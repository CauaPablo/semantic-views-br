-- =============================================================================
-- semantic-views-br | 99_cleanup.sql
-- Derruba tudo que o kit criou. Não tem volta: os dados são sintéticos e o
-- 00 → 02 recria tudo igual (seed fixa), mas confira antes de rodar.
--
-- Docs consultadas:
--   https://docs.snowflake.com/en/sql-reference/sql/alter-dynamic-table
--   https://docs.snowflake.com/en/sql-reference/sql/drop-database
--   https://docs.snowflake.com/en/sql-reference/sql/drop-warehouse
--   https://docs.snowflake.com/en/sql-reference/sql/drop-role
-- =============================================================================

USE ROLE ACCOUNTADMIN;

-- O database leva junto schemas, tabelas, Dynamic Tables, a Semantic View,
-- o stage de avaliação e o agente (todos vivem dentro de SVBR_DEMO).
DROP DATABASE IF EXISTS SVBR_DEMO;

DROP WAREHOUSE IF EXISTS SVBR_WH;

DROP ROLE IF EXISTS SVBR_ROLE;

-- Se você habilitou a inferência cross-region só para o kit, desfaça:
-- ALTER ACCOUNT SET CORTEX_ENABLED_CROSS_REGION = 'DISABLED';

-- Conferência: as três consultas devem voltar vazias.
SHOW DATABASES LIKE 'SVBR_DEMO';
SHOW WAREHOUSES LIKE 'SVBR_WH';
SHOW ROLES LIKE 'SVBR_ROLE';
