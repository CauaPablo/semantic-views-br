"""Gera as demos animadas (SVG + SMIL) do README em docs/assets/."""
import sys
from pathlib import Path
from xml.sax.saxutils import escape

OUT = Path(sys.argv[1])

BG, CARD, LINE = "#0d1117", "#161b22", "#30363d"
TXT, DIM, ACC, OK, YEL = "#e6edf3", "#8b949e", "#29b5e8", "#3fb950", "#d29922"
SANS = "-apple-system,BlinkMacSystemFont,'Segoe UI',Helvetica,Arial,sans-serif"
MONO = "ui-monospace,SFMono-Regular,Menlo,Consolas,monospace"


def svg(w, h, dur, body, title):
    return f"""<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}" role="img" aria-label="{escape(title)}">
<title>{escape(title)}</title>
<rect width="{w}" height="{h}" rx="12" fill="{BG}"/>
<rect width="0" height="0"><animate id="loop" attributeName="x" from="0" to="0" dur="{dur}s" begin="0;loop.end"/></rect>
{body}
</svg>
"""


def show(t, out=None):
    """Aparece em t s depois do início de cada volta; some em `out` (se dado)."""
    a = (f'<set attributeName="opacity" to="0" begin="loop.begin"/>'
         f'<animate attributeName="opacity" values="0;1" begin="loop.begin+{t}s" dur="0.4s" fill="freeze"/>')
    if out is not None:
        a += f'<animate attributeName="opacity" values="1;0" begin="loop.begin+{out}s" dur="0.4s" fill="freeze"/>'
    return a


def text(x, y, s, size=15, color=TXT, weight=400, mono=False, anchor="start", anim="", op=None):
    o = f' opacity="{op}"' if op is not None else ""
    return (f'<text x="{x}" y="{y}" font-family="{MONO if mono else SANS}" font-size="{size}" '
            f'fill="{color}" font-weight="{weight}" text-anchor="{anchor}"{o} xml:space="preserve">{escape(s)}{anim}</text>')


def header(w, titulo, direita):
    return (f'<rect x="0" y="0" width="{w}" height="44" rx="12" fill="{CARD}"/>'
            f'<rect x="0" y="32" width="{w}" height="12" fill="{CARD}"/>'
            f'<line x1="0" y1="44" x2="{w}" y2="44" stroke="{LINE}"/>'
            + "".join(f'<circle cx="{20 + i * 18}" cy="22" r="6" fill="{c}"/>'
                      for i, c in enumerate(["#f85149", YEL, OK]))
            + text(84, 27, titulo, 14, DIM, 600)
            + text(w - 20, 27, direita, 13, DIM, anchor="end"))


def rodape(w, h, s):
    return text(w / 2, h - 16, s, 12, DIM, anchor="middle")


# ---------------------------------------------------------------- 1. CoWork
def demo_cowork():
    w, h, dur = 880, 520, 18
    perg = "Qual foi o faturamento líquido em 2025?"
    b = [header(w, "Agente · Vendas Loja Exemplo", "dados sintéticos")]
    # pergunta digitada
    b.append(f'<clipPath id="tp"><rect x="470" y="66" height="40" width="0">'
             f'<set attributeName="width" to="0" begin="loop.begin"/>'
             f'<animate attributeName="width" values="0;380" begin="loop.begin+0.6s" dur="2s" fill="freeze"/>'
             f'</rect></clipPath>')
    b.append(f'<g opacity="0">{show(0.3)}<rect x="460" y="64" width="400" height="44" rx="14" fill="{ACC}" fill-opacity="0.18" stroke="{ACC}" stroke-opacity="0.5"/></g>')
    b.append(f'<g clip-path="url(#tp)">{text(480, 92, perg, 16)}</g>')
    # raciocínio
    passos = [("Ferramenta: VENDAS_BR (Cortex Analyst sobre a Semantic View)", 3.2),
              ("“faturamento líquido” → métrica receita_liquida (sinônimo)", 4.2),
              ("Período: 01/01/2025 a 31/12/2025", 5.2)]
    for i, (s, t) in enumerate(passos):
        y = 150 + i * 28
        b.append(f'<g opacity="0">{show(t)}<circle cx="34" cy="{y - 5}" r="4" fill="{ACC}"/>{text(48, y, s, 15, DIM)}</g>')
    # SQL
    sql = ["SELECT ROUND(SUM(receita_liquida_item), 2) AS receita_liquida",
           "FROM __vendas",
           "WHERE data_emissao BETWEEN '2025-01-01' AND '2025-12-31'"]
    g = [f'<rect x="24" y="238" width="832" height="104" rx="8" fill="{CARD}" stroke="{LINE}"/>',
         text(40, 260, "SQL (nomes lógicos da Semantic View)", 12, DIM)]
    g += [text(40, 284 + i * 22, s, 14, "#a5d6ff", mono=True) for i, s in enumerate(sql)]
    b.append(f'<g opacity="0">{show(6.6)}{"".join(g)}</g>')
    # resposta
    r = [f'<rect x="24" y="362" width="620" height="100" rx="14" fill="{CARD}" stroke="{OK}" stroke-opacity="0.6"/>',
         text(44, 392, "Receita líquida em 2025: R$ 47.233.239,28", 17, TXT, 600),
         text(44, 418, "= receita bruta − ICMS − PIS − COFINS − devoluções − descontos", 14, DIM),
         text(44, 442, "Alíquotas ilustrativas, não use como referência fiscal.", 13, YEL)]
    b.append(f'<g opacity="0">{show(8.6)}{"".join(r)}</g>')
    b.append(rodape(w, h, "Receita líquida da base sintética do kit (semente fixa), conferida em 14/12/2026. Fluxo do agente ilustrativo."))
    return svg(w, h, dur, "\n".join(b), "Demo: pergunta em português no agente, resposta com a receita líquida")


# ---------------------------------------------------------- 2. Quickstart
def demo_quickstart():
    passos = [
        ("00_setup.sql", "role, warehouse X-SMALL (suspende em 60 s), database SVBR_DEMO"),
        ("01_dados_sinteticos.sql", "Loja Exemplo: clientes, produtos, notas, itens, devoluções"),
        ("02_pipeline.sql", "Dynamic Tables RAW → SILVER → GOLD com a regra de receita"),
        ("03_semantic_view.sql", "VENDAS_BR: 24 métricas, sinônimos PT-BR, 49 verified queries"),
        ("04_verified_queries.sql", "gabarito executável das perguntas"),
        ("05_avaliacao.sql", "Cortex Analyst responde as 31 perguntas, acurácia por tipo"),
        ("06_agente.sql", "AGENTE_VENDAS_BR pronto para perguntar no CoWork"),
        ("99_cleanup.sql", "quando terminar: derruba tudo"),
    ]
    w, h, passo, ini = 880, 420, 1.3, 0.8
    dur = round(ini + passo * len(passos) + 4, 1)
    b = [header(w, "Workspace do Snowsight · um script por vez", "~15 min numa conta trial")]
    for i, (arq, desc) in enumerate(passos):
        y = 82 + i * 38
        t = ini + i * passo
        b.append(f'<rect x="20" y="{y - 22}" width="840" height="32" rx="6" fill="{CARD}" opacity="0">'
                 f'{show(t, t + passo)}</rect>')
        b.append(f'<circle cx="40" cy="{y - 6}" r="7" fill="none" stroke="{LINE}" stroke-width="2"/>')
        b.append(f'<g opacity="0">{show(t + passo * 0.7)}<circle cx="40" cy="{y - 6}" r="8" fill="{OK}"/>'
                 f'<path d="M36 {y - 6} l3 3 l5 -6" stroke="{BG}" stroke-width="2" fill="none"/></g>')
        cor = DIM if arq.startswith("99") else TXT
        b.append(text(60, y, arq, 14, cor, 600, mono=True))
        b.append(text(290, y, desc, 14, DIM))
    b.append(rodape(w, h, "Ilustração da ordem dos scripts. Passo a passo completo no Quickstart abaixo."))
    return svg(w, h, dur, "\n".join(b), "Quickstart: os scripts 00 a 06 rodados em ordem")


# ------------------------------------------------------- 3. Semântica
def demo_semantica():
    w, h, dur = 880, 470, 16
    b = [header(w, "Como a Semantic View entende a pergunta", "VENDAS_BR")]
    b.append(text(w / 2, 88, "“Quanto vendemos em SP no último trimestre?”", 20, TXT, 600, anchor="middle"))
    maps = [("Quanto vendemos", "métrica receita_liquida", "sinônimo definido na view", 1.5),
            ("em SP", "dimensão uf_destino = 'SP'", "UF de destino da nota", 3.0),
            ("no último trimestre", "01/10/2025 a 31/12/2025", "a base termina em 31/12/2025", 4.5)]
    for i, (de, para, nota, t) in enumerate(maps):
        y = 140 + i * 56
        g = [f'<rect x="40" y="{y - 24}" width="230" height="38" rx="19" fill="{YEL}" fill-opacity="0.15" stroke="{YEL}" stroke-opacity="0.6"/>',
             text(155, y + 1, de, 15, TXT, 600, anchor="middle"),
             f'<path d="M285 {y - 5} H355" stroke="{DIM}" stroke-width="2"/><path d="M350 {y - 10} l8 5 l-8 5" fill="{DIM}"/>',
             f'<rect x="370" y="{y - 24}" width="470" height="38" rx="8" fill="{CARD}" stroke="{ACC}" stroke-opacity="0.6"/>',
             text(386, y + 1, para, 15, "#a5d6ff", mono=True),
             text(828, y + 1, nota, 12, DIM, anchor="end")]
        b.append(f'<g opacity="0">{show(t)}{"".join(g)}</g>')
    sql = ["SELECT ROUND(SUM(receita_liquida_item), 2) AS receita_liquida",
           "FROM __vendas",
           "WHERE uf_destino = 'SP'",
           "  AND data_emissao BETWEEN '2025-10-01' AND '2025-12-31'"]
    g = [f'<rect x="40" y="310" width="800" height="118" rx="8" fill="{CARD}" stroke="{LINE}"/>',
         text(56, 330, "Verified query aval_08 (gabarito da avaliação)", 12, DIM)]
    g += [text(56, 354 + i * 21, s, 14, "#a5d6ff", mono=True) for i, s in enumerate(sql)]
    b.append(f'<g opacity="0">{show(6.3)}{"".join(g)}</g>')
    b.append(rodape(w, h, "Sinônimos, instruções e verified queries ficam na Semantic View, não no prompt."))
    return svg(w, h, dur, "\n".join(b), "Como a Semantic View traduz a pergunta em métrica, filtro e período")


for nome, f in [("demo-cowork.svg", demo_cowork), ("demo-quickstart.svg", demo_quickstart),
                ("demo-semantica.svg", demo_semantica)]:
    (OUT / nome).write_text(f(), encoding="utf-8")
    print(nome, len((OUT / nome).read_bytes()), "bytes")
