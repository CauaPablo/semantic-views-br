# Como contribuir

Valeu por chegar até aqui. O kit cresce de um jeito: **uma métrica de negócio brasileira por vez,
definida uma vez, com pergunta de avaliação junto.** Este guia mostra o caminho completo para
adicionar uma métrica nova.

Antes de abrir um PR, abra uma issue com o template **Nova métrica**. Dá pra discutir a definição
antes de alguém escrever SQL.

## Regras que não se quebram

- **Nada de dado real.** Nenhum nome de cliente, empresa ou projeto real em código, dados,
  comentários ou commits.
- **Não invente sintaxe Snowflake.** Confira na [docs.snowflake.com](https://docs.snowflake.com) e
  cite a URL num comentário no topo do arquivo SQL. Se não deu pra confirmar, deixe
  `-- TODO(verificar): ...` e diga no PR.
- **Alíquota é ilustrativa.** Se sua métrica usa imposto, repita o aviso.
- **Só recurso GA ou public preview.** Se for preview, atualize a tabela de status no README.

## Passo a passo: adicionar uma métrica

Exemplo ao longo do guia: **taxa de cancelamento** = valor cancelado ÷ (receita bruta + valor cancelado).

### 1. A métrica precisa de coluna nova na GOLD?

Se dá pra calcular com o que já existe em `GOLD.FATO_VENDAS` (é o caso do exemplo), pule para o
passo 2. Se não dá:

- Gere o dado em `sql/01_dados_sinteticos.sql` usando `SORTEIO(...)` / `SORTEIO_INTEIRO(...)` com um
  nome de campo novo. Nunca use `RANDOM()`: o kit precisa ser determinístico.
- Carregue a coluna pela SILVER e crie a medida na GOLD em `sql/02_pipeline.sql`, com prefixo `vl_`
  (valor em R$) ou `qt_` (quantidade) e `COMMENT`.
- Documente a regra em `docs/regras-de-negocio.md`.

> Mudar o `01` muda os números de todo mundo. Se mexer no gerador, avise no PR e espere a próxima
> versão do gabarito.

### 2. Adicione a métrica na Semantic View

Em `sql/03_semantic_view.sql`, dentro de `METRICS (...)`:

```sql
vendas.taxa_cancelamento_pct AS vendas.valor_cancelado / NULLIF(vendas.receita_bruta + vendas.valor_cancelado, 0) * 100
WITH SYNONYMS = ('taxa de cancelamento', '% de cancelamento', 'índice de cancelamento')
COMMENT = 'Valor cancelado sobre o total faturado mais o cancelado, em %.',
```

Regras que a doc impõe e que pegam gente:

- Métrica que não é derivada precisa de função de agregação (`SUM`, `COUNT`...). Métrica que usa
  outras métricas da mesma tabela não agrega de novo (como no exemplo).
- Não dê a uma métrica, fato ou dimensão o nome de uma coluna física que outra expressão usa. Na
  Semantic View o nome resolve para a expressão semântica, não para a coluna.
- Sinônimos em português, do jeito que o time fala. Se um sinônimo já é de outra métrica, escolha
  outro.

Se a métrica muda a interpretação de alguma palavra ("receita", "margem"...), ajuste o
`AI_SQL_GENERATION` no mesmo arquivo.

### 3. Adicione as perguntas em `eval/perguntas.yaml`

Duas, no mínimo:

- **uma de guia** (grupo `guia`, período de 2024), que ensina o Analyst a usar a métrica;
- **uma de avaliação** (grupo `avaliacao`, período de 2025, com `tipo`), que mede se ele aprendeu.

```yaml
  - id: aval_26_taxa_cancelamento_2025
    tipo: armadilha
    pergunta: "Qual foi a taxa de cancelamento em 2025?"
    sql: |
      SELECT
        ROUND(SUM(valor_cancelado_item) / NULLIF(SUM(receita_bruta_item) + SUM(valor_cancelado_item), 0) * 100, 2)
          AS taxa_cancelamento_pct
      FROM __vendas
      WHERE data_emissao BETWEEN '2025-01-01' AND '2025-12-31'
```

Regras do SQL das perguntas:

- Nomes **lógicos**: tabelas com `__` (`__vendas`, `__ufs`, `__produtos`, `__clientes`,
  `__calendario`), fatos com sufixo `_item`, dimensões pelo nome da Semantic View.
- Datas **absolutas**. A base vai de 2024-01-01 a 2025-12-31.
- A pergunta de avaliação não pode ser parecida demais com uma de guia. Se for, ela mede memória,
  não entendimento.
- Resposta única: cuidado com empate em ranking.

### 4. Gere os arquivos derivados

```bash
pip install pyyaml "sqlfluff==4.5.0"
python3 eval/gerar_sql.py
```

Isso reescreve o bloco de verified queries do `03`, o gabarito físico do `04`, a tabela de tipos
do `05` e a lista do `eval/analyst_evaluation_config.yaml`. Não edite esses trechos à mão.

### 5. Rode o lint

```bash
sqlfluff lint sql/
```

O CI roda o mesmo comando em todo push e PR, sem credenciais Snowflake.

### 6. Teste na sua conta (trial)

1. Rode o `03` de novo e confira que a Semantic View compila.
2. Rode a consulta da sua pergunta no `04` e confira o número à mão em pelo menos um caso.
3. Pergunte no Cortex Analyst e compare.
4. Se puder, rode o `05` e cole a acurácia da sua pergunta no PR.

### 7. Abra o PR

Use o template. Conte qual é a definição de negócio, de onde ela vem (regra contábil, prática de
mercado) e o que ficou como `TODO(verificar)`.

## Outros tipos de contribuição

- **Bug** (algo não roda, número errado): template **Bug**, com o arquivo e a mensagem de erro
  completa. Não cole o identificador da sua conta.
- **Resultado de avaliação**: rodou o `05`? Abra um PR atualizando `eval/RESULTADOS.md` com os
  números reais, a região e a data.
- **Correção de sintaxe**: confirmou um `TODO(verificar)` numa conta real? Remova o TODO e diga no PR
  o que rodou.
