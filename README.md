# semantic-views-br

Kit de Snowflake Semantic Views para métricas de vendas brasileiras: a receita líquida certa, perguntada em português, no Cortex Analyst, num Cortex Agent ou no Snowflake CoWork.

[![Licença: Apache 2.0](https://img.shields.io/badge/licen%C3%A7a-Apache%202.0-blue.svg)](LICENSE)
[![lint](https://github.com/CauaPablo/semantic-views-br/actions/workflows/lint.yml/badge.svg)](https://github.com/CauaPablo/semantic-views-br/actions/workflows/lint.yml)

## Demo em 60 segundos

<!-- VIDEO_DEMO: substituir pelo mp4 arrastado no editor do GitHub -->
![Pergunta em português no agente: "faturamento líquido" vira a métrica receita_liquida, com o SQL e a resposta](docs/assets/demo-cowork.svg)

## O problema

Pergunta "qual foi o faturamento de 2025?" para três pessoas da empresa e você recebe três números. Um somou quantidade × preço, outro tirou as notas canceladas, o terceiro descontou imposto e devolução. Um LLM fazendo text-to-SQL direto nas tabelas é a quarta pessoa: ele não sabe que, no Brasil, receita líquida passa por ICMS, PIS, COFINS, devoluções e descontos, nem que "faturamento", "receita" e "venda" costumam querer dizer a mesma coisa. O kit define a métrica uma vez, numa Semantic View, ensina os sinônimos em português e mede quantas perguntas o Cortex Analyst acerta.

## O que tem no kit

- Dados sintéticos de um varejo fictício (a "Loja Exemplo"), gerados por SQL com semente fixa: todo mundo obtém os mesmos números
- Pipeline com Dynamic Tables: RAW → SILVER → GOLD, com a regra de receita líquida na GOLD
- Semantic View `SVBR_DEMO.SEMANTIC.VENDAS_BR` com 27 métricas, sinônimos em português, instruções personalizadas e 68 verified queries
- 39 perguntas de avaliação com gabarito (diretas, sinônimos, armadilhas de regra de negócio e rankings) e o script que mede a acurácia
- Um Cortex Agent pronto para o Snowflake CoWork
- Lint de SQL (SQLFluff, dialeto `snowflake`) no CI

## Arquitetura

```mermaid
flowchart LR
    subgraph RAW["RAW · tabelas"]
        R1[NOTAS_FISCAIS]
        R2[ITENS_NOTA]
        R3[DEVOLUCOES]
        R4[CLIENTES · PRODUTOS · UFS · CALENDARIO]
    end
    subgraph SILVER["SILVER · Dynamic Tables"]
        S1[NOTAS]
        S2[ITENS_ENRIQUECIDOS]
    end
    subgraph GOLD["GOLD · Dynamic Tables"]
        G1[FATO_VENDAS<br/>bruta · deduções · líquida · margem]
        G2[DIM_CLIENTE · DIM_PRODUTO<br/>DIM_UF · DIM_CALENDARIO]
    end
    SV[[Semantic View<br/>VENDAS_BR]]
    RAW --> SILVER --> GOLD --> SV
    SV --> CA[Cortex Analyst]
    SV --> AG[Cortex Agent<br/>AGENTE_VENDAS_BR]
    AG --> CW[Snowflake CoWork]
    SV -. verified queries .-> EV[Avaliação<br/>05_avaliacao.sql]
```

Detalhes, decisões e o porquê de cada camada em [docs/arquitetura.md](docs/arquitetura.md).

<!-- VIDEO_POR_DENTRO: substituir pelo mp4 "Por dentro da Semantic View" arrastado no editor do GitHub -->
<!-- GIF_SEMANTIC_VIEW: substituir por docs/assets/semantic-view-metrica.gif -->

## Quickstart em 15 minutos

<!-- VIDEO_QUICKSTART: substituir pelo mp4 arrastado no editor do GitHub -->
![Os scripts 00 a 06 rodados em ordem numa Workspace do Snowsight](docs/assets/demo-quickstart.svg)

### Pré-requisitos

- Uma conta Snowflake. **Use uma conta trial**: o Cortex consome créditos e o kit cria uma role, um warehouse e um database.
- Acesso a `ACCOUNTADMIN` para rodar o `00_setup.sql`. Ele cria a role `SVBR_ROLE` e concede só o que o kit precisa:
  - `USAGE` e `OPERATE` no warehouse `SVBR_WH`
  - `CREATE DATABASE` na conta (a role vira dona de tudo que cria)
  - `USE AI FUNCTIONS` e a database role `SNOWFLAKE.CORTEX_USER`
  - `EXECUTE TASK` na conta (a avaliação roda em tasks)
- Cortex disponível na região da conta. Se não estiver, habilite a inferência cross-region (linha comentada no `00_setup.sql`, só `ACCOUNTADMIN`).

### Passo a passo

1. Clone o repo.
   ```bash
   git clone https://github.com/CauaPablo/semantic-views-br.git
   ```
2. No Snowsight, abra uma Workspace e traga os arquivos de `sql/` (importando os arquivos ou criando a Workspace a partir do repositório Git).
3. Rode cada arquivo inteiro, em ordem:

| Arquivo | O que faz | Tempo aprox. |
|---|---|---|
| `00_setup.sql` | role, warehouse X-SMALL, database `SVBR_DEMO`, schemas | segundos |
| `01_dados_sinteticos.sql` | gera ~15 mil notas e ~52 mil itens com semente fixa | 1 a 2 min |
| `02_pipeline.sql` | Dynamic Tables até a GOLD + checagem de fechamento | 1 a 2 min |
| `03_semantic_view.sql` | Semantic View `VENDAS_BR` com as 68 verified queries | segundos |
| `04_verified_queries.sql` | gabarito: a resposta certa de cada pergunta, direto na GOLD | segundos |
| `05_avaliacao.sql` | roda a avaliação do Cortex Analyst (opcional) | 5 a 15 min |
| `06_agente.sql` | cria o Cortex Agent e testa por SQL | segundos |

4. Faça a primeira pergunta: no Snowsight, em **AI & ML » Cortex Analyst**, escolha `VENDAS_BR` e pergunte *"Qual foi o faturamento líquido em 2025?"*. Compare com a linha `aval_07` do `04_verified_queries.sql`.

O fim do `02_pipeline.sql` mostra o fechamento por ano. As colunas `DIF_LIQUIDA` e `DIF_DEDUCOES` precisam dar zero. Se não derem, abra uma issue.

## Validação

Execução real em 14/12/2026, numa conta Azure Brazil South sem inferência cross-region, a partir do commit `d1ea6c3`:

| Arquivo | Status |
|---|---|
| `00_setup.sql` | ✅ validado em 14/12/2026: rodou sem erro e sem alteração no SQL |
| `01_dados_sinteticos.sql` | ✅ validado em 14/12/2026: rodou sem erro e sem alteração no SQL |
| `02_pipeline.sql` | ✅ validado em 14/12/2026: `DIF_LIQUIDA` e `DIF_DEDUCOES` = 0 em 2024 e 2025 |
| `03_semantic_view.sql` | ✅ validado em 14/12/2026: o `CREATE SEMANTIC VIEW` passou sem alteração no SQL |
| `04_verified_queries.sql` | ✅ validado em 14/12/2026: rodou sem erro e sem alteração no SQL |
| `05_avaliacao.sql` | ⏳ ainda não validado |
| `06_agente.sql` | ⏳ ainda não validado |

Como a semente é fixa, quem rodar o kit tem que chegar exatamente nestes valores de receita líquida (consulta `aval_07` do `04` para 2025, e a mesma consulta com o período de 2024):

| Ano | Receita líquida |
|---|---:|
| 2024 | R$ 42.593.387,22 |
| 2025 | R$ 47.233.239,28 |

Se o seu número for diferente, abra uma issue com a região da conta e o resultado do fechamento do `02`.

## Teste no CoWork

Depois do `06_agente.sql`, o agente `AGENTE_VENDAS_BR` aparece no Snowflake CoWork. Se a sua conta usa o objeto `SNOWFLAKE_INTELLIGENCE_OBJECT_DEFAULT`, rode também o bloco comentado de publicação no fim do `06`.

Perguntas para testar:

1. Qual foi o faturamento líquido em 2025?
2. Quanto vendemos em SP no último trimestre?
3. Quais as top 5 categorias por margem no Nordeste em 2025?
4. Quanto deixamos de faturar com notas canceladas em 2025?
5. Qual a previsão do tempo para São Paulo amanhã? *(fora do escopo: o agente tem que recusar)*

As respostas certas das quatro primeiras estão no `04_verified_queries.sql` (`aval_07`, `aval_08`, `aval_20` e `aval_15`).

<!-- GIF_COWORK: substituir por docs/assets/cowork-pergunta.gif -->
![Como a Semantic View traduz "Quanto vendemos em SP no último trimestre?" em métrica, filtro e período](docs/assets/demo-semantica.svg)

## Resultados da avaliação

A acurácia geral, por tipo de pergunta e a lista do que falhou ficam em [eval/RESULTADOS.md](eval/RESULTADOS.md). Lá só entra número de rodada real; enquanto a tabela estiver vazia, o kit não foi avaliado.

Como a avaliação funciona: no Cortex Analyst, o conjunto de avaliação são as verified queries da própria view. As 39 perguntas de avaliação ficam na view junto com as 29 de guia, e o `eval/analyst_evaluation_config.yaml` seleciona as 39. Durante a rodada a Snowflake tira essas 37 de uma cópia temporária da view, então elas não "colam" a resposta. Uma verified query guia **ou** serve de gabarito, nunca as duas na mesma rodada.

## Regras de negócio

Receita bruta, deduções, receita líquida, margem e ticket médio, com uma nota calculada à mão, em [docs/regras-de-negocio.md](docs/regras-de-negocio.md).

> ⚠️ **As alíquotas de ICMS, PIS e COFINS são ilustrativas.** Valores simplificados para fins didáticos. Não use como referência fiscal.

## Como contribuir

Tem uma métrica que todo varejo brasileiro calcula e ninguém define igual? Inadimplência, recorrência de cliente, receita por m²... Traz pra cá. O passo a passo (onde mexer na Semantic View, como adicionar a verified query e a pergunta de avaliação, como rodar o lint) está no [CONTRIBUTING.md](CONTRIBUTING.md). Comunidade Snowflake Brasil, esse convite é pra vocês.

## Custo e limpeza

- Tudo roda num warehouse X-SMALL com `AUTO_SUSPEND = 60`: ele desliga sozinho depois de um minuto parado. X-SMALL consome 1 crédito por hora ligado.
- Tudo fica dentro do database `SVBR_DEMO`.
- As Dynamic Tables da GOLD têm `TARGET_LAG = '1 day'`. Os dados são estáticos, então quase não há o que atualizar; para zerar, o fim do `02_pipeline.sql` tem os `ALTER DYNAMIC TABLE ... SUSPEND`.
- **Cortex consome créditos**: cada pergunta ao Analyst ou ao agente, e cada rodada de avaliação (39 perguntas + o modelo juiz). Use conta trial e acompanhe o consumo.
- Para apagar tudo: rode o [`sql/99_cleanup.sql`](sql/99_cleanup.sql). Ele derruba o database, o warehouse e a role.

## Status dos recursos usados

Conferido na documentação da Snowflake em dezembro de 2026. Status mudam: confira antes de levar para produção.

| Recurso | Onde | Status na doc |
|---|---|---|
| Dynamic Tables | `02` | GA |
| Semantic Views (`CREATE SEMANTIC VIEW`) | `03` | sem rótulo de preview na doc |
| Instruções personalizadas e verified queries na view | `03` | sem rótulo de preview na doc |
| Avaliação do Cortex Analyst (`EXECUTE_AI_EVALUATION`) | `05` | sem rótulo de preview na doc; a própria doc recomenda migrar para Cortex Agents |
| Cortex Agents (`CREATE AGENT`) | `06` | sem rótulo de preview nas páginas lidas |
| Snowflake CoWork | `06` | GA (nov/2025) |

O kit não usa nada marcado como preview privado. Se algum desses itens aparecer como preview na sua conta, ele continua funcionando, mas sem as garantias de GA.

## Próximos passos

- **Rodar a avaliação no CI.** A doc de avaliação do Cortex Analyst recomenda fixar a versão da métrica em avaliações agendadas e de CI/CD, e a Snowflake tem um guia de CI/CD com portão de avaliação para agentes: [Agent CI/CD with dbt](https://docs.snowflake.com/en/developer-guide/cortex-ai-cookbook/agent-ci-cd-with-dbt). O plano é usar o mesmo padrão para a Semantic View: cada PR que mexe no `03` sobe a view num schema temporário, roda o `05` e falha se a acurácia cair. Não está nesta versão.
- Mais métricas (ver issues com a label `nova-metrica`).

## Limitações conhecidas

- **Regra fiscal simplificada.** Sem DIFAL, FCP, substituição tributária, ICMS "por dentro", benefícios fiscais nem crédito de imposto na devolução. Alíquotas ilustrativas.
- **Devolução conta na data da venda original**, não na data em que aconteceu.
- **Dados param em 31/12/2025.** "Último trimestre" é contado a partir dessa data, por instrução na Semantic View. Se o modelo ignorar a instrução e usar a data de hoje, a resposta vem vazia; é uma das coisas que a avaliação pega.
- **Uma linha por item.** Contar notas exige `COUNT(DISTINCT)`; a métrica `notas_emitidas` já faz isso, mas um SQL gerado fora da view pode errar.
- **A nota da avaliação depende de um juiz LLM** (`sql_correctness` v3). Ela compara resultados, mas versões diferentes do juiz não são comparáveis entre si.
- **Avaliação e agente ainda não validados.** Os scripts `00` a `04` rodaram sem alteração numa conta real em 14/12/2026 (ver [Validação](#validação)). O `05` e o `06` ainda não foram executados, e a tabela do [eval/RESULTADOS.md](eval/RESULTADOS.md) continua vazia.
- **Pontos que só a avaliação ou o agente confirmam** estão marcados com `TODO(verificar)` (procure por essa string): o JOIN entre tabelas lógicas no SQL das verified queries (`03`), o `analyst_name` e a leitura dos resultados da avaliação (`05` e `eval/analyst_evaluation_config.yaml`), e a especificação do agente (`06`). O [roteiro da primeira rodada](docs/rodada-trial.md) diz o que tentar em cada um.
- O agente responde só pelo Cortex Analyst. Não há busca em documentos (Cortex Search) nesta versão.

## English

**semantic-views-br** is an open source kit of Snowflake Semantic Views for Brazilian sales metrics. Text-to-SQL without a governed semantic layer gets local business rules wrong: in Brazil, net revenue ("receita líquida") is gross revenue minus sales taxes (ICMS, PIS, COFINS), returns and discounts, and people use "faturamento", "receita" and "venda" interchangeably. The kit generates deterministic synthetic retail data in SQL, builds a RAW → SILVER → GOLD pipeline with Dynamic Tables, defines the metrics once in a Semantic View with Portuguese synonyms, custom instructions and 68 verified queries, measures Cortex Analyst accuracy on 39 held-out questions, and ships a Cortex Agent for Snowflake CoWork. Tax rates are illustrative only, not tax guidance.

Validation: scripts `00`–`04` ran unchanged on a real account (Azure Brazil South) on 2026-12-14, with net revenue of R$ 42,593,387.22 for 2024 and R$ 47,233,239.28 for 2025. The evaluation (`05`) and the agent (`06`) have not been run yet.

### Quickstart

1. Use a Snowflake **trial account** (Cortex consumes credits) and `ACCOUNTADMIN` for the setup script.
2. Clone the repo and open the `sql/` files in a Snowsight Workspace.
3. Run, in order: `00_setup.sql` (role, X-Small warehouse with 60 s auto-suspend, `SVBR_DEMO` database), `01_dados_sinteticos.sql` (synthetic data, fixed seed), `02_pipeline.sql` (Dynamic Tables), `03_semantic_view.sql` (the `VENDAS_BR` semantic view), `04_verified_queries.sql` (answer key), optionally `05_avaliacao.sql` (Cortex Analyst evaluation), and `06_agente.sql` (Cortex Agent).
4. In Snowsight, go to **AI & ML » Cortex Analyst**, pick `VENDAS_BR` and ask *"Qual foi o faturamento líquido em 2025?"*.
5. Clean up with `99_cleanup.sql`.

## Autor

Cauã Pablo · Snowflake Data Superhero · [LinkedIn](https://www.linkedin.com/in/cauapabloc/)

Licença [Apache 2.0](LICENSE). Dados 100% sintéticos: nenhum cliente, empresa ou projeto real.
