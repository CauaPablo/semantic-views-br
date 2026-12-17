# Regras de negócio

> ⚠️ **Alíquotas ilustrativas.** ICMS, PIS e COFINS aqui são simplificados para fins didáticos.
> Valores ilustrativos, não use como referência fiscal.

Este é o contrato da camada GOLD (`SVBR_DEMO.GOLD.FATO_VENDAS`). A Semantic View só expõe o que
está aqui. Se uma pergunta em português dá um número diferente disso, quem está errado é o
modelo, não a regra.

## As métricas

| Métrica | Definição | Coluna na GOLD |
|---|---|---|
| Receita bruta | Σ quantidade × preço unitário praticado, **só notas emitidas** | `VL_RECEITA_BRUTA` |
| Descontos | Desconto concedido no item | `VL_DESCONTO` |
| Devoluções | Quantidade devolvida × (preço unitário − desconto unitário) | `VL_DEVOLUCAO` |
| Base dos impostos | Receita bruta − descontos − devoluções | `VL_BASE_IMPOSTOS` |
| Impostos sobre venda | Base × (ICMS da UF de destino + PIS + COFINS), arredondado item a item | `VL_IMPOSTOS` |
| Deduções | Descontos + devoluções + impostos sobre venda | `VL_DEDUCOES` |
| **Receita líquida** | Receita bruta − deduções | `VL_RECEITA_LIQUIDA` |
| CMV | (quantidade − quantidade devolvida) × custo unitário | `VL_CMV` |
| Margem bruta | Receita líquida − CMV | `VL_MARGEM_BRUTA` |
| Ticket médio | Receita líquida ÷ nº de notas emitidas | calculado na Semantic View |
| Taxa de cancelamento % | Valor cancelado ÷ (receita bruta + valor cancelado) × 100 | calculado na Semantic View (`VL_CANCELADO` / `VL_RECEITA_BRUTA`) |
| Taxa de recorrência de clientes | Clientes com 2 ou mais notas **emitidas** no período ÷ clientes com 1 ou mais notas emitidas no período, × 100 | verified query (ver abaixo) |
| Clientes ativos | Nº de clientes distintos com pelo menos uma nota **emitida** no período (cadastro sem compra e nota cancelada não contam) | calculado na Semantic View (`clientes_ativos`) |
| Receita por cliente ativo | Receita líquida ÷ clientes ativos | calculado na Semantic View (`receita_por_cliente_ativo`) |
| Itens por nota | Quantidade vendida (unidades) ÷ nº de notas emitidas | calculado na Semantic View (`itens_por_nota`) |
| Preço médio praticado | Receita bruta ÷ quantidade vendida (R$ por unidade, antes de descontos e impostos) | calculado na Semantic View (`preco_medio_praticado`) |
| Desconto médio % | Descontos ÷ receita bruta × 100 (base é a bruta, não a líquida) | calculado na Semantic View |
| Carga tributária % | Impostos sobre venda ÷ receita bruta × 100 (base é a bruta, não a líquida). Alíquotas ilustrativas, não use como referência fiscal | calculado na Semantic View |
| Curva ABC | Itens em ordem decrescente de receita líquida, com participação acumulada. A: participação acumulada antes do item < 80% (quem cruza os 80% é A); B: o mesmo com 95%; C: o resto | verified query |
| Markup | Receita líquida ÷ CMV, em múltiplo (1,8 = vende por 1,8 vez o custo; não é percentual nem a margem) | calculado na Semantic View |
| Semana do ano | Semana ISO (segunda a domingo), de 1 a 53. Agrupe por `ano_semana` (AAAA-SNN, com o ano ISO), não por ano + número da semana: os primeiros e últimos dias do ano podem cair na semana do ano vizinho. Filtrando por período, as semanas das pontas contam só os dias dentro do período | dimensões `semana_do_ano` e `ano_semana` da `DIM_CALENDARIO` (calculadas no `02`) |
| Fim de semana | Sábado e domingo (`fim_de_semana = TRUE`); dia útil é de segunda a sexta, sem tratar feriados | dimensão `fim_de_semana` |

Na GOLD as colunas têm prefixo técnico (`VL_` = valor em R$, `QT_` = quantidade). Os nomes de
negócio (`receita_liquida`, `margem_bruta`, `ticket_medio`...) existem só na Semantic View.

**Recorrência não é métrica da Semantic View.** Ela precisa agregar duas vezes (notas por cliente,
depois clientes por faixa), e uma métrica da view só faz uma agregação. Por isso ela vive como
verified query (`guia_recorrencia_clientes_2024`, com `aval_27_recorrencia_clientes_2025` na
avaliação) e como regra no `AI_SQL_GENERATION`. Notas canceladas não contam, e o denominador é só
quem comprou no período, não a base cadastrada.

Convenções que a Semantic View vai assumir:

- "Receita", "faturamento" e "venda" sem qualificador = **receita líquida**.
- Sem período na pergunta = **últimos 12 meses com dados** (até a última data de emissão da base).
  Os dados sintéticos vão de 01/01/2024 a 31/12/2025 e não andam com o relógio, então "últimos 12
  meses" contado a partir de hoje daria vazio.
- **Participação %** de um grupo (canal, UF, região, categoria) = receita líquida do grupo ÷ receita
  líquida total do mesmo período × 100. Não é métrica da Semantic View: o total precisa de função de
  janela (`SUM(SUM(...)) OVER ()`), então ela vive nas verified queries `guia_participacao_canal_2024`
  e `aval_35_participacao_categoria_2025` e na instrução 10 do `AI_SQL_GENERATION`.
- **Concentração de receita** (verified queries `guia_concentracao_top10_clientes_2024` e
  `aval_37`): participação da receita líquida dos N% maiores clientes na receita líquida total do
  período. Só entram clientes com receita líquida positiva no período; o corte é
  `CEIL(clientes ativos × N%)` clientes, ordenados por receita líquida decrescente (desempate por
  `cliente_id`). Não é métrica da view: é consulta de guia, porque depende de ranking e janela.

## Alíquotas ilustrativas

A Loja Exemplo fatura tudo a partir de um CD em SP. O ICMS depende da UF de destino:

| Destino | ICMS ilustrativo |
|---|---|
| SP (operação interna) | 18% |
| Sul e Sudeste, exceto ES | 12% |
| Norte, Nordeste, Centro-Oeste e ES | 7% |

PIS 1,65% e COFINS 7,6% (regime não cumulativo simplificado). Ficam de fora, de propósito: DIFAL,
FCP, substituição tributária, ICMS "por dentro", benefícios fiscais, crédito de impostos na
devolução. Valores ilustrativos, não use como referência fiscal.

## Casos de borda

- **Nota cancelada** (~2% das notas): continua na GOLD, para dar pra contar, mas todas as medidas de
  receita, imposto e custo ficam zeradas. O valor que teria sido faturado vai para `VL_CANCELADO`.
- **Devolução**: conta na **data da venda original** (`DATA_EMISSAO`), não na data da devolução.
  É uma simplificação: na contabilidade real ela costuma entrar no mês em que acontece.
- **Devolução com desconto**: devolve-se o que o cliente pagou. Se o item teve desconto, o valor
  devolvido é líquido do desconto proporcional.
- **Arredondamento**: impostos são calculados e arredondados a 2 casas **por item**. Somar por nota
  ou por mês pode dar centavos de diferença em relação a aplicar a alíquota no total.

## Exemplo numérico: uma nota, à mão

Nota hipotética (não é uma linha da base), emitida para um cliente na Bahia (ICMS ilustrativo 7%).

| Item | Qtd | Preço unit. | Bruta | Desconto | Devolvido | Custo unit. |
|---|---:|---:|---:|---:|---:|---:|
| Air fryer | 2 | 499,90 | 999,80 | 99,98 | 1 un. | 290,00 |
| Jogo de cama | 1 | 189,90 | 189,90 | 0,00 | — | 85,00 |
| **Total** | | | **1.189,70** | **99,98** | | |

**1. Devolução** (item 1): desconto unitário = 99,98 ÷ 2 = 49,99, então
1 × (499,90 − 49,99) = **449,91**.

**2. Base dos impostos**
- Item 1: 999,80 − 99,98 − 449,91 = 449,91
- Item 2: 189,90 − 0 − 0 = 189,90

**3. Impostos** (arredondados por item)

| | ICMS 7% | PIS 1,65% | COFINS 7,6% | Total |
|---|---:|---:|---:|---:|
| Item 1 (base 449,91) | 31,49 | 7,42 | 34,19 | 73,10 |
| Item 2 (base 189,90) | 13,29 | 3,13 | 14,43 | 30,85 |
| **Nota** | | | | **103,95** |

**4. Fechamento da nota**

| | R$ |
|---|---:|
| Receita bruta | 1.189,70 |
| (−) Descontos | 99,98 |
| (−) Devoluções | 449,91 |
| (−) Impostos sobre venda | 103,95 |
| = Deduções | 653,84 |
| **Receita líquida** | **535,86** |
| (−) CMV: (2 − 1) × 290,00 + 1 × 85,00 | 375,00 |
| **Margem bruta** | **160,86** |

Se essa fosse a única nota do período, o ticket médio seria 535,86. Se ela tivesse sido
**cancelada**, receita bruta, deduções, líquida e margem seriam todas zero, e `VL_CANCELADO`
seria 1.189,70.

Repare no tamanho da diferença: alguém que pergunta "qual o faturamento?" e recebe a soma de
quantidade × preço vê 1.189,70. A receita líquida é 535,86, menos da metade. É esse tipo de erro
que a Semantic View existe para evitar.

## Como conferir na sua conta

Depois de rodar `00` → `02`, estas consultas fecham a regra com os dados reais.

**Volumes** (o fim do `01_dados_sinteticos.sql` já mostra): 27 UFs, 731 dias, 3.000 clientes,
255 produtos e 15.000 notas são exatos. Itens ficam em torno de 52 mil e devoluções em torno de
2 mil. Os números exatos dependem só da semente, então serão iguais em qualquer conta.

**Identidades da regra** (o fim do `02_pipeline.sql` já roda): `DIF_LIQUIDA` e `DIF_DEDUCOES`
precisam dar zero; notas canceladas perto de 2%; devoluções entre 3% e 5% da receita bruta.

**Uma nota real, recalculada fora da GOLD**: pega a primeira nota com desconto e devolução e
refaz a conta direto da RAW, com as mesmas fórmulas deste documento. As duas colunas de receita
líquida têm que ser iguais.

```sql
USE ROLE SVBR_ROLE;
USE WAREHOUSE SVBR_WH;

WITH nota AS (
    SELECT MIN(nota_id) AS nota_id
    FROM SVBR_DEMO.GOLD.FATO_VENDAS
    WHERE nota_emitida AND vl_desconto > 0 AND qt_devolvida > 0
),

manual AS (
    SELECT
        i.item_id,
        i.quantidade * i.preco_unitario AS bruta,
        i.valor_desconto AS desconto,
        ROUND(COALESCE(d.quantidade_devolvida, 0) * (i.preco_unitario - i.valor_desconto / i.quantidade), 2)
            AS devolucao,
        u.aliquota_icms
    FROM SVBR_DEMO.RAW.ITENS_NOTA AS i
    INNER JOIN nota ON i.nota_id = nota.nota_id
    INNER JOIN SVBR_DEMO.RAW.NOTAS_FISCAIS AS n ON i.nota_id = n.nota_id
    INNER JOIN SVBR_DEMO.RAW.UFS AS u ON n.uf_destino = u.uf
    LEFT JOIN SVBR_DEMO.RAW.DEVOLUCOES AS d ON i.item_id = d.item_id
)

SELECT
    m.item_id,
    m.bruta,
    m.desconto,
    m.devolucao,
    m.aliquota_icms,
    (m.bruta - m.desconto - m.devolucao)
    - ROUND((m.bruta - m.desconto - m.devolucao) * m.aliquota_icms, 2)
    - ROUND((m.bruta - m.desconto - m.devolucao) * 0.0165, 2)
    - ROUND((m.bruta - m.desconto - m.devolucao) * 0.076, 2) AS liquida_manual,
    f.vl_receita_liquida AS liquida_gold
FROM manual AS m
INNER JOIN SVBR_DEMO.GOLD.FATO_VENDAS AS f ON m.item_id = f.item_id
ORDER BY m.item_id;
```

Quer fazer à mão de verdade? Copie as colunas `bruta`, `desconto`, `devolucao` e `aliquota_icms`
de um item e siga os passos 1 a 4 do exemplo acima.
