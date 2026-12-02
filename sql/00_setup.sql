-- =============================================================================
-- semantic-views-br | 00_setup.sql
-- Cria a role, o warehouse X-SMALL, o database SVBR_DEMO e os schemas.
--
-- Rode como ACCOUNTADMIN (numa conta trial você já é). Tudo que o kit cria
-- fica dentro de SVBR_DEMO + SVBR_WH + SVBR_ROLE, e o 99_cleanup.sql derruba.
--
-- Docs consultadas:
--   https://docs.snowflake.com/en/sql-reference/sql/create-warehouse
--   https://docs.snowflake.com/en/sql-reference/sql/grant-role
--   https://docs.snowflake.com/en/sql-reference/sql/grant-privilege
--   https://docs.snowflake.com/en/sql-reference/sql/execute-immediate
--   https://docs.snowflake.com/en/user-guide/snowflake-cortex/aisql-privileges-and-access
--   https://docs.snowflake.com/en/user-guide/snowflake-cortex/cross-region-inference
--   https://docs.snowflake.com/en/user-guide/dynamic-tables-privileges
--   https://docs.snowflake.com/en/user-guide/snowflake-cortex/cortex-analyst-evaluations
-- =============================================================================

USE ROLE ACCOUNTADMIN;

-- -----------------------------------------------------------------------------
-- 1. Role do kit
-- -----------------------------------------------------------------------------
CREATE ROLE IF NOT EXISTS SVBR_ROLE
COMMENT = 'semantic-views-br: role dona de todos os objetos do kit';

-- Mantém a hierarquia recomendada: SYSADMIN enxerga o que a SVBR_ROLE cria.
GRANT ROLE SVBR_ROLE TO ROLE SYSADMIN;

-- Concede a role ao usuário que está rodando o script.
-- GRANT ROLE ... TO USER não aceita IDENTIFIER() segundo a doc, então o
-- comando é montado numa variável de sessão e executado com EXECUTE IMMEDIATE.
-- TODO(verificar): a doc de EXECUTE IMMEDIATE aceita "a single SQL statement"
-- via $variavel, mas não traz exemplo com GRANT. Se falhar na sua conta, rode
-- na mão: GRANT ROLE SVBR_ROLE TO USER <seu_usuario>;
SET svbr_grant_sql = 'GRANT ROLE SVBR_ROLE TO USER "' || CURRENT_USER() || '"';
EXECUTE IMMEDIATE $svbr_grant_sql;

-- -----------------------------------------------------------------------------
-- 2. Warehouse X-SMALL que desliga sozinho depois de 60 s parado
-- -----------------------------------------------------------------------------
CREATE WAREHOUSE IF NOT EXISTS SVBR_WH
WAREHOUSE_SIZE = XSMALL
AUTO_SUSPEND = 60
AUTO_RESUME = TRUE
INITIALLY_SUSPENDED = TRUE
COMMENT = 'semantic-views-br: warehouse da demo (X-SMALL, auto suspend 60 s)';

GRANT USAGE, OPERATE ON WAREHOUSE SVBR_WH TO ROLE SVBR_ROLE;

-- -----------------------------------------------------------------------------
-- 3. Privilégios de conta
-- -----------------------------------------------------------------------------
-- A própria SVBR_ROLE cria o database, então vira dona de tudo (inclusive dos
-- schemas, tabelas e Dynamic Tables), sem precisar de grants objeto a objeto.
GRANT CREATE DATABASE ON ACCOUNT TO ROLE SVBR_ROLE;

-- Cortex (Analyst, Agents, funções de IA). USE AI FUNCTIONS já vem concedido a
-- PUBLIC por padrão; o grant explícito só deixa a dependência visível.
GRANT USE AI FUNCTIONS ON ACCOUNT TO ROLE SVBR_ROLE; -- noqa: PRS
GRANT DATABASE ROLE SNOWFLAKE.CORTEX_USER TO ROLE SVBR_ROLE; -- noqa: PRS

-- A avaliação do Cortex Analyst (05_avaliacao.sql) roda com tasks da Snowflake.
-- A doc exige EXECUTE TASK na conta, na MESMA role primária (tasks não
-- enxergam roles secundárias). CREATE TASK, CREATE DATASET, SELECT e MONITOR
-- a SVBR_ROLE já tem por ser dona do schema e da Semantic View.
GRANT EXECUTE TASK ON ACCOUNT TO ROLE SVBR_ROLE;

-- Opcional: se os modelos do Cortex não estiverem disponíveis na sua região,
-- habilite a inferência cross-region (só ACCOUNTADMIN pode). Leia a doc antes:
-- os dados do prompt podem ser processados em outra região.
-- ALTER ACCOUNT SET CORTEX_ENABLED_CROSS_REGION = 'ANY_REGION';

-- -----------------------------------------------------------------------------
-- 4. Database e schemas (criados já com a role do kit)
-- -----------------------------------------------------------------------------
USE ROLE SVBR_ROLE;
USE WAREHOUSE SVBR_WH;

CREATE DATABASE IF NOT EXISTS SVBR_DEMO
    COMMENT = 'semantic-views-br: dados 100% sintéticos da Loja Exemplo';

CREATE SCHEMA IF NOT EXISTS SVBR_DEMO.RAW
    COMMENT = 'Dados sintéticos brutos, gerados pelo 01_dados_sinteticos.sql';
CREATE SCHEMA IF NOT EXISTS SVBR_DEMO.SILVER
    COMMENT = 'Dynamic Tables de limpeza e enriquecimento';
CREATE SCHEMA IF NOT EXISTS SVBR_DEMO.GOLD
    COMMENT = 'Dynamic Tables com as regras de negócio (receita bruta, deduções, líquida)';
CREATE SCHEMA IF NOT EXISTS SVBR_DEMO.SEMANTIC
    COMMENT = 'Semantic View VENDAS_BR e o Cortex Agent';
CREATE SCHEMA IF NOT EXISTS SVBR_DEMO.EVAL
    COMMENT = 'Stage e resultados da avaliação do Cortex Analyst';

-- -----------------------------------------------------------------------------
-- 5. Checagem rápida
-- -----------------------------------------------------------------------------
SHOW SCHEMAS IN DATABASE SVBR_DEMO;
