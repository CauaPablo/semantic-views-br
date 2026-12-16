# Primeira rodada numa conta trial

Roteiro para rodar o kit do zero numa conta trial, fechar os `TODO(verificar)` e preencher o
[`eval/RESULTADOS.md`](../eval/RESULTADOS.md) com números reais. Leva umas 2 horas, contando o
tempo de espera da avaliação.

> **Validado em 14/12/2026:** do `00` ao `04` rodaram sem alteração numa conta Azure Brazil South,
> sem cross-region (ver [Validação](../README.md#validação) no README). O que falta é o `05` e o `06`.

Anote tudo num arquivo de texto enquanto roda: cada erro (mensagem completa), a linha do script e
o que você mudou para passar. Essas anotações viram os commits de correção.

## 0. Criar a conta trial (10 min)

1. Cadastre-se em <https://signup.snowflake.com>. A trial dura 30 dias ou até acabarem os créditos
   grátis, o que vier primeiro, e não pede cartão no cadastro
   ([doc](https://docs.snowflake.com/en/user-guide/admin-trial-account)).
2. Escolha:
   - **Edição:** Enterprise.
   - **Nuvem e região:** AWS US West 2 (Oregon) ou AWS US East 1 (Virginia). São regiões onde o
     Cortex Analyst roda nativo, sem inferência cross-region
     ([doc](https://docs.snowflake.com/en/user-guide/snowflake-cortex/cortex-analyst)).
3. **Cadastre um cartão de crédito na conta.** Nas trials self-service, os recursos de IA vêm
   desligados até você adicionar um cartão. Adicionar o cartão não encerra a trial nem a torna
   paga, e o uso continua saindo dos créditos grátis
   ([doc](https://docs.snowflake.com/en/user-guide/admin-trial-account)). Sem isso, o `03` até
   cria a view, mas o `05` e o `06` não funcionam.
4. Traga o repositório para uma Workspace do Snowsight (Projects › Workspaces, a partir do
   repositório Git ou importando os arquivos de `sql/`).

## 1. `00_setup.sql`

Rode inteiro como ACCOUNTADMIN.

| Ponto a conferir | Se der erro |
|---|---|
| `EXECUTE IMMEDIATE $svbr_grant_sql` (validado em 14/12/2026) | Rode na mão `GRANT ROLE SVBR_ROLE TO USER "<seu_usuario>";` e abra uma issue com a mensagem. |
| `SHOW SCHEMAS` no fim lista `RAW`, `SILVER`, `GOLD`, `SEMANTIC`, `EVAL` | — |

## 2. `01_dados_sinteticos.sql` e `02_pipeline.sql`

- O fim do `01` (seção 10, "Conferência dos volumes") mostra quantas linhas cada tabela tem.
  **Anote os números**: com a semente fixa, todo mundo tem que ter os mesmos.
- O fim do `02` mostra o fechamento por ano. **Todas as colunas de diferença têm que dar 0.**
  Se alguma não der, pare e me mande o resultado: é bug na regra da GOLD.
- Se as Dynamic Tables ainda estiverem atualizando, espere o primeiro refresh terminar
  (aparece no Snowsight, na tela de Dynamic Tables) antes de seguir.

## 3. `03_semantic_view.sql`

O `CREATE SEMANTIC VIEW` passou sem alteração na validação de 14/12/2026, o que fechou os pontos 1, 3 e 4
abaixo. Se mesmo assim falhar na sua conta, a mensagem diz qual é:

| TODO | O que tentar se falhar |
|---|---|
| 1. `COUNT(DISTINCT IFF(...))` como métrica | Trocar por `SUM(IFF(..., 1, 0))` sobre um fato por nota, ou mover a contagem para uma coluna da GOLD. |
| 2. `JOIN` entre tabelas lógicas no SQL das VQs (**ainda aberto**: só o `05` confirma) | Reescrever a VQ afetada usando só `__vendas` (a fato já tem UF, canal e data) e anotar quais VQs mudaram. |
| 3. Aspas `''` dentro do SQL das VQs | Trocar o delimitador da string da VQ por `$$ ... $$`. |
| 4. Dimensões com o mesmo nome em tabelas diferentes (`cliente_id`, `produto_id`) | Renomear o lado de `vendas` para `vendas.cliente_id_nota` / `produto_id_item`. |

As VQs são geradas: a correção vai em `eval/perguntas.yaml` ou em `eval/gerar_sql.py`, nunca à mão
no `03`. Se for o caso, só me mande o erro que eu corrijo no gerador.

No fim do `03` tem uma consulta de teste com `SEMANTIC_VIEW()`. Ela tem que devolver receita
bruta, deduções, líquida, margem e ticket por ano, sem erro.

## 4. `04_verified_queries.sql`

É o gabarito físico. Rode e guarde a resposta de `aval_07` (faturamento líquido de 2025): é o
número que o agente tem que dar no CoWork. O valor esperado é **R$ 47.233.239,28** (2024:
R$ 42.593.387,22).

## 5. `05_avaliacao.sql` (30 a 60 min, a maior parte esperando)

1. Rode até o `LIST @SVBR_DEMO.EVAL.CONFIG_AVALIACAO`.
2. Suba `eval/analyst_evaluation_config.yaml` pela UI: Ingestion › Add Data › Load files into a
   Stage › `SVBR_DEMO.EVAL.CONFIG_AVALIACAO`. Confira no `LIST` que o nome está exato, sem `.gz`.
3. Rode o `START`. Depois rode o `STATUS` de tempos em tempos até `COMPLETED` (ou
   `PARTIALLY_COMPLETED`).
4. Rode a seção 5 (resultados) e as duas consultas da seção 6.

| TODO | Como fechar |
|---|---|
| `analyst_name: "VENDAS_BR"` no YAML | Se a rodada não achar a view, troque por `SVBR_DEMO.SEMANTIC.VENDAS_BR`, suba de novo e use outro `run_name`. |
| Colunas do `STATUS` | Anote as colunas que vieram (um print serve). |
| Escala de `EVAL_AGG_SCORE` | Veja os valores na `RESULTADO_ULTIMA_RODADA`. Se não for 0 a 1, o resumo da seção 6 precisa de ajuste: me mande alguns valores. |

**Exporte para CSV** as duas consultas da seção 6 (acurácia por tipo e perguntas que falharam).
É com elas que o `RESULTADOS.md` é preenchido.

Também anote: o `run_name`, a data, a região da conta e se a inferência cross-region estava
ligada.

## 6. `06_agente.sql` e o CoWork

| TODO | Se der erro |
|---|---|
| `execution_environment` dentro de `tool_resources` | Apague as 3 linhas do bloco, rode de novo e escolha o warehouse `SVBR_WH` na UI do agente. |
| Corpo do `DATA_AGENT_RUN` no teste | Anote o erro. O teste pelo CoWork já basta para validar o agente. |

Depois:

1. Se a conta tiver o objeto `SNOWFLAKE_INTELLIGENCE_OBJECT_DEFAULT`, rode o bloco comentado de
   publicação como ACCOUNTADMIN.
2. Abra o CoWork, escolha "Vendas Loja Exemplo" e faça as 5 perguntas do fim do `06`.
3. Confira se a resposta de "Qual foi o faturamento líquido em 2025?" é igual ao `aval_07` do `04`.

### Gravação para o README

Grave a tela (QuickTime ou Cmd+Shift+5) enquanto faz as perguntas 1 e 2 no CoWork. Esconda o
identificador da conta e o e-mail. O roteiro completo dos vídeos e os comandos de `ffmpeg` estão em
[`docs/video-roteiros.md`](video-roteiros.md).

## 7. O que me mandar

- As anotações de erro (mensagem + script + o que você mudou).
- Os volumes do fim do `01` e o fechamento do `02`.
- Os dois CSVs do `05`, mais `run_name`, data e região.
- A resposta do `aval_07` no `04` e a do agente no CoWork.
- O vídeo (mp4).

Com isso eu abro os PRs: um corrigindo cada TODO que falhou, um com o `RESULTADOS.md`
preenchido e um trocando as demos pela gravação.

## 8. Limpeza

Quando terminar (e depois de gravar), rode `sql/99_cleanup.sql`. Ele derruba tudo o que o kit
criou.
