-- =============================================================================
-- semantic-views-br | 02_pipeline.sql
-- Dynamic Tables RAW -> SILVER -> GOLD com as regras de negócio.
--
-- Regras (detalhe e exemplo numérico em docs/regras-de-negocio.md):
--   receita bruta   = quantidade x preço unitário praticado (só notas emitidas)
--   base tributável = receita bruta - descontos - devoluções
--   impostos        = base x (ICMS da UF de destino + PIS + COFINS)
--   deduções        = descontos + devoluções + impostos
--   receita líquida = receita bruta - deduções
--   margem bruta    = receita líquida - CMV
-- Notas canceladas ficam na tabela (para dar pra contar), com todas as medidas
-- de receita zeradas e o valor em VL_CANCELADO.
--
-- Nomes: as colunas de medida da GOLD têm prefixo técnico (vl_ = valor em R$,
-- qt_ = quantidade). Os nomes de negócio (receita_liquida, margem_bruta...)
-- ficam para a Semantic View. Isso evita conflito de nome: na Semantic View,
-- uma referência a um nome que é ao mesmo tempo coluna e expressão semântica
-- resolve para a expressão semântica.
--
-- ALÍQUOTAS ILUSTRATIVAS: valores ilustrativos, não use como referência fiscal.
-- PIS 1,65% e COFINS 7,6% (regime não cumulativo simplificado); ICMS em RAW.UFS.
--
-- Agendamento: SILVER usa TARGET_LAG = DOWNSTREAM (só atualiza quando a GOLD
-- pede) e a GOLD usa '1 day'. Os dados são estáticos, então as atualizações
-- não têm o que processar. Para zerar até isso, suspenda (ver fim do arquivo).
--
-- Docs consultadas:
--   https://docs.snowflake.com/en/sql-reference/sql/create-dynamic-table
--   https://docs.snowflake.com/en/user-guide/dynamic-tables-privileges
--   https://docs.snowflake.com/en/user-guide/dynamic-tables-supported-queries
--   https://docs.snowflake.com/en/user-guide/dynamic-tables-target-lag
--   https://docs.snowflake.com/en/sql-reference/sql/alter-dynamic-table
--   https://docs.snowflake.com/en/sql-reference/functions/year (WEEKISO e YEAROFWEEKISO)
-- =============================================================================

USE ROLE SVBR_ROLE;
USE WAREHOUSE SVBR_WH;
USE DATABASE SVBR_DEMO;

-- =============================================================================
-- SILVER
-- =============================================================================

-- Notas com status e canal padronizados.
CREATE OR REPLACE DYNAMIC TABLE SILVER.NOTAS
TARGET_LAG = DOWNSTREAM
WAREHOUSE = SVBR_WH
REFRESH_MODE = AUTO
COMMENT = 'Notas fiscais com status e canal padronizados'
AS
SELECT
    nota_id,
    data_emissao,
    cliente_id,
    uf_origem,
    uf_destino,
    CASE canal
        WHEN 'loja' THEN 'Loja física'
        WHEN 'e-commerce' THEN 'E-commerce'
        WHEN 'marketplace' THEN 'Marketplace'
    END AS canal,
    UPPER(status) AS status_nota,
    status = 'emitida' AS nota_emitida
FROM RAW.NOTAS_FISCAIS;

-- Devoluções agregadas por item (hoje é no máximo uma por item, mas o
-- agregado deixa a regra correta se alguém gerar devoluções parciais repetidas).
CREATE OR REPLACE DYNAMIC TABLE SILVER.DEVOLUCOES_POR_ITEM
TARGET_LAG = DOWNSTREAM
WAREHOUSE = SVBR_WH
REFRESH_MODE = AUTO
COMMENT = 'Quantidade devolvida por item de nota'
AS
SELECT
    item_id,
    SUM(quantidade_devolvida) AS quantidade_devolvida,
    MAX(data_devolucao) AS data_ultima_devolucao
FROM RAW.DEVOLUCOES
GROUP BY item_id;

-- Item com tudo que a regra de negócio precisa numa linha só.
CREATE OR REPLACE DYNAMIC TABLE SILVER.ITENS_ENRIQUECIDOS
TARGET_LAG = DOWNSTREAM
WAREHOUSE = SVBR_WH
REFRESH_MODE = AUTO
COMMENT = 'Itens de nota com nota, produto, alíquota de ICMS ilustrativa e devolução'
AS
SELECT
    i.item_id,
    i.nota_id,
    i.item_seq,
    n.data_emissao,
    n.cliente_id,
    i.produto_id,
    n.uf_origem,
    n.uf_destino,
    n.canal,
    n.status_nota,
    n.nota_emitida,
    i.quantidade,
    i.preco_unitario,
    i.valor_desconto,
    p.custo_unitario,
    u.aliquota_icms,
    COALESCE(d.quantidade_devolvida, 0) AS quantidade_devolvida
FROM RAW.ITENS_NOTA AS i
INNER JOIN SILVER.NOTAS AS n
    ON i.nota_id = n.nota_id
INNER JOIN RAW.PRODUTOS AS p
    ON i.produto_id = p.produto_id
INNER JOIN RAW.UFS AS u
    ON n.uf_destino = u.uf
LEFT OUTER JOIN SILVER.DEVOLUCOES_POR_ITEM AS d
    ON i.item_id = d.item_id;

-- =============================================================================
-- GOLD
-- =============================================================================

-- Fato no grão de item de nota. Todas as medidas de receita são zero em notas
-- canceladas; o valor que seria faturado fica em VALOR_CANCELADO.
CREATE OR REPLACE DYNAMIC TABLE GOLD.FATO_VENDAS (
    item_id COMMENT 'Chave do item (NOTA_ID * 10 + ITEM_SEQ)',
    nota_id COMMENT 'Número da nota fiscal',
    data_emissao COMMENT 'Data de emissão da nota. Devoluções contam na data da venda original',
    cliente_id COMMENT 'Cliente da nota',
    produto_id COMMENT 'Produto vendido',
    uf_origem COMMENT 'UF de origem (fixa em SP)',
    uf_destino COMMENT 'UF de destino da mercadoria, define o ICMS',
    canal COMMENT 'Canal de venda: Loja física, E-commerce ou Marketplace',
    status_nota COMMENT 'EMITIDA ou CANCELADA',
    nota_emitida COMMENT 'TRUE se a nota foi emitida (não cancelada)',
    qt_vendida COMMENT 'Quantidade vendida (0 se a nota foi cancelada)',
    qt_devolvida COMMENT 'Quantidade devolvida pelo cliente',
    vl_preco_unitario COMMENT 'Preço unitário praticado',
    vl_receita_bruta COMMENT 'Quantidade x preço unitário, só notas emitidas',
    vl_desconto COMMENT 'Desconto concedido no item',
    vl_devolucao COMMENT 'Valor devolvido, já líquido do desconto proporcional',
    vl_base_impostos COMMENT 'Receita bruta - descontos - devoluções',
    aliquota_icms COMMENT 'ICMS ILUSTRATIVO da UF de destino. Não use como referência fiscal',
    vl_icms COMMENT 'ICMS ilustrativo sobre a base',
    vl_pis COMMENT 'PIS ilustrativo (1,65%) sobre a base',
    vl_cofins COMMENT 'COFINS ilustrativo (7,6%) sobre a base',
    vl_impostos COMMENT 'ICMS + PIS + COFINS',
    vl_deducoes COMMENT 'Descontos + devoluções + impostos sobre venda',
    vl_receita_liquida COMMENT 'Receita bruta - deduções',
    vl_cmv COMMENT 'Custo das mercadorias vendidas (quantidade não devolvida x custo unitário)',
    vl_margem_bruta COMMENT 'Receita líquida - CMV',
    vl_cancelado COMMENT 'Valor bruto de notas canceladas (zero nas emitidas)'
)
TARGET_LAG = '1 day'
WAREHOUSE = SVBR_WH
REFRESH_MODE = AUTO
COMMENT = 'Fato de vendas no grão de item, com receita bruta, deduções e receita líquida'
AS
WITH valores AS (
    -- Referências qualificadas com "e." de propósito: alguns aliases abaixo têm
    -- o mesmo nome da coluna de origem, e o Snowflake permite referenciar alias
    -- na mesma SELECT. Qualificar evita qualquer ambiguidade.
    SELECT
        e.item_id,
        e.nota_id,
        e.data_emissao,
        e.cliente_id,
        e.produto_id,
        e.uf_origem,
        e.uf_destino,
        e.canal,
        e.status_nota,
        e.nota_emitida,
        e.preco_unitario,
        e.aliquota_icms,
        e.custo_unitario,
        IFF(e.nota_emitida, e.quantidade, 0) AS quantidade,
        IFF(e.nota_emitida, e.quantidade_devolvida, 0) AS quantidade_devolvida,
        IFF(e.nota_emitida, e.quantidade * e.preco_unitario, 0)::NUMBER(14, 2) AS receita_bruta,
        IFF(e.nota_emitida, e.valor_desconto, 0)::NUMBER(14, 2) AS valor_desconto,
        -- Devolução pelo preço efetivamente pago: preço - desconto unitário.
        IFF(
            e.nota_emitida,
            ROUND(e.quantidade_devolvida * (e.preco_unitario - e.valor_desconto / e.quantidade), 2),
            0
        )::NUMBER(14, 2) AS valor_devolucao,
        IFF(e.nota_emitida, 0, e.quantidade * e.preco_unitario)::NUMBER(14, 2) AS valor_cancelado
    FROM SILVER.ITENS_ENRIQUECIDOS AS e
),

impostos AS (
    SELECT
        *,
        (receita_bruta - valor_desconto - valor_devolucao)::NUMBER(14, 2) AS base_impostos,
        ROUND((receita_bruta - valor_desconto - valor_devolucao) * aliquota_icms, 2)::NUMBER(14, 2) AS valor_icms,
        ROUND((receita_bruta - valor_desconto - valor_devolucao) * 0.0165, 2)::NUMBER(14, 2) AS valor_pis,
        ROUND((receita_bruta - valor_desconto - valor_devolucao) * 0.076, 2)::NUMBER(14, 2) AS valor_cofins
    FROM valores
)

SELECT
    item_id,
    nota_id,
    data_emissao,
    cliente_id,
    produto_id,
    uf_origem,
    uf_destino,
    canal,
    status_nota,
    nota_emitida,
    quantidade,
    quantidade_devolvida,
    preco_unitario,
    receita_bruta,
    valor_desconto,
    valor_devolucao,
    base_impostos,
    aliquota_icms,
    valor_icms,
    valor_pis,
    valor_cofins,
    (valor_icms + valor_pis + valor_cofins)::NUMBER(14, 2) AS valor_impostos,
    (valor_desconto + valor_devolucao + valor_icms + valor_pis + valor_cofins)::NUMBER(14, 2) AS deducoes,
    (base_impostos - valor_icms - valor_pis - valor_cofins)::NUMBER(14, 2) AS receita_liquida,
    ((quantidade - quantidade_devolvida) * custo_unitario)::NUMBER(14, 2) AS cmv,
    (
        base_impostos - valor_icms - valor_pis - valor_cofins
        - (quantidade - quantidade_devolvida) * custo_unitario
    )::NUMBER(14, 2) AS margem_bruta,
    valor_cancelado
FROM impostos;

CREATE OR REPLACE DYNAMIC TABLE GOLD.DIM_CLIENTE
TARGET_LAG = '1 day'
WAREHOUSE = SVBR_WH
REFRESH_MODE = AUTO
COMMENT = 'Clientes fictícios com UF e região de cadastro'
AS
SELECT
    c.cliente_id,
    c.nome AS nome_cliente,
    c.tipo_pessoa,
    IFF(c.tipo_pessoa = 'PF', 'Pessoa física', 'Pessoa jurídica') AS descricao_tipo_pessoa,
    c.cidade,
    c.uf,
    u.nome_uf,
    u.regiao,
    c.data_cadastro
FROM RAW.CLIENTES AS c
INNER JOIN RAW.UFS AS u
    ON c.uf = u.uf;

CREATE OR REPLACE DYNAMIC TABLE GOLD.DIM_PRODUTO
TARGET_LAG = '1 day'
WAREHOUSE = SVBR_WH
REFRESH_MODE = AUTO
COMMENT = 'Catálogo fictício de produtos'
AS
SELECT
    produto_id,
    nome AS nome_produto,
    categoria,
    subcategoria,
    preco_lista,
    custo_unitario
FROM RAW.PRODUTOS;

-- UF de destino da nota (é por ela que o ICMS e as perguntas por estado/região
-- funcionam).
CREATE OR REPLACE DYNAMIC TABLE GOLD.DIM_UF
TARGET_LAG = '1 day'
WAREHOUSE = SVBR_WH
REFRESH_MODE = AUTO
COMMENT = 'UFs com região e alíquota de ICMS ilustrativa (não use como referência fiscal)'
AS
SELECT
    uf,
    nome_uf,
    regiao,
    capital,
    aliquota_icms
FROM RAW.UFS;

CREATE OR REPLACE DYNAMIC TABLE GOLD.DIM_CALENDARIO
TARGET_LAG = '1 day'
WAREHOUSE = SVBR_WH
REFRESH_MODE = AUTO
COMMENT = 'Calendário em português'
AS
SELECT
    data_calendario,
    ano,
    mes,
    nome_mes,
    ano_mes,
    trimestre,
    nome_trimestre,
    dia,
    dia_semana,
    nome_dia_semana,
    fim_de_semana,
    WEEKISO(data_calendario) AS semana_do_ano,
    YEAROFWEEKISO(data_calendario) || '-S' || LPAD(WEEKISO(data_calendario), 2, '0') AS ano_semana
FROM RAW.CALENDARIO;

-- =============================================================================
-- Conferência
-- =============================================================================

-- Modo de refresh escolhido pelo AUTO (e o motivo, se caiu para FULL).
SHOW DYNAMIC TABLES IN DATABASE SVBR_DEMO; -- noqa: PRS

-- Fechamento por ano: as identidades da regra têm que bater (diferenças = 0).
SELECT
    YEAR(data_emissao) AS ano,
    COUNT(DISTINCT IFF(nota_emitida, nota_id, NULL)) AS notas_emitidas,
    COUNT(DISTINCT IFF(NOT nota_emitida, nota_id, NULL)) AS notas_canceladas,
    SUM(vl_receita_bruta) AS vl_receita_bruta,
    SUM(vl_deducoes) AS vl_deducoes,
    SUM(vl_receita_liquida) AS vl_receita_liquida,
    SUM(vl_margem_bruta) AS vl_margem_bruta,
    ROUND(SUM(vl_devolucao) / NULLIF(SUM(vl_receita_bruta), 0) * 100, 2) AS pct_devolucao,
    SUM(vl_receita_bruta) - SUM(vl_deducoes) - SUM(vl_receita_liquida) AS dif_liquida,
    SUM(vl_deducoes) - SUM(vl_desconto) - SUM(vl_devolucao) - SUM(vl_impostos) AS dif_deducoes
FROM GOLD.FATO_VENDAS
GROUP BY ano
ORDER BY ano;

-- =============================================================================
-- Opcional: zerar o custo de agendamento depois da demo
-- =============================================================================
-- Nada depende da GOLD ainda; com ela suspensa, a SILVER (DOWNSTREAM) também
-- para de atualizar sozinha. Para voltar, troque SUSPEND por RESUME.
-- ALTER DYNAMIC TABLE GOLD.FATO_VENDAS SUSPEND;
-- ALTER DYNAMIC TABLE GOLD.DIM_CLIENTE SUSPEND;
-- ALTER DYNAMIC TABLE GOLD.DIM_PRODUTO SUSPEND;
-- ALTER DYNAMIC TABLE GOLD.DIM_UF SUSPEND;
-- ALTER DYNAMIC TABLE GOLD.DIM_CALENDARIO SUSPEND;
