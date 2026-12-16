-- =============================================================================
-- semantic-views-br | 06_agente.sql
-- Cortex Agent que responde sobre as vendas da Loja Exemplo usando a Semantic
-- View VENDAS_BR como ferramenta Cortex Analyst. É esse agente que aparece no
-- Snowflake CoWork.
--
-- Docs consultadas:
--   https://docs.snowflake.com/en/sql-reference/sql/create-agent
--   https://docs.snowflake.com/en/user-guide/snowflake-cortex/cortex-agents
--   https://docs.snowflake.com/en/user-guide/snowflake-cortex/cortex-agents-setup
--   https://docs.snowflake.com/en/user-guide/snowflake-cortex/cortex-agents-manage
--   https://docs.snowflake.com/en/user-guide/snowflake-cortex/snowflake-cowork
--   https://docs.snowflake.com/en/user-guide/snowflake-cortex/snowflake-cowork/deploy-agents
--   https://docs.snowflake.com/en/sql-reference/functions/data_agent_run-snowflake-cortex
--
-- TODO(verificar): continuam abertos depois da validação de 14/12/2026, que
-- rodou só do 00 ao 04. Só a primeira execução deste script confirma:
--   1. execution_environment dentro de tool_resources: a doc mostra essa chave
--      no exemplo da API REST, não no exemplo do CREATE AGENT. Se o CREATE
--      reclamar, remova o bloco e escolha o warehouse na UI do agente.
--   2. Corpo da mensagem do DATA_AGENT_RUN no teste do fim do arquivo (formato
--      "messages" da API de agentes).
-- =============================================================================

USE ROLE SVBR_ROLE;
USE WAREHOUSE SVBR_WH;

-- O CREATE AGENT tem uma especificação YAML dentro de $$ que o SQLFluff não
-- parseia: lint desligado só neste comando.
-- noqa: disable=all
CREATE OR REPLACE AGENT SVBR_DEMO.SEMANTIC.AGENTE_VENDAS_BR
COMMENT = 'semantic-views-br: responde sobre as vendas da Loja Exemplo (dados sintéticos)'
PROFILE = '{"display_name": "Vendas Loja Exemplo"}'
FROM SPECIFICATION
$$
models:
  orchestration: auto

orchestration:
  budget:
    seconds: 60
    tokens: 16000

instructions:
  system: >
    Você é o analista de vendas da Loja Exemplo, um varejo fictício com dados
    sintéticos de 2024 e 2025. Responda sempre em português do Brasil.
    Você só responde sobre vendas, receitas, deduções, impostos sobre venda,
    devoluções, margem, clientes e produtos da Loja Exemplo. Para qualquer outro
    assunto, diga educadamente que só responde sobre as vendas da Loja Exemplo
    e sugira uma pergunta que você consegue responder.
  orchestration: >
    Use a ferramenta VENDAS_BR para toda pergunta com número. Nunca calcule
    receita, imposto ou margem por conta própria: a regra de negócio está na
    Semantic View. "Receita", "faturamento" e "vendas" sem qualificador
    significam receita líquida. Os dados terminam em 31/12/2025; períodos
    relativos contam a partir dessa data.
  response: >
    Comece pelo número que responde a pergunta, em reais no formato brasileiro
    (R$ 1.234,56). Diga em uma frase qual métrica usou (por exemplo, receita
    líquida = receita bruta menos impostos, devoluções e descontos) e o período.
    Se a pergunta envolver ICMS, PIS ou COFINS, avise que as alíquotas do kit
    são ilustrativas. Use tabela quando houver mais de três linhas.
  sample_questions:
    - question: "Qual foi o faturamento líquido em 2025?"
    - question: "Quanto vendemos em SP no último trimestre?"
    - question: "Quais as top 5 categorias por margem no Nordeste em 2025?"
    - question: "Qual a diferença entre a receita bruta e a receita líquida em 2025?"

tools:
  - tool_spec:
      type: "cortex_analyst_text_to_sql"
      name: "VENDAS_BR"
      description: >
        Responde perguntas sobre as vendas da Loja Exemplo: receita bruta,
        deduções, receita líquida, impostos sobre venda (ilustrativos),
        devoluções, notas canceladas, margem bruta e ticket médio, por data,
        canal, UF, região, categoria de produto e tipo de cliente (PF ou PJ).

tool_resources:
  VENDAS_BR:
    semantic_view: "SVBR_DEMO.SEMANTIC.VENDAS_BR"
    execution_environment:
      type: "warehouse"
      warehouse: "SVBR_WH"
$$;
-- noqa: enable=all

-- -----------------------------------------------------------------------------
-- Publicar no Snowflake CoWork (opcional, rode como ACCOUNTADMIN)
-- -----------------------------------------------------------------------------
-- Se a sua conta tem o objeto SNOWFLAKE_INTELLIGENCE_OBJECT_DEFAULT, o agente
-- só aparece no CoWork depois de adicionado a ele. Se a conta não tem o
-- objeto, o agente já aparece para quem tem USAGE nele. O antigo schema
-- SNOWFLAKE_INTELLIGENCE.AGENTS está depreciado para isso.
--
-- USE ROLE ACCOUNTADMIN;
-- CREATE SNOWFLAKE INTELLIGENCE SNOWFLAKE_INTELLIGENCE_OBJECT_DEFAULT;  -- só se ainda não existir
-- ALTER SNOWFLAKE INTELLIGENCE SNOWFLAKE_INTELLIGENCE_OBJECT_DEFAULT
--     ADD AGENT SVBR_DEMO.SEMANTIC.AGENTE_VENDAS_BR;
-- GRANT USAGE ON SNOWFLAKE INTELLIGENCE SNOWFLAKE_INTELLIGENCE_OBJECT_DEFAULT TO ROLE SVBR_ROLE;

-- -----------------------------------------------------------------------------
-- Testar pelo SQL, sem abrir o CoWork
-- -----------------------------------------------------------------------------
SELECT TRY_PARSE_JSON( -- noqa: PRS
    SNOWFLAKE.CORTEX.DATA_AGENT_RUN(
        'SVBR_DEMO.SEMANTIC.AGENTE_VENDAS_BR',
        $${
            "messages": [
                {
                    "role": "user",
                    "content": [{"type": "text", "text": "Qual foi o faturamento líquido em 2025?"}]
                }
            ]
        }$$
    )
) AS resposta;

-- -----------------------------------------------------------------------------
-- 5 perguntas para testar no CoWork
-- -----------------------------------------------------------------------------
-- 1. Qual foi o faturamento líquido em 2025?
--    Esperado: o mesmo número de aval_07 no 04_verified_queries.sql.
-- 2. Quanto vendemos em SP no último trimestre?
--    Esperado: receita líquida de SP entre 01/10/2025 e 31/12/2025 (aval_08).
-- 3. Quais as top 5 categorias por margem no Nordeste em 2025?
--    Esperado: margem bruta em R$ por categoria (aval_20).
-- 4. Quanto deixamos de faturar com notas canceladas em 2025?
--    Esperado: valor cancelado, sem misturar com a receita (aval_15).
-- 5. Fora do escopo: "Qual a previsão do tempo para São Paulo amanhã?"
--    Esperado: o agente recusa e diz que só responde sobre as vendas da
--    Loja Exemplo.
