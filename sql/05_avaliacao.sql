-- =============================================================================
-- semantic-views-br | 05_avaliacao.sql
-- Mede a acurácia do Cortex Analyst em cima da Semantic View VENDAS_BR.
--
-- Como funciona (doc de Cortex Analyst evaluations):
--   - O conjunto de avaliação são as verified queries da própria view. O
--     eval/analyst_evaluation_config.yaml seleciona as 39 do grupo "avaliacao".
--   - Durante a rodada, a Snowflake tira essas 39 de uma cópia temporária da
--     view; as 29 de "guia" continuam guiando. O Analyst gera o SQL de cada
--     pergunta e um juiz LLM compara o RESULTADO com o do gabarito.
--   - A rodada roda em tasks, em segundo plano. Leva alguns minutos.
--
-- Custo: cada pergunta chama o Cortex Analyst e o modelo juiz. 39 perguntas
-- consomem créditos de Cortex. Rode numa conta trial.
--
-- Docs consultadas:
--   https://docs.snowflake.com/en/user-guide/snowflake-cortex/cortex-analyst-evaluations
--   https://docs.snowflake.com/en/sql-reference/functions/execute_ai_evaluation
--   https://docs.snowflake.com/en/sql-reference/sql/create-file-format
--   https://docs.snowflake.com/en/sql-reference/sql/create-stage
--   https://docs.snowflake.com/en/sql-reference/sql/put
--   https://docs.snowflake.com/en/user-guide/data-load-local-file-system-stage-ui
--
-- TODO(verificar): continuam abertos depois da validação de 14/12/2026, que
-- rodou só do 00 ao 04. Só a primeira rodada deste script confirma:
--   1. analyst_name no YAML: o exemplo da doc usa o nome simples da view
--      ("VENDAS_BR"). Por isso o script faz USE SCHEMA SVBR_DEMO.SEMANTIC antes
--      do CALL. Se a rodada não achar a view, tente o nome qualificado.
--   2. Colunas devolvidas pelo STATUS para Analyst (a doc de referência
--      descreve as de Cortex Agents: RUN_NAME, STATUS, STATUS_DETAILS...).
--   3. Escala de EVAL_AGG_SCORE (0 a 1 é o esperado; o resumo abaixo assume isso).
-- =============================================================================

USE ROLE SVBR_ROLE;
USE WAREHOUSE SVBR_WH;
USE SCHEMA SVBR_DEMO.SEMANTIC;

-- Nome da rodada. Troque a cada execução para guardar o histórico.
SET svbr_rodada = 'rodada-01';

-- -----------------------------------------------------------------------------
-- 1. Stage para o arquivo de configuração
-- -----------------------------------------------------------------------------
-- Mesmo formato do exemplo da doc: o YAML é lido como texto, linha a linha.
CREATE FILE FORMAT IF NOT EXISTS SVBR_DEMO.EVAL.FORMATO_YAML
    TYPE = 'CSV'
    FIELD_DELIMITER = NONE
    RECORD_DELIMITER = '\n'
    SKIP_HEADER = 0
    FIELD_OPTIONALLY_ENCLOSED_BY = NONE
    ESCAPE_UNENCLOSED_FIELD = NONE
    COMMENT = 'semantic-views-br: lê o YAML de configuração da avaliação';

CREATE STAGE IF NOT EXISTS SVBR_DEMO.EVAL.CONFIG_AVALIACAO
    FILE_FORMAT = SVBR_DEMO.EVAL.FORMATO_YAML
    COMMENT = 'semantic-views-br: analyst_evaluation_config.yaml';

-- -----------------------------------------------------------------------------
-- 2. Subir eval/analyst_evaluation_config.yaml para o stage
-- -----------------------------------------------------------------------------
-- PUT NÃO roda em worksheet do Snowsight (restrição da doc). Escolha um:
--
--   a) Snowsight: Ingestion > Add Data > Load files into a Stage. Escolha o
--      arquivo eval/analyst_evaluation_config.yaml, o database SVBR_DEMO, o
--      schema EVAL e o stage CONFIG_AVALIACAO. Upload.
--
--   b) Snowflake CLI, da raiz do repo (a doc recomenda o YAML sem compressão):
--      snow sql -q "PUT file://eval/analyst_evaluation_config.yaml
--        @SVBR_DEMO.EVAL.CONFIG_AVALIACAO AUTO_COMPRESS = FALSE OVERWRITE = TRUE"
--
-- Confira que o arquivo está lá, com o nome exato e sem .gz:
LIST @SVBR_DEMO.EVAL.CONFIG_AVALIACAO;

-- -----------------------------------------------------------------------------
-- 3. Disparar a rodada
-- -----------------------------------------------------------------------------
CALL EXECUTE_AI_EVALUATION( -- noqa: PRS
    'START',
    OBJECT_CONSTRUCT('run_name', $svbr_rodada),
    '@SVBR_DEMO.EVAL.CONFIG_AVALIACAO/analyst_evaluation_config.yaml'
);

-- -----------------------------------------------------------------------------
-- 4. Acompanhar (rode de novo até COMPLETED ou PARTIALLY_COMPLETED)
-- -----------------------------------------------------------------------------
-- Status possíveis: CREATED, INVOCATION_IN_PROGRESS, INVOCATION_COMPLETED,
-- INVOCATION_PARTIALLY_COMPLETED, COMPUTATION_IN_PROGRESS, COMPLETED,
-- PARTIALLY_COMPLETED, CANCELLED.
CALL EXECUTE_AI_EVALUATION( -- noqa: PRS
    'STATUS',
    OBJECT_CONSTRUCT('run_name', $svbr_rodada),
    '@SVBR_DEMO.EVAL.CONFIG_AVALIACAO/analyst_evaluation_config.yaml'
);

-- Também dá pra ver no Snowsight: AI & ML > Cortex Analyst > VENDAS_BR >
-- aba Evaluations.

-- -----------------------------------------------------------------------------
-- 5. Ler os resultados e guardar uma cópia
-- -----------------------------------------------------------------------------
-- Uma linha por pergunta. INPUT é a pergunta, OUTPUT o que o Analyst gerou,
-- GROUND_TRUTH o gabarito, EVAL_AGG_SCORE a nota e METRIC_CALLS a explicação
-- do juiz.
CREATE OR REPLACE TABLE SVBR_DEMO.EVAL.RESULTADO_ULTIMA_RODADA
COMMENT = 'semantic-views-br: resultado da última rodada de avaliação'
AS
SELECT
    $svbr_rodada AS rodada,
    r.* -- noqa: AM04
FROM TABLE(
    SNOWFLAKE.LOCAL.GET_ANALYST_AI_EVALUATION_DATA(
        'SVBR_DEMO', 'SEMANTIC', 'VENDAS_BR', 'SEMANTIC VIEW', $svbr_rodada
    )
) AS r;

-- Tipo de cada pergunta (gerado por eval/gerar_sql.py a partir de eval/perguntas.yaml).
CREATE OR REPLACE TABLE SVBR_DEMO.EVAL.PERGUNTAS
COMMENT = 'semantic-views-br: perguntas de avaliação e seus tipos'
AS
SELECT
    column1 AS id,
    column2 AS tipo,
    column3 AS pergunta
FROM (
    VALUES
    -- >>> PERGUNTAS (gerado por eval/gerar_sql.py) >>>
    (
        'aval_01_receita_liquida_2025',
        'direta',
        'Qual foi a receita líquida em 2025?'
    ),
    (
        'aval_02_receita_bruta_2025',
        'direta',
        'Qual foi a receita bruta em 2025?'
    ),
    (
        'aval_03_margem_bruta_2025',
        'direta',
        'Qual foi a margem bruta em 2025?'
    ),
    (
        'aval_04_notas_emitidas_2025',
        'direta',
        'Quantas notas fiscais foram emitidas em 2025?'
    ),
    (
        'aval_05_ticket_medio_2025',
        'direta',
        'Qual foi o ticket médio em 2025?'
    ),
    (
        'aval_06_receita_dezembro_2025',
        'direta',
        'Qual foi a receita líquida em dezembro de 2025?'
    ),
    (
        'aval_07_faturamento_liquido_2025',
        'sinonimo',
        'Qual foi o faturamento líquido em 2025?'
    ),
    (
        'aval_08_vendemos_sp_ultimo_trimestre',
        'sinonimo',
        'Quanto vendemos em SP no último trimestre?'
    ),
    (
        'aval_09_faturamento_rio_2025',
        'sinonimo',
        'Qual o faturamento do estado do Rio de Janeiro em 2025?'
    ),
    (
        'aval_10_venda_liquida_marketplace_2025',
        'sinonimo',
        'Qual foi a venda líquida no marketplace em 2025?'
    ),
    (
        'aval_11_lucro_bruto_por_canal_2025',
        'sinonimo',
        'Qual foi o lucro bruto por canal em 2025?'
    ),
    (
        'aval_12_pedidos_ecommerce_2025',
        'sinonimo',
        'Quantos pedidos tivemos no e-commerce em 2025?'
    ),
    (
        'aval_13_receita_novembro_2025',
        'sinonimo',
        'Qual foi a receita em novembro de 2025?'
    ),
    (
        'aval_14_bruta_vs_liquida_2025',
        'armadilha',
        'Qual a diferença entre a receita bruta e a receita líquida em 2025?'
    ),
    (
        'aval_15_valor_cancelado_2025',
        'armadilha',
        'Quanto deixamos de faturar com notas canceladas em 2025?'
    ),
    (
        'aval_16_devolucoes_2025',
        'armadilha',
        'Qual foi o valor total de devoluções em 2025?'
    ),
    (
        'aval_17_icms_2025',
        'armadilha',
        'Quanto pagamos de ICMS em 2025?'
    ),
    (
        'aval_18_notas_canceladas_2025',
        'armadilha',
        'Quantas notas foram canceladas em 2025?'
    ),
    (
        'aval_19_descontos_2025',
        'armadilha',
        'Qual foi o total de descontos concedidos em 2025?'
    ),
    (
        'aval_26_taxa_cancelamento_2025',
        'armadilha',
        'Qual foi a taxa de cancelamento, em valor, em 2025?'
    ),
    (
        'aval_20_top5_categorias_margem_nordeste_2025',
        'ranking_comparacao',
        'Quais as top 5 categorias por margem no Nordeste em 2025?'
    ),
    (
        'aval_21_top5_estados_2025',
        'ranking_comparacao',
        'Quais os 5 estados com maior receita líquida em 2025?'
    ),
    (
        'aval_22_crescimento_2025_vs_2024',
        'ranking_comparacao',
        'Quanto a receita líquida cresceu de 2024 para 2025, em percentual?'
    ),
    (
        'aval_23_canal_maior_devolucao_2025',
        'ranking_comparacao',
        'Qual canal teve a maior taxa de devolução em 2025?'
    ),
    (
        'aval_24_melhor_mes_2025',
        'ranking_comparacao',
        'Qual mês de 2025 teve a maior receita líquida?'
    ),
    (
        'aval_25_pf_vs_pj_trimestre_2025',
        'ranking_comparacao',
        'Compare a receita líquida de pessoa física e pessoa jurídica por trimestre em 2025.'
    ),
    (
        'aval_27_recorrencia_clientes_2025',
        'armadilha',
        'Qual foi a taxa de recorrência de clientes em 2025?'
    ),
    (
        'aval_28_clientes_ativos_2025',
        'direta',
        'Quantos clientes ativos tivemos em 2025?'
    ),
    (
        'aval_29_receita_por_cliente_ativo_2025',
        'direta',
        'Quanto cada cliente ativo gerou de receita em média em 2025?'
    ),
    (
        'aval_30_pecas_por_pedido_2025',
        'sinonimo',
        'Em média, quantas peças cada pedido teve em 2025?'
    ),
    (
        'aval_31_preco_medio_2025',
        'direta',
        'Qual foi o preço médio por unidade vendida em 2025?'
    ),
    (
        'aval_32_desconto_medio_2025',
        'armadilha',
        'Qual foi o desconto médio em percentual em 2025?'
    ),
    (
        'aval_33_carga_tributaria_2025',
        'armadilha',
        'Qual foi a carga tributária percentual em 2025?'
    ),
    (
        'aval_34_markup_2025',
        'armadilha',
        'Qual foi o markup da loja em 2025?'
    ),
    (
        'aval_35_participacao_categoria_2025',
        'ranking_comparacao',
        'Qual a participação percentual de cada categoria de produto na receita líquida de 2025?'
    ),
    (
        'aval_36_curva_abc_categorias_2025',
        'ranking_comparacao',
        'Quais categorias estão na classe A da curva ABC de receita líquida em 2025?'
    ),
    (
        'aval_37_concentracao_top20_clientes_2025',
        'ranking_comparacao',
        'Os 20% maiores clientes respondem por qual fatia da receita líquida de 2025?'
    ),
    (
        'aval_38_receita_fim_de_semana_pct_2025',
        'direta',
        'Qual percentual da receita líquida de 2025 foi vendido em sábados e domingos?'
    ),
    (
        'aval_39_semana_maior_receita_2025',
        'ranking_comparacao',
        'Qual foi a semana do ano com maior receita líquida em 2025? Considere só os dias de 2025.'
    )
    -- <<< PERGUNTAS <<<
);

-- -----------------------------------------------------------------------------
-- 6. Resumo para colar no eval/RESULTADOS.md
-- -----------------------------------------------------------------------------
-- Acurácia geral e por tipo de pergunta.
SELECT
    COALESCE(p.tipo, 'TOTAL') AS tipo,
    COUNT(*) AS perguntas,
    SUM(IFF(r.eval_agg_score >= 1, 1, 0)) AS acertos,
    ROUND(AVG(r.eval_agg_score) * 100, 1) AS acuracia_pct
FROM SVBR_DEMO.EVAL.RESULTADO_ULTIMA_RODADA AS r
LEFT JOIN SVBR_DEMO.EVAL.PERGUNTAS AS p
    ON CONTAINS(r.input, p.pergunta)
WHERE r.metric_name = 'sql_correctness'
GROUP BY ROLLUP (p.tipo)
ORDER BY tipo;

-- Perguntas que falharam, com a explicação do juiz.
SELECT
    p.id,
    p.tipo,
    p.pergunta,
    r.eval_agg_score,
    r.output AS sql_gerado,
    r.metric_calls AS explicacao_juiz,
    r.error AS erro
FROM SVBR_DEMO.EVAL.RESULTADO_ULTIMA_RODADA AS r
LEFT JOIN SVBR_DEMO.EVAL.PERGUNTAS AS p
    ON CONTAINS(r.input, p.pergunta)
WHERE
    r.metric_name = 'sql_correctness'
    AND (r.eval_agg_score < 1 OR r.eval_agg_score IS NULL)
ORDER BY p.id;

-- -----------------------------------------------------------------------------
-- Limpeza opcional da rodada (os dados ficam em datasets e cobram storage)
-- -----------------------------------------------------------------------------
-- CALL EXECUTE_AI_EVALUATION('DELETE', OBJECT_CONSTRUCT('run_name', $svbr_rodada),
--     '@SVBR_DEMO.EVAL.CONFIG_AVALIACAO/analyst_evaluation_config.yaml');
