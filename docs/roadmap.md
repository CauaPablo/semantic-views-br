# Roadmap

Backlog de features, uma por PR. Até 31/01/2027 uma rotina diária pega o próximo item livre,
implementa num branch `feature/NN-slug` e abre o PR. O autor revisa e faz o merge.

Regras para cada item:

- Sem conta Snowflake no CI: tudo precisa passar em `sqlfluff lint sql/` e em
  `python3 eval/gerar_sql.py` (idempotente). O que não der pra confirmar sem rodar vira
  `-- TODO(verificar): ...` e vai no corpo do PR.
- Sintaxe Snowflake só com a URL de docs.snowflake.com citada no topo do arquivo.
- Dados sintéticos, alíquotas ilustrativas, nenhum nome real.
- Métrica nova sempre com uma pergunta de guia e uma de avaliação em `eval/perguntas.yaml`.
  Pergunta de avaliação nova muda o total (25 → 26...): atualizar README, `RESULTADOS.md` e CLAUDE.md.
- Mudança no gerador de dados (`01`) muda o gabarito de todo mundo: só nos itens que dizem isso.

Um item está **pego** se existe o branch remoto `feature/NN-*`. Quando o PR é mergeado, o próprio
PR já marca o item com `[x]`.

## Métricas novas (sem mudar o gerador)

- [ ] 01 Taxa de cancelamento % (valor cancelado ÷ (bruta + cancelado))
- [ ] 02 Recorrência de cliente: % de clientes com 2+ notas emitidas no período
- [ ] 03 Clientes ativos (nº de clientes distintos com nota emitida)
- [ ] 04 Receita líquida por cliente ativo
- [ ] 05 Itens por nota (quantidade vendida ÷ notas emitidas)
- [ ] 06 Preço médio praticado (receita bruta ÷ quantidade vendida)
- [ ] 07 Desconto médio % (descontos ÷ receita bruta)
- [ ] 08 Carga tributária % (impostos sobre venda ÷ receita bruta)
- [ ] 09 Markup (receita líquida ÷ CMV)
- [x] 10 Participação % da receita líquida (share por canal, UF, categoria), com VQ de exemplo
- [ ] 11 Crescimento mês contra mês e ano contra ano como verified queries de guia
- [ ] 12 Receita líquida acumulada no ano (YTD) como verified query de guia
- [ ] 13 Curva ABC de produtos (verified query: classe A/B/C por receita líquida acumulada)
- [ ] 14 Concentração de receita: % da receita nos top 10% clientes

## Dimensões e semântica

- [ ] 15 Dimensão semana do ano e flag de fim de semana no calendário
- [ ] 16 Faixa de preço do produto como dimensão (baixa/média/alta)
- [ ] 17 Faixa de ticket da nota como dimensão
- [ ] 18 Mais sinônimos regionais em português para métricas e dimensões (revisão completa)
- [ ] 19 Datas comemorativas (Black Friday, Natal, Dia das Mães) como dimensão do calendário
- [ ] 20 Revisão das instruções `AI_SQL_GENERATION`: formato de moeda e de percentual

## Avaliação

- [ ] 21 +5 perguntas de avaliação do tipo armadilha (bruta vs líquida, cancelada, devolução)
- [ ] 22 +5 perguntas de avaliação com sinônimos regionais
- [ ] 23 Consulta no `05` que compara duas rodadas (acurácia por tipo, antes × depois)
- [ ] 24 Script `eval/checar_perguntas.py`: valida ids únicos, tipos válidos, datas absolutas
- [ ] 25 Rodar `eval/checar_perguntas.py` e o gerador no CI (checa se o `03`/`04` estão em dia)

## Dados sintéticos (muda o gabarito)

- [ ] 26 Lojas físicas com UF e área em m² + métrica receita por m²
- [ ] 27 Condição de pagamento, vencimento e baixas + métrica inadimplência
- [ ] 28 Frete na nota + métrica frete % da receita
- [ ] 29 Metas mensais por canal + métrica atingimento de meta %

## Agente e consumo

- [ ] 30 Segunda ferramenta no agente: busca em texto nas regras de negócio (Cortex Search), se GA ou public preview
- [ ] 31 Perguntas de exemplo do agente cobrindo cada tipo de avaliação
- [ ] 32 Exemplo de chamada à API REST do Cortex Analyst em Python (`exemplos/analyst_api.py`)
- [ ] 33 Exemplo de Streamlit in Snowflake que pergunta à Semantic View
- [ ] 34 Consultas `SEMANTIC_VIEW()` prontas para dashboards em `exemplos/`

## Operação e qualidade

- [ ] 35 Data metric functions na GOLD (nulos, duplicidade de item_id) com doc citada
- [ ] 36 Tags e comentários de governança nos objetos (`TAG` de domínio "vendas")
- [ ] 37 Consulta de custo do kit (créditos do warehouse e do Cortex) em `sql/98_custo.sql`
- [ ] 38 Pre-commit com SQLFluff e o gerador
- [ ] 39 Glossário PT-EN das métricas em `docs/glossario.md`
- [ ] 40 Tradução completa do README para inglês em `README.en.md`

Quando o backlog acabar, a rotina propõe o item 41 em diante seguindo o mesmo formato.
