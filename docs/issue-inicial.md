# Contribua: adicione uma métrica ao kit

> Texto da primeira issue do repositório, aberta em 03/12/2026 como
> [#3](https://github.com/CauaPablo/semantic-views-br/issues/3) com as labels `nova-metrica` e `good first issue`.

O `semantic-views-br` tem hoje 19 métricas de vendas: receita bruta, deduções, receita líquida,
impostos sobre venda, devoluções, margem bruta, ticket médio e outras. A ideia é crescer com
métricas que todo time de dados no Brasil acaba tendo que definir, **uma por PR, com pergunta de
avaliação junto**.

O passo a passo completo está no [CONTRIBUTING.md](../CONTRIBUTING.md). Resumo: métrica na Semantic
View (`sql/03`), uma pergunta de guia e uma de avaliação em `eval/perguntas.yaml`,
`python3 eval/gerar_sql.py`, lint.

## Três sugestões para começar

### 1. Inadimplência

Percentual do valor faturado a prazo que venceu e não foi pago.

- Precisa de dado novo: condição de pagamento e vencimento na nota, e uma tabela de títulos/baixas
  em `RAW` (gerada com `SORTEIO`, como o resto).
- Decisões para discutir na issue: inadimplência por dias de atraso (30/60/90)? Sobre receita bruta
  ou sobre o saldo a receber?
- Pergunta de avaliação candidata: "Qual foi a inadimplência acima de 90 dias no Nordeste em 2025?"

### 2. Recorrência de cliente

Percentual de clientes que compraram de novo num período (ou receita vinda de clientes recorrentes).

- Dá pra fazer com o que já existe na `GOLD.FATO_VENDAS` (cliente e data da nota).
- Decisões: "recorrente" é quem comprou no período anterior ou quem tem duas ou mais notas no mesmo
  período? Como tratar notas canceladas?
- Pergunta de avaliação candidata: "Quantos por cento dos clientes PJ compraram de novo em 2025?"

### 3. Receita por m² de loja

Receita líquida do canal loja física dividida pela área de venda.

- Precisa de dado novo: uma dimensão de lojas com UF e área em m², e a loja na nota do canal
  "Loja física".
- Decisões: área de venda ou área total? Como ratear loja aberta no meio do ano?
- Pergunta de avaliação candidata: "Quais as 3 lojas com maior receita por m² em 2025?"

## Antes de começar

- Comente aqui qual métrica vai pegar, para ninguém fazer em dobro.
- Abra uma issue com o template **Nova métrica** para discutir a definição antes do SQL.
- Dados sempre sintéticos. Nada de nome de empresa ou cliente real.
