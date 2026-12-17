-- =============================================================================
-- semantic-views-br | 03_semantic_view.sql
-- Semantic View SVBR_DEMO.SEMANTIC.VENDAS_BR: a definição única de receita
-- bruta, deduções, receita líquida e margem, com sinônimos em português,
-- instruções personalizadas e as verified queries.
--
-- As verified queries ficam aqui dentro (cláusula AI_VERIFIED_QUERIES do
-- CREATE SEMANTIC VIEW), não num arquivo separado. O bloco entre os marcadores
-- ">>> VERIFIED QUERIES" e "<<< VERIFIED QUERIES" é GERADO a partir de
-- eval/perguntas.yaml por eval/gerar_sql.py. Não edite à mão: edite o YAML e
-- rode o gerador. O 04_verified_queries.sql traz o gabarito executável.
--
-- TODO(verificar): as VQs guia_crescimento_* usam CTE e LAG() dentro do SQL da
-- verified query. Confirmar numa conta que o CREATE aceita e que o Analyst as usa.
--
-- Alíquotas de ICMS, PIS e COFINS: valores ilustrativos, não use como
-- referência fiscal.
--
-- Docs consultadas:
--   https://docs.snowflake.com/en/sql-reference/sql/create-semantic-view
--   https://docs.snowflake.com/en/user-guide/views-semantic/overview
--   https://docs.snowflake.com/en/user-guide/views-semantic/sql
--   https://docs.snowflake.com/en/user-guide/views-semantic/validation-rules
--   https://docs.snowflake.com/en/user-guide/views-semantic/custom-instructions
--   https://docs.snowflake.com/en/user-guide/views-semantic/verified-query-repository
--   https://docs.snowflake.com/en/user-guide/views-semantic/querying
--   https://docs.snowflake.com/en/user-guide/snowflake-cortex/cortex-analyst-evaluations
--
-- Validado numa conta real em 14/12/2026: o CREATE SEMANTIC VIEW passou sem
-- alteração, o que confirma três pontos que a doc não mostrava com exemplo:
-- COUNT(DISTINCT IFF(...)) como expressão de métrica, aspas simples escapadas
-- como '' no SQL das VQs e dimensões com o mesmo nome em tabelas lógicas
-- diferentes (vendas.cliente_id e clientes.cliente_id; idem produto_id).
--
-- TODO(verificar): JOIN explícito entre tabelas lógicas (__vendas JOIN __ufs)
-- no SQL das verified queries. O CREATE passou, mas a doc não diz se ele
-- executa o SQL das VQs; quem confirma é a avaliação do 05 (que usa as VQs
-- como gabarito) ou uma pergunta ao Cortex Analyst. A doc de VQ só mostra
-- consulta numa tabela lógica.
--
-- TODO(verificar): CTE (WITH) e COUNT_IF sobre tabela lógica (__vendas) no SQL
-- das VQs de recorrência de clientes. É SQL comum, mas a doc de VQ não mostra
-- exemplo; como no item acima, só o 05 ou uma pergunta ao Analyst confirma.
--
-- TODO(verificar): função de janela sobre agregado (SUM(SUM(x)) OVER (...)) no
-- SQL das VQs de participação % e de receita acumulada no ano (YTD). A doc de
-- VQ não mostra exemplo com janela.
-- Se o 05 rejeitar, troque por subconsulta com o total do período.
--
-- TODO(verificar): CTE e LAG() no SQL das VQs guia_crescimento_*. O CREATE
-- não executa o SQL das VQs; uma pergunta ao Analyst confirma se ele as usa.
--
-- TODO(verificar): CTE e janelas (SUM() OVER) no SQL das VQs da curva ABC
-- (guia_curva_abc_produtos_2024 e aval_36). Só o 05 confirma.
--
-- TODO(verificar): CTE, ROW_NUMBER() OVER, COUNT_IF e HAVING no SQL das VQs de
-- concentração de receita (guia_concentracao_top10_clientes_2024 e aval_37).
-- Só o 05 confirma.
--
-- TODO(verificar): WEEKISO, YEAROFWEEKISO e LPAD na DIM_CALENDARIO (02) e as
-- dimensões semana_do_ano e ano_semana na view. A doc lista as funções ISO
-- (sql-reference/functions/year); quem confirma é o 02 rodando numa conta e o
-- 03 compilando. O GROUP BY ano_semana e o filtro por fim_de_semana nas VQs
-- (guia_receita_por_semana_jan_2024, aval_39) só o 05 confirma.
--
-- Nomes: fatos terminam em _item e apontam para as colunas vl_/qt_ da GOLD;
-- métricas usam o nome de negócio (receita_liquida, margem_bruta...). Nenhuma
-- expressão semântica tem o mesmo nome de uma coluna que outra expressão usa,
-- porque a doc diz que nesse caso a referência resolve para a expressão.
-- =============================================================================

USE ROLE SVBR_ROLE;
USE WAREHOUSE SVBR_WH;

-- O SQLFluff 4.5 ainda não conhece CREATE SEMANTIC VIEW: o lint fica desligado
-- só neste comando (o noqa: enable=all logo depois do ponto e vírgula religa).
-- noqa: disable=all
CREATE OR REPLACE SEMANTIC VIEW SVBR_DEMO.SEMANTIC.VENDAS_BR

TABLES (
    vendas AS SVBR_DEMO.GOLD.FATO_VENDAS
    PRIMARY KEY (item_id)
    WITH SYNONYMS = ('itens vendidos', 'notas fiscais', 'vendas da Loja Exemplo')
    COMMENT = 'Itens de nota fiscal da Loja Exemplo. Uma linha por item. Notas canceladas têm valores zerados.',

    clientes AS SVBR_DEMO.GOLD.DIM_CLIENTE
    PRIMARY KEY (cliente_id)
    WITH SYNONYMS = ('compradores', 'consumidores')
    COMMENT = 'Clientes fictícios, pessoa física ou jurídica.',

    produtos AS SVBR_DEMO.GOLD.DIM_PRODUTO
    PRIMARY KEY (produto_id)
    WITH SYNONYMS = ('catálogo', 'mercadorias', 'itens do catálogo')
    COMMENT = 'Catálogo de produtos com categoria e subcategoria.',

    ufs AS SVBR_DEMO.GOLD.DIM_UF
    PRIMARY KEY (uf)
    WITH SYNONYMS = ('estados', 'unidades federativas', 'UF de destino')
    COMMENT = 'UF de destino da nota fiscal, com região. É a UF do cliente e define o ICMS.',

    calendario AS SVBR_DEMO.GOLD.DIM_CALENDARIO
    PRIMARY KEY (data_calendario)
    WITH SYNONYMS = ('datas', 'tempo', 'período')
    COMMENT = 'Calendário em português de 2024-01-01 a 2025-12-31.'
)

RELATIONSHIPS (
    vendas_para_clientes AS vendas (cliente_id) REFERENCES clientes,
    vendas_para_produtos AS vendas (produto_id) REFERENCES produtos,
    vendas_para_ufs AS vendas (uf_destino) REFERENCES ufs,
    vendas_para_calendario AS vendas (data_emissao) REFERENCES calendario
)

FACTS (
    vendas.quantidade_item AS qt_vendida
    COMMENT = 'Unidades vendidas no item (zero em nota cancelada).',
    vendas.quantidade_devolvida_item AS qt_devolvida
    COMMENT = 'Unidades devolvidas pelo cliente.',
    vendas.preco_unitario_item AS vl_preco_unitario
    COMMENT = 'Preço unitário praticado na nota.',
    vendas.receita_bruta_item AS vl_receita_bruta
    COMMENT = 'Quantidade x preço unitário, só de notas emitidas.',
    vendas.valor_desconto_item AS vl_desconto
    COMMENT = 'Desconto concedido no item.',
    vendas.valor_devolucao_item AS vl_devolucao
    COMMENT = 'Valor devolvido, líquido do desconto proporcional.',
    vendas.valor_icms_item AS vl_icms
    COMMENT = 'ICMS ilustrativo do item. Não use como referência fiscal.',
    vendas.valor_pis_item AS vl_pis
    COMMENT = 'PIS ilustrativo (1,65%) do item.',
    vendas.valor_cofins_item AS vl_cofins
    COMMENT = 'COFINS ilustrativo (7,6%) do item.',
    vendas.valor_impostos_item AS vl_impostos
    COMMENT = 'ICMS + PIS + COFINS do item.',
    vendas.deducoes_item AS vl_deducoes
    COMMENT = 'Descontos + devoluções + impostos sobre venda do item.',
    vendas.receita_liquida_item AS vl_receita_liquida
    COMMENT = 'Receita bruta - deduções do item.',
    vendas.cmv_item AS vl_cmv
    COMMENT = 'Custo das mercadorias vendidas do item (unidades não devolvidas x custo).',
    vendas.margem_bruta_item AS vl_margem_bruta
    COMMENT = 'Receita líquida - CMV do item.',
    vendas.valor_cancelado_item AS vl_cancelado
    COMMENT = 'Valor bruto do item se a nota foi cancelada; zero se emitida.'
)

DIMENSIONS (
    -- vendas
    vendas.nota_id AS nota_id
    WITH SYNONYMS = ('número da nota', 'nota fiscal', 'pedido')
    COMMENT = 'Número da nota fiscal. Conte notas com COUNT(DISTINCT), porque a tabela é por item.',
    vendas.data_emissao AS data_emissao
    WITH SYNONYMS = ('data da venda', 'data da nota', 'data', 'dia da venda')
    COMMENT = 'Data de emissão da nota. Devoluções contam na data da venda original.',
    vendas.canal AS canal
    WITH SYNONYMS = ('canal de venda', 'canal de vendas', 'origem do pedido')
    COMMENT = 'Canal: Loja física, E-commerce ou Marketplace.',
    vendas.status_nota AS status_nota
    WITH SYNONYMS = ('situação da nota', 'status')
    COMMENT = 'EMITIDA ou CANCELADA.',
    vendas.nota_emitida AS nota_emitida
    COMMENT = 'TRUE se a nota foi emitida; FALSE se cancelada.',
    vendas.uf_destino AS uf_destino
    WITH SYNONYMS = ('estado', 'UF', 'estado de destino', 'estado do cliente')
    COMMENT = 'Sigla da UF de destino (SP, RJ, BA...). Use para perguntas por estado.',
    vendas.cliente_id AS cliente_id
    COMMENT = 'Código do cliente.',
    vendas.produto_id AS produto_id
    COMMENT = 'Código do produto.',

    -- clientes
    clientes.cliente_id AS cliente_id
    COMMENT = 'Código do cliente.',
    clientes.nome_cliente AS nome_cliente
    WITH SYNONYMS = ('cliente', 'nome do cliente', 'razão social')
    COMMENT = 'Nome fictício do cliente.',
    clientes.tipo_pessoa AS tipo_pessoa
    WITH SYNONYMS = ('tipo de cliente', 'PF ou PJ', 'pessoa física ou jurídica')
    COMMENT = 'PF (pessoa física) ou PJ (pessoa jurídica).',
    clientes.descricao_tipo_pessoa AS descricao_tipo_pessoa
    COMMENT = 'Pessoa física ou Pessoa jurídica, por extenso.',
    clientes.cidade AS cidade
    WITH SYNONYMS = ('município')
    COMMENT = 'Cidade do cliente.',
    clientes.data_cadastro AS data_cadastro
    WITH SYNONYMS = ('data de cadastro', 'cliente desde')
    COMMENT = 'Data de cadastro do cliente.',

    -- produtos
    produtos.produto_id AS produto_id
    COMMENT = 'Código do produto.',
    produtos.nome_produto AS nome_produto
    WITH SYNONYMS = ('produto', 'modelo', 'item')
    COMMENT = 'Nome do produto.',
    produtos.categoria AS categoria
    WITH SYNONYMS = ('categoria de produto', 'departamento', 'linha de produto')
    COMMENT = 'Eletrônicos, Eletrodomésticos, Casa, Moda, Esporte ou Beleza.',
    produtos.subcategoria AS subcategoria
    WITH SYNONYMS = ('subcategoria de produto', 'tipo de produto')
    COMMENT = 'Subcategoria do produto, por exemplo Smartphones ou Air fryers.',

    -- ufs
    ufs.uf AS uf
    WITH SYNONYMS = ('sigla do estado')
    COMMENT = 'Sigla da UF.',
    ufs.nome_uf AS nome_uf
    WITH SYNONYMS = ('nome do estado')
    COMMENT = 'Nome do estado por extenso, por exemplo São Paulo.',
    ufs.regiao AS regiao
    WITH SYNONYMS = ('região', 'região do Brasil')
    COMMENT = 'Norte, Nordeste, Centro-Oeste, Sudeste ou Sul.',

    -- calendario
    calendario.data_calendario AS data_calendario
    COMMENT = 'Data do calendário. Liga com data_emissao.',
    calendario.ano AS ano
    COMMENT = 'Ano (2024 ou 2025).',
    calendario.mes AS mes
    WITH SYNONYMS = ('número do mês')
    COMMENT = 'Mês de 1 a 12.',
    calendario.nome_mes AS nome_mes
    WITH SYNONYMS = ('mês')
    COMMENT = 'Nome do mês em português minúsculo: janeiro, fevereiro...',
    calendario.ano_mes AS ano_mes
    WITH SYNONYMS = ('mês/ano', 'competência')
    COMMENT = 'Ano e mês no formato AAAA-MM.',
    calendario.trimestre AS trimestre
    COMMENT = 'Trimestre de 1 a 4.',
    calendario.nome_trimestre AS nome_trimestre
    COMMENT = 'Trimestre por extenso, por exemplo 4º trimestre de 2025.',
    calendario.nome_dia_semana AS nome_dia_semana
    WITH SYNONYMS = ('dia da semana')
    COMMENT = 'Nome do dia da semana em português.',
    calendario.fim_de_semana AS fim_de_semana
    WITH SYNONYMS = ('final de semana', 'sábado e domingo')
    COMMENT = 'TRUE para sábado e domingo; FALSE de segunda a sexta (dia útil, sem considerar feriados).',
    calendario.semana_do_ano AS semana_do_ano
    WITH SYNONYMS = ('número da semana', 'semana ISO')
    COMMENT = 'Número da semana ISO, de 1 a 53 (semana de segunda a domingo). Para agrupar por semana use ano_semana, porque os primeiros e últimos dias do ano podem cair na semana ISO do ano vizinho.',
    calendario.ano_semana AS ano_semana
    WITH SYNONYMS = ('semana/ano', 'semana do ano e ano')
    COMMENT = 'Ano e semana ISO no formato AAAA-SNN, por exemplo 2025-S07. O ano é o ano ISO da semana, que pode diferir do ano da data nos primeiros e últimos dias do ano.'
)

METRICS (
    vendas.receita_bruta AS SUM(vendas.receita_bruta_item)
    WITH SYNONYMS = ('faturamento bruto', 'venda bruta', 'vendas brutas', 'receita operacional bruta')
    COMMENT = 'Soma de quantidade x preço unitário das notas emitidas. Não desconta impostos, devoluções nem descontos.',

    vendas.descontos AS SUM(vendas.valor_desconto_item)
    WITH SYNONYMS = ('descontos concedidos', 'abatimentos')
    COMMENT = 'Total de descontos concedidos.',

    vendas.devolucoes AS SUM(vendas.valor_devolucao_item)
    WITH SYNONYMS = ('valor devolvido', 'trocas e devoluções')
    COMMENT = 'Valor das devoluções, pelo preço efetivamente pago.',

    vendas.icms AS SUM(vendas.valor_icms_item)
    COMMENT = 'ICMS ilustrativo pela UF de destino. Não use como referência fiscal.',

    vendas.pis AS SUM(vendas.valor_pis_item)
    COMMENT = 'PIS ilustrativo. Não use como referência fiscal.',

    vendas.cofins AS SUM(vendas.valor_cofins_item)
    COMMENT = 'COFINS ilustrativo. Não use como referência fiscal.',

    vendas.impostos_sobre_venda AS SUM(vendas.valor_impostos_item)
    WITH SYNONYMS = ('impostos', 'tributos', 'impostos sobre vendas')
    COMMENT = 'ICMS + PIS + COFINS ilustrativos.',

    vendas.deducoes AS SUM(vendas.deducoes_item)
    WITH SYNONYMS = ('deduções da receita', 'deduções de vendas')
    COMMENT = 'Descontos + devoluções + impostos sobre venda.',

    vendas.receita_liquida AS SUM(vendas.receita_liquida_item)
    WITH SYNONYMS = (
        'receita', 'faturamento', 'faturamento líquido', 'venda líquida', 'vendas líquidas',
        'vendas', 'quanto vendemos', 'receita operacional líquida'
    )
    COMMENT = 'Receita bruta - deduções. É a métrica padrão para receita, faturamento e vendas.',

    vendas.cmv AS SUM(vendas.cmv_item)
    WITH SYNONYMS = ('custo das mercadorias vendidas', 'custo dos produtos vendidos', 'CPV')
    COMMENT = 'Custo das unidades vendidas e não devolvidas.',

    vendas.margem_bruta AS SUM(vendas.margem_bruta_item)
    WITH SYNONYMS = ('lucro bruto', 'margem', 'resultado bruto')
    COMMENT = 'Receita líquida - CMV, em reais.',

    vendas.valor_cancelado AS SUM(vendas.valor_cancelado_item)
    WITH SYNONYMS = ('valor de notas canceladas', 'faturamento perdido com cancelamento')
    COMMENT = 'Valor bruto das notas canceladas. Não entra em nenhuma receita.',

    vendas.quantidade_vendida AS SUM(vendas.quantidade_item)
    WITH SYNONYMS = ('unidades vendidas', 'peças vendidas', 'volume')
    COMMENT = 'Unidades vendidas em notas emitidas.',

    vendas.quantidade_devolvida AS SUM(vendas.quantidade_devolvida_item)
    WITH SYNONYMS = ('unidades devolvidas')
    COMMENT = 'Unidades devolvidas.',

    vendas.notas_emitidas AS COUNT(DISTINCT IFF(vendas.nota_emitida, vendas.nota_id, NULL))
    WITH SYNONYMS = ('número de notas', 'quantidade de notas', 'pedidos', 'número de pedidos', 'vendas realizadas')
    COMMENT = 'Número de notas fiscais emitidas (não canceladas).',

    vendas.notas_canceladas AS COUNT(DISTINCT IFF(NOT vendas.nota_emitida, vendas.nota_id, NULL))
    WITH SYNONYMS = ('cancelamentos', 'pedidos cancelados')
    COMMENT = 'Número de notas fiscais canceladas.',

    vendas.clientes_ativos AS COUNT(DISTINCT IFF(vendas.nota_emitida, vendas.cliente_id, NULL))
    WITH SYNONYMS = ('clientes que compraram', 'base ativa', 'clientes compradores')
    COMMENT = 'Número de clientes distintos com pelo menos uma nota emitida no período. Notas canceladas não contam.',

    vendas.ticket_medio AS vendas.receita_liquida / NULLIF(vendas.notas_emitidas, 0)
    WITH SYNONYMS = ('valor médio por pedido', 'ticket', 'valor médio da nota')
    COMMENT = 'Receita líquida dividida pelo número de notas emitidas.',

    vendas.receita_por_cliente_ativo AS vendas.receita_liquida / NULLIF(vendas.clientes_ativos, 0)
    WITH SYNONYMS = ('receita média por cliente', 'receita por cliente ativo', 'receita média por comprador')
    COMMENT = 'Receita líquida dividida pelo número de clientes ativos (com nota emitida) no período.',

    vendas.itens_por_nota AS vendas.quantidade_vendida / NULLIF(vendas.notas_emitidas, 0)
    WITH SYNONYMS = ('unidades por nota', 'peças por nota', 'itens por pedido', 'média de peças por pedido')
    COMMENT = 'Unidades vendidas divididas pelo número de notas emitidas (média de peças por nota).',

    vendas.preco_medio_praticado AS vendas.receita_bruta / NULLIF(vendas.quantidade_vendida, 0)
    WITH SYNONYMS = ('preço médio', 'preço médio de venda', 'preço médio por unidade', 'preço médio praticado')
    COMMENT = 'Receita bruta dividida pelas unidades vendidas: preço médio praticado por unidade, em R$, antes de descontos e impostos.',

    vendas.desconto_medio_pct AS vendas.descontos / NULLIF(vendas.receita_bruta, 0) * 100
    WITH SYNONYMS = ('desconto médio', '% de desconto', 'percentual de desconto', 'taxa de desconto')
    COMMENT = 'Descontos concedidos sobre receita bruta, em %. A base é a receita bruta, não a líquida.',

    vendas.carga_tributaria_pct AS vendas.impostos_sobre_venda / NULLIF(vendas.receita_bruta, 0) * 100
    WITH SYNONYMS = ('carga tributária', '% de impostos', 'percentual de impostos', 'peso dos impostos')
    COMMENT = 'ICMS + PIS + COFINS ilustrativos sobre receita bruta, em %. A base é a receita bruta, não a líquida. Valores ilustrativos, não use como referência fiscal.',

    vendas.markup AS vendas.receita_liquida / NULLIF(vendas.cmv, 0)
    WITH SYNONYMS = ('markup sobre o custo', 'multiplicador sobre o custo', 'fator de markup', 'quantas vezes o custo')
    COMMENT = 'Receita líquida dividida pelo CMV, em múltiplo (1,8 = vende por 1,8 vez o custo). Não é percentual e não é a margem.',

    vendas.margem_bruta_pct AS vendas.margem_bruta / NULLIF(vendas.receita_liquida, 0) * 100
    WITH SYNONYMS = ('margem percentual', 'margem bruta percentual', '% de margem')
    COMMENT = 'Margem bruta sobre receita líquida, em %.',

    vendas.taxa_devolucao_pct AS vendas.devolucoes / NULLIF(vendas.receita_bruta, 0) * 100
    WITH SYNONYMS = ('taxa de devolução', '% de devolução', 'índice de devolução')
    COMMENT = 'Devoluções sobre receita bruta, em %.',

    vendas.taxa_cancelamento_pct AS vendas.valor_cancelado / NULLIF(vendas.receita_bruta + vendas.valor_cancelado, 0) * 100
    WITH SYNONYMS = ('taxa de cancelamento', '% de cancelamento', 'índice de cancelamento')
    COMMENT = 'Valor cancelado sobre (receita bruta + valor cancelado), em %.'
)

COMMENT = 'semantic-views-br: métricas de vendas da Loja Exemplo (dados sintéticos). Alíquotas ilustrativas.'

AI_SQL_GENERATION 'Você responde perguntas sobre as vendas da Loja Exemplo, um varejo fictício.
1. "Receita", "faturamento", "venda", "vendas" e "quanto vendemos" sem qualificador significam receita_liquida. Só use receita_bruta quando a pergunta disser bruta.
2. Nunca some valor_cancelado em receita. Notas canceladas já têm receita zero; não filtre status_nota para calcular receita.
3. Para contar notas ou pedidos use COUNT(DISTINCT) de nota_id com nota_emitida = TRUE, porque a tabela vendas tem uma linha por item.
4. Os dados vão de 2024-01-01 a 2025-12-31 e não acompanham a data de hoje. Períodos relativos ("último mês", "último trimestre", "este ano", "últimos 12 meses") são contados a partir de 2025-12-31, a última data com vendas. Nunca use CURRENT_DATE.
5. Se a pergunta não disser período, use os últimos 12 meses com dados: 2025-01-01 a 2025-12-31.
6. Perguntas por estado usam uf_destino (sigla). Perguntas por região usam regiao da tabela ufs.
7. Arredonde valores em reais para 2 casas decimais. Percentuais e taxas são multiplicados por 100.
8. Nomes de canal: Loja física, E-commerce, Marketplace. Nomes de mês são minúsculos (janeiro, fevereiro...).
9. "Margem" ou "lucro" sem qualificador significam margem_bruta em reais. Use margem_bruta_pct só quando a pergunta pedir percentual.
10. "Taxa de cancelamento" é em valor: valor_cancelado / (receita_bruta + valor_cancelado) * 100 (métrica taxa_cancelamento_pct). Não confunda com notas_canceladas, que é a quantidade de notas.
11. Recorrência de clientes ("taxa de recorrência", "clientes recorrentes", "compraram mais de uma vez") é o percentual de clientes com 2 ou mais notas emitidas no período sobre os clientes com 1 ou mais notas emitidas no período. Conte notas com COUNT(DISTINCT nota_id) e nota_emitida = TRUE por cliente_id numa subconsulta, depois conte os clientes; notas canceladas não contam.
12. "Clientes ativos" (ou "clientes que compraram", "quantos clientes compraram") é a métrica clientes_ativos: clientes distintos com pelo menos uma nota emitida no período. Cliente cadastrado que não comprou no período não conta. Só conte a tabela clientes quando a pergunta for sobre clientes cadastrados.
13. "Receita por cliente ativo", "receita média por cliente" e "quanto cada cliente gerou em média" são a métrica receita_por_cliente_ativo: receita_liquida dividida por clientes_ativos. "Faturamento por cliente" ou "receita por cliente" sem a palavra média pede a lista por cliente: agrupe a receita_liquida por cliente.
14. "Itens por nota", "peças por pedido" e "unidades por nota" significam itens_por_nota: quantidade_vendida dividida por notas_emitidas (unidades, não linhas da tabela).
15. "Preço médio", "preço médio de venda" e "preço médio por unidade" significam preco_medio_praticado: receita_bruta dividida por quantidade_vendida (não é a receita líquida nem o preço de tabela).
16. "Desconto médio" ou "% de desconto" significa desconto_medio_pct: descontos sobre receita_bruta (nunca sobre receita_liquida), em %.
17. "Carga tributária" ou "% de impostos" significa carga_tributaria_pct: impostos_sobre_venda sobre receita_bruta (nunca sobre receita_liquida), em %. Valores ilustrativos, não use como referência fiscal.
18. "Markup" é receita_liquida dividida por cmv, um múltiplo (por exemplo 1,8), e não é multiplicado por 100. Não confunda com margem_bruta_pct, que divide pela receita líquida.
19. "Participação", "share", "peso" ou "quanto representa" da receita líquida por canal, estado, região ou categoria é a receita líquida do grupo dividida pela receita líquida total do mesmo período, vezes 100: SUM(receita_liquida_item) / SUM(SUM(receita_liquida_item)) OVER () * 100. Nunca filtre o total pelo grupo.
20. Curva ABC: ordene os itens por receita_liquida decrescente e acumule a participação na receita do período. Classe A é o item cuja participação acumulada ANTES dele é menor que 80% (o item que cruza 80% entra na A); classe B, o mesmo com 95%; o resto é C.
21. Concentração de receita ("os N% maiores clientes respondem por quanto"): considere só clientes com receita_liquida positiva no período, ordene por receita_liquida decrescente (desempate por cliente_id), pegue os CEIL(total de clientes × N%) primeiros e divida a receita deles pela receita de todos esses clientes, em %.
22. "Semana" e "semana do ano" são a semana ISO (segunda a domingo). Para agrupar ou ranquear por semana use ano_semana (nunca ano com semana_do_ano, que mistura semanas de anos diferentes) e filtre o período por data_emissao: as semanas das pontas contam só os dias dentro do período pedido. "Fim de semana" e "final de semana" são fim_de_semana = TRUE (sábado e domingo); "dia útil" é fim_de_semana = FALSE, sem tratar feriados.'

AI_QUESTION_CATEGORIZATION 'Esta Semantic View responde só sobre vendas, receitas, deduções, impostos sobre venda, devoluções, margem, clientes e produtos da Loja Exemplo.
Recuse perguntas fora desse escopo (por exemplo RH, finanças pessoais, previsão do tempo) e diga que só responde sobre as vendas da Loja Exemplo.
Recuse pedidos de orientação fiscal ou tributária real e explique que as alíquotas do kit são ilustrativas. Perguntas sobre os impostos e a carga tributária das vendas da Loja Exemplo estão no escopo: responda com os dados da view.'

-- >>> VERIFIED QUERIES (gerado por eval/gerar_sql.py a partir de eval/perguntas.yaml) >>>
AI_VERIFIED_QUERIES (
    guia_receita_por_ano AS (
        QUESTION 'Qual foi a receita líquida por ano?'
        SQL '
        SELECT c.ano, ROUND(SUM(v.receita_liquida_item), 2) AS receita_liquida
        FROM __vendas AS v
        INNER JOIN __calendario AS c ON v.data_emissao = c.data_calendario
        GROUP BY c.ano
        ORDER BY c.ano
    '
    ),
    guia_bruta_deducoes_liquida_2024 AS (
        QUESTION 'Qual a receita bruta, as deduções e a receita líquida de 2024?'
        SQL '
        SELECT
          ROUND(SUM(receita_bruta_item), 2) AS receita_bruta,
          ROUND(SUM(deducoes_item), 2) AS deducoes,
          ROUND(SUM(receita_liquida_item), 2) AS receita_liquida
        FROM __vendas
        WHERE data_emissao BETWEEN ''2024-01-01'' AND ''2024-12-31''
    '
    ),
    guia_faturamento_por_canal_2024 AS (
        QUESTION 'Quanto faturamos por canal de venda em 2024?'
        SQL '
        SELECT canal, ROUND(SUM(receita_liquida_item), 2) AS receita_liquida
        FROM __vendas
        WHERE data_emissao BETWEEN ''2024-01-01'' AND ''2024-12-31''
        GROUP BY canal
        ORDER BY receita_liquida DESC
    '
    ),
    guia_receita_por_regiao_2024 AS (
        QUESTION 'Qual a receita líquida por região em 2024?'
        SQL '
        SELECT u.regiao, ROUND(SUM(v.receita_liquida_item), 2) AS receita_liquida
        FROM __vendas AS v
        INNER JOIN __ufs AS u ON v.uf_destino = u.uf
        WHERE v.data_emissao BETWEEN ''2024-01-01'' AND ''2024-12-31''
        GROUP BY u.regiao
        ORDER BY receita_liquida DESC
    '
    ),
    guia_top3_categorias_2024 AS (
        QUESTION 'Quais as 3 categorias com maior receita líquida em 2024?'
        SQL '
        SELECT p.categoria, ROUND(SUM(v.receita_liquida_item), 2) AS receita_liquida
        FROM __vendas AS v
        INNER JOIN __produtos AS p ON v.produto_id = p.produto_id
        WHERE v.data_emissao BETWEEN ''2024-01-01'' AND ''2024-12-31''
        GROUP BY p.categoria
        ORDER BY receita_liquida DESC
        LIMIT 3
    '
    ),
    guia_canceladas_2024 AS (
        QUESTION 'Quantas notas foram canceladas em 2024 e qual o valor cancelado?'
        SQL '
        SELECT
          COUNT(DISTINCT IFF(NOT nota_emitida, nota_id, NULL)) AS notas_canceladas,
          ROUND(SUM(valor_cancelado_item), 2) AS valor_cancelado
        FROM __vendas
        WHERE data_emissao BETWEEN ''2024-01-01'' AND ''2024-12-31''
    '
    ),
    guia_ticket_medio_mensal_2024 AS (
        QUESTION 'Qual o ticket médio por mês em 2024?'
        SQL '
        SELECT
          c.ano_mes,
          ROUND(SUM(v.receita_liquida_item) / NULLIF(COUNT(DISTINCT IFF(v.nota_emitida, v.nota_id, NULL)), 0), 2)
            AS ticket_medio
        FROM __vendas AS v
        INNER JOIN __calendario AS c ON v.data_emissao = c.data_calendario
        WHERE c.ano = 2024
        GROUP BY c.ano_mes
        ORDER BY c.ano_mes
    '
    ),
    guia_taxa_devolucao_canal_2024 AS (
        QUESTION 'Qual a taxa de devolução por canal em 2024?'
        SQL '
        SELECT
          canal,
          ROUND(SUM(valor_devolucao_item) / NULLIF(SUM(receita_bruta_item), 0) * 100, 2) AS taxa_devolucao_pct
        FROM __vendas
        WHERE data_emissao BETWEEN ''2024-01-01'' AND ''2024-12-31''
        GROUP BY canal
        ORDER BY taxa_devolucao_pct DESC
    '
    ),
    guia_margem_por_categoria_2024 AS (
        QUESTION 'Qual a margem bruta e a margem bruta percentual por categoria em 2024?'
        SQL '
        SELECT
          p.categoria,
          ROUND(SUM(v.margem_bruta_item), 2) AS margem_bruta,
          ROUND(SUM(v.margem_bruta_item) / NULLIF(SUM(v.receita_liquida_item), 0) * 100, 2) AS margem_bruta_pct
        FROM __vendas AS v
        INNER JOIN __produtos AS p ON v.produto_id = p.produto_id
        WHERE v.data_emissao BETWEEN ''2024-01-01'' AND ''2024-12-31''
        GROUP BY p.categoria
        ORDER BY margem_bruta DESC
    '
    ),
    guia_receita_pj_2024 AS (
        QUESTION 'Qual a receita líquida de clientes pessoa jurídica em 2024?'
        SQL '
        SELECT ROUND(SUM(v.receita_liquida_item), 2) AS receita_liquida
        FROM __vendas AS v
        INNER JOIN __clientes AS cl ON v.cliente_id = cl.cliente_id
        WHERE cl.tipo_pessoa = ''PJ''
          AND v.data_emissao BETWEEN ''2024-01-01'' AND ''2024-12-31''
    '
    ),
    guia_impostos_por_uf_2024 AS (
        QUESTION 'Quanto foi pago de ICMS, PIS e COFINS por UF em 2024?'
        SQL '
        SELECT
          uf_destino,
          ROUND(SUM(valor_icms_item), 2) AS icms,
          ROUND(SUM(valor_pis_item), 2) AS pis,
          ROUND(SUM(valor_cofins_item), 2) AS cofins,
          ROUND(SUM(valor_impostos_item), 2) AS impostos_sobre_venda
        FROM __vendas
        WHERE data_emissao BETWEEN ''2024-01-01'' AND ''2024-12-31''
        GROUP BY uf_destino
        ORDER BY impostos_sobre_venda DESC
    '
    ),
    guia_receita_ultimos_12_meses AS (
        QUESTION 'Qual a receita líquida dos últimos 12 meses?'
        SQL '
        SELECT ROUND(SUM(receita_liquida_item), 2) AS receita_liquida
        FROM __vendas
        WHERE data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
    '
    ),
    guia_taxa_cancelamento_canal_2024 AS (
        QUESTION 'Qual a taxa de cancelamento por canal em 2024?'
        SQL '
        SELECT
          canal,
          ROUND(SUM(valor_cancelado_item) / NULLIF(SUM(receita_bruta_item) + SUM(valor_cancelado_item), 0) * 100, 2)
            AS taxa_cancelamento_pct
        FROM __vendas
        WHERE data_emissao BETWEEN ''2024-01-01'' AND ''2024-12-31''
        GROUP BY canal
        ORDER BY taxa_cancelamento_pct DESC
    '
    ),
    guia_recorrencia_clientes_2024 AS (
        QUESTION 'Qual o percentual de clientes que compraram mais de uma vez em 2024?'
        SQL '
        WITH notas_por_cliente AS (
          SELECT cliente_id, COUNT(DISTINCT nota_id) AS notas
          FROM __vendas
          WHERE nota_emitida
            AND data_emissao BETWEEN ''2024-01-01'' AND ''2024-12-31''
          GROUP BY cliente_id
        )
        SELECT ROUND(COUNT_IF(notas >= 2) / NULLIF(COUNT(*), 0) * 100, 2) AS recorrencia_pct
        FROM notas_por_cliente
    '
    ),
    guia_clientes_ativos_2024 AS (
        QUESTION 'Quantos clientes compraram em 2024?'
        SQL '
        SELECT COUNT(DISTINCT cliente_id) AS clientes_ativos
        FROM __vendas
        WHERE nota_emitida
          AND data_emissao BETWEEN ''2024-01-01'' AND ''2024-12-31''
    '
    ),
    guia_receita_por_cliente_ativo_2024 AS (
        QUESTION 'Qual foi a receita líquida por cliente ativo em 2024?'
        SQL '
        SELECT
          ROUND(
            SUM(receita_liquida_item) / NULLIF(COUNT(DISTINCT IFF(nota_emitida, cliente_id, NULL)), 0),
            2
          ) AS receita_por_cliente_ativo
        FROM __vendas
        WHERE data_emissao BETWEEN ''2024-01-01'' AND ''2024-12-31''
    '
    ),
    guia_itens_por_nota_2024 AS (
        QUESTION 'Qual o número médio de itens por nota em 2024?'
        SQL '
        SELECT
          ROUND(SUM(quantidade_item) / NULLIF(COUNT(DISTINCT IFF(nota_emitida, nota_id, NULL)), 0), 2)
            AS itens_por_nota
        FROM __vendas
        WHERE data_emissao BETWEEN ''2024-01-01'' AND ''2024-12-31''
    '
    ),
    guia_preco_medio_praticado_2024 AS (
        QUESTION 'Qual o preço médio praticado por unidade em 2024?'
        SQL '
        SELECT ROUND(SUM(receita_bruta_item) / NULLIF(SUM(quantidade_item), 0), 2) AS preco_medio_praticado
        FROM __vendas
        WHERE data_emissao BETWEEN ''2024-01-01'' AND ''2024-12-31''
    '
    ),
    guia_desconto_medio_categoria_2024 AS (
        QUESTION 'Qual o desconto médio percentual por categoria em 2024?'
        SQL '
        SELECT
          p.categoria,
          ROUND(SUM(v.valor_desconto_item) / NULLIF(SUM(v.receita_bruta_item), 0) * 100, 2) AS desconto_medio_pct
        FROM __vendas AS v
        INNER JOIN __produtos AS p ON v.produto_id = p.produto_id
        WHERE v.data_emissao BETWEEN ''2024-01-01'' AND ''2024-12-31''
        GROUP BY p.categoria
        ORDER BY desconto_medio_pct DESC
    '
    ),
    guia_carga_tributaria_canal_2024 AS (
        QUESTION 'Qual a carga tributária percentual por canal de venda em 2024?'
        SQL '
        SELECT
          canal,
          ROUND(SUM(valor_impostos_item) / NULLIF(SUM(receita_bruta_item), 0) * 100, 2) AS carga_tributaria_pct
        FROM __vendas
        WHERE data_emissao BETWEEN ''2024-01-01'' AND ''2024-12-31''
        GROUP BY canal
        ORDER BY carga_tributaria_pct DESC
    '
    ),
    guia_markup_por_categoria_2024 AS (
        QUESTION 'Qual o markup por categoria em 2024?'
        SQL '
        SELECT
          p.categoria,
          ROUND(SUM(v.receita_liquida_item) / NULLIF(SUM(v.cmv_item), 0), 2) AS markup
        FROM __vendas AS v
        INNER JOIN __produtos AS p ON v.produto_id = p.produto_id
        WHERE v.data_emissao BETWEEN ''2024-01-01'' AND ''2024-12-31''
        GROUP BY p.categoria
        ORDER BY markup DESC
    '
    ),
    guia_participacao_canal_2024 AS (
        QUESTION 'Qual a participação de cada canal na receita líquida em 2024?'
        SQL '
        SELECT
          canal,
          ROUND(SUM(receita_liquida_item), 2) AS receita_liquida,
          ROUND(SUM(receita_liquida_item) / NULLIF(SUM(SUM(receita_liquida_item)) OVER (), 0) * 100, 2)
            AS participacao_pct
        FROM __vendas
        WHERE data_emissao BETWEEN ''2024-01-01'' AND ''2024-12-31''
        GROUP BY canal
        ORDER BY participacao_pct DESC
    '
    ),
    guia_crescimento_mensal_2024 AS (
        QUESTION 'Qual o crescimento da receita líquida de cada mês de 2024 contra o mês anterior?'
        SQL '
        WITH mensal AS (
          SELECT c.ano_mes, ROUND(SUM(v.receita_liquida_item), 2) AS receita_liquida
          FROM __vendas AS v
          INNER JOIN __calendario AS c ON v.data_emissao = c.data_calendario
          WHERE v.data_emissao BETWEEN ''2024-01-01'' AND ''2024-12-31''
          GROUP BY c.ano_mes
        )

        SELECT
          ano_mes,
          receita_liquida,
          ROUND((receita_liquida / NULLIF(LAG(receita_liquida) OVER (ORDER BY ano_mes), 0) - 1) * 100, 2)
            AS crescimento_mes_anterior_pct
        FROM mensal
        ORDER BY ano_mes
    '
    ),
    guia_crescimento_trimestre_ano_contra_ano AS (
        QUESTION 'Qual o crescimento da receita líquida de cada trimestre de 2025 contra o mesmo trimestre de 2024?'
        SQL '
        WITH trimestral AS (
          SELECT
            c.trimestre,
            ROUND(SUM(IFF(c.ano = 2024, v.receita_liquida_item, 0)), 2) AS receita_liquida_2024,
            ROUND(SUM(IFF(c.ano = 2025, v.receita_liquida_item, 0)), 2) AS receita_liquida_2025
          FROM __vendas AS v
          INNER JOIN __calendario AS c ON v.data_emissao = c.data_calendario
          WHERE v.data_emissao BETWEEN ''2024-01-01'' AND ''2025-12-31''
          GROUP BY c.trimestre
        )

        SELECT
          trimestre,
          receita_liquida_2024,
          receita_liquida_2025,
          ROUND((receita_liquida_2025 / NULLIF(receita_liquida_2024, 0) - 1) * 100, 2) AS crescimento_ano_contra_ano_pct
        FROM trimestral
        ORDER BY trimestre
    '
    ),
    guia_receita_acumulada_ano_2024 AS (
        QUESTION 'Qual a receita líquida acumulada no ano (YTD) por mês em 2024?'
        SQL '
        SELECT
          c.ano_mes,
          ROUND(SUM(v.receita_liquida_item), 2) AS receita_liquida,
          ROUND(SUM(SUM(v.receita_liquida_item)) OVER (PARTITION BY c.ano ORDER BY c.ano_mes), 2) AS receita_liquida_acumulada_ano
        FROM __vendas AS v
        INNER JOIN __calendario AS c ON v.data_emissao = c.data_calendario
        WHERE v.data_emissao BETWEEN ''2024-01-01'' AND ''2024-12-31''
        GROUP BY c.ano, c.ano_mes
        ORDER BY c.ano_mes
    '
    ),
    guia_curva_abc_produtos_2024 AS (
        QUESTION 'Qual a curva ABC dos produtos por receita líquida em 2024?'
        SQL '
        WITH por_produto AS (
          SELECT
            p.produto_id,
            p.nome_produto,
            SUM(v.receita_liquida_item) AS receita_liquida
          FROM __vendas AS v
          INNER JOIN __produtos AS p ON v.produto_id = p.produto_id
          WHERE v.data_emissao BETWEEN ''2024-01-01'' AND ''2024-12-31''
          GROUP BY p.produto_id, p.nome_produto
        ),
        acumulado AS (
          SELECT
            produto_id,
            nome_produto,
            receita_liquida,
            SUM(receita_liquida) OVER (ORDER BY receita_liquida DESC, produto_id) AS receita_acumulada,
            SUM(receita_liquida) OVER () AS receita_total
          FROM por_produto
        )
        SELECT
          nome_produto,
          ROUND(receita_liquida, 2) AS receita_liquida,
          ROUND(receita_acumulada / NULLIF(receita_total, 0) * 100, 2) AS participacao_acumulada_pct,
          CASE
            WHEN (receita_acumulada - receita_liquida) / NULLIF(receita_total, 0) < 0.80 THEN ''A''
            WHEN (receita_acumulada - receita_liquida) / NULLIF(receita_total, 0) < 0.95 THEN ''B''
            ELSE ''C''
          END AS classe_abc
        FROM acumulado
        ORDER BY receita_liquida DESC, produto_id
    '
    ),
    guia_concentracao_top10_clientes_2024 AS (
        QUESTION 'Qual a concentração de receita: quanto da receita líquida de 2024 vem dos 10% maiores clientes?'
        SQL '
        WITH por_cliente AS (
          SELECT
            cliente_id,
            SUM(receita_liquida_item) AS receita_liquida
          FROM __vendas
          WHERE data_emissao BETWEEN ''2024-01-01'' AND ''2024-12-31''
          GROUP BY cliente_id
          HAVING SUM(receita_liquida_item) > 0
        ),
        ranqueado AS (
          SELECT
            receita_liquida,
            ROW_NUMBER() OVER (ORDER BY receita_liquida DESC, cliente_id) AS posicao,
            COUNT(*) OVER () AS total_clientes
          FROM por_cliente
        )
        SELECT
          MAX(total_clientes) AS clientes_ativos,
          COUNT_IF(posicao <= CEIL(total_clientes * 0.10)) AS clientes_no_topo,
          ROUND(SUM(IFF(posicao <= CEIL(total_clientes * 0.10), receita_liquida, 0)), 2) AS receita_liquida_topo,
          ROUND(SUM(IFF(posicao <= CEIL(total_clientes * 0.10), receita_liquida, 0)) / NULLIF(SUM(receita_liquida), 0) * 100, 2) AS participacao_topo_pct
        FROM ranqueado
    '
    ),
    guia_receita_dia_util_fim_de_semana_2024 AS (
        QUESTION 'Qual a receita líquida de dias úteis e de fim de semana em 2024?'
        SQL '
        SELECT
          c.fim_de_semana,
          ROUND(SUM(v.receita_liquida_item), 2) AS receita_liquida
        FROM __vendas AS v
        INNER JOIN __calendario AS c ON v.data_emissao = c.data_calendario
        WHERE v.data_emissao BETWEEN ''2024-01-01'' AND ''2024-12-31''
        GROUP BY c.fim_de_semana
        ORDER BY c.fim_de_semana
    '
    ),
    guia_receita_por_semana_jan_2024 AS (
        QUESTION 'Qual a receita líquida por semana do ano em janeiro de 2024?'
        SQL '
        SELECT
          c.ano_semana,
          ROUND(SUM(v.receita_liquida_item), 2) AS receita_liquida
        FROM __vendas AS v
        INNER JOIN __calendario AS c ON v.data_emissao = c.data_calendario
        WHERE v.data_emissao BETWEEN ''2024-01-01'' AND ''2024-01-31''
        GROUP BY c.ano_semana
        ORDER BY c.ano_semana
    '
    ),
    aval_01_receita_liquida_2025 AS (
        QUESTION 'Qual foi a receita líquida em 2025?'
        SQL '
        SELECT ROUND(SUM(receita_liquida_item), 2) AS receita_liquida
        FROM __vendas
        WHERE data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
    '
    ),
    aval_02_receita_bruta_2025 AS (
        QUESTION 'Qual foi a receita bruta em 2025?'
        SQL '
        SELECT ROUND(SUM(receita_bruta_item), 2) AS receita_bruta
        FROM __vendas
        WHERE data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
    '
    ),
    aval_03_margem_bruta_2025 AS (
        QUESTION 'Qual foi a margem bruta em 2025?'
        SQL '
        SELECT ROUND(SUM(margem_bruta_item), 2) AS margem_bruta
        FROM __vendas
        WHERE data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
    '
    ),
    aval_04_notas_emitidas_2025 AS (
        QUESTION 'Quantas notas fiscais foram emitidas em 2025?'
        SQL '
        SELECT COUNT(DISTINCT IFF(nota_emitida, nota_id, NULL)) AS notas_emitidas
        FROM __vendas
        WHERE data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
    '
    ),
    aval_05_ticket_medio_2025 AS (
        QUESTION 'Qual foi o ticket médio em 2025?'
        SQL '
        SELECT
          ROUND(SUM(receita_liquida_item) / NULLIF(COUNT(DISTINCT IFF(nota_emitida, nota_id, NULL)), 0), 2)
            AS ticket_medio
        FROM __vendas
        WHERE data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
    '
    ),
    aval_06_receita_dezembro_2025 AS (
        QUESTION 'Qual foi a receita líquida em dezembro de 2025?'
        SQL '
        SELECT ROUND(SUM(receita_liquida_item), 2) AS receita_liquida
        FROM __vendas
        WHERE data_emissao BETWEEN ''2025-12-01'' AND ''2025-12-31''
    '
    ),
    aval_07_faturamento_liquido_2025 AS (
        QUESTION 'Qual foi o faturamento líquido em 2025?'
        SQL '
        SELECT ROUND(SUM(receita_liquida_item), 2) AS receita_liquida
        FROM __vendas
        WHERE data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
    '
    ),
    aval_08_vendemos_sp_ultimo_trimestre AS (
        QUESTION 'Quanto vendemos em SP no último trimestre?'
        SQL '
        SELECT ROUND(SUM(receita_liquida_item), 2) AS receita_liquida
        FROM __vendas
        WHERE uf_destino = ''SP''
          AND data_emissao BETWEEN ''2025-10-01'' AND ''2025-12-31''
    '
    ),
    aval_09_faturamento_rio_2025 AS (
        QUESTION 'Qual o faturamento do estado do Rio de Janeiro em 2025?'
        SQL '
        SELECT ROUND(SUM(receita_liquida_item), 2) AS receita_liquida
        FROM __vendas
        WHERE uf_destino = ''RJ''
          AND data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
    '
    ),
    aval_10_venda_liquida_marketplace_2025 AS (
        QUESTION 'Qual foi a venda líquida no marketplace em 2025?'
        SQL '
        SELECT ROUND(SUM(receita_liquida_item), 2) AS receita_liquida
        FROM __vendas
        WHERE canal = ''Marketplace''
          AND data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
    '
    ),
    aval_11_lucro_bruto_por_canal_2025 AS (
        QUESTION 'Qual foi o lucro bruto por canal em 2025?'
        SQL '
        SELECT canal, ROUND(SUM(margem_bruta_item), 2) AS margem_bruta
        FROM __vendas
        WHERE data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
        GROUP BY canal
        ORDER BY margem_bruta DESC
    '
    ),
    aval_12_pedidos_ecommerce_2025 AS (
        QUESTION 'Quantos pedidos tivemos no e-commerce em 2025?'
        SQL '
        SELECT COUNT(DISTINCT IFF(nota_emitida, nota_id, NULL)) AS notas_emitidas
        FROM __vendas
        WHERE canal = ''E-commerce''
          AND data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
    '
    ),
    aval_13_receita_novembro_2025 AS (
        QUESTION 'Qual foi a receita em novembro de 2025?'
        SQL '
        SELECT ROUND(SUM(receita_liquida_item), 2) AS receita_liquida
        FROM __vendas
        WHERE data_emissao BETWEEN ''2025-11-01'' AND ''2025-11-30''
    '
    ),
    aval_14_bruta_vs_liquida_2025 AS (
        QUESTION 'Qual a diferença entre a receita bruta e a receita líquida em 2025?'
        SQL '
        SELECT
          ROUND(SUM(receita_bruta_item), 2) AS receita_bruta,
          ROUND(SUM(receita_liquida_item), 2) AS receita_liquida,
          ROUND(SUM(receita_bruta_item) - SUM(receita_liquida_item), 2) AS diferenca
        FROM __vendas
        WHERE data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
    '
    ),
    aval_15_valor_cancelado_2025 AS (
        QUESTION 'Quanto deixamos de faturar com notas canceladas em 2025?'
        SQL '
        SELECT ROUND(SUM(valor_cancelado_item), 2) AS valor_cancelado
        FROM __vendas
        WHERE data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
    '
    ),
    aval_16_devolucoes_2025 AS (
        QUESTION 'Qual foi o valor total de devoluções em 2025?'
        SQL '
        SELECT ROUND(SUM(valor_devolucao_item), 2) AS devolucoes
        FROM __vendas
        WHERE data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
    '
    ),
    aval_17_icms_2025 AS (
        QUESTION 'Quanto pagamos de ICMS em 2025?'
        SQL '
        SELECT ROUND(SUM(valor_icms_item), 2) AS icms
        FROM __vendas
        WHERE data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
    '
    ),
    aval_18_notas_canceladas_2025 AS (
        QUESTION 'Quantas notas foram canceladas em 2025?'
        SQL '
        SELECT COUNT(DISTINCT IFF(NOT nota_emitida, nota_id, NULL)) AS notas_canceladas
        FROM __vendas
        WHERE data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
    '
    ),
    aval_19_descontos_2025 AS (
        QUESTION 'Qual foi o total de descontos concedidos em 2025?'
        SQL '
        SELECT ROUND(SUM(valor_desconto_item), 2) AS descontos
        FROM __vendas
        WHERE data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
    '
    ),
    aval_26_taxa_cancelamento_2025 AS (
        QUESTION 'Qual foi a taxa de cancelamento, em valor, em 2025?'
        SQL '
        SELECT
          ROUND(SUM(valor_cancelado_item) / NULLIF(SUM(receita_bruta_item) + SUM(valor_cancelado_item), 0) * 100, 2)
            AS taxa_cancelamento_pct
        FROM __vendas
        WHERE data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
    '
    ),
    aval_20_top5_categorias_margem_nordeste_2025 AS (
        QUESTION 'Quais as top 5 categorias por margem no Nordeste em 2025?'
        SQL '
        SELECT p.categoria, ROUND(SUM(v.margem_bruta_item), 2) AS margem_bruta
        FROM __vendas AS v
        INNER JOIN __produtos AS p ON v.produto_id = p.produto_id
        INNER JOIN __ufs AS u ON v.uf_destino = u.uf
        WHERE u.regiao = ''Nordeste''
          AND v.data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
        GROUP BY p.categoria
        ORDER BY margem_bruta DESC
        LIMIT 5
    '
    ),
    aval_21_top5_estados_2025 AS (
        QUESTION 'Quais os 5 estados com maior receita líquida em 2025?'
        SQL '
        SELECT uf_destino, ROUND(SUM(receita_liquida_item), 2) AS receita_liquida
        FROM __vendas
        WHERE data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
        GROUP BY uf_destino
        ORDER BY receita_liquida DESC
        LIMIT 5
    '
    ),
    aval_22_crescimento_2025_vs_2024 AS (
        QUESTION 'Quanto a receita líquida cresceu de 2024 para 2025, em percentual?'
        SQL '
        SELECT
          ROUND(SUM(IFF(YEAR(data_emissao) = 2024, receita_liquida_item, 0)), 2) AS receita_liquida_2024,
          ROUND(SUM(IFF(YEAR(data_emissao) = 2025, receita_liquida_item, 0)), 2) AS receita_liquida_2025,
          ROUND(
            (SUM(IFF(YEAR(data_emissao) = 2025, receita_liquida_item, 0))
              / NULLIF(SUM(IFF(YEAR(data_emissao) = 2024, receita_liquida_item, 0)), 0) - 1) * 100,
            2
          ) AS crescimento_pct
        FROM __vendas
        WHERE data_emissao BETWEEN ''2024-01-01'' AND ''2025-12-31''
    '
    ),
    aval_23_canal_maior_devolucao_2025 AS (
        QUESTION 'Qual canal teve a maior taxa de devolução em 2025?'
        SQL '
        SELECT
          canal,
          ROUND(SUM(valor_devolucao_item) / NULLIF(SUM(receita_bruta_item), 0) * 100, 2) AS taxa_devolucao_pct
        FROM __vendas
        WHERE data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
        GROUP BY canal
        ORDER BY taxa_devolucao_pct DESC
        LIMIT 1
    '
    ),
    aval_24_melhor_mes_2025 AS (
        QUESTION 'Qual mês de 2025 teve a maior receita líquida?'
        SQL '
        SELECT c.nome_mes, ROUND(SUM(v.receita_liquida_item), 2) AS receita_liquida
        FROM __vendas AS v
        INNER JOIN __calendario AS c ON v.data_emissao = c.data_calendario
        WHERE c.ano = 2025
        GROUP BY c.nome_mes
        ORDER BY receita_liquida DESC
        LIMIT 1
    '
    ),
    aval_25_pf_vs_pj_trimestre_2025 AS (
        QUESTION 'Compare a receita líquida de pessoa física e pessoa jurídica por trimestre em 2025.'
        SQL '
        SELECT c.trimestre, cl.tipo_pessoa, ROUND(SUM(v.receita_liquida_item), 2) AS receita_liquida
        FROM __vendas AS v
        INNER JOIN __calendario AS c ON v.data_emissao = c.data_calendario
        INNER JOIN __clientes AS cl ON v.cliente_id = cl.cliente_id
        WHERE c.ano = 2025
        GROUP BY c.trimestre, cl.tipo_pessoa
        ORDER BY c.trimestre, cl.tipo_pessoa
    '
    ),
    aval_27_recorrencia_clientes_2025 AS (
        QUESTION 'Qual foi a taxa de recorrência de clientes em 2025?'
        SQL '
        WITH notas_por_cliente AS (
          SELECT cliente_id, COUNT(DISTINCT nota_id) AS notas
          FROM __vendas
          WHERE nota_emitida
            AND data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
          GROUP BY cliente_id
        )
        SELECT ROUND(COUNT_IF(notas >= 2) / NULLIF(COUNT(*), 0) * 100, 2) AS recorrencia_pct
        FROM notas_por_cliente
    '
    ),
    aval_28_clientes_ativos_2025 AS (
        QUESTION 'Quantos clientes ativos tivemos em 2025?'
        SQL '
        SELECT COUNT(DISTINCT cliente_id) AS clientes_ativos
        FROM __vendas
        WHERE nota_emitida
          AND data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
    '
    ),
    aval_29_receita_por_cliente_ativo_2025 AS (
        QUESTION 'Quanto cada cliente ativo gerou de receita em média em 2025?'
        SQL '
        SELECT
          ROUND(
            SUM(receita_liquida_item) / NULLIF(COUNT(DISTINCT IFF(nota_emitida, cliente_id, NULL)), 0),
            2
          ) AS receita_por_cliente_ativo
        FROM __vendas
        WHERE data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
    '
    ),
    aval_30_pecas_por_pedido_2025 AS (
        QUESTION 'Em média, quantas peças cada pedido teve em 2025?'
        SQL '
        SELECT
          ROUND(SUM(quantidade_item) / NULLIF(COUNT(DISTINCT IFF(nota_emitida, nota_id, NULL)), 0), 2)
            AS itens_por_nota
        FROM __vendas
        WHERE data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
    '
    ),
    aval_31_preco_medio_2025 AS (
        QUESTION 'Qual foi o preço médio por unidade vendida em 2025?'
        SQL '
        SELECT ROUND(SUM(receita_bruta_item) / NULLIF(SUM(quantidade_item), 0), 2) AS preco_medio_praticado
        FROM __vendas
        WHERE data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
    '
    ),
    aval_32_desconto_medio_2025 AS (
        QUESTION 'Qual foi o desconto médio em percentual em 2025?'
        SQL '
        SELECT
          ROUND(SUM(valor_desconto_item) / NULLIF(SUM(receita_bruta_item), 0) * 100, 2) AS desconto_medio_pct
        FROM __vendas
        WHERE data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
    '
    ),
    aval_33_carga_tributaria_2025 AS (
        QUESTION 'Qual foi a carga tributária percentual em 2025?'
        SQL '
        SELECT
          ROUND(SUM(valor_impostos_item) / NULLIF(SUM(receita_bruta_item), 0) * 100, 2) AS carga_tributaria_pct
        FROM __vendas
        WHERE data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
    '
    ),
    aval_34_markup_2025 AS (
        QUESTION 'Qual foi o markup da loja em 2025?'
        SQL '
        SELECT ROUND(SUM(receita_liquida_item) / NULLIF(SUM(cmv_item), 0), 2) AS markup
        FROM __vendas
        WHERE data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
    '
    ),
    aval_35_participacao_categoria_2025 AS (
        QUESTION 'Qual a participação percentual de cada categoria de produto na receita líquida de 2025?'
        SQL '
        SELECT
          p.categoria,
          ROUND(SUM(v.receita_liquida_item) / NULLIF(SUM(SUM(v.receita_liquida_item)) OVER (), 0) * 100, 2)
            AS participacao_pct
        FROM __vendas AS v
        INNER JOIN __produtos AS p ON v.produto_id = p.produto_id
        WHERE v.data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
        GROUP BY p.categoria
        ORDER BY participacao_pct DESC
    '
    ),
    aval_36_curva_abc_categorias_2025 AS (
        QUESTION 'Quais categorias estão na classe A da curva ABC de receita líquida em 2025?'
        SQL '
        WITH por_categoria AS (
          SELECT
            p.categoria,
            SUM(v.receita_liquida_item) AS receita_liquida
          FROM __vendas AS v
          INNER JOIN __produtos AS p ON v.produto_id = p.produto_id
          WHERE v.data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
          GROUP BY p.categoria
        ),
        acumulado AS (
          SELECT
            categoria,
            receita_liquida,
            SUM(receita_liquida) OVER (ORDER BY receita_liquida DESC, categoria) AS receita_acumulada,
            SUM(receita_liquida) OVER () AS receita_total
          FROM por_categoria
        )
        SELECT
          categoria,
          ROUND(receita_liquida, 2) AS receita_liquida,
          ROUND(receita_acumulada / NULLIF(receita_total, 0) * 100, 2) AS participacao_acumulada_pct
        FROM acumulado
        WHERE (receita_acumulada - receita_liquida) / NULLIF(receita_total, 0) < 0.80
        ORDER BY receita_liquida DESC, categoria
    '
    ),
    aval_37_concentracao_top20_clientes_2025 AS (
        QUESTION 'Os 20% maiores clientes respondem por qual fatia da receita líquida de 2025?'
        SQL '
        WITH por_cliente AS (
          SELECT
            cliente_id,
            SUM(receita_liquida_item) AS receita_liquida
          FROM __vendas
          WHERE data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
          GROUP BY cliente_id
          HAVING SUM(receita_liquida_item) > 0
        ),
        ranqueado AS (
          SELECT
            receita_liquida,
            ROW_NUMBER() OVER (ORDER BY receita_liquida DESC, cliente_id) AS posicao,
            COUNT(*) OVER () AS total_clientes
          FROM por_cliente
        )
        SELECT
          MAX(total_clientes) AS clientes_ativos,
          COUNT_IF(posicao <= CEIL(total_clientes * 0.20)) AS clientes_no_topo,
          ROUND(SUM(IFF(posicao <= CEIL(total_clientes * 0.20), receita_liquida, 0)), 2) AS receita_liquida_topo,
          ROUND(SUM(IFF(posicao <= CEIL(total_clientes * 0.20), receita_liquida, 0)) / NULLIF(SUM(receita_liquida), 0) * 100, 2) AS participacao_topo_pct
        FROM ranqueado
    '
    ),
    aval_38_receita_fim_de_semana_pct_2025 AS (
        QUESTION 'Qual percentual da receita líquida de 2025 foi vendido em sábados e domingos?'
        SQL '
        SELECT
          ROUND(SUM(IFF(c.fim_de_semana, v.receita_liquida_item, 0)) / NULLIF(SUM(v.receita_liquida_item), 0) * 100, 2) AS receita_fim_de_semana_pct
        FROM __vendas AS v
        INNER JOIN __calendario AS c ON v.data_emissao = c.data_calendario
        WHERE v.data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
    '
    ),
    aval_39_semana_maior_receita_2025 AS (
        QUESTION 'Qual foi a semana do ano com maior receita líquida em 2025? Considere só os dias de 2025.'
        SQL '
        SELECT
          c.ano_semana,
          ROUND(SUM(v.receita_liquida_item), 2) AS receita_liquida
        FROM __vendas AS v
        INNER JOIN __calendario AS c ON v.data_emissao = c.data_calendario
        WHERE v.data_emissao BETWEEN ''2025-01-01'' AND ''2025-12-31''
        GROUP BY c.ano_semana
        ORDER BY receita_liquida DESC, c.ano_semana
        LIMIT 1
    '
    )
)
-- <<< VERIFIED QUERIES <<<
;
-- noqa: enable=all

-- =============================================================================
-- Conferência
-- =============================================================================
DESCRIBE SEMANTIC VIEW SVBR_DEMO.SEMANTIC.VENDAS_BR; -- noqa: PRS

-- A Semantic View já responde em SQL, sem LLM nenhum. Os números aqui são os
-- mesmos que o Cortex Analyst tem que devolver.
SELECT *
FROM SEMANTIC_VIEW( -- noqa: PRS
    SVBR_DEMO.SEMANTIC.VENDAS_BR
    DIMENSIONS calendario.ano
    METRICS vendas.receita_bruta, vendas.deducoes, vendas.receita_liquida, vendas.margem_bruta, vendas.ticket_medio
)
ORDER BY ano;
