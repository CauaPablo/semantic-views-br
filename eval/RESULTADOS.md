# Resultados da avaliação

> **Nenhum número aqui é inventado.** Esta página é um modelo: os campos vazios são preenchidos
> com a saída real do `sql/05_avaliacao.sql`. Enquanto estiverem vazios, o kit ainda não foi avaliado.
>
> **Status em 14/12/2026:** a avaliação do Cortex Analyst ainda não foi rodada. Os scripts `00` a
> `04` foram validados numa conta real (ver [Validação](../README.md#validação) no README).

## Como gerar

1. Rode `sql/00` → `sql/04` (ver [README](../README.md#quickstart-em-15-minutos)).
2. Suba `eval/analyst_evaluation_config.yaml` para `@SVBR_DEMO.EVAL.CONFIG_AVALIACAO` (instruções no `05`).
3. Rode o `sql/05_avaliacao.sql` até o STATUS ficar `COMPLETED`.
4. Cole aqui o resultado das duas consultas do fim do `05`.

## Rodada

| Campo | Valor |
|---|---|
| Rodada (`run_name`) | |
| Data | |
| Versão do kit (tag) | |
| Métrica / versão do juiz | `sql_correctness` v3 |
| Região da conta / cross-region | |
| Verified queries de guia na view | 29 |
| Perguntas avaliadas | 39 |

## Acurácia geral

| | Perguntas | Acertos | Acurácia |
|---|---:|---:|---:|
| **Total** | 39 | | |

## Acurácia por tipo de pergunta

| Tipo | O que testa | Perguntas | Acertos | Acurácia |
|---|---|---:|---:|---:|
| direta | métrica e período explícitos, clientes ativos, fim de semana | 10 | | |
| sinonimo | "faturamento", "quanto vendemos", "lucro bruto", "pedidos" | 8 | | |
| armadilha | bruta × líquida, canceladas, taxa de cancelamento, devoluções, ICMS, descontos, recorrência de clientes | 11 | | |
| ranking_comparacao | top N, crescimento ano a ano, melhor mês, PF × PJ, melhor semana | 10 | | |

## Perguntas que falharam

Para cada uma: o SQL que o Analyst gerou, o que o juiz explicou e o que vai ser mudado na
Semantic View (sinônimo, comentário, instrução ou verified query de guia).

| ID | Tipo | Pergunta | O que deu errado | Correção |
|---|---|---|---|---|
| | | | | |

## Pergunta a pergunta

| ID | Tipo | Pergunta | Nota | Observação |
|---|---|---|---:|---|
| `aval_01` | direta | Qual foi a receita líquida em 2025? | | |
| `aval_02` | direta | Qual foi a receita bruta em 2025? | | |
| `aval_03` | direta | Qual foi a margem bruta em 2025? | | |
| `aval_04` | direta | Quantas notas fiscais foram emitidas em 2025? | | |
| `aval_05` | direta | Qual foi o ticket médio em 2025? | | |
| `aval_06` | direta | Qual foi a receita líquida em dezembro de 2025? | | |
| `aval_07` | sinonimo | Qual foi o faturamento líquido em 2025? | | |
| `aval_08` | sinonimo | Quanto vendemos em SP no último trimestre? | | |
| `aval_09` | sinonimo | Qual o faturamento do estado do Rio de Janeiro em 2025? | | |
| `aval_10` | sinonimo | Qual foi a venda líquida no marketplace em 2025? | | |
| `aval_11` | sinonimo | Qual foi o lucro bruto por canal em 2025? | | |
| `aval_12` | sinonimo | Quantos pedidos tivemos no e-commerce em 2025? | | |
| `aval_13` | sinonimo | Qual foi a receita em novembro de 2025? | | |
| `aval_14` | armadilha | Qual a diferença entre a receita bruta e a receita líquida em 2025? | | |
| `aval_15` | armadilha | Quanto deixamos de faturar com notas canceladas em 2025? | | |
| `aval_16` | armadilha | Qual foi o valor total de devoluções em 2025? | | |
| `aval_17` | armadilha | Quanto pagamos de ICMS em 2025? | | |
| `aval_18` | armadilha | Quantas notas foram canceladas em 2025? | | |
| `aval_19` | armadilha | Qual foi o total de descontos concedidos em 2025? | | |
| `aval_26` | armadilha | Qual foi a taxa de cancelamento, em valor, em 2025? | | |
| `aval_20` | ranking_comparacao | Quais as top 5 categorias por margem no Nordeste em 2025? | | |
| `aval_21` | ranking_comparacao | Quais os 5 estados com maior receita líquida em 2025? | | |
| `aval_22` | ranking_comparacao | Quanto a receita líquida cresceu de 2024 para 2025, em percentual? | | |
| `aval_23` | ranking_comparacao | Qual canal teve a maior taxa de devolução em 2025? | | |
| `aval_24` | ranking_comparacao | Qual mês de 2025 teve a maior receita líquida? | | |
| `aval_25` | ranking_comparacao | Compare a receita líquida de pessoa física e pessoa jurídica por trimestre em 2025. | | |
| `aval_27` | armadilha | Qual foi a taxa de recorrência de clientes em 2025? | | |
| `aval_28` | direta | Quantos clientes ativos tivemos em 2025? | | |
| `aval_29` | direta | Quanto cada cliente ativo gerou de receita em média em 2025? | | |
| `aval_30` | sinonimo | Em média, quantas peças cada pedido teve em 2025? | | |
| `aval_31` | direta | Qual foi o preço médio por unidade vendida em 2025? | | |
| `aval_32` | armadilha | Qual foi o desconto médio em percentual em 2025? | | |
| `aval_33` | armadilha | Qual foi a carga tributária percentual em 2025? | | |
| `aval_34` | armadilha | Qual foi o markup da loja em 2025? | | |
| `aval_35` | ranking_comparacao | Qual a participação percentual de cada categoria de produto na receita líquida de 2025? | | |
| `aval_36` | ranking_comparacao | Quais categorias estão na classe A da curva ABC de receita líquida em 2025? | | |
| `aval_37` | ranking_comparacao | Os 20% maiores clientes respondem por qual fatia da receita líquida de 2025? | | |
| `aval_38` | direta | Qual percentual da receita líquida de 2025 foi vendido em sábados e domingos? | | |
| `aval_39` | ranking_comparacao | Qual foi a semana do ano com maior receita líquida em 2025? Considere só os dias de 2025. | | |

## Histórico

| Rodada | Data | Mudança na Semantic View | Acurácia |
|---|---|---|---:|
| | | primeira rodada | |
