# CLAUDE.md — semantic-views-br

Contexto para futuras sessões do Claude Code neste repositório.

## O que é

Kit open source (Apache 2.0) de Snowflake Semantic Views para métricas de vendas brasileiras.
Dados 100% sintéticos, gerados por SQL. Alvo: alguém clona e roda `sql/00` → `sql/06` numa conta
trial em ~15 minutos, e faz perguntas em português no Cortex Analyst, num Cortex Agent ou no
Snowflake CoWork, recebendo a receita líquida certa.

Autor: Cauã Pablo (GitHub `CauaPablo`). O repo é público e faz parte da renovação do programa
Snowflake Data Superhero: precisa mostrar domínio técnico real e ser fácil de rodar.

## Regras que não se quebram

1. **Nada de dado real.** Nenhum nome de cliente, empresa ou projeto real em código, dados,
   comentários ou commits. A empresa fictícia é a "Loja Exemplo".
2. **Só recursos GA ou public preview.** Se estiver em preview, o README diz.
3. **Não inventar sintaxe Snowflake.** Antes de escrever DDL ou chamada de função, conferir em
   docs.snowflake.com e citar a URL num comentário no topo do arquivo SQL. Sem confirmação:
   `-- TODO(verificar): ...` e avisar no resumo da fase.
4. **Alíquotas são ilustrativas.** ICMS por UF, PIS e COFINS simplificados. Todo lugar que usa
   alíquota repete: "valores ilustrativos, não use como referência fiscal".
5. **Custo baixo.** Warehouse X-SMALL, `AUTO_SUSPEND = 60`, tudo dentro do database `SVBR_DEMO`.
   `sql/99_cleanup.sql` derruba tudo.
6. **Nunca rodar nada na conta Snowflake do autor.** O repo no GitHub é privado até o autor decidir
   abrir. Push para ele foi autorizado (02/12/2026); mudanças novas entram por PR, uma feature por PR.

## Estrutura

- `sql/` — scripts numerados, rodados em ordem numa Workspace do Snowsight.
  - `00_setup` role, warehouse, database `SVBR_DEMO`, schemas `RAW/SILVER/GOLD/SEMANTIC/EVAL`
  - `01_dados_sinteticos` gerador com `GENERATOR()` e seed fixa
  - `02_pipeline` Dynamic Tables RAW → SILVER → GOLD
  - `03_semantic_view` `SVBR_DEMO.SEMANTIC.VENDAS_BR`
  - `04_verified_queries` verified queries (ou dentro do 03, conforme a doc)
  - `05_avaliacao` avaliação do Cortex Analyst
  - `06_agente` Cortex Agent
  - `99_cleanup`
- `eval/` — 26 perguntas com SQL esperado, config da avaliação, `RESULTADOS.md` (só números reais).
- `docs/` — arquitetura, regras de negócio, roteiros de vídeo, `assets/` (GIFs e thumbnails).

## Regras de negócio (camada GOLD)

- Receita bruta = Σ quantidade × preço unitário praticado, só notas `emitida`.
- Deduções = impostos sobre venda (ICMS pela UF de destino, PIS, COFINS) + devoluções + descontos.
- Receita líquida = receita bruta − deduções.
- Margem bruta = receita líquida − CMV.
- Ticket médio = receita líquida ÷ nº de notas emitidas.
- "Receita", "faturamento" e "venda" sem qualificador = receita líquida.
- Sem período informado = últimos 12 meses **com dados** (a base vai de 2024-01-01 a 2025-12-31 e
  não anda com o relógio).
- Impostos: base = bruta − descontos − devoluções; ICMS pela UF de destino + PIS 1,65% + COFINS 7,6%,
  arredondados por item. Devolução conta na data da venda original. Notas canceladas ficam na GOLD
  com medidas zeradas e o valor em `VALOR_CANCELADO`.

## Decisões de implementação

- Sorteios determinísticos via `MD5_NUMBER_LOWER64(semente|campo|id)` (UDFs `RAW.SORTEIO` e
  `RAW.SORTEIO_INTEIRO`). Não usar `RANDOM(seed)`: a doc diz que ele não repete valores entre
  execuções. Pesos de sorteio são inteiros para não depender da ordem de soma em ponto flutuante.
- `GENERATOR(ROWCOUNT => ...)` só aceita constante: gera um teto fixo e filtra pela variável.
- Change tracking ligado explicitamente nas tabelas RAW (`ALTER TABLE ... SET CHANGE_TRACKING`).
- Dynamic Tables: SILVER com `TARGET_LAG = DOWNSTREAM`, GOLD com `'1 day'`, `REFRESH_MODE = AUTO`.
- Coluna de data do calendário é `DATA_CALENDARIO` (`data` é palavra reservada para o SQLFluff).

## Verified queries × avaliação

- No Cortex Analyst, o conjunto de avaliação **são as próprias VQs da Semantic View**. Todas as 39
  ficam na cláusula `AI_VERIFIED_QUERIES` do `03`; o `eval/analyst_evaluation_config.yaml` seleciona as
  26 de avaliação pelo texto da pergunta, e a Snowflake tira essas da view durante a rodada. As 13 de
  guia continuam guiando. Uma VQ guia **ou** serve de gabarito, nunca as duas na mesma rodada.
- Fonte única: `eval/perguntas.yaml`. Depois de editar, rode `python3 eval/gerar_sql.py` (precisa de
  `pyyaml` e `sqlfluff`): ele reescreve o bloco entre marcadores do `03`, o `04` inteiro (gabarito
  físico, já formatado pelo SQLFluff) e a lista de perguntas do config de avaliação.
- SQL das VQs usa nomes lógicos: tabelas `__vendas`, `__clientes`, `__produtos`, `__ufs`,
  `__calendario`; fatos `*_item`; datas absolutas (a doc recomenda).
- Nomes: GOLD usa `vl_`/`qt_` nas medidas; a Semantic View usa nomes de negócio. Não criar expressão
  semântica com o mesmo nome de uma coluna física que outra expressão usa (a referência resolve para
  a expressão semântica).
- `03` e `06` têm `-- noqa: disable=all` / `enable=all` em volta do CREATE SEMANTIC VIEW e do CREATE
  AGENT (SQLFluff não parseia).
- Avaliação: o `05` lê os resultados com `SNOWFLAKE.LOCAL.GET_ANALYST_AI_EVALUATION_DATA` e cruza com
  `SVBR_DEMO.EVAL.PERGUNTAS` (gerada) para dar acurácia por tipo. `RESULTADOS.md` só leva número real.
- Agente: `SVBR_DEMO.SEMANTIC.AGENTE_VENDAS_BR`. CoWork usa o objeto
  `SNOWFLAKE_INTELLIGENCE_OBJECT_DEFAULT` (`ALTER SNOWFLAKE INTELLIGENCE ... ADD AGENT`); o schema
  `SNOWFLAKE_INTELLIGENCE.AGENTS` está depreciado.

## Lint

```bash
pip install "sqlfluff==4.5.0"
sqlfluff lint sql/
```

Config em `.sqlfluff` (dialeto `snowflake`, templater `raw`, palavras-chave em maiúsculas).
CP02 está desligada: objetos em MAIÚSCULAS, colunas em minúsculas. Sintaxe válida que o parser do
SQLFluff ainda não conhece leva `-- noqa: PRS` na linha (ex.: `GRANT USE AI FUNCTIONS`, `SHOW DYNAMIC TABLES`).
O CI (`.github/workflows/lint.yml`) roda o mesmo comando, sem credenciais Snowflake.

## Marcadores no README

Espaços reservados de mídia usam comentários HTML fáceis de achar:
`<!-- VIDEO_... -->` e `<!-- GIF_... -->`. Não remover sem colocar a mídia no lugar.

## Tom

Português direto, informal, de quem já pôs isso em produção. Sem linguagem de marketing.
README em PT-BR com seção "English" no fim.
