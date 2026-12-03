# Exemplo de preenchimento do RESULTADOS.md

> **Exemplo, não é resultado.** Os números desta página são fictícios. Ela mostra como o
> [RESULTADOS.md](RESULTADOS.md) fica depois de uma rodada: o formato das tabelas, o nível de
> detalhe das falhas e o tipo de correção que entra na Semantic View. Os números reais saem do
> `sql/05_avaliacao.sql` e vão no `RESULTADOS.md`.

## Rodada

| Campo | Valor |
|---|---|
| Rodada (`run_name`) | `rodada-01` |
| Data | AAAA-MM-DD |
| Versão do kit (tag) | `v0.1.0` |
| Métrica / versão do juiz | `sql_correctness` v3 |
| Região da conta / cross-region | AWS us-west-2 / desligado |
| Verified queries de guia na view | 12 |
| Perguntas avaliadas | 25 |

## Acurácia geral

| | Perguntas | Acertos | Acurácia |
|---|---:|---:|---:|
| **Total** | 25 | 19 | 76% |

## Acurácia por tipo de pergunta

| Tipo | O que testa | Perguntas | Acertos | Acurácia |
|---|---|---:|---:|---:|
| direta | métrica e período explícitos | 6 | 6 | 100% |
| sinonimo | "faturamento", "quanto vendemos", "lucro bruto", "pedidos" | 7 | 5 | 71% |
| armadilha | bruta × líquida, canceladas, devoluções, ICMS, descontos | 6 | 4 | 67% |
| ranking_comparacao | top N, crescimento ano a ano, melhor mês, PF × PJ | 6 | 4 | 67% |

## Perguntas que falharam

| ID | Tipo | Pergunta | O que deu errado | Correção |
|---|---|---|---|---|
| `aval_08` | sinonimo | Quanto vendemos em SP no último trimestre? | Contou o trimestre a partir da data de hoje, não do fim da base. | Reforçar em `AI_SQL_GENERATION` que período relativo conta a partir de 31/12/2025. |
| `aval_12` | sinonimo | Quantos pedidos tivemos no e-commerce em 2025? | Contou notas canceladas junto. | Sinônimo "pedidos" em `notas_emitidas` e comentário dizendo que cancelada não conta. |
| `aval_15` | armadilha | Quanto deixamos de faturar com notas canceladas em 2025? | Somou a receita bruta das canceladas, que é zero na GOLD. | Sinônimos "deixamos de faturar" e "perdido com cancelamento" em `valor_cancelado`. |
| `aval_17` | armadilha | Quanto pagamos de ICMS em 2025? | Devolveu o total de impostos (ICMS + PIS + COFINS). | Sinônimo "ICMS pago" na métrica `icms` e VQ de guia separando os impostos. |
| `aval_22` | ranking_comparacao | Quanto a receita líquida cresceu de 2024 para 2025, em percentual? | Calculou a diferença em reais, sem o percentual. | VQ de guia de crescimento ano a ano em percentual. |
| `aval_25` | ranking_comparacao | Compare a receita líquida de pessoa física e pessoa jurídica por trimestre em 2025. | Agrupou só por tipo de cliente, sem o trimestre. | Comentário na dimensão de trimestre e VQ de guia com duas dimensões. |

## Pergunta a pergunta

Nota 1 = o juiz considerou o resultado igual ao do gabarito; 0 = diferente.

| ID | Tipo | Nota | ID | Tipo | Nota |
|---|---|---:|---|---|---:|
| `aval_01` | direta | 1 | `aval_14` | armadilha | 1 |
| `aval_02` | direta | 1 | `aval_15` | armadilha | 0 |
| `aval_03` | direta | 1 | `aval_16` | armadilha | 1 |
| `aval_04` | direta | 1 | `aval_17` | armadilha | 0 |
| `aval_05` | direta | 1 | `aval_18` | armadilha | 1 |
| `aval_06` | direta | 1 | `aval_19` | armadilha | 1 |
| `aval_07` | sinonimo | 1 | `aval_20` | ranking_comparacao | 1 |
| `aval_08` | sinonimo | 0 | `aval_21` | ranking_comparacao | 1 |
| `aval_09` | sinonimo | 1 | `aval_22` | ranking_comparacao | 0 |
| `aval_10` | sinonimo | 1 | `aval_23` | ranking_comparacao | 1 |
| `aval_11` | sinonimo | 1 | `aval_24` | ranking_comparacao | 1 |
| `aval_12` | sinonimo | 0 | `aval_25` | ranking_comparacao | 0 |
| `aval_13` | sinonimo | 1 | | | |

## Histórico

| Rodada | Data | Mudança na Semantic View | Acurácia |
|---|---|---|---:|
| `rodada-01` | AAAA-MM-DD | primeira rodada | 76% |
| `rodada-02` | AAAA-MM-DD | correções da tabela de falhas acima | — |
