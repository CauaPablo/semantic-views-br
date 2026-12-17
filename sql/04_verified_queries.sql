-- =============================================================================
-- semantic-views-br | 04_verified_queries.sql
-- GERADO por eval/gerar_sql.py a partir de eval/perguntas.yaml. Não edite à mão.
--
-- As verified queries vivem dentro da Semantic View (cláusula
-- AI_VERIFIED_QUERIES do 03_semantic_view.sql), escritas com nomes lógicos
-- (__vendas, receita_liquida_item...). Este arquivo traz as MESMAS consultas
-- traduzidas para as tabelas físicas da GOLD: rode no worksheet para ver a
-- resposta certa de cada pergunta antes de perguntar ao Cortex Analyst.
--
-- Valores esperados (semente fixa; conferidos numa conta real em 14/12/2026):
--   aval_07 (receita líquida de 2025) = R$ 47.233.239,28
--   receita líquida total de 2024     = R$ 42.593.387,22
-- Se a sua conta der outro número, confira o fechamento no fim do 02.
--
-- Doc: https://docs.snowflake.com/en/user-guide/views-semantic/verified-query-repository
-- =============================================================================

USE ROLE SVBR_ROLE;
USE WAREHOUSE SVBR_WH;

-- =============================================================================
-- GUIA (ficam na view e guiam o Analyst)
-- =============================================================================

-- guia_receita_por_ano
-- Qual foi a receita líquida por ano?
SELECT
    c.ano,
    ROUND(SUM(v.vl_receita_liquida), 2) AS receita_liquida
FROM SVBR_DEMO.GOLD.FATO_VENDAS AS v
INNER JOIN SVBR_DEMO.GOLD.DIM_CALENDARIO AS c ON v.data_emissao = c.data_calendario
GROUP BY c.ano
ORDER BY c.ano;

-- guia_bruta_deducoes_liquida_2024
-- Qual a receita bruta, as deduções e a receita líquida de 2024?
SELECT
    ROUND(SUM(vl_receita_bruta), 2) AS receita_bruta,
    ROUND(SUM(vl_deducoes), 2) AS deducoes,
    ROUND(SUM(vl_receita_liquida), 2) AS receita_liquida
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2024-01-01' AND '2024-12-31';

-- guia_faturamento_por_canal_2024
-- Quanto faturamos por canal de venda em 2024?
SELECT
    canal,
    ROUND(SUM(vl_receita_liquida), 2) AS receita_liquida
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2024-01-01' AND '2024-12-31'
GROUP BY canal
ORDER BY receita_liquida DESC;

-- guia_receita_por_regiao_2024
-- Qual a receita líquida por região em 2024?
SELECT
    u.regiao,
    ROUND(SUM(v.vl_receita_liquida), 2) AS receita_liquida
FROM SVBR_DEMO.GOLD.FATO_VENDAS AS v
INNER JOIN SVBR_DEMO.GOLD.DIM_UF AS u ON v.uf_destino = u.uf
WHERE v.data_emissao BETWEEN '2024-01-01' AND '2024-12-31'
GROUP BY u.regiao
ORDER BY receita_liquida DESC;

-- guia_top3_categorias_2024
-- Quais as 3 categorias com maior receita líquida em 2024?
SELECT
    p.categoria,
    ROUND(SUM(v.vl_receita_liquida), 2) AS receita_liquida
FROM SVBR_DEMO.GOLD.FATO_VENDAS AS v
INNER JOIN SVBR_DEMO.GOLD.DIM_PRODUTO AS p ON v.produto_id = p.produto_id
WHERE v.data_emissao BETWEEN '2024-01-01' AND '2024-12-31'
GROUP BY p.categoria
ORDER BY receita_liquida DESC
LIMIT 3;

-- guia_canceladas_2024
-- Quantas notas foram canceladas em 2024 e qual o valor cancelado?
SELECT
    COUNT(DISTINCT IFF(NOT nota_emitida, nota_id, NULL)) AS notas_canceladas,
    ROUND(SUM(vl_cancelado), 2) AS valor_cancelado
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2024-01-01' AND '2024-12-31';

-- guia_ticket_medio_mensal_2024
-- Qual o ticket médio por mês em 2024?
SELECT
    c.ano_mes,
    ROUND(SUM(v.vl_receita_liquida) / NULLIF(COUNT(DISTINCT IFF(v.nota_emitida, v.nota_id, NULL)), 0), 2)
        AS ticket_medio
FROM SVBR_DEMO.GOLD.FATO_VENDAS AS v
INNER JOIN SVBR_DEMO.GOLD.DIM_CALENDARIO AS c ON v.data_emissao = c.data_calendario
WHERE c.ano = 2024
GROUP BY c.ano_mes
ORDER BY c.ano_mes;

-- guia_taxa_devolucao_canal_2024
-- Qual a taxa de devolução por canal em 2024?
SELECT
    canal,
    ROUND(SUM(vl_devolucao) / NULLIF(SUM(vl_receita_bruta), 0) * 100, 2) AS taxa_devolucao_pct
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2024-01-01' AND '2024-12-31'
GROUP BY canal
ORDER BY taxa_devolucao_pct DESC;

-- guia_margem_por_categoria_2024
-- Qual a margem bruta e a margem bruta percentual por categoria em 2024?
SELECT
    p.categoria,
    ROUND(SUM(v.vl_margem_bruta), 2) AS margem_bruta,
    ROUND(SUM(v.vl_margem_bruta) / NULLIF(SUM(v.vl_receita_liquida), 0) * 100, 2) AS margem_bruta_pct
FROM SVBR_DEMO.GOLD.FATO_VENDAS AS v
INNER JOIN SVBR_DEMO.GOLD.DIM_PRODUTO AS p ON v.produto_id = p.produto_id
WHERE v.data_emissao BETWEEN '2024-01-01' AND '2024-12-31'
GROUP BY p.categoria
ORDER BY margem_bruta DESC;

-- guia_receita_pj_2024
-- Qual a receita líquida de clientes pessoa jurídica em 2024?
SELECT ROUND(SUM(v.vl_receita_liquida), 2) AS receita_liquida
FROM SVBR_DEMO.GOLD.FATO_VENDAS AS v
INNER JOIN SVBR_DEMO.GOLD.DIM_CLIENTE AS cl ON v.cliente_id = cl.cliente_id
WHERE
    cl.tipo_pessoa = 'PJ'
    AND v.data_emissao BETWEEN '2024-01-01' AND '2024-12-31';

-- guia_impostos_por_uf_2024
-- Quanto foi pago de ICMS, PIS e COFINS por UF em 2024?
SELECT
    uf_destino,
    ROUND(SUM(vl_icms), 2) AS icms,
    ROUND(SUM(vl_pis), 2) AS pis,
    ROUND(SUM(vl_cofins), 2) AS cofins,
    ROUND(SUM(vl_impostos), 2) AS impostos_sobre_venda
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2024-01-01' AND '2024-12-31'
GROUP BY uf_destino
ORDER BY impostos_sobre_venda DESC;

-- guia_receita_ultimos_12_meses
-- Qual a receita líquida dos últimos 12 meses?
SELECT ROUND(SUM(vl_receita_liquida), 2) AS receita_liquida
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2025-01-01' AND '2025-12-31';

-- guia_taxa_cancelamento_canal_2024
-- Qual a taxa de cancelamento por canal em 2024?
SELECT
    canal,
    ROUND(SUM(vl_cancelado) / NULLIF(SUM(vl_receita_bruta) + SUM(vl_cancelado), 0) * 100, 2)
        AS taxa_cancelamento_pct
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2024-01-01' AND '2024-12-31'
GROUP BY canal
ORDER BY taxa_cancelamento_pct DESC;

-- guia_recorrencia_clientes_2024
-- Qual o percentual de clientes que compraram mais de uma vez em 2024?
WITH notas_por_cliente AS (
    SELECT
        cliente_id,
        COUNT(DISTINCT nota_id) AS notas
    FROM SVBR_DEMO.GOLD.FATO_VENDAS
    WHERE
        nota_emitida
        AND data_emissao BETWEEN '2024-01-01' AND '2024-12-31'
    GROUP BY cliente_id
)

SELECT ROUND(COUNT_IF(notas >= 2) / NULLIF(COUNT(*), 0) * 100, 2) AS recorrencia_pct
FROM notas_por_cliente;

-- guia_clientes_ativos_2024
-- Quantos clientes compraram em 2024?
SELECT COUNT(DISTINCT cliente_id) AS clientes_ativos
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE
    nota_emitida
    AND data_emissao BETWEEN '2024-01-01' AND '2024-12-31';

-- guia_receita_por_cliente_ativo_2024
-- Qual foi a receita líquida por cliente ativo em 2024?
SELECT
    ROUND(
        SUM(vl_receita_liquida) / NULLIF(COUNT(DISTINCT IFF(nota_emitida, cliente_id, NULL)), 0),
        2
    ) AS receita_por_cliente_ativo
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2024-01-01' AND '2024-12-31';

-- guia_itens_por_nota_2024
-- Qual o número médio de itens por nota em 2024?
SELECT
    ROUND(SUM(qt_vendida) / NULLIF(COUNT(DISTINCT IFF(nota_emitida, nota_id, NULL)), 0), 2)
        AS itens_por_nota
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2024-01-01' AND '2024-12-31';

-- guia_preco_medio_praticado_2024
-- Qual o preço médio praticado por unidade em 2024?
SELECT ROUND(SUM(vl_receita_bruta) / NULLIF(SUM(qt_vendida), 0), 2) AS preco_medio_praticado
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2024-01-01' AND '2024-12-31';

-- guia_desconto_medio_categoria_2024
-- Qual o desconto médio percentual por categoria em 2024?
SELECT
    p.categoria,
    ROUND(SUM(v.vl_desconto) / NULLIF(SUM(v.vl_receita_bruta), 0) * 100, 2) AS desconto_medio_pct
FROM SVBR_DEMO.GOLD.FATO_VENDAS AS v
INNER JOIN SVBR_DEMO.GOLD.DIM_PRODUTO AS p ON v.produto_id = p.produto_id
WHERE v.data_emissao BETWEEN '2024-01-01' AND '2024-12-31'
GROUP BY p.categoria
ORDER BY desconto_medio_pct DESC;

-- guia_carga_tributaria_canal_2024
-- Qual a carga tributária percentual por canal de venda em 2024?
SELECT
    canal,
    ROUND(SUM(vl_impostos) / NULLIF(SUM(vl_receita_bruta), 0) * 100, 2) AS carga_tributaria_pct
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2024-01-01' AND '2024-12-31'
GROUP BY canal
ORDER BY carga_tributaria_pct DESC;

-- guia_markup_por_categoria_2024
-- Qual o markup por categoria em 2024?
SELECT
    p.categoria,
    ROUND(SUM(v.vl_receita_liquida) / NULLIF(SUM(v.vl_cmv), 0), 2) AS markup
FROM SVBR_DEMO.GOLD.FATO_VENDAS AS v
INNER JOIN SVBR_DEMO.GOLD.DIM_PRODUTO AS p ON v.produto_id = p.produto_id
WHERE v.data_emissao BETWEEN '2024-01-01' AND '2024-12-31'
GROUP BY p.categoria
ORDER BY markup DESC;

-- guia_participacao_canal_2024
-- Qual a participação de cada canal na receita líquida em 2024?
SELECT
    canal,
    ROUND(SUM(vl_receita_liquida), 2) AS receita_liquida,
    ROUND(SUM(vl_receita_liquida) / NULLIF(SUM(SUM(vl_receita_liquida)) OVER (), 0) * 100, 2)
        AS participacao_pct
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2024-01-01' AND '2024-12-31'
GROUP BY canal
ORDER BY participacao_pct DESC;

-- guia_crescimento_mensal_2024
-- Qual o crescimento da receita líquida de cada mês de 2024 contra o mês anterior?
WITH mensal AS (
    SELECT
        c.ano_mes,
        ROUND(SUM(v.vl_receita_liquida), 2) AS receita_liquida
    FROM SVBR_DEMO.GOLD.FATO_VENDAS AS v
    INNER JOIN SVBR_DEMO.GOLD.DIM_CALENDARIO AS c ON v.data_emissao = c.data_calendario
    WHERE v.data_emissao BETWEEN '2024-01-01' AND '2024-12-31'
    GROUP BY c.ano_mes
)

SELECT
    ano_mes,
    receita_liquida,
    ROUND((receita_liquida / NULLIF(LAG(receita_liquida) OVER (ORDER BY ano_mes), 0) - 1) * 100, 2)
        AS crescimento_mes_anterior_pct
FROM mensal
ORDER BY ano_mes;

-- guia_crescimento_trimestre_ano_contra_ano
-- Qual o crescimento da receita líquida de cada trimestre de 2025 contra o mesmo trimestre de 2024?
WITH trimestral AS (
    SELECT
        c.trimestre,
        ROUND(SUM(IFF(c.ano = 2024, v.vl_receita_liquida, 0)), 2) AS receita_liquida_2024,
        ROUND(SUM(IFF(c.ano = 2025, v.vl_receita_liquida, 0)), 2) AS receita_liquida_2025
    FROM SVBR_DEMO.GOLD.FATO_VENDAS AS v
    INNER JOIN SVBR_DEMO.GOLD.DIM_CALENDARIO AS c ON v.data_emissao = c.data_calendario
    WHERE v.data_emissao BETWEEN '2024-01-01' AND '2025-12-31'
    GROUP BY c.trimestre
)

SELECT
    trimestre,
    receita_liquida_2024,
    receita_liquida_2025,
    ROUND((receita_liquida_2025 / NULLIF(receita_liquida_2024, 0) - 1) * 100, 2) AS crescimento_ano_contra_ano_pct
FROM trimestral
ORDER BY trimestre;

-- guia_receita_acumulada_ano_2024
-- Qual a receita líquida acumulada no ano (YTD) por mês em 2024?
SELECT
    c.ano_mes,
    ROUND(SUM(v.vl_receita_liquida), 2) AS receita_liquida,
    ROUND(SUM(SUM(v.vl_receita_liquida)) OVER (PARTITION BY c.ano ORDER BY c.ano_mes), 2)
        AS receita_liquida_acumulada_ano
FROM SVBR_DEMO.GOLD.FATO_VENDAS AS v
INNER JOIN SVBR_DEMO.GOLD.DIM_CALENDARIO AS c ON v.data_emissao = c.data_calendario
WHERE v.data_emissao BETWEEN '2024-01-01' AND '2024-12-31'
GROUP BY c.ano, c.ano_mes
ORDER BY c.ano_mes;

-- guia_curva_abc_produtos_2024
-- Qual a curva ABC dos produtos por receita líquida em 2024?
WITH por_produto AS (
    SELECT
        p.produto_id,
        p.nome_produto,
        SUM(v.vl_receita_liquida) AS receita_liquida
    FROM SVBR_DEMO.GOLD.FATO_VENDAS AS v
    INNER JOIN SVBR_DEMO.GOLD.DIM_PRODUTO AS p ON v.produto_id = p.produto_id
    WHERE v.data_emissao BETWEEN '2024-01-01' AND '2024-12-31'
    GROUP BY p.produto_id, p.nome_produto
),

acumulado AS (
    SELECT
        produto_id,
        nome_produto,
        receita_liquida,
        SUM(receita_liquida) OVER (ORDER BY receita_liquida DESC, produto_id ASC) AS receita_acumulada,
        SUM(receita_liquida) OVER () AS receita_total
    FROM por_produto
)

SELECT
    nome_produto,
    ROUND(receita_liquida, 2) AS receita_liquida,
    ROUND(receita_acumulada / NULLIF(receita_total, 0) * 100, 2) AS participacao_acumulada_pct,
    CASE
        WHEN (receita_acumulada - receita_liquida) / NULLIF(receita_total, 0) < 0.80 THEN 'A'
        WHEN (receita_acumulada - receita_liquida) / NULLIF(receita_total, 0) < 0.95 THEN 'B'
        ELSE 'C'
    END AS classe_abc
FROM acumulado
ORDER BY receita_liquida DESC, produto_id ASC;

-- guia_concentracao_top10_clientes_2024
-- Qual a concentração de receita: quanto da receita líquida de 2024 vem dos 10% maiores clientes?
WITH por_cliente AS (
    SELECT
        cliente_id,
        SUM(vl_receita_liquida) AS receita_liquida
    FROM SVBR_DEMO.GOLD.FATO_VENDAS
    WHERE data_emissao BETWEEN '2024-01-01' AND '2024-12-31'
    GROUP BY cliente_id
    HAVING SUM(vl_receita_liquida) > 0
),

ranqueado AS (
    SELECT
        receita_liquida,
        ROW_NUMBER() OVER (ORDER BY receita_liquida DESC, cliente_id ASC) AS posicao,
        COUNT(*) OVER () AS total_clientes
    FROM por_cliente
)

SELECT
    MAX(total_clientes) AS clientes_ativos,
    COUNT_IF(posicao <= CEIL(total_clientes * 0.10)) AS clientes_no_topo,
    ROUND(SUM(IFF(posicao <= CEIL(total_clientes * 0.10), receita_liquida, 0)), 2) AS receita_liquida_topo,
    ROUND(
        SUM(IFF(posicao <= CEIL(total_clientes * 0.10), receita_liquida, 0)) / NULLIF(SUM(receita_liquida), 0) * 100, 2
    ) AS participacao_topo_pct
FROM ranqueado;

-- guia_receita_dia_util_fim_de_semana_2024
-- Qual a receita líquida de dias úteis e de fim de semana em 2024?
SELECT
    c.fim_de_semana,
    ROUND(SUM(v.vl_receita_liquida), 2) AS receita_liquida
FROM SVBR_DEMO.GOLD.FATO_VENDAS AS v
INNER JOIN SVBR_DEMO.GOLD.DIM_CALENDARIO AS c ON v.data_emissao = c.data_calendario
WHERE v.data_emissao BETWEEN '2024-01-01' AND '2024-12-31'
GROUP BY c.fim_de_semana
ORDER BY c.fim_de_semana;

-- guia_receita_por_semana_jan_2024
-- Qual a receita líquida por semana do ano em janeiro de 2024?
SELECT
    c.ano_semana,
    ROUND(SUM(v.vl_receita_liquida), 2) AS receita_liquida
FROM SVBR_DEMO.GOLD.FATO_VENDAS AS v
INNER JOIN SVBR_DEMO.GOLD.DIM_CALENDARIO AS c ON v.data_emissao = c.data_calendario
WHERE v.data_emissao BETWEEN '2024-01-01' AND '2024-01-31'
GROUP BY c.ano_semana
ORDER BY c.ano_semana;

-- =============================================================================
-- AVALIAÇÃO (gabarito do 05_avaliacao.sql)
-- =============================================================================

-- aval_01_receita_liquida_2025 [direta]
-- Qual foi a receita líquida em 2025?
SELECT ROUND(SUM(vl_receita_liquida), 2) AS receita_liquida
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2025-01-01' AND '2025-12-31';

-- aval_02_receita_bruta_2025 [direta]
-- Qual foi a receita bruta em 2025?
SELECT ROUND(SUM(vl_receita_bruta), 2) AS receita_bruta
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2025-01-01' AND '2025-12-31';

-- aval_03_margem_bruta_2025 [direta]
-- Qual foi a margem bruta em 2025?
SELECT ROUND(SUM(vl_margem_bruta), 2) AS margem_bruta
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2025-01-01' AND '2025-12-31';

-- aval_04_notas_emitidas_2025 [direta]
-- Quantas notas fiscais foram emitidas em 2025?
SELECT COUNT(DISTINCT IFF(nota_emitida, nota_id, NULL)) AS notas_emitidas
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2025-01-01' AND '2025-12-31';

-- aval_05_ticket_medio_2025 [direta]
-- Qual foi o ticket médio em 2025?
SELECT
    ROUND(SUM(vl_receita_liquida) / NULLIF(COUNT(DISTINCT IFF(nota_emitida, nota_id, NULL)), 0), 2)
        AS ticket_medio
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2025-01-01' AND '2025-12-31';

-- aval_06_receita_dezembro_2025 [direta]
-- Qual foi a receita líquida em dezembro de 2025?
SELECT ROUND(SUM(vl_receita_liquida), 2) AS receita_liquida
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2025-12-01' AND '2025-12-31';

-- aval_07_faturamento_liquido_2025 [sinonimo]
-- Qual foi o faturamento líquido em 2025?
SELECT ROUND(SUM(vl_receita_liquida), 2) AS receita_liquida
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2025-01-01' AND '2025-12-31';

-- aval_08_vendemos_sp_ultimo_trimestre [sinonimo]
-- Quanto vendemos em SP no último trimestre?
SELECT ROUND(SUM(vl_receita_liquida), 2) AS receita_liquida
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE
    uf_destino = 'SP'
    AND data_emissao BETWEEN '2025-10-01' AND '2025-12-31';

-- aval_09_faturamento_rio_2025 [sinonimo]
-- Qual o faturamento do estado do Rio de Janeiro em 2025?
SELECT ROUND(SUM(vl_receita_liquida), 2) AS receita_liquida
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE
    uf_destino = 'RJ'
    AND data_emissao BETWEEN '2025-01-01' AND '2025-12-31';

-- aval_10_venda_liquida_marketplace_2025 [sinonimo]
-- Qual foi a venda líquida no marketplace em 2025?
SELECT ROUND(SUM(vl_receita_liquida), 2) AS receita_liquida
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE
    canal = 'Marketplace'
    AND data_emissao BETWEEN '2025-01-01' AND '2025-12-31';

-- aval_11_lucro_bruto_por_canal_2025 [sinonimo]
-- Qual foi o lucro bruto por canal em 2025?
SELECT
    canal,
    ROUND(SUM(vl_margem_bruta), 2) AS margem_bruta
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2025-01-01' AND '2025-12-31'
GROUP BY canal
ORDER BY margem_bruta DESC;

-- aval_12_pedidos_ecommerce_2025 [sinonimo]
-- Quantos pedidos tivemos no e-commerce em 2025?
SELECT COUNT(DISTINCT IFF(nota_emitida, nota_id, NULL)) AS notas_emitidas
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE
    canal = 'E-commerce'
    AND data_emissao BETWEEN '2025-01-01' AND '2025-12-31';

-- aval_13_receita_novembro_2025 [sinonimo]
-- Qual foi a receita em novembro de 2025?
SELECT ROUND(SUM(vl_receita_liquida), 2) AS receita_liquida
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2025-11-01' AND '2025-11-30';

-- aval_14_bruta_vs_liquida_2025 [armadilha]
-- Qual a diferença entre a receita bruta e a receita líquida em 2025?
SELECT
    ROUND(SUM(vl_receita_bruta), 2) AS receita_bruta,
    ROUND(SUM(vl_receita_liquida), 2) AS receita_liquida,
    ROUND(SUM(vl_receita_bruta) - SUM(vl_receita_liquida), 2) AS diferenca
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2025-01-01' AND '2025-12-31';

-- aval_15_valor_cancelado_2025 [armadilha]
-- Quanto deixamos de faturar com notas canceladas em 2025?
SELECT ROUND(SUM(vl_cancelado), 2) AS valor_cancelado
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2025-01-01' AND '2025-12-31';

-- aval_16_devolucoes_2025 [armadilha]
-- Qual foi o valor total de devoluções em 2025?
SELECT ROUND(SUM(vl_devolucao), 2) AS devolucoes
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2025-01-01' AND '2025-12-31';

-- aval_17_icms_2025 [armadilha]
-- Quanto pagamos de ICMS em 2025?
SELECT ROUND(SUM(vl_icms), 2) AS icms
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2025-01-01' AND '2025-12-31';

-- aval_18_notas_canceladas_2025 [armadilha]
-- Quantas notas foram canceladas em 2025?
SELECT COUNT(DISTINCT IFF(NOT nota_emitida, nota_id, NULL)) AS notas_canceladas
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2025-01-01' AND '2025-12-31';

-- aval_19_descontos_2025 [armadilha]
-- Qual foi o total de descontos concedidos em 2025?
SELECT ROUND(SUM(vl_desconto), 2) AS descontos
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2025-01-01' AND '2025-12-31';

-- aval_26_taxa_cancelamento_2025 [armadilha]
-- Qual foi a taxa de cancelamento, em valor, em 2025?
SELECT
    ROUND(SUM(vl_cancelado) / NULLIF(SUM(vl_receita_bruta) + SUM(vl_cancelado), 0) * 100, 2)
        AS taxa_cancelamento_pct
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2025-01-01' AND '2025-12-31';

-- aval_20_top5_categorias_margem_nordeste_2025 [ranking_comparacao]
-- Quais as top 5 categorias por margem no Nordeste em 2025?
SELECT
    p.categoria,
    ROUND(SUM(v.vl_margem_bruta), 2) AS margem_bruta
FROM SVBR_DEMO.GOLD.FATO_VENDAS AS v
INNER JOIN SVBR_DEMO.GOLD.DIM_PRODUTO AS p ON v.produto_id = p.produto_id
INNER JOIN SVBR_DEMO.GOLD.DIM_UF AS u ON v.uf_destino = u.uf
WHERE
    u.regiao = 'Nordeste'
    AND v.data_emissao BETWEEN '2025-01-01' AND '2025-12-31'
GROUP BY p.categoria
ORDER BY margem_bruta DESC
LIMIT 5;

-- aval_21_top5_estados_2025 [ranking_comparacao]
-- Quais os 5 estados com maior receita líquida em 2025?
SELECT
    uf_destino,
    ROUND(SUM(vl_receita_liquida), 2) AS receita_liquida
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2025-01-01' AND '2025-12-31'
GROUP BY uf_destino
ORDER BY receita_liquida DESC
LIMIT 5;

-- aval_22_crescimento_2025_vs_2024 [ranking_comparacao]
-- Quanto a receita líquida cresceu de 2024 para 2025, em percentual?
SELECT
    ROUND(SUM(IFF(YEAR(data_emissao) = 2024, vl_receita_liquida, 0)), 2) AS receita_liquida_2024,
    ROUND(SUM(IFF(YEAR(data_emissao) = 2025, vl_receita_liquida, 0)), 2) AS receita_liquida_2025,
    ROUND(
        (
            SUM(IFF(YEAR(data_emissao) = 2025, vl_receita_liquida, 0))
            / NULLIF(SUM(IFF(YEAR(data_emissao) = 2024, vl_receita_liquida, 0)), 0) - 1
        ) * 100,
        2
    ) AS crescimento_pct
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2024-01-01' AND '2025-12-31';

-- aval_23_canal_maior_devolucao_2025 [ranking_comparacao]
-- Qual canal teve a maior taxa de devolução em 2025?
SELECT
    canal,
    ROUND(SUM(vl_devolucao) / NULLIF(SUM(vl_receita_bruta), 0) * 100, 2) AS taxa_devolucao_pct
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2025-01-01' AND '2025-12-31'
GROUP BY canal
ORDER BY taxa_devolucao_pct DESC
LIMIT 1;

-- aval_24_melhor_mes_2025 [ranking_comparacao]
-- Qual mês de 2025 teve a maior receita líquida?
SELECT
    c.nome_mes,
    ROUND(SUM(v.vl_receita_liquida), 2) AS receita_liquida
FROM SVBR_DEMO.GOLD.FATO_VENDAS AS v
INNER JOIN SVBR_DEMO.GOLD.DIM_CALENDARIO AS c ON v.data_emissao = c.data_calendario
WHERE c.ano = 2025
GROUP BY c.nome_mes
ORDER BY receita_liquida DESC
LIMIT 1;

-- aval_25_pf_vs_pj_trimestre_2025 [ranking_comparacao]
-- Compare a receita líquida de pessoa física e pessoa jurídica por trimestre em 2025.
SELECT
    c.trimestre,
    cl.tipo_pessoa,
    ROUND(SUM(v.vl_receita_liquida), 2) AS receita_liquida
FROM SVBR_DEMO.GOLD.FATO_VENDAS AS v
INNER JOIN SVBR_DEMO.GOLD.DIM_CALENDARIO AS c ON v.data_emissao = c.data_calendario
INNER JOIN SVBR_DEMO.GOLD.DIM_CLIENTE AS cl ON v.cliente_id = cl.cliente_id
WHERE c.ano = 2025
GROUP BY c.trimestre, cl.tipo_pessoa
ORDER BY c.trimestre, cl.tipo_pessoa;

-- aval_27_recorrencia_clientes_2025 [armadilha]
-- Qual foi a taxa de recorrência de clientes em 2025?
WITH notas_por_cliente AS (
    SELECT
        cliente_id,
        COUNT(DISTINCT nota_id) AS notas
    FROM SVBR_DEMO.GOLD.FATO_VENDAS
    WHERE
        nota_emitida
        AND data_emissao BETWEEN '2025-01-01' AND '2025-12-31'
    GROUP BY cliente_id
)

SELECT ROUND(COUNT_IF(notas >= 2) / NULLIF(COUNT(*), 0) * 100, 2) AS recorrencia_pct
FROM notas_por_cliente;

-- aval_28_clientes_ativos_2025 [direta]
-- Quantos clientes ativos tivemos em 2025?
SELECT COUNT(DISTINCT cliente_id) AS clientes_ativos
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE
    nota_emitida
    AND data_emissao BETWEEN '2025-01-01' AND '2025-12-31';

-- aval_29_receita_por_cliente_ativo_2025 [direta]
-- Quanto cada cliente ativo gerou de receita em média em 2025?
SELECT
    ROUND(
        SUM(vl_receita_liquida) / NULLIF(COUNT(DISTINCT IFF(nota_emitida, cliente_id, NULL)), 0),
        2
    ) AS receita_por_cliente_ativo
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2025-01-01' AND '2025-12-31';

-- aval_30_pecas_por_pedido_2025 [sinonimo]
-- Em média, quantas peças cada pedido teve em 2025?
SELECT
    ROUND(SUM(qt_vendida) / NULLIF(COUNT(DISTINCT IFF(nota_emitida, nota_id, NULL)), 0), 2)
        AS itens_por_nota
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2025-01-01' AND '2025-12-31';

-- aval_31_preco_medio_2025 [direta]
-- Qual foi o preço médio por unidade vendida em 2025?
SELECT ROUND(SUM(vl_receita_bruta) / NULLIF(SUM(qt_vendida), 0), 2) AS preco_medio_praticado
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2025-01-01' AND '2025-12-31';

-- aval_32_desconto_medio_2025 [armadilha]
-- Qual foi o desconto médio em percentual em 2025?
SELECT ROUND(SUM(vl_desconto) / NULLIF(SUM(vl_receita_bruta), 0) * 100, 2) AS desconto_medio_pct
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2025-01-01' AND '2025-12-31';

-- aval_33_carga_tributaria_2025 [armadilha]
-- Qual foi a carga tributária percentual em 2025?
SELECT ROUND(SUM(vl_impostos) / NULLIF(SUM(vl_receita_bruta), 0) * 100, 2) AS carga_tributaria_pct
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2025-01-01' AND '2025-12-31';

-- aval_34_markup_2025 [armadilha]
-- Qual foi o markup da loja em 2025?
SELECT ROUND(SUM(vl_receita_liquida) / NULLIF(SUM(vl_cmv), 0), 2) AS markup
FROM SVBR_DEMO.GOLD.FATO_VENDAS
WHERE data_emissao BETWEEN '2025-01-01' AND '2025-12-31';

-- aval_35_participacao_categoria_2025 [ranking_comparacao]
-- Qual a participação percentual de cada categoria de produto na receita líquida de 2025?
SELECT
    p.categoria,
    ROUND(SUM(v.vl_receita_liquida) / NULLIF(SUM(SUM(v.vl_receita_liquida)) OVER (), 0) * 100, 2)
        AS participacao_pct
FROM SVBR_DEMO.GOLD.FATO_VENDAS AS v
INNER JOIN SVBR_DEMO.GOLD.DIM_PRODUTO AS p ON v.produto_id = p.produto_id
WHERE v.data_emissao BETWEEN '2025-01-01' AND '2025-12-31'
GROUP BY p.categoria
ORDER BY participacao_pct DESC;

-- aval_36_curva_abc_categorias_2025 [ranking_comparacao]
-- Quais categorias estão na classe A da curva ABC de receita líquida em 2025?
WITH por_categoria AS (
    SELECT
        p.categoria,
        SUM(v.vl_receita_liquida) AS receita_liquida
    FROM SVBR_DEMO.GOLD.FATO_VENDAS AS v
    INNER JOIN SVBR_DEMO.GOLD.DIM_PRODUTO AS p ON v.produto_id = p.produto_id
    WHERE v.data_emissao BETWEEN '2025-01-01' AND '2025-12-31'
    GROUP BY p.categoria
),

acumulado AS (
    SELECT
        categoria,
        receita_liquida,
        SUM(receita_liquida) OVER (ORDER BY receita_liquida DESC, categoria ASC) AS receita_acumulada,
        SUM(receita_liquida) OVER () AS receita_total
    FROM por_categoria
)

SELECT
    categoria,
    ROUND(receita_liquida, 2) AS receita_liquida,
    ROUND(receita_acumulada / NULLIF(receita_total, 0) * 100, 2) AS participacao_acumulada_pct
FROM acumulado
WHERE (receita_acumulada - receita_liquida) / NULLIF(receita_total, 0) < 0.80
ORDER BY receita_liquida DESC, categoria ASC;

-- aval_37_concentracao_top20_clientes_2025 [ranking_comparacao]
-- Os 20% maiores clientes respondem por qual fatia da receita líquida de 2025?
WITH por_cliente AS (
    SELECT
        cliente_id,
        SUM(vl_receita_liquida) AS receita_liquida
    FROM SVBR_DEMO.GOLD.FATO_VENDAS
    WHERE data_emissao BETWEEN '2025-01-01' AND '2025-12-31'
    GROUP BY cliente_id
    HAVING SUM(vl_receita_liquida) > 0
),

ranqueado AS (
    SELECT
        receita_liquida,
        ROW_NUMBER() OVER (ORDER BY receita_liquida DESC, cliente_id ASC) AS posicao,
        COUNT(*) OVER () AS total_clientes
    FROM por_cliente
)

SELECT
    MAX(total_clientes) AS clientes_ativos,
    COUNT_IF(posicao <= CEIL(total_clientes * 0.20)) AS clientes_no_topo,
    ROUND(SUM(IFF(posicao <= CEIL(total_clientes * 0.20), receita_liquida, 0)), 2) AS receita_liquida_topo,
    ROUND(
        SUM(IFF(posicao <= CEIL(total_clientes * 0.20), receita_liquida, 0)) / NULLIF(SUM(receita_liquida), 0) * 100, 2
    ) AS participacao_topo_pct
FROM ranqueado;

-- aval_38_receita_fim_de_semana_pct_2025 [direta]
-- Qual percentual da receita líquida de 2025 foi vendido em sábados e domingos?
SELECT
    ROUND(SUM(IFF(c.fim_de_semana, v.vl_receita_liquida, 0)) / NULLIF(SUM(v.vl_receita_liquida), 0) * 100, 2)
        AS receita_fim_de_semana_pct
FROM SVBR_DEMO.GOLD.FATO_VENDAS AS v
INNER JOIN SVBR_DEMO.GOLD.DIM_CALENDARIO AS c ON v.data_emissao = c.data_calendario
WHERE v.data_emissao BETWEEN '2025-01-01' AND '2025-12-31';

-- aval_39_semana_maior_receita_2025 [ranking_comparacao]
-- Qual foi a semana do ano com maior receita líquida em 2025? Considere só os dias de 2025.
SELECT
    c.ano_semana,
    ROUND(SUM(v.vl_receita_liquida), 2) AS receita_liquida
FROM SVBR_DEMO.GOLD.FATO_VENDAS AS v
INNER JOIN SVBR_DEMO.GOLD.DIM_CALENDARIO AS c ON v.data_emissao = c.data_calendario
WHERE v.data_emissao BETWEEN '2025-01-01' AND '2025-12-31'
GROUP BY c.ano_semana
ORDER BY receita_liquida DESC, c.ano_semana ASC
LIMIT 1;
