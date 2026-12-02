# semantic-views-br

Kit de Snowflake Semantic Views para métricas de vendas brasileiras: receita líquida certa, em português, no Cortex Analyst, em Cortex Agents e no Snowflake CoWork.

[![Licença: Apache 2.0](https://img.shields.io/badge/licen%C3%A7a-Apache%202.0-blue.svg)](LICENSE)
[![lint](https://github.com/CauaPablo/semantic-views-br/actions/workflows/lint.yml/badge.svg)](https://github.com/CauaPablo/semantic-views-br/actions/workflows/lint.yml)

> 🚧 Esqueleto (Fase 1). As seções abaixo estão em tópicos e vão ganhar texto completo na Fase 5.

## Demo em 60 segundos

<!-- VIDEO_DEMO: substituir pelo link do YouTube ou pelo mp4 arrastado no GitHub -->
[![Demo de 60 segundos](docs/assets/thumb-demo.png)](#)

## O problema

- O mesmo "faturamento" dá números diferentes conforme quem pergunta.
- Text-to-SQL sem camada semântica não conhece a regra brasileira: impostos sobre venda, devoluções, notas canceladas.
- "Faturamento", "receita" e "venda líquida" são usados como sinônimos, e o LLM chuta.
- O kit define a métrica uma vez, numa Semantic View, e mede a acurácia.

## O que tem no kit

- Dados sintéticos de um varejo fictício ("Loja Exemplo"), gerados por SQL com seed fixa
- Pipeline com Dynamic Tables (RAW → SILVER → GOLD)
- Semantic View `SVBR_DEMO.SEMANTIC.VENDAS_BR` com sinônimos e verified queries em português
- 25 perguntas de avaliação com SQL esperado + script de avaliação do Cortex Analyst
- Um Cortex Agent pronto para testar no Snowflake CoWork
- Lint de SQL no CI

## Arquitetura

```mermaid
flowchart LR
    RAW[(RAW<br/>dados sintéticos)] --> DT1[Dynamic Tables<br/>SILVER]
    DT1 --> DT2[Dynamic Tables<br/>GOLD]
    DT2 --> SV[Semantic View<br/>VENDAS_BR]
    SV --> CA[Cortex Analyst]
    SV --> AG[Cortex Agent]
    AG --> CW[Snowflake CoWork]
```

Detalhes em [docs/arquitetura.md](docs/arquitetura.md).

## Quickstart em 15 minutos

<!-- VIDEO_QUICKSTART: substituir pelo link do YouTube ou pelo mp4 arrastado no GitHub -->

- Pré-requisitos
  - Conta Snowflake (trial serve)
  - Role com as permissões listadas (a detalhar na Fase 5)
  - Cortex disponível na região ou cross-region inference habilitado
- Passos
  - Clonar o repo
  - Abrir uma Workspace no Snowsight
  - Rodar `sql/00` → `sql/06` em ordem
  - Fazer a primeira pergunta

## Teste no CoWork

- Perguntas de exemplo (entram na Fase 4)

<!-- GIF_COWORK: substituir por docs/assets/cowork-pergunta.gif -->
![Pergunta no CoWork](docs/assets/cowork-pergunta.gif)

## Resultados da avaliação

- Ver [eval/RESULTADOS.md](eval/RESULTADOS.md)

## Regras de negócio

- Ver [docs/regras-de-negocio.md](docs/regras-de-negocio.md)
- ⚠️ Alíquotas de ICMS, PIS e COFINS são ilustrativas. Não use como referência fiscal.

## Como contribuir

- Ver [CONTRIBUTING.md](CONTRIBUTING.md). A comunidade Snowflake Brasil está convidada a adicionar métricas.

## Custo e limpeza

- Warehouse X-SMALL com `AUTO_SUSPEND = 60`, tudo dentro do database `SVBR_DEMO`
- Cortex consome créditos: recomendo conta trial
- `sql/99_cleanup.sql` derruba tudo

## Próximos passos

- Rodar a avaliação no CI, seguindo o guia oficial da Snowflake de avaliação de semantic views com CI/CD (link na Fase 5)

## Limitações conhecidas

- Regras fiscais simplificadas
- (lista honesta a completar na Fase 5)

## English

- One-paragraph summary + quickstart in English (Phase 5)

## Autor

Cauã Pablo — [LinkedIn](https://www.linkedin.com/in/cauapabloc/)
