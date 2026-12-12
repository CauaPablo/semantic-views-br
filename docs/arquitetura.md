# Arquitetura

```mermaid
flowchart TB
    subgraph G["01 · Gerador (SQL puro)"]
        GEN["GENERATOR() + SORTEIO(semente, campo, id)<br/>MD5 determinístico"]
    end
    subgraph RAW["SVBR_DEMO.RAW · tabelas"]
        UFS[UFS<br/>região · ICMS ilustrativo]
        CAL[CALENDARIO]
        CLI[CLIENTES]
        PRO[PRODUTOS]
        NF[NOTAS_FISCAIS]
        IT[ITENS_NOTA]
        DEV[DEVOLUCOES]
    end
    subgraph SILVER["SVBR_DEMO.SILVER · Dynamic Tables · TARGET_LAG = DOWNSTREAM"]
        SN[NOTAS<br/>status e canal padronizados]
        SD[DEVOLUCOES_POR_ITEM]
        SI[ITENS_ENRIQUECIDOS<br/>item + nota + custo + ICMS + devolução]
    end
    subgraph GOLD["SVBR_DEMO.GOLD · Dynamic Tables · TARGET_LAG = 1 day"]
        F[FATO_VENDAS<br/>vl_receita_bruta · vl_deducoes<br/>vl_receita_liquida · vl_margem_bruta]
        DC[DIM_CLIENTE]
        DP[DIM_PRODUTO]
        DU[DIM_UF]
        DCAL[DIM_CALENDARIO]
    end
    subgraph SEM["SVBR_DEMO.SEMANTIC"]
        SV[[VENDAS_BR<br/>19 métricas · sinônimos PT-BR<br/>instruções · 39 verified queries]]
        AG[AGENTE_VENDAS_BR<br/>Cortex Agent]
    end
    subgraph EVAL["SVBR_DEMO.EVAL"]
        ST[(stage CONFIG_AVALIACAO)]
        RES[RESULTADO_ULTIMA_RODADA]
    end

    GEN --> RAW
    NF --> SN
    DEV --> SD
    IT & SN & SD & PRO & UFS --> SI
    SI --> F
    CLI & UFS --> DC
    PRO --> DP
    UFS --> DU
    CAL --> DCAL
    F & DC & DP & DU & DCAL --> SV
    SV --> CA[Cortex Analyst]
    SV --> AG --> CW[Snowflake CoWork]
    ST --> EX[EXECUTE_AI_EVALUATION] --> RES
    SV -. 26 VQs de avaliação .-> EX
```

## Por que cada camada existe

**RAW** imita o que chega de um ERP: notas, itens e devoluções separados, canal em minúsculo,
status como texto. Nada de regra de negócio aqui.

**SILVER** limpa e junta. Padroniza canal e status, agrega devoluções por item e coloca numa linha
só tudo que a regra precisa (preço, desconto, custo, alíquota de ICMS da UF de destino, quantidade
devolvida). As Dynamic Tables usam `TARGET_LAG = DOWNSTREAM`: só atualizam quando a GOLD pede.

**GOLD** aplica a regra de negócio uma vez, no grão de item. Notas canceladas continuam na tabela,
com todas as medidas zeradas e o valor em `VL_CANCELADO`, para dar pra contar cancelamento sem
contaminar a receita. As medidas têm prefixo técnico (`vl_`, `qt_`).

**Semantic View** traduz a GOLD para a língua do negócio. É aqui que `vl_receita_liquida` vira a
métrica `receita_liquida`, com os sinônimos "faturamento", "venda líquida", "quanto vendemos".
Também ficam aqui as instruções ("receita" sem qualificador é líquida; períodos relativos contam a
partir de 31/12/2025) e as verified queries.

**Cortex Analyst / Agent / CoWork** só consomem a Semantic View. Nenhum deles conhece a regra de
receita líquida: eles escolhem a métrica, e a métrica já está certa.

## Decisões que valem explicar

| Decisão | Por quê |
|---|---|
| Sorteio por `MD5(semente, campo, id)` em vez de `RANDOM(seed)` | A doc do `RANDOM` diz que ele não garante os mesmos valores entre execuções, mesmo com seed. Com MD5, qualquer conta gera exatamente os mesmos dados, e o gabarito da avaliação vale para todo mundo. |
| Pesos inteiros nos sorteios ponderados | Soma de ponto flutuante em paralelo pode mudar na última casa e trocar um registro de faixa. Inteiro não muda. |
| Grão de item na fato | É o grão em que imposto e devolução acontecem. O ticket médio usa `COUNT(DISTINCT nota)`. |
| Impostos arredondados por item | É como uma nota fiscal faz. A diferença para "alíquota × total" é de centavos e está documentada. |
| Devolução na data da venda | Deixa "receita de dezembro" estável. A contrapartida está nas limitações do README. |
| Prefixo `vl_`/`qt_` na GOLD | Na Semantic View, um nome que é ao mesmo tempo coluna e expressão semântica resolve para a expressão. Sem o prefixo, o fato `receita_liquida_item AS receita_liquida` apontaria para a métrica. |
| Todas as VQs dentro da view, avaliação seleciona 26 | É como a avaliação do Cortex Analyst funciona: o conjunto avaliado são as verified queries da view, e as selecionadas saem de uma cópia temporária durante a rodada. |
| `eval/perguntas.yaml` como fonte única | O bloco de VQs do `03`, o gabarito do `04`, a tabela de tipos do `05` e a lista do config de avaliação são gerados por `eval/gerar_sql.py`. Ninguém edita quatro lugares à mão. |
| Datas absolutas nas VQs | Recomendação da doc de avaliação: pergunta relativa ("último trimestre") faz o gabarito andar com o tempo. A instrução da view fixa o "hoje" em 31/12/2025. |

## Objetos criados

| Objeto | Tipo | Script |
|---|---|---|
| `SVBR_ROLE` | role | `00` |
| `SVBR_WH` | warehouse X-SMALL, auto suspend 60 s | `00` |
| `SVBR_DEMO` + schemas `RAW`, `SILVER`, `GOLD`, `SEMANTIC`, `EVAL` | database | `00` |
| `RAW.SORTEIO`, `RAW.SORTEIO_INTEIRO` | funções SQL | `01` |
| 7 tabelas em `RAW` | tabelas | `01` |
| 3 em `SILVER`, 5 em `GOLD` | Dynamic Tables | `02` |
| `SEMANTIC.VENDAS_BR` | Semantic View | `03` |
| `EVAL.FORMATO_YAML`, `EVAL.CONFIG_AVALIACAO`, `EVAL.PERGUNTAS`, `EVAL.RESULTADO_ULTIMA_RODADA` | file format, stage, tabelas | `05` |
| `SEMANTIC.AGENTE_VENDAS_BR` | Cortex Agent | `06` |

O `99_cleanup.sql` derruba o database (que leva tudo acima), o warehouse e a role.
