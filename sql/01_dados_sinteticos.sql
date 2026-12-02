-- =============================================================================
-- semantic-views-br | 01_dados_sinteticos.sql
-- Gera os dados 100% sintéticos da "Loja Exemplo", um varejo fictício que
-- fatura a partir de um CD em SP para clientes de todas as UFs.
--
-- Tabelas criadas em SVBR_DEMO.RAW:
--   UFS, CLIENTES, PRODUTOS, CALENDARIO, NOTAS_FISCAIS, ITENS_NOTA, DEVOLUCOES
--
-- Por que não usar RANDOM(seed)? A doc diz que RANDOM não garante os mesmos
-- valores entre execuções, "whether or not you specify a seed". Para todo mundo
-- obter exatamente os mesmos números (e as perguntas de avaliação terem uma
-- resposta única), cada sorteio aqui é um hash MD5 de (semente, campo, id).
-- MD5 é um algoritmo padronizado: a mesma entrada sempre dá a mesma saída.
-- Os pesos dos sorteios ponderados são inteiros, para não depender da ordem de
-- soma de ponto flutuante.
--
-- Nomes de clientes e produtos são combinações fictícias. Nenhum dado real.
-- As alíquotas de ICMS em RAW.UFS são ILUSTRATIVAS: valores ilustrativos,
-- não use como referência fiscal.
--
-- Docs consultadas:
--   https://docs.snowflake.com/en/sql-reference/functions/generator
--   https://docs.snowflake.com/en/sql-reference/functions/seq1
--   https://docs.snowflake.com/en/sql-reference/functions/random
--   https://docs.snowflake.com/en/sql-reference/functions/md5_number_lower64
--   https://docs.snowflake.com/en/sql-reference/functions/array_construct
--   https://docs.snowflake.com/en/sql-reference/functions/get
--   https://docs.snowflake.com/en/sql-reference/session-variables
--   https://docs.snowflake.com/en/sql-reference/sql/create-function
--   https://docs.snowflake.com/en/sql-reference/sql/alter-table
-- =============================================================================

USE ROLE SVBR_ROLE;
USE WAREHOUSE SVBR_WH;
USE SCHEMA SVBR_DEMO.RAW;

-- -----------------------------------------------------------------------------
-- 0. Parâmetros (mude aqui; o resto do arquivo lê essas variáveis)
-- -----------------------------------------------------------------------------
-- Mudar a semente ou os volumes muda TODOS os números, inclusive o gabarito
-- de eval/perguntas.yaml. Para comparar resultados com o README, não mexa.
SET svbr_semente = 'svbr-v1';
SET svbr_data_inicio = '2024-01-01';
SET svbr_data_fim = '2025-12-31';
SET svbr_n_clientes = 3000;     -- máx. 1.000.000
SET svbr_n_produtos = 255;      -- máx. 10.000 (15 por subcategoria no padrão)
SET svbr_n_notas = 15000;       -- máx. 1.000.000 (~3,5 itens por nota)

-- -----------------------------------------------------------------------------
-- 1. Funções de sorteio determinístico
-- -----------------------------------------------------------------------------
-- SORTEIO: número em [0, 1) a partir de (semente, campo, id).
CREATE OR REPLACE FUNCTION SORTEIO(semente VARCHAR, campo VARCHAR, id NUMBER)
RETURNS FLOAT
COMMENT = 'semantic-views-br: sorteio determinístico em [0, 1) via MD5'
AS
$$
    MOD(MD5_NUMBER_LOWER64(semente || '|' || campo || '|' || TO_VARCHAR(id)), 1000000) / 1000000
$$;

-- SORTEIO_INTEIRO: inteiro em [0, n) a partir de (semente, campo, id).
CREATE OR REPLACE FUNCTION SORTEIO_INTEIRO(semente VARCHAR, campo VARCHAR, id NUMBER, n NUMBER)
RETURNS NUMBER
COMMENT = 'semantic-views-br: sorteio determinístico inteiro em [0, n) via MD5'
AS
$$
    MOD(MD5_NUMBER_LOWER64(semente || '|' || campo || '|' || TO_VARCHAR(id)), n)
$$;

-- -----------------------------------------------------------------------------
-- 2. UFS: região, capital, peso na base de clientes e ICMS ilustrativo
-- -----------------------------------------------------------------------------
-- Regra ILUSTRATIVA de ICMS para saídas de SP (valores ilustrativos, não use
-- como referência fiscal):
--   destino SP                         -> 18% (operação interna)
--   destino Sul e Sudeste, exceto ES   -> 12% (interestadual)
--   destino Norte, Nordeste, CO e ES   ->  7% (interestadual)
-- DIFAL, FCP, substituição tributária e benefícios fiscais ficam de fora.
CREATE OR REPLACE TABLE UFS (
    UF VARCHAR(2) COMMENT 'Sigla da UF',
    NOME_UF VARCHAR COMMENT 'Nome do estado',
    REGIAO VARCHAR COMMENT 'Região do Brasil',
    CAPITAL VARCHAR COMMENT 'Capital, usada como cidade dos clientes sintéticos',
    PESO_CLIENTES NUMBER COMMENT 'Peso inteiro do sorteio de UF dos clientes',
    ALIQUOTA_ICMS NUMBER(5, 4) COMMENT 'ICMS ILUSTRATIVO para saída de SP. Não use como referência fiscal'
)
COMMENT = 'semantic-views-br: UFs com ICMS ilustrativo (não use como referência fiscal)'
AS
SELECT
    column1,
    column2,
    column3,
    column4,
    column5,
    column6
FROM (
    VALUES
    ('AC', 'Acre', 'Norte', 'Rio Branco', 3, 0.07),
    ('AL', 'Alagoas', 'Nordeste', 'Maceió', 10, 0.07),
    ('AM', 'Amazonas', 'Norte', 'Manaus', 15, 0.07),
    ('AP', 'Amapá', 'Norte', 'Macapá', 3, 0.07),
    ('BA', 'Bahia', 'Nordeste', 'Salvador', 50, 0.07),
    ('CE', 'Ceará', 'Nordeste', 'Fortaleza', 30, 0.07),
    ('DF', 'Distrito Federal', 'Centro-Oeste', 'Brasília', 30, 0.07),
    ('ES', 'Espírito Santo', 'Sudeste', 'Vitória', 20, 0.07),
    ('GO', 'Goiás', 'Centro-Oeste', 'Goiânia', 30, 0.07),
    ('MA', 'Maranhão', 'Nordeste', 'São Luís', 10, 0.07),
    ('MG', 'Minas Gerais', 'Sudeste', 'Belo Horizonte', 100, 0.12),
    ('MS', 'Mato Grosso do Sul', 'Centro-Oeste', 'Campo Grande', 12, 0.07),
    ('MT', 'Mato Grosso', 'Centro-Oeste', 'Cuiabá', 15, 0.07),
    ('PA', 'Pará', 'Norte', 'Belém', 20, 0.07),
    ('PB', 'Paraíba', 'Nordeste', 'João Pessoa', 10, 0.07),
    ('PE', 'Pernambuco', 'Nordeste', 'Recife', 40, 0.07),
    ('PI', 'Piauí', 'Nordeste', 'Teresina', 8, 0.07),
    ('PR', 'Paraná', 'Sul', 'Curitiba', 60, 0.12),
    ('RJ', 'Rio de Janeiro', 'Sudeste', 'Rio de Janeiro', 100, 0.12),
    ('RN', 'Rio Grande do Norte', 'Nordeste', 'Natal', 10, 0.07),
    ('RO', 'Rondônia', 'Norte', 'Porto Velho', 7, 0.07),
    ('RR', 'Roraima', 'Norte', 'Boa Vista', 3, 0.07),
    ('RS', 'Rio Grande do Sul', 'Sul', 'Porto Alegre', 60, 0.12),
    ('SC', 'Santa Catarina', 'Sul', 'Florianópolis', 50, 0.12),
    ('SE', 'Sergipe', 'Nordeste', 'Aracaju', 7, 0.07),
    ('SP', 'São Paulo', 'Sudeste', 'São Paulo', 300, 0.18),
    ('TO', 'Tocantins', 'Norte', 'Palmas', 6, 0.07)
);

-- -----------------------------------------------------------------------------
-- 3. CALENDARIO: dimensão de datas em português
-- -----------------------------------------------------------------------------
CREATE OR REPLACE TABLE CALENDARIO
COMMENT = 'semantic-views-br: calendário com nomes de mês, trimestre e dia da semana em português'
AS
WITH dias AS (
    SELECT DATEADD(DAY, n - 1, $svbr_data_inicio::DATE) AS data_calendario
    FROM (
        SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS n
        FROM TABLE(GENERATOR(ROWCOUNT => 10000))
    ) AS g
    WHERE DATEADD(DAY, n - 1, $svbr_data_inicio::DATE) <= $svbr_data_fim::DATE
)

SELECT
    data_calendario,
    YEAR(data_calendario) AS ano,
    MONTH(data_calendario) AS mes,
    GET(
        ARRAY_CONSTRUCT(
            'janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho',
            'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'
        ),
        MONTH(data_calendario) - 1
    )::VARCHAR AS nome_mes,
    TO_VARCHAR(data_calendario, 'YYYY-MM') AS ano_mes,
    QUARTER(data_calendario) AS trimestre,
    QUARTER(data_calendario) || 'º trimestre de ' || YEAR(data_calendario) AS nome_trimestre,
    DAY(data_calendario) AS dia,
    DAYOFWEEKISO(data_calendario) AS dia_semana,
    GET(
        ARRAY_CONSTRUCT(
            'segunda-feira', 'terça-feira', 'quarta-feira', 'quinta-feira',
            'sexta-feira', 'sábado', 'domingo'
        ),
        DAYOFWEEKISO(data_calendario) - 1
    )::VARCHAR AS nome_dia_semana,
    DAYOFWEEKISO(data_calendario) IN (6, 7) AS fim_de_semana
FROM dias;

-- -----------------------------------------------------------------------------
-- 4. CLIENTES
-- -----------------------------------------------------------------------------
CREATE OR REPLACE TABLE CLIENTES
COMMENT = 'semantic-views-br: clientes fictícios (nomes são combinações sintéticas)'
AS
WITH ids AS (
    SELECT n AS cliente_id
    FROM (
        SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS n
        FROM TABLE(GENERATOR(ROWCOUNT => 1000000))
    ) AS g
    WHERE n <= $svbr_n_clientes
),

ufs_acumulado AS (
    SELECT
        uf,
        capital,
        SUM(peso_clientes) OVER (ORDER BY uf ROWS UNBOUNDED PRECEDING) - peso_clientes AS limite_inferior,
        SUM(peso_clientes) OVER (ORDER BY uf ROWS UNBOUNDED PRECEDING) AS limite_superior
    FROM UFS
),

total_peso AS (
    SELECT SUM(peso_clientes) AS total FROM UFS
),

sorteios AS (
    SELECT
        i.cliente_id,
        IFF(SORTEIO($svbr_semente, 'cliente_tipo', i.cliente_id) < 0.85, 'PF', 'PJ') AS tipo_pessoa,
        SORTEIO_INTEIRO($svbr_semente, 'cliente_uf', i.cliente_id, t.total) AS sorteio_uf,
        SORTEIO_INTEIRO($svbr_semente, 'cliente_nome', i.cliente_id, 20) AS idx_nome,
        SORTEIO_INTEIRO($svbr_semente, 'cliente_sobrenome', i.cliente_id, 20) AS idx_sobrenome,
        SORTEIO_INTEIRO($svbr_semente, 'cliente_ramo', i.cliente_id, 6) AS idx_ramo,
        SORTEIO_INTEIRO($svbr_semente, 'cliente_cadastro', i.cliente_id, 1095) AS dias_cadastro
    FROM ids AS i
    CROSS JOIN total_peso AS t
)

SELECT
    s.cliente_id,
    CASE
        WHEN s.tipo_pessoa = 'PF'
            THEN
                GET(
                    ARRAY_CONSTRUCT(
                        'Ana', 'Bruno', 'Carla', 'Diego', 'Eduarda', 'Felipe', 'Gabriela', 'Henrique',
                        'Isabela', 'João', 'Larissa', 'Marcos', 'Natália', 'Otávio', 'Patrícia', 'Rafael',
                        'Sabrina', 'Thiago', 'Vanessa', 'Wesley'
                    ),
                    s.idx_nome
                )::VARCHAR
                || ' '
                || GET(
                    ARRAY_CONSTRUCT(
                        'Almeida', 'Barbosa', 'Cardoso', 'Dias', 'Esteves', 'Ferreira', 'Gomes', 'Lima',
                        'Moreira', 'Nunes', 'Oliveira', 'Pereira', 'Ribeiro', 'Santos', 'Teixeira', 'Souza',
                        'Vieira', 'Xavier', 'Rocha', 'Martins'
                    ),
                    s.idx_sobrenome
                )::VARCHAR
        ELSE
            GET(
                ARRAY_CONSTRUCT('Comercial', 'Distribuidora', 'Mercado', 'Atacado', 'Empório', 'Papelaria'),
                s.idx_ramo
            )::VARCHAR
            || ' Exemplo ' || LPAD(TO_VARCHAR(s.cliente_id), 4, '0') || ' Ltda'
    END AS nome,
    s.tipo_pessoa,
    u.uf,
    u.capital AS cidade,
    DATEADD(DAY, s.dias_cadastro, '2021-01-01'::DATE) AS data_cadastro
FROM sorteios AS s
INNER JOIN ufs_acumulado AS u
    ON s.sorteio_uf >= u.limite_inferior AND s.sorteio_uf < u.limite_superior;

-- -----------------------------------------------------------------------------
-- 5. PRODUTOS
-- -----------------------------------------------------------------------------
-- Catálogo de 17 subcategorias com faixa de preço, custo relativo e peso de
-- venda (quanto maior, mais itens dessa subcategoria aparecem nas notas).
CREATE OR REPLACE TEMPORARY TABLE SVBR_TMP_SUBCATEGORIAS AS
SELECT
    column1 AS subcategoria_id,
    column2 AS categoria,
    column3 AS subcategoria,
    column4 AS item,
    column5 AS preco_min,
    column6 AS preco_max,
    column7 AS custo_relativo,
    column8 AS peso_venda
FROM (
    VALUES
    (1, 'Eletrônicos', 'Smartphones', 'Smartphone', 900, 4500, 0.72, 8),
    (2, 'Eletrônicos', 'Notebooks', 'Notebook', 2500, 7000, 0.75, 3),
    (3, 'Eletrônicos', 'Fones de ouvido', 'Fone de ouvido', 80, 900, 0.55, 12),
    (4, 'Eletrônicos', 'Smart TVs', 'Smart TV', 1500, 6000, 0.74, 3),
    (5, 'Eletrodomésticos', 'Geladeiras', 'Geladeira', 2200, 6500, 0.70, 2),
    (6, 'Eletrodomésticos', 'Micro-ondas', 'Micro-ondas', 450, 1200, 0.65, 3),
    (7, 'Eletrodomésticos', 'Lavadoras', 'Lavadora', 1600, 4200, 0.70, 2),
    (8, 'Eletrodomésticos', 'Air fryers', 'Air fryer', 250, 900, 0.58, 9),
    (9, 'Casa', 'Cama e banho', 'Jogo de cama', 90, 450, 0.45, 9),
    (10, 'Casa', 'Utilidades domésticas', 'Jogo de panelas', 120, 800, 0.50, 7),
    (11, 'Casa', 'Decoração', 'Luminária', 60, 500, 0.42, 6),
    (12, 'Moda', 'Calçados', 'Tênis', 150, 700, 0.48, 10),
    (13, 'Moda', 'Vestuário', 'Jaqueta', 90, 450, 0.40, 8),
    (14, 'Esporte', 'Fitness', 'Kit de halteres', 100, 900, 0.52, 5),
    (15, 'Esporte', 'Ciclismo', 'Bicicleta', 900, 4500, 0.68, 2),
    (16, 'Beleza', 'Perfumaria', 'Perfume', 90, 650, 0.50, 9),
    (17, 'Beleza', 'Cuidados pessoais', 'Secador de cabelo', 120, 600, 0.55, 6)
);

-- Produto i pertence à subcategoria MOD(i - 1, 17) + 1 e é o modelo
-- FLOOR((i - 1) / 17) + 1 dela. Assim o sorteio dos itens não precisa de join.
CREATE OR REPLACE TABLE PRODUTOS
COMMENT = 'semantic-views-br: catálogo fictício (sem marcas reais)'
AS
WITH ids AS (
    SELECT n AS produto_id
    FROM (
        SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS n
        FROM TABLE(GENERATOR(ROWCOUNT => 10000))
    ) AS g
    WHERE n <= $svbr_n_produtos
),

base AS (
    SELECT
        i.produto_id,
        s.categoria,
        s.subcategoria,
        s.item,
        s.custo_relativo,
        FLOOR((i.produto_id - 1) / 17) + 1 AS modelo,
        -- Preço "psicológico" terminando em ,90.
        FLOOR(
            s.preco_min + SORTEIO($svbr_semente, 'produto_preco', i.produto_id) * (s.preco_max - s.preco_min)
        ) + 0.90 AS preco_lista
    FROM ids AS i
    INNER JOIN SVBR_TMP_SUBCATEGORIAS AS s
        ON MOD(i.produto_id - 1, 17) + 1 = s.subcategoria_id
)

SELECT
    produto_id,
    item || ' Modelo ' || LPAD(TO_VARCHAR(modelo), 3, '0') AS nome,
    categoria,
    subcategoria,
    preco_lista::NUMBER(12, 2) AS preco_lista,
    ROUND(
        preco_lista * (custo_relativo + (SORTEIO($svbr_semente, 'produto_custo', produto_id) - 0.5) * 0.10), 2
    )::NUMBER(12, 2) AS custo_unitario
FROM base;

-- -----------------------------------------------------------------------------
-- 6. NOTAS_FISCAIS
-- -----------------------------------------------------------------------------
-- Sazonalidade: peso inteiro por dia. Base 100; jan/fev 85; nov 150; dez 180;
-- Black Friday (sexta entre 23 e 29/nov) 4x o peso de novembro.
-- Crescimento: cada ano após o primeiro soma 12% ao peso.
CREATE OR REPLACE TEMPORARY TABLE SVBR_TMP_DIAS AS
WITH pesos AS (
    SELECT
        data_calendario,
        CASE
            WHEN mes = 11 AND dia_semana = 5 AND dia BETWEEN 23 AND 29 THEN 600
            WHEN mes = 11 THEN 150
            WHEN mes = 12 THEN 180
            WHEN mes IN (1, 2) THEN 85
            ELSE 100
        END * (100 + 12 * (ano - YEAR($svbr_data_inicio::DATE))) AS peso
    FROM CALENDARIO
)

SELECT
    data_calendario,
    peso,
    SUM(peso) OVER (ORDER BY data_calendario ROWS UNBOUNDED PRECEDING) - peso AS limite_inferior,
    SUM(peso) OVER (ORDER BY data_calendario ROWS UNBOUNDED PRECEDING) AS limite_superior
FROM pesos;

CREATE OR REPLACE TABLE NOTAS_FISCAIS
COMMENT = 'semantic-views-br: notas fiscais sintéticas (UF de origem fixa em SP)'
AS
WITH ids AS (
    SELECT n AS nota_id
    FROM (
        SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS n
        FROM TABLE(GENERATOR(ROWCOUNT => 1000000))
    ) AS g
    WHERE n <= $svbr_n_notas
),

total_peso AS (
    SELECT SUM(peso) AS total FROM SVBR_TMP_DIAS
),

sorteios AS (
    SELECT
        i.nota_id,
        SORTEIO_INTEIRO($svbr_semente, 'nota_data', i.nota_id, t.total) AS sorteio_dia,
        1 + SORTEIO_INTEIRO($svbr_semente, 'nota_cliente', i.nota_id, $svbr_n_clientes) AS cliente_id,
        SORTEIO($svbr_semente, 'nota_canal', i.nota_id) AS sorteio_canal,
        SORTEIO($svbr_semente, 'nota_status', i.nota_id) AS sorteio_status
    FROM ids AS i
    CROSS JOIN total_peso AS t
)

SELECT
    s.nota_id,
    d.data_calendario AS data_emissao,
    s.cliente_id,
    'SP' AS uf_origem,
    c.uf AS uf_destino,
    CASE
        WHEN s.sorteio_canal < 0.45 THEN 'loja'
        WHEN s.sorteio_canal < 0.80 THEN 'e-commerce'
        ELSE 'marketplace'
    END AS canal,
    IFF(s.sorteio_status < 0.02, 'cancelada', 'emitida') AS status
FROM sorteios AS s
INNER JOIN SVBR_TMP_DIAS AS d
    ON s.sorteio_dia >= d.limite_inferior AND s.sorteio_dia < d.limite_superior
INNER JOIN CLIENTES AS c
    ON s.cliente_id = c.cliente_id;

-- -----------------------------------------------------------------------------
-- 7. ITENS_NOTA
-- -----------------------------------------------------------------------------
-- 1 a 6 itens por nota. ITEM_ID = NOTA_ID * 10 + ITEM_SEQ (chave única simples).
-- Desconto: 25% dos itens no ano, 55% em novembro, 35% em dezembro, +10 p.p.
-- no marketplace; quando há desconto, ele fica entre 5% e 20% do valor do item.
CREATE OR REPLACE TABLE ITENS_NOTA
COMMENT = 'semantic-views-br: itens das notas fiscais sintéticas'
AS
WITH sequencia AS (
    SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS item_seq
    FROM TABLE(GENERATOR(ROWCOUNT => 6))
),

itens AS (
    SELECT
        n.nota_id,
        q.item_seq,
        n.nota_id * 10 + q.item_seq AS item_id,
        n.data_emissao,
        n.canal,
        c.tipo_pessoa
    FROM NOTAS_FISCAIS AS n
    INNER JOIN CLIENTES AS c
        ON n.cliente_id = c.cliente_id
    CROSS JOIN sequencia AS q
    WHERE q.item_seq <= 1 + SORTEIO_INTEIRO($svbr_semente, 'nota_qtd_itens', n.nota_id, 6)
),

subcategorias_acumulado AS (
    SELECT
        subcategoria_id,
        SUM(peso_venda) OVER (ORDER BY subcategoria_id ROWS UNBOUNDED PRECEDING) - peso_venda AS limite_inferior,
        SUM(peso_venda) OVER (ORDER BY subcategoria_id ROWS UNBOUNDED PRECEDING) AS limite_superior,
        SUM(peso_venda) OVER () AS total
    FROM SVBR_TMP_SUBCATEGORIAS
),

itens_subcategoria AS (
    SELECT
        i.*,
        s.subcategoria_id,
        -- Quantos produtos existem nessa subcategoria com o volume configurado.
        FLOOR(($svbr_n_produtos - s.subcategoria_id) / 17) + 1 AS produtos_na_subcategoria
    FROM itens AS i
    INNER JOIN subcategorias_acumulado AS s
        ON
            SORTEIO_INTEIRO($svbr_semente, 'item_subcategoria', i.item_id, s.total) >= s.limite_inferior
            AND SORTEIO_INTEIRO($svbr_semente, 'item_subcategoria', i.item_id, s.total) < s.limite_superior
),

itens_produto AS (
    SELECT
        i.*,
        SORTEIO_INTEIRO($svbr_semente, 'item_modelo', i.item_id, i.produtos_na_subcategoria) * 17
        + i.subcategoria_id AS produto_id,
        SORTEIO($svbr_semente, 'item_quantidade', i.item_id) AS sorteio_quantidade,
        SORTEIO($svbr_semente, 'item_preco', i.item_id) AS sorteio_preco,
        SORTEIO($svbr_semente, 'item_tem_desconto', i.item_id) AS sorteio_tem_desconto,
        SORTEIO($svbr_semente, 'item_desconto', i.item_id) AS sorteio_desconto,
        CASE MONTH(i.data_emissao)
            WHEN 11 THEN 0.55
            WHEN 12 THEN 0.35
            ELSE 0.25
        END + IFF(i.canal = 'marketplace', 0.10, 0) AS chance_desconto
    FROM itens_subcategoria AS i
),

itens_valor AS (
    SELECT
        i.nota_id,
        i.item_seq,
        i.item_id,
        i.produto_id,
        i.sorteio_tem_desconto,
        i.sorteio_desconto,
        i.chance_desconto,
        CASE
            WHEN i.sorteio_quantidade < 0.70 THEN 1
            WHEN i.sorteio_quantidade < 0.92 THEN 2
            ELSE 3
        END
        * IFF(i.tipo_pessoa = 'PJ', 1 + SORTEIO_INTEIRO($svbr_semente, 'item_qtd_pj', i.item_id, 4), 1) AS quantidade,
        -- Preço praticado entre 92% e 102% do preço de lista.
        ROUND(p.preco_lista * (0.92 + i.sorteio_preco * 0.10), 2)::NUMBER(12, 2) AS preco_unitario
    FROM itens_produto AS i
    INNER JOIN PRODUTOS AS p
        ON i.produto_id = p.produto_id
)

SELECT
    item_id,
    nota_id,
    item_seq,
    produto_id,
    quantidade,
    preco_unitario,
    IFF(
        sorteio_tem_desconto < chance_desconto,
        ROUND(quantidade * preco_unitario * (0.05 + sorteio_desconto * 0.15), 2),
        0
    )::NUMBER(12, 2) AS valor_desconto
FROM itens_valor;

-- -----------------------------------------------------------------------------
-- 8. DEVOLUCOES
-- -----------------------------------------------------------------------------
-- Só itens de notas emitidas. Chance de devolução por item: 2,5% na loja,
-- 5,5% no e-commerce e no marketplace. Devolve de 1 até a quantidade comprada,
-- de 2 a 30 dias depois da emissão.
CREATE OR REPLACE TABLE DEVOLUCOES
COMMENT = 'semantic-views-br: devoluções sintéticas de itens de notas emitidas'
AS
SELECT
    i.item_id AS devolucao_id,
    i.nota_id,
    i.item_seq,
    i.item_id,
    1 + SORTEIO_INTEIRO($svbr_semente, 'devolucao_qtd', i.item_id, i.quantidade) AS quantidade_devolvida,
    DATEADD(
        DAY, 2 + SORTEIO_INTEIRO($svbr_semente, 'devolucao_dias', i.item_id, 29), n.data_emissao
    ) AS data_devolucao,
    GET(
        ARRAY_CONSTRUCT(
            'Produto com defeito',
            'Arrependimento (até 7 dias)',
            'Produto diferente do anunciado',
            'Avaria no transporte',
            'Tamanho ou modelo errado'
        ),
        SORTEIO_INTEIRO($svbr_semente, 'devolucao_motivo', i.item_id, 5)
    )::VARCHAR AS motivo
FROM ITENS_NOTA AS i
INNER JOIN NOTAS_FISCAIS AS n
    ON i.nota_id = n.nota_id
WHERE
    n.status = 'emitida'
    AND SORTEIO($svbr_semente, 'devolucao', i.item_id) < IFF(n.canal = 'loja', 0.025, 0.055);

-- -----------------------------------------------------------------------------
-- 9. Change tracking (necessário para as Dynamic Tables do 02_pipeline.sql)
-- -----------------------------------------------------------------------------
ALTER TABLE UFS SET CHANGE_TRACKING = TRUE;
ALTER TABLE CALENDARIO SET CHANGE_TRACKING = TRUE;
ALTER TABLE CLIENTES SET CHANGE_TRACKING = TRUE;
ALTER TABLE PRODUTOS SET CHANGE_TRACKING = TRUE;
ALTER TABLE NOTAS_FISCAIS SET CHANGE_TRACKING = TRUE;
ALTER TABLE ITENS_NOTA SET CHANGE_TRACKING = TRUE;
ALTER TABLE DEVOLUCOES SET CHANGE_TRACKING = TRUE;

-- -----------------------------------------------------------------------------
-- 10. Conferência dos volumes
-- -----------------------------------------------------------------------------
SELECT
    'UFS' AS tabela,
    COUNT(*) AS linhas
FROM UFS
UNION ALL
SELECT
    'CALENDARIO' AS tabela,
    COUNT(*) AS linhas
FROM CALENDARIO
UNION ALL
SELECT
    'CLIENTES' AS tabela,
    COUNT(*) AS linhas
FROM CLIENTES
UNION ALL
SELECT
    'PRODUTOS' AS tabela,
    COUNT(*) AS linhas
FROM PRODUTOS
UNION ALL
SELECT
    'NOTAS_FISCAIS' AS tabela,
    COUNT(*) AS linhas
FROM NOTAS_FISCAIS
UNION ALL
SELECT
    'ITENS_NOTA' AS tabela,
    COUNT(*) AS linhas
FROM ITENS_NOTA
UNION ALL
SELECT
    'DEVOLUCOES' AS tabela,
    COUNT(*) AS linhas
FROM DEVOLUCOES
ORDER BY tabela;
