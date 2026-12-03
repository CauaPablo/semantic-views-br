# Roteiros dos vídeos

Três vídeos, gravados numa conta trial depois de rodar `00` → `06`. Regras para gravar:

- **Nenhum número inventado.** Todo valor que aparece na tela ou na narração sai da conta, na hora.
  Onde o roteiro diz `[R$ X]`, leia o número que apareceu.
- Esconda o identificador da conta e o e-mail (zoom no editor, barra lateral recolhida).
- Resolução 1920×1080, fonte do Snowsight em 125%, tema claro.
- Todos os dados são sintéticos ("Loja Exemplo"). Diga isso uma vez em cada vídeo.

Os GIFs saem dos próprios vídeos com `ffmpeg` (paleta gerada por trecho, 12 fps, 960 px de largura).

---

## Vídeo 1 — Demo em 60 segundos

**Onde entra no README:** seção "Demo em 60 segundos", no marcador `<!-- VIDEO_DEMO: ... -->`.
A thumbnail vai em `docs/assets/thumb-demo.png`.

| Tempo | Tela | Narração |
|---|---|---|
| 0:00–0:06 | Rosto ou título "Qual foi o faturamento de 2025?" | "Pergunta pra três pessoas qual foi o faturamento do ano. Você recebe três números." |
| 0:06–0:15 | Tabela `GOLD.FATO_VENDAS` com as colunas `vl_receita_bruta`, `vl_impostos`, `vl_devolucao`, `vl_receita_liquida` destacadas | "No Brasil, receita líquida é a bruta menos ICMS, PIS, COFINS, devoluções e descontos. Um LLM olhando a tabela não sabe disso." |
| 0:15–0:30 | CoWork, agente "Vendas Loja Exemplo". Digita: "Qual foi o faturamento líquido em 2025?" Resposta aparece. | "Aqui o agente usa uma Semantic View. Pergunto em português e ele responde [R$ X], dizendo que é receita líquida." |
| 0:30–0:42 | Digita: "Quanto vendemos em SP no último trimestre?" | "'Quanto vendemos' é sinônimo de receita líquida, e 'último trimestre' conta a partir do fim da base. Sem eu explicar nada." |
| 0:42–0:52 | Workspace com o `05`, resultado da acurácia por tipo | "E dá pra medir: 26 perguntas com gabarito, acurácia de [X%] nesta rodada." |
| 0:52–1:00 | README no GitHub | "Dados sintéticos, open source, roda numa conta trial em 15 minutos. Link na descrição." |

**Título do YouTube:** Receita líquida certa em português: Snowflake Semantic Views + CoWork em 60s

**Descrição do YouTube:**

```text
Uma pergunta em português, a receita líquida certa: ICMS, PIS, COFINS, devoluções e descontos já
descontados. É o kit open source semantic-views-br, com Snowflake Semantic Views, Cortex Analyst,
Cortex Agent e Snowflake CoWork.

Dados 100% sintéticos (empresa fictícia "Loja Exemplo"). Alíquotas ilustrativas, não use como
referência fiscal.

Código: https://github.com/CauaPablo/semantic-views-br

#Snowflake #SemanticViews #CortexAnalyst #DataSuperhero
```

**GIF** (a pergunta no CoWork, para o marcador `<!-- GIF_COWORK: ... -->` na seção "Teste no CoWork"):

```bash
ffmpeg -ss 00:00:15 -t 12 -i demo.mp4 \
  -vf "fps=12,scale=960:-1:flags=lanczos,split[s0][s1];[s0]palettegen[p];[s1][p]paletteuse" \
  -loop 0 docs/assets/cowork-pergunta.gif
```

**Thumbnail:**

```bash
ffmpeg -ss 00:00:20 -i demo.mp4 -frames:v 1 -vf "scale=1280:-1" docs/assets/thumb-demo.png
```

---

## Vídeo 2 — Quickstart em 5 minutos

**Onde entra no README:** seção "Quickstart em 15 minutos", no marcador `<!-- VIDEO_QUICKSTART: ... -->`.

| Tempo | Tela | Narração |
|---|---|---|
| 0:00–0:20 | README no GitHub, seção Quickstart | "Neste vídeo eu rodo o kit do zero numa conta trial. São sete scripts, na ordem. Use trial: Cortex consome crédito." |
| 0:20–0:50 | GitHub → Snowsight: Projects › Workspaces › criar a partir de repositório Git (ou importar os arquivos) | "Trago o repositório para uma Workspace do Snowsight. Dá pra conectar o Git ou subir os arquivos." |
| 0:50–1:30 | Roda `00_setup.sql` inteiro | "O 00 cria uma role, um warehouse X-SMALL que suspende em 60 segundos e o database SVBR_DEMO. Precisa de ACCOUNTADMIN só aqui." |
| 1:30–2:15 | Roda `01_dados_sinteticos.sql`, mostra a contagem final | "O 01 gera os dados com semente fixa. Todo mundo que roda tem exatamente os mesmos números: [N] notas, [N] itens." |
| 2:15–2:50 | Roda `02_pipeline.sql`, abre o grafo de Dynamic Tables | "O 02 cria o pipeline em Dynamic Tables. A regra de receita líquida mora na GOLD. A checagem do fim mostra diferença zero." |
| 2:50–3:30 | Roda `03_semantic_view.sql`, depois a consulta de teste com `SEMANTIC_VIEW()` | "O 03 é a Semantic View: 20 métricas, sinônimos em português, instruções e 39 verified queries." |
| 3:30–4:15 | Sobe o YAML no stage pela UI, roda o `05` (START, STATUS, resultado) | "O 05 roda a avaliação do Cortex Analyst com as 26 perguntas de gabarito. Aqui deu [X%]." |
| 4:15–4:45 | Roda `06_agente.sql`, abre o CoWork e faz uma pergunta | "O 06 cria o agente. Ele aparece no CoWork e responde em português." |
| 4:45–5:00 | Roda `99_cleanup.sql` | "Terminou? O 99 derruba tudo. Nada fica gastando crédito." |

**Título do YouTube:** Snowflake Semantic Views do zero numa conta trial (quickstart semantic-views-br)

**Descrição do YouTube:**

```text
Passo a passo para rodar o kit semantic-views-br numa conta trial do Snowflake: setup, dados
sintéticos, Dynamic Tables, Semantic View, avaliação do Cortex Analyst e Cortex Agent no CoWork.

00:00 O que vamos fazer
00:20 Trazendo o repositório para uma Workspace
00:50 00_setup
01:30 01_dados_sinteticos
02:15 02_pipeline (Dynamic Tables)
02:50 03_semantic_view
03:30 05_avaliacao
04:15 06_agente e CoWork
04:45 99_cleanup

Use uma conta trial: o Cortex consome créditos.
Dados 100% sintéticos. Alíquotas ilustrativas, não use como referência fiscal.

Código: https://github.com/CauaPablo/semantic-views-br
```

**GIF** (opcional, a Semantic View respondendo no teste do `03`, para o marcador
`<!-- GIF_SEMANTIC_VIEW: ... -->` na seção "Arquitetura"):

```bash
ffmpeg -ss 00:02:50 -t 10 -i quickstart.mp4 \
  -vf "fps=12,scale=960:-1:flags=lanczos,split[s0][s1];[s0]palettegen[p];[s1][p]paletteuse" \
  -loop 0 docs/assets/semantic-view-metrica.gif
```

---

## Vídeo 3 — Por dentro da Semantic View (5 a 8 minutos)

**Onde entra no README:** seção "Arquitetura", no marcador `<!-- VIDEO_POR_DENTRO: ... -->`.

| Tempo | Tela | Narração |
|---|---|---|
| 0:00–0:30 | `docs/arquitetura.md`, diagrama | "Neste vídeo eu abro a Semantic View do kit e mostro cada decisão: por que a métrica fica aqui e não no prompt." |
| 0:30–1:30 | `03_semantic_view.sql`, cláusulas `TABLES` e `RELATIONSHIPS` | "Cinco tabelas lógicas em cima da GOLD, com chave primária, e quatro relacionamentos da fato para as dimensões. O Analyst só faz join por aqui." |
| 1:30–2:30 | `FACTS` e `METRICS`, com `receita_liquida` destacada | "Fato é por linha, métrica é agregada. `receita_liquida` é uma soma de `vl_receita_liquida`. O prefixo vl_ existe por um motivo: se a coluna tivesse o mesmo nome da expressão semântica, a referência resolveria para a expressão." |
| 2:30–3:15 | `WITH SYNONYMS` de `receita_liquida` | "Os sinônimos são o português do time: faturamento, venda líquida, quanto vendemos. É isso que faz 'faturamento' cair na métrica certa." |
| 3:15–4:15 | `AI_SQL_GENERATION` e `AI_QUESTION_CATEGORIZATION` | "Instruções em texto: receita sem qualificador é líquida; período relativo conta a partir de 31/12/2025, porque a base não anda com o relógio; pergunta fora do escopo é recusada." |
| 4:15–5:30 | `eval/perguntas.yaml` → `gerar_sql.py` → bloco `AI_VERIFIED_QUERIES` | "As verified queries saem de um YAML só. Doze guiam o modelo, vinte e cinco viram gabarito. O script gera o bloco da view, o gabarito físico e o config da avaliação." |
| 5:30–6:30 | `05_avaliacao.sql`, resultado por tipo e a lista de falhas | "Na avaliação, a Snowflake tira as 26 de gabarito de uma cópia da view e pergunta. Aqui está a acurácia por tipo: [números]. E aqui as que erraram, com o SQL gerado ao lado do esperado." |
| 6:30–7:15 | Uma falha específica e o ajuste (sinônimo ou instrução) | "Quando erra, o conserto é na view: um sinônimo, uma instrução, uma verified query de guia. Não no prompt do usuário." |
| 7:15–7:45 | `CONTRIBUTING.md` | "Quer adicionar uma métrica? O CONTRIBUTING mostra o passo a passo. Abra uma issue." |

**Título do YouTube:** Por dentro de uma Snowflake Semantic View: métricas, sinônimos e avaliação do Cortex Analyst

**Descrição do YouTube:**

```text
Abrindo, cláusula por cláusula, a Semantic View do kit semantic-views-br: tabelas lógicas,
relacionamentos, fatos, métricas, sinônimos em português, instruções personalizadas e verified
queries. No fim, a avaliação do Cortex Analyst com 26 perguntas de gabarito e como corrigir quando
ele erra.

00:00 Introdução
00:30 Tabelas e relacionamentos
01:30 Fatos e métricas
02:30 Sinônimos
03:15 Instruções personalizadas
04:15 Verified queries a partir de um YAML
05:30 Avaliação
06:30 Corrigindo uma falha
07:15 Como contribuir

Dados 100% sintéticos. Alíquotas ilustrativas, não use como referência fiscal.

Código: https://github.com/CauaPablo/semantic-views-br
```

**GIF:** este vídeo não gera GIF para o README. Se quiser um para post, use o trecho de 1:30–2:30:

```bash
ffmpeg -ss 00:01:30 -t 10 -i por-dentro.mp4 \
  -vf "fps=12,scale=960:-1:flags=lanczos,split[s0][s1];[s0]palettegen[p];[s1][p]paletteuse" \
  -loop 0 docs/assets/por-dentro-metrica.gif
```

---

## Checklist depois de gravar

- [ ] Números da narração conferidos com a conta.
- [ ] Identificador da conta e e-mail fora da tela.
- [ ] GIFs abaixo de 10 MB (o GitHub não mostra acima disso). Se passar, baixe `fps` para 10 ou `scale` para 800.
- [ ] Marcadores `<!-- VIDEO_... -->` e `<!-- GIF_... -->` substituídos pela mídia, não só apagados.
- [ ] `eval/RESULTADOS.md` com os números da mesma rodada mostrada no vídeo.
