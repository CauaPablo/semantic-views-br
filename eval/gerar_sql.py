#!/usr/bin/env python3
"""Gera as verified queries do sql/03 e o gabarito físico do sql/04.

Fonte única: eval/perguntas.yaml. Uso, da raiz do repo:

    pip install pyyaml "sqlfluff==4.5.0"
    python3 eval/gerar_sql.py

O que faz:
  1. Reescreve o bloco entre os marcadores ">>> VERIFIED QUERIES" e
     "<<< VERIFIED QUERIES" do sql/03_semantic_view.sql com a cláusula
     AI_VERIFIED_QUERIES (guia + avaliação).
  2. Reescreve sql/04_verified_queries.sql com as mesmas consultas traduzidas
     para as tabelas físicas da GOLD, para conferir as respostas no worksheet.
  3. Reescreve a lista de perguntas do eval/analyst_evaluation_config.yaml
     (só o grupo "avaliacao").
  4. Reescreve a tabela de tipos de pergunta do sql/05_avaliacao.sql.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

import sqlfluff
import yaml

RAIZ = Path(__file__).resolve().parent.parent
PERGUNTAS = RAIZ / "eval" / "perguntas.yaml"
SQL_03 = RAIZ / "sql" / "03_semantic_view.sql"
SQL_04 = RAIZ / "sql" / "04_verified_queries.sql"
CONFIG_EVAL = RAIZ / "eval" / "analyst_evaluation_config.yaml"
SQL_05 = RAIZ / "sql" / "05_avaliacao.sql"

INICIO = "-- >>> VERIFIED QUERIES (gerado por eval/gerar_sql.py a partir de eval/perguntas.yaml) >>>"
FIM = "-- <<< VERIFIED QUERIES <<<"

# Tabela lógica -> tabela física
TABELAS = {
    "__vendas": "SVBR_DEMO.GOLD.FATO_VENDAS",
    "__clientes": "SVBR_DEMO.GOLD.DIM_CLIENTE",
    "__produtos": "SVBR_DEMO.GOLD.DIM_PRODUTO",
    "__ufs": "SVBR_DEMO.GOLD.DIM_UF",
    "__calendario": "SVBR_DEMO.GOLD.DIM_CALENDARIO",
}

# Fato lógico -> coluna física (o resto das colunas tem o mesmo nome nos dois lados)
FATOS = {
    "quantidade_item": "qt_vendida",
    "quantidade_devolvida_item": "qt_devolvida",
    "preco_unitario_item": "vl_preco_unitario",
    "receita_bruta_item": "vl_receita_bruta",
    "valor_desconto_item": "vl_desconto",
    "valor_devolucao_item": "vl_devolucao",
    "valor_icms_item": "vl_icms",
    "valor_pis_item": "vl_pis",
    "valor_cofins_item": "vl_cofins",
    "valor_impostos_item": "vl_impostos",
    "deducoes_item": "vl_deducoes",
    "receita_liquida_item": "vl_receita_liquida",
    "cmv_item": "vl_cmv",
    "margem_bruta_item": "vl_margem_bruta",
    "valor_cancelado_item": "vl_cancelado",
}


def literal(texto: str) -> str:
    """String literal do Snowflake: aspas simples dobradas."""
    return "'" + texto.replace("'", "''") + "'"


def para_fisico(sql: str) -> str:
    for logico, fisico in {**TABELAS, **FATOS}.items():
        sql = re.sub(rf"\b{re.escape(logico)}\b", fisico, sql)
    return sql


def bloco_vqs(vqs: list[dict]) -> str:
    itens = []
    for vq in vqs:
        sql = vq["sql"].strip()
        sql_indentado = "\n".join("        " + linha if linha else "" for linha in sql.splitlines())
        itens.append(
            f"    {vq['id']} AS (\n"
            f"        QUESTION {literal(vq['pergunta'])}\n"
            f"        SQL {literal(chr(10) + sql_indentado + chr(10) + '    ')}\n"
            f"    )"
        )
    return "AI_VERIFIED_QUERIES (\n" + ",\n".join(itens) + "\n)"


def gerar_04(dados: dict) -> str:
    cabecalho = """-- =============================================================================
-- semantic-views-br | 04_verified_queries.sql
-- GERADO por eval/gerar_sql.py a partir de eval/perguntas.yaml. Não edite à mão.
--
-- As verified queries vivem dentro da Semantic View (cláusula
-- AI_VERIFIED_QUERIES do 03_semantic_view.sql), escritas com nomes lógicos
-- (__vendas, receita_liquida_item...). Este arquivo traz as MESMAS consultas
-- traduzidas para as tabelas físicas da GOLD: rode no worksheet para ver a
-- resposta certa de cada pergunta antes de perguntar ao Cortex Analyst.
--
-- Valores esperados (semente fixa; conferidos numa conta real em 14/12/2026):
--   aval_07 (receita líquida de 2025) = R$ 47.233.239,28
--   receita líquida total de 2024     = R$ 42.593.387,22
-- Se a sua conta der outro número, confira o fechamento no fim do 02.
--
-- Doc: https://docs.snowflake.com/en/user-guide/views-semantic/verified-query-repository
-- =============================================================================

USE ROLE SVBR_ROLE;
USE WAREHOUSE SVBR_WH;
"""
    partes = [cabecalho]
    for grupo, titulo in (("guia", "GUIA (ficam na view e guiam o Analyst)"),
                          ("avaliacao", "AVALIAÇÃO (gabarito do 05_avaliacao.sql)")):
        partes.append(f"\n-- {'=' * 77}\n-- {titulo}\n-- {'=' * 77}\n")
        for vq in dados[grupo]:
            tipo = f" [{vq['tipo']}]" if "tipo" in vq else ""
            partes.append(f"\n-- {vq['id']}{tipo}\n-- {vq['pergunta']}\n{para_fisico(vq['sql'].strip())};\n")
    return "".join(partes)


def item_yaml(pergunta: str) -> str:
    """Pergunta como item de lista YAML, numa linha só.

    Sem width, o safe_dump quebra a string perto de 80 colunas, e a pergunta
    sairia cortada no config (a rodada do 05 não acharia a VQ).
    """
    linhas = yaml.safe_dump(pergunta, allow_unicode=True, width=10**9).splitlines()
    linhas = [linha for linha in linhas if linha != "..."]
    if len(linhas) != 1:
        sys.exit(f"Pergunta não cabe numa linha de YAML: {pergunta!r}")
    return linhas[0]


def gerar_config(dados: dict) -> str:
    texto = CONFIG_EVAL.read_text(encoding="utf-8")
    inicio = "    verified_queries:\n"
    fim = "  # <<< fim da lista gerada"
    if inicio not in texto or fim not in texto:
        sys.exit(f"Marcadores não encontrados em {CONFIG_EVAL}")
    lista = "".join(f"      - {item_yaml(vq['pergunta'])}\n" for vq in dados["avaliacao"])
    antes = texto[: texto.index(inicio) + len(inicio)]
    depois = texto[texto.index(fim):]
    return antes + lista + depois


def substituir_bloco(texto: str, inicio: str, fim: str, conteudo: str, arquivo: Path) -> str:
    if inicio not in texto or fim not in texto:
        sys.exit(f"Marcadores não encontrados em {arquivo}")
    antes = texto[: texto.index(inicio) + len(inicio)]
    depois = texto[texto.index(fim):]
    return antes + "\n" + conteudo + "\n" + depois


def bloco_perguntas_05(dados: dict) -> str:
    linhas = [
        f"    (\n        {literal(vq['id'])},\n        {literal(vq['tipo'])},\n        {literal(vq['pergunta'])}\n    )"
        for vq in dados["avaliacao"]
    ]
    return ",\n".join(linhas)


def main() -> None:
    dados = yaml.safe_load(PERGUNTAS.read_text(encoding="utf-8"))
    vqs = dados["guia"] + dados["avaliacao"]

    ids = [vq["id"] for vq in vqs]
    perguntas = [vq["pergunta"] for vq in vqs]
    if len(set(ids)) != len(ids) or len(set(perguntas)) != len(perguntas):
        sys.exit("IDs e perguntas precisam ser únicos.")

    texto = SQL_03.read_text(encoding="utf-8")
    if INICIO not in texto or FIM not in texto:
        sys.exit(f"Marcadores não encontrados em {SQL_03}")
    antes = texto[: texto.index(INICIO) + len(INICIO)]
    depois = texto[texto.index(FIM):]
    SQL_03.write_text(antes + "\n" + bloco_vqs(vqs) + "\n" + depois, encoding="utf-8")

    # O 04 passa pelo SQLFluff com a config do repo, para o lint do CI passar.
    SQL_04.write_text(sqlfluff.fix(gerar_04(dados), config_path=str(RAIZ / ".sqlfluff")), encoding="utf-8")

    texto_05 = SQL_05.read_text(encoding="utf-8")
    SQL_05.write_text(
        substituir_bloco(texto_05, "    -- >>> PERGUNTAS (gerado por eval/gerar_sql.py) >>>",
                         "    -- <<< PERGUNTAS <<<", bloco_perguntas_05(dados), SQL_05),
        encoding="utf-8",
    )

    if CONFIG_EVAL.exists():
        CONFIG_EVAL.write_text(gerar_config(dados), encoding="utf-8")

    print(f"{len(dados['guia'])} VQs de guia + {len(dados['avaliacao'])} de avaliação geradas.")


if __name__ == "__main__":
    main()
