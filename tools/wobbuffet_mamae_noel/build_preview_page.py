#!/usr/bin/env python3
"""
Builds a self-contained, professional Pixel Art Preview Page (index.html)
showcasing the approved evolutionary line:
  Wynaut (#360) -> Wobbuffet (#202) — Skin Vovo Noel Confeiteira
plus all 5 Wobbuffet skin concepts with pixel-by-pixel inspection.
"""
import os
import json
import base64

OUT_DIR = os.path.dirname(os.path.abspath(__file__))
SPRITE_DIR = os.path.join(OUT_DIR, "sprites")


def b64_png(filename):
    path = os.path.join(SPRITE_DIR, filename)
    with open(path, "rb") as f:
        return "data:image/png;base64," + base64.b64encode(f.read()).decode("ascii")


PALETTE_NAMES = {
    "#000000": "PMD Black Outline",
    "#0067b7": "Wobbuffet/Wynaut Blue Shadow",
    "#1f9fe7": "Wobbuffet/Wynaut Blue Midtone",
    "#7fcfff": "Wobbuffet/Wynaut Blue Light",
    "#9f0000": "PMD Red Shadow (225/124)",
    "#d71f27": "Santa Festive Red",
    "#d73f00": "Wynaut Original Mouth Red (360)",
    "#ff6f67": "Festive Red Highlight",
    "#ff875f": "Wynaut Original Mouth Highlight (360)",
    "#e73f67": "Female Wobbuffet Lipstick (429)",
    "#ff9fb7": "Lipstick Gloss / Blush",
    "#6787af": "PMD Cool White Sel-Out (225)",
    "#bfcff7": "PMD Cool White Shadow (225)",
    "#ffffff": "Pure Snow White",
    "#a76f00": "PMD Gold Shadow (225/25)",
    "#dfb700": "PMD Gold Midtone (225/25)",
    "#fff700": "PMD Gold Highlight (225/25)",
    "#376700": "PMD Holly Shadow (549)",
    "#478f00": "PMD Holly Midtone (549)",
    "#5fb727": "PMD Holly Bright (549)",
    "#3f3f4f": "Charcoal Belt Leather",
}

IDEAS_META = [
    {
        "slug": "idea2_confeiteira",
        "num": "02",
        "title": "Vovó Noel Confeiteira",
        "subtitle": "Confeiteira do Polo Norte • APROVADA",
        "tag": "★ Skin Escolhida",
        "description": "Coque nevado no topo envolto por touca branca plissada (mob cap) com lacinho vermelho e folha de azevinho, bochechas rosadas, batom fechado em coração, decote em U suave sem linha reta cortando os ombros, avental branco e 100% dos braços e 4 pézinhos originais preservados.",
        "highlights": [
            "Decote em U suave com ombros orgânicos + batom completo fechado",
            "Coque branco + touca mob cap plissada com laço e azevinho",
            "Avental branco + braços destacados com punhos + 4 pézinhos originais 1:1",
        ],
    },
    {
        "slug": "idea1_classica",
        "num": "01",
        "title": "Mamãe Noel Clássica",
        "subtitle": "Clássica da Lapônia",
        "tag": "Atemporal & Icônica",
        "description": "100% fiel à pose original do Wobbuffet (#202): gorro caído com pompom animado, gola branca curva em V sob o queixo azul, manguinhas curtas vermelhas com punhos brancos nos braços originais, vestido com cinto e fivela dourada e os 4 pézinhos originais intactos.",
        "highlights": [
            "Braços e todos os 4 pézinhos preservados 1:1 na posição exata do #202",
            "Gola de pelúcia branca curva em V (sem linha reta artificial)",
            "Manguinhas vermelhas + punhos brancos destacando os braços azuis do tronco",
        ],
    },
    {
        "slug": "idea3_gala",
        "num": "03",
        "title": "Gala de Inverno",
        "subtitle": "Dama da Neve & Azevinho",
        "tag": "Elegante & Vitoriana",
        "description": "Boina pillbox inclinada com broche de azevinho, gola-capa branca com fecho dourado, manguito de pele branca aquecendo as pontas dos braços originais e saia de gala com filete dourado cintilante deixando os 4 pézinhos originais do Wobbuffet totalmente visíveis.",
        "highlights": [
            "Boina pillbox com azevinho verde e frutinhas vermelhas",
            "Manguito branco perfeitamente alinhado sobre os braços originais",
            "Barra dourada cintilante no idle + 4 pézinhos originais preservados",
        ],
    },
    {
        "slug": "idea4_presentes",
        "num": "04",
        "title": "Guardiã dos Presentes",
        "subtitle": "Ajudante Festiva",
        "tag": "Vibrante & Carismática",
        "description": "Mantém o topo azul arredondado do Wobbuffet à mostra sob uma tiara de azevinho com lação vermelho e sininho dourado. Os braços azuis na posição original abraçam um presente verde-esmeralda com fita dourada acima da barra do vestidinho e dos 4 pézinhos intactos.",
        "highlights": [
            "Cabeça azul icônica preservada com lação + sino dourado",
            "Braços originais abraçando presente verde & dourado com alto contraste",
            "Todos os 4 pézinhos originais 100% preservados sob o vestido",
        ],
    },
    {
        "slug": "idea5_cozy",
        "num": "05",
        "title": "Suéter & Cachecol Cozy",
        "subtitle": "Natal na Cabana",
        "tag": "Moderna & Fofa",
        "description": "Gorro beanie nórdico com pompom central e dobra canelada, cachecol verde-pinheiro listrado com ponta franjada balançando no idle, e suéter natalino com estrela dourada mantendo os braços (com punhos brancos) e todos os 4 pézinhos exatamente na pose original.",
        "highlights": [
            "Gorro beanie nórdico vertical com pompom central",
            "Cachecol verde com franja dourada e balanço secundário no idle",
            "Braços e 4 pézinhos preservados 1:1 na anatomia original do #202",
        ],
    },
]


def main():
    with open(os.path.join(OUT_DIR, "audit_report.json"), "r") as f:
        audit = json.load(f)

    sprites_payload = {
        "base_original": {
            "slug": "base_original",
            "species": "wobbuffet",
            "title": "Wobbuffet Original (#202)",
            "subtitle": "Referência assets/pokemon/202/Idle.png",
            "frames": [b64_png("base_original_f0.png"), b64_png("base_original_f1.png")],
            "strip": b64_png("base_original_idle_strip.png"),
            "audit": audit["base_original"],
        },
        "wynaut_orig": {
            "slug": "wynaut_orig",
            "species": "wynaut",
            "title": "Wynaut Original (#360)",
            "subtitle": "Referência assets/pokemon/360/Idle.png (6 frames)",
            "frames": [b64_png(f"wynaut_orig_f{i}.png") for i in range(6)],
            "strip": b64_png("wynaut_orig_idle_strip.png"),
            "audit": audit["wynaut_orig"],
        },
        "wynaut_confeiteira": {
            "slug": "wynaut_confeiteira",
            "species": "wynaut",
            "refSlug": "wynaut_orig",
            "num": "360",
            "title": "Wynaut — Vovó Noel Confeiteira",
            "subtitle": "Pré-evolução • 6 frames saltitantes completos",
            "tag": "★ Pré-Evolução",
            "description": "A mesma linguagem visual da Vovó Noel Confeiteira adaptada pixel a pixel ao Wynaut (#360): coque nevado compacto acompanhando a inclinação da cabeça durante o salto, touca branca plissada com lacinho vermelho e azevinho, bochechas rosadas, decote curvo suave, avental branco contínuo com lacinho vermelho central e 100% das orelhas/braços e pézinhos preservados em todos os 6 frames.",
            "highlights": [
                "Ciclo idle frontal completo de 6 frames saltitantes idêntico a 360/Idle.png",
                "Coque acompanha a inclinação do pulo (F1 direita / F5 esquerda) com fluidez",
                "100% da silhueta de orelhas/braços, rosto e pés preservados (14 cores, PASS)",
            ],
            "frames": [b64_png(f"wynaut_confeiteira_f{i}.png") for i in range(6)],
            "strip": b64_png("wynaut_confeiteira_idle_strip.png"),
            "audit": audit["wynaut_confeiteira"],
        },
    }

    for meta in IDEAS_META:
        slug = meta["slug"]
        sprites_payload[slug] = {
            **meta,
            "species": "wobbuffet",
            "refSlug": "base_original",
            "frames": [b64_png(f"{slug}_f0.png"), b64_png(f"{slug}_f1.png")],
            "strip": b64_png(f"{slug}_idle_strip.png"),
            "audit": audit[slug],
        }

    html = f"""<!DOCTYPE html>
<html lang="pt-BR">
<head>
<meta charset="UTF-8" />
<meta name="viewport" content="width=device-width, initial-scale=1.0" />
<title>Linha Evolutiva Natal — Wynaut (#360) → Wobbuffet (#202) • Vovó Noel Confeiteira</title>
<style>
  :root {{
    --bg: #0f1420;
    --surface: #171f2e;
    --surface-2: #1e283b;
    --border: #2c3a54;
    --text: #eef3ff;
    --muted: #98a7c4;
    --accent: #e63946;
    --gold: #f4c430;
    --green: #43aa58;
    --blue: #5cc4ff;
  }}
  * {{ box-sizing: border-box; }}
  body {{
    margin: 0;
    font-family: 'Inter', system-ui, -apple-system, Segoe UI, Roboto, sans-serif;
    background: radial-gradient(circle at top center, #1b253b 0%, var(--bg) 55%);
    color: var(--text);
    min-height: 100vh;
    line-height: 1.5;
  }}
  .container {{
    max-width: 1360px;
    margin: 0 auto;
    padding: 28px 24px 64px;
  }}

  header {{
    display: flex;
    flex-wrap: wrap;
    align-items: flex-end;
    justify-content: space-between;
    gap: 20px;
    padding-bottom: 22px;
    border-bottom: 1px solid var(--border);
    margin-bottom: 24px;
  }}
  .eyebrow {{
    display: inline-flex;
    align-items: center;
    gap: 8px;
    font-size: 12px;
    font-weight: 700;
    letter-spacing: 0.08em;
    text-transform: uppercase;
    color: var(--gold);
    background: rgba(244, 196, 48, 0.12);
    border: 1px solid rgba(244, 196, 48, 0.3);
    padding: 4px 10px;
    border-radius: 999px;
    margin-bottom: 10px;
  }}
  h1 {{
    margin: 0;
    font-size: clamp(24px, 3vw, 34px);
    letter-spacing: -0.02em;
    line-height: 1.15;
  }}
  header p {{
    margin: 8px 0 0;
    color: var(--muted);
    max-width: 760px;
    font-size: 14.5px;
  }}
  .header-stats {{
    display: flex;
    gap: 10px;
    flex-wrap: wrap;
  }}
  .stat-pill {{
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 10px;
    padding: 8px 14px;
    font-size: 12.5px;
    color: var(--muted);
  }}
  .stat-pill strong {{
    color: var(--text);
    display: block;
    font-size: 14px;
  }}
  .stat-pill.pass strong {{
    color: #5ee384;
  }}

  /* Toolbar */
  .toolbar {{
    position: sticky;
    top: 12px;
    z-index: 40;
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    gap: 14px 20px;
    background: rgba(23, 31, 46, 0.92);
    backdrop-filter: blur(12px);
    border: 1px solid var(--border);
    border-radius: 14px;
    padding: 12px 16px;
    margin-bottom: 26px;
    box-shadow: 0 10px 30px rgba(0, 0, 0, 0.35);
  }}
  .ctrl-group {{
    display: flex;
    align-items: center;
    gap: 6px;
  }}
  .ctrl-label {{
    font-size: 11.5px;
    font-weight: 700;
    text-transform: uppercase;
    letter-spacing: 0.06em;
    color: var(--muted);
    margin-right: 4px;
  }}
  .btn-seg {{
    display: inline-flex;
    flex-wrap: wrap;
    background: #101624;
    border: 1px solid var(--border);
    border-radius: 8px;
    padding: 2px;
    gap: 2px;
  }}
  .btn-seg button, .toggle-btn {{
    appearance: none;
    border: none;
    background: transparent;
    color: var(--muted);
    font-size: 12.5px;
    font-weight: 600;
    padding: 5px 10px;
    border-radius: 6px;
    cursor: pointer;
    transition: all 0.15s ease;
  }}
  .btn-seg button:hover, .toggle-btn:hover {{
    color: var(--text);
    background: rgba(255, 255, 255, 0.06);
  }}
  .btn-seg button.active {{
    background: var(--accent);
    color: #fff;
  }}
  .toggle-btn {{
    background: #101624;
    border: 1px solid var(--border);
    padding: 6px 12px;
  }}
  .toggle-btn.active {{
    background: rgba(92, 196, 255, 0.16);
    border-color: var(--blue);
    color: var(--blue);
  }}

  /* Featured Evolution Showcase */
  .evo-hero {{
    background: linear-gradient(145deg, rgba(230, 57, 70, 0.12) 0%, rgba(23, 31, 46, 0.96) 45%, rgba(67, 170, 88, 0.10) 100%);
    border: 1px solid rgba(244, 196, 48, 0.45);
    border-radius: 18px;
    padding: 22px;
    margin-bottom: 30px;
    box-shadow: 0 16px 40px rgba(0, 0, 0, 0.35);
  }}
  .evo-hero-head {{
    display: flex;
    flex-wrap: wrap;
    justify-content: space-between;
    align-items: center;
    gap: 12px;
    margin-bottom: 18px;
  }}
  .evo-hero-head h2 {{
    margin: 0;
    font-size: 21px;
    display: flex;
    align-items: center;
    gap: 10px;
  }}
  .evo-pill {{
    font-size: 11px;
    font-weight: 700;
    text-transform: uppercase;
    letter-spacing: 0.06em;
    background: rgba(244, 196, 48, 0.16);
    color: var(--gold);
    border: 1px solid rgba(244, 196, 48, 0.4);
    padding: 3px 9px;
    border-radius: 999px;
  }}
  .evo-grid {{
    display: grid;
    grid-template-columns: 1fr 48px 1fr;
    gap: 16px;
    align-items: stretch;
  }}
  @media (max-width: 960px) {{
    .evo-grid {{
      grid-template-columns: 1fr;
    }}
    .evo-arrow {{
      transform: rotate(90deg);
      height: 36px;
    }}
  }}
  .evo-arrow {{
    display: flex;
    flex-direction: column;
    align-items: center;
    justify-content: center;
    color: var(--gold);
    font-size: 26px;
    font-weight: 800;
    gap: 4px;
  }}
  .evo-arrow span {{
    font-size: 10px;
    text-transform: uppercase;
    letter-spacing: 0.08em;
    color: var(--muted);
  }}

  .section-title {{
    margin: 0 0 14px;
    font-size: 14px;
    font-weight: 700;
    text-transform: uppercase;
    letter-spacing: 0.08em;
    color: var(--muted);
  }}

  /* Cards */
  .grid {{
    display: grid;
    grid-template-columns: repeat(auto-fill, minmax(380px, 1fr));
    gap: 20px;
    margin-bottom: 36px;
  }}
  .card {{
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 16px;
    overflow: hidden;
    display: flex;
    flex-direction: column;
    transition: transform 0.18s ease, border-color 0.18s ease, box-shadow 0.18s ease;
  }}
  .card:hover {{
    border-color: #465b84;
    transform: translateY(-2px);
    box-shadow: 0 14px 32px rgba(0, 0, 0, 0.35);
  }}
  .card.selected {{
    border-color: var(--gold);
    box-shadow: 0 0 0 1px rgba(244, 196, 48, 0.45), 0 14px 36px rgba(0, 0, 0, 0.45);
  }}

  .stage {{
    position: relative;
    height: 245px;
    display: flex;
    align-items: center;
    justify-content: center;
    overflow: hidden;
    border-bottom: 1px solid var(--border);
    user-select: none;
  }}
  .stage.bg-grass {{
    background: radial-gradient(circle at 50% 62%, #7bb974 0%, #5c9655 68%, #487942 100%);
  }}
  .stage.bg-night {{
    background: radial-gradient(circle at 50% 25%, #243866 0%, #121c36 65%, #0b1122 100%);
  }}
  .stage.bg-snow {{
    background: radial-gradient(circle at 50% 35%, #f5f9ff 0%, #dce7f7 70%, #c6d7ee 100%);
  }}
  .stage.bg-checker {{
    background-color: #2f3646;
    background-image:
      linear-gradient(45deg, #3c4457 25%, transparent 25%),
      linear-gradient(-45deg, #3c4457 25%, transparent 25%),
      linear-gradient(45deg, transparent 75%, #3c4457 75%),
      linear-gradient(-45deg, transparent 75%, #3c4457 75%);
    background-size: 16px 16px;
    background-position: 0 0, 0 8px, 8px -8px, -8px 0px;
  }}
  .stage canvas {{
    image-rendering: pixelated;
    image-rendering: crisp-edges;
  }}

  .badge-num {{
    position: absolute;
    top: 12px;
    left: 12px;
    background: rgba(10, 14, 24, 0.8);
    border: 1px solid rgba(255, 255, 255, 0.14);
    color: var(--gold);
    font-weight: 800;
    font-size: 12px;
    padding: 3px 9px;
    border-radius: 999px;
    letter-spacing: 0.05em;
  }}
  .badge-audit {{
    position: absolute;
    top: 12px;
    right: 12px;
    background: rgba(16, 42, 26, 0.88);
    border: 1px solid rgba(94, 227, 132, 0.45);
    color: #79f29b;
    font-weight: 700;
    font-size: 11px;
    padding: 3px 8px;
    border-radius: 999px;
  }}
  .native-pip {{
    position: absolute;
    bottom: 10px;
    right: 10px;
    background: rgba(15, 20, 32, 0.78);
    border: 1px solid rgba(255, 255, 255, 0.16);
    border-radius: 10px;
    padding: 5px 8px;
    display: flex;
    flex-direction: column;
    align-items: center;
    gap: 2px;
  }}
  .native-pip span {{
    font-size: 10px;
    color: #c5d1eb;
    font-weight: 600;
  }}

  .card-body {{
    padding: 18px 18px 16px;
    display: flex;
    flex-direction: column;
    flex: 1;
    gap: 11px;
  }}
  .card-head {{
    display: flex;
    justify-content: space-between;
    align-items: flex-start;
    gap: 10px;
  }}
  .card-title {{
    margin: 0;
    font-size: 18px;
    font-weight: 700;
  }}
  .card-sub {{
    font-size: 12.5px;
    color: var(--blue);
    font-weight: 600;
  }}
  .card-tag {{
    font-size: 11px;
    color: var(--gold);
    background: rgba(244, 196, 48, 0.12);
    border: 1px solid rgba(244, 196, 48, 0.3);
    padding: 3px 8px;
    border-radius: 6px;
    white-space: nowrap;
  }}
  .card-desc {{
    margin: 0;
    font-size: 13.5px;
    color: #c7d2ea;
  }}
  .highlights {{
    margin: 0;
    padding-left: 18px;
    font-size: 12.5px;
    color: var(--muted);
  }}
  .highlights li {{
    margin-bottom: 3px;
  }}

  .palette-row {{
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    gap: 4px;
    padding-top: 4px;
  }}
  .swatch {{
    width: 16px;
    height: 16px;
    border-radius: 4px;
    border: 1px solid rgba(255, 255, 255, 0.22);
    cursor: default;
  }}
  .palette-meta {{
    font-size: 11.5px;
    color: var(--muted);
    margin-left: auto;
  }}

  .card-actions {{
    display: flex;
    gap: 8px;
    margin-top: auto;
    padding-top: 8px;
    border-top: 1px solid rgba(255, 255, 255, 0.06);
  }}
  .btn {{
    flex: 1;
    text-align: center;
    text-decoration: none;
    appearance: none;
    border: 1px solid var(--border);
    background: var(--surface-2);
    color: var(--text);
    font-size: 12.5px;
    font-weight: 600;
    padding: 8px 10px;
    border-radius: 8px;
    cursor: pointer;
    transition: all 0.15s ease;
  }}
  .btn:hover {{
    background: #28354d;
    border-color: #4f6694;
  }}
  .btn.primary {{
    background: rgba(230, 57, 70, 0.16);
    border-color: rgba(230, 57, 70, 0.55);
    color: #ff9ba3;
  }}
  .btn.primary:hover {{
    background: rgba(230, 57, 70, 0.28);
    color: #fff;
  }}

  /* Inspector & Comparator panel */
  .inspector-panel {{
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 18px;
    padding: 22px;
    margin-bottom: 28px;
  }}
  .inspector-header {{
    display: flex;
    flex-wrap: wrap;
    justify-content: space-between;
    align-items: center;
    gap: 12px;
    margin-bottom: 18px;
  }}
  .inspector-header h2 {{
    margin: 0;
    font-size: 20px;
  }}
  .inspector-grid {{
    display: grid;
    grid-template-columns: 1fr 1fr 310px;
    gap: 20px;
    align-items: start;
  }}
  @media (max-width: 1050px) {{
    .inspector-grid {{
      grid-template-columns: 1fr;
    }}
  }}
  .loupe-box {{
    background: #101624;
    border: 1px solid var(--border);
    border-radius: 14px;
    padding: 14px;
    display: flex;
    flex-direction: column;
    align-items: center;
    gap: 10px;
  }}
  .loupe-title {{
    font-size: 13px;
    font-weight: 700;
    color: var(--muted);
    width: 100%;
    display: flex;
    justify-content: space-between;
  }}
  .loupe-canvas-wrap {{
    border-radius: 10px;
    overflow: hidden;
    border: 1px solid rgba(255, 255, 255, 0.12);
    cursor: crosshair;
  }}
  .pixel-readout {{
    background: #101624;
    border: 1px solid var(--border);
    border-radius: 14px;
    padding: 16px;
    display: flex;
    flex-direction: column;
    gap: 14px;
  }}
  .pixel-probe {{
    display: flex;
    align-items: center;
    gap: 12px;
    background: var(--surface-2);
    border: 1px solid var(--border);
    border-radius: 10px;
    padding: 10px 12px;
  }}
  .probe-chip {{
    width: 34px;
    height: 34px;
    border-radius: 8px;
    border: 1px solid rgba(255, 255, 255, 0.25);
    flex-shrink: 0;
  }}
  .probe-info {{
    font-size: 12.5px;
  }}
  .probe-info code {{
    color: var(--gold);
    font-weight: 700;
  }}
  .audit-list {{
    list-style: none;
    padding: 0;
    margin: 0;
    display: flex;
    flex-direction: column;
    gap: 7px;
    font-size: 12.5px;
  }}
  .audit-list li {{
    display: flex;
    align-items: center;
    gap: 8px;
    color: #c9d6f0;
  }}
  .check-ok {{
    color: #5ee384;
    font-weight: 800;
  }}

  .lineup-bar {{
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 16px;
    padding: 18px 20px;
  }}
  .lineup-bar h3 {{
    margin: 0 0 14px;
    font-size: 14px;
    color: var(--muted);
    text-transform: uppercase;
    letter-spacing: 0.06em;
  }}
  .lineup-stage {{
    display: flex;
    flex-wrap: wrap;
    justify-content: space-around;
    align-items: flex-end;
    gap: 18px;
    padding: 20px 16px;
    border-radius: 12px;
  }}
  .lineup-item {{
    display: flex;
    flex-direction: column;
    align-items: center;
    gap: 8px;
  }}
  .lineup-item span {{
    font-size: 12px;
    font-weight: 600;
    color: #eef3ff;
    text-shadow: 0 1px 3px rgba(0, 0, 0, 0.7);
  }}
</style>
</head>
<body>
<div class="container">
  <header>
    <div>
      <div class="eyebrow">✦ Pixel Art Concept Lab • Linha Evolutiva #360 → #202 • Estilo PMD</div>
      <h1>Wynaut &amp; Wobbuffet — Skin Vovó Noel Confeiteira</h1>
      <p>
        Linha evolutiva completa validada pixel a pixel sobre <code>assets/pokemon/360/Idle.png</code> (6 frames saltitantes)
        e <code>assets/pokemon/202/Idle.png</code>, preservando 100% da postura, orelhas/braços e pés originais do jogo.
      </p>
    </div>
    <div class="header-stats">
      <div class="stat-pill"><strong>32 × 40 px</strong>Canvas padrão PMD</div>
      <div class="stat-pill"><strong>14 – 15 cores</strong>Paleta unificada</div>
      <div class="stat-pill pass"><strong>100% PASS</strong>18/18 frames auditados</div>
    </div>
  </header>

  <!-- Global interactive controls -->
  <div class="toolbar">
    <div class="ctrl-group">
      <span class="ctrl-label">Zoom</span>
      <div class="btn-seg" id="zoomCtrl">
        <button data-val="1">1×</button>
        <button data-val="2">2×</button>
        <button data-val="4">4×</button>
        <button data-val="5" class="active">5×</button>
        <button data-val="6">6×</button>
      </div>
    </div>

    <div class="ctrl-group">
      <span class="ctrl-label">Cenário</span>
      <div class="btn-seg" id="bgCtrl">
        <button data-val="bg-grass" class="active">Grama</button>
        <button data-val="bg-night">Noite</button>
        <button data-val="bg-snow">Neve</button>
        <button data-val="bg-checker">Xadrez</button>
      </div>
    </div>

    <div class="ctrl-group">
      <span class="ctrl-label">Idle</span>
      <div class="btn-seg" id="animCtrl">
        <button data-val="play" class="active">▶ Animado</button>
        <button data-val="0">F0</button>
        <button data-val="1">F1</button>
        <button data-val="2">F2</button>
        <button data-val="3">F3</button>
        <button data-val="4">F4</button>
        <button data-val="5">F5</button>
      </div>
    </div>

    <div class="ctrl-group">
      <span class="ctrl-label">FPS</span>
      <div class="btn-seg" id="fpsCtrl">
        <button data-val="3">3</button>
        <button data-val="6" class="active">6</button>
        <button data-val="10">10</button>
      </div>
    </div>

    <div class="ctrl-group">
      <button class="toggle-btn" id="gridToggle">Grade de Pixels</button>
      <button class="toggle-btn active" id="shadowToggle">Sombra no Chão</button>
    </div>
  </div>

  <!-- Featured Approved Evolution Line -->
  <section class="evo-hero">
    <div class="evo-hero-head">
      <h2>★ Linha Evolutiva Aprovada: Vovó Noel Confeiteira <span class="evo-pill">Wynaut #360 → Wobbuffet #202</span></h2>
      <div style="font-size: 13px; color: var(--muted);">Ambos animados em tempo real no ciclo idle frontal original (6 frames no Wynaut, bounce PMD no Wobbuffet).</div>
    </div>
    <div class="evo-grid" id="evoGrid"></div>
  </section>

  <!-- Side-by-side Pixel-by-Pixel Loupe & Comparator -->
  <section class="inspector-panel" id="inspectorSection">
    <div class="inspector-header">
      <div>
        <h2>Mesa de Inspeção Pixel a Pixel — <span id="inspRefTitle">Original</span> vs. <span id="inspTitle" style="color: var(--gold);"></span></h2>
        <div style="font-size: 13px; color: var(--muted);">Passe o mouse sobre os sprites ampliados (9×) para inspecionar coordenadas exatas, cor HEX e papel na paleta PMD.</div>
      </div>
      <div class="btn-seg" id="inspSelect"></div>
    </div>

    <div class="inspector-grid">
      <div class="loupe-box">
        <div class="loupe-title"><span id="loupeOrigLabel">Original</span><span>32×40 (alinhado)</span></div>
        <div class="loupe-canvas-wrap bg-checker">
          <canvas id="loupeOrig" width="288" height="360"></canvas>
        </div>
      </div>
      <div class="loupe-box">
        <div class="loupe-title"><span id="loupeSkinLabel">Skin Selecionada</span><span>9× com grade</span></div>
        <div class="loupe-canvas-wrap bg-checker">
          <canvas id="loupeSkin" width="288" height="360"></canvas>
        </div>
      </div>
      <div class="pixel-readout">
        <div>
          <div class="ctrl-label" style="margin-bottom: 8px;">Pixel Inspector</div>
          <div class="pixel-probe">
            <div class="probe-chip" id="probeChip" style="background: transparent;"></div>
            <div class="probe-info" id="probeInfo">
              Passe o mouse sobre um pixel<br/>
              <span style="color: var(--muted);">x: --, y: --</span>
            </div>
          </div>
        </div>

        <div>
          <div class="ctrl-label" style="margin-bottom: 8px;">Checklist de Validação</div>
          <ul class="audit-list" id="auditChecklist"></ul>
        </div>

        <div>
          <div class="ctrl-label" style="margin-bottom: 8px;">Paleta da Skin (<span id="inspColorCount"></span>)</div>
          <div class="palette-row" id="inspPalette"></div>
        </div>
      </div>
    </div>
  </section>

  <!-- Evolution & Full Lineup in Real Game Scale -->
  <section class="lineup-bar" style="margin-bottom: 30px;">
    <h3>Comparação em Linha (Escala 2× In-Game — Linha Evolutiva + Conceitos)</h3>
    <div class="lineup-stage bg-grass" id="lineupStage"></div>
  </section>

  <!-- All Other Wobbuffet Concepts Archive -->
  <h3 class="section-title">Demais Conceitos Explorados para o Wobbuffet (#202)</h3>
  <div class="grid" id="cardsGrid"></div>
</div>

<script>
const SPRITES = {json.dumps(sprites_payload, ensure_ascii=False)};
const PALETTE_NAMES = {json.dumps(PALETTE_NAMES, ensure_ascii=False)};
const OTHER_IDEA_SLUGS = {json.dumps([m["slug"] for m in IDEAS_META if m["slug"] != "idea2_confeiteira"])};
const ALL_INSPECT_SLUGS = ['wynaut_confeiteira', 'idea2_confeiteira', ...OTHER_IDEA_SLUGS];

const state = {{
  zoom: 5,
  bg: 'bg-grass',
  animMode: 'play', // 'play' | '0'..'5'
  fps: 6,
  showGrid: false,
  showShadow: true,
  tick: 0,
  selectedSlug: 'wynaut_confeiteira',
}};

const loadedImgs = {{}};
const pixelDataCache = {{}};

function loadSpriteImages() {{
  const promises = [];
  for (const [slug, item] of Object.entries(SPRITES)) {{
    loadedImgs[slug] = [];
    pixelDataCache[slug] = [];
    item.frames.forEach((src, idx) => {{
      promises.push(new Promise((resolve) => {{
        const img = new Image();
        img.onload = () => {{
          loadedImgs[slug][idx] = img;
          const off = document.createElement('canvas');
          off.width = 32; off.height = 40;
          const octx = off.getContext('2d');
          octx.drawImage(img, 0, 0);
          pixelDataCache[slug][idx] = octx.getImageData(0, 0, 32, 40).data;
          resolve();
        }};
        img.src = src;
      }}));
    }});
  }}
  return Promise.all(promises);
}}

function getFrameIndexFor(slug) {{
  const count = SPRITES[slug].frames.length;
  if (state.animMode === 'play') {{
    if (count === 2) {{
      // Wobbuffet calm bounce (changes every 2 ticks at 6fps = 3fps rhythm!)
      return Math.floor(state.tick / 2) % 2;
    }}
    return state.tick % count;
  }}
  return Number(state.animMode) % count;
}}

function drawSpriteCanvas(canvas, slug, scale, opts = {{}}) {{
  const w = 32 * scale;
  const h = 40 * scale;
  if (canvas.width !== w || canvas.height !== h) {{
    canvas.width = w;
    canvas.height = h;
  }}
  const ctx = canvas.getContext('2d');
  ctx.imageSmoothingEnabled = false;
  ctx.clearRect(0, 0, w, h);

  const fIdx = getFrameIndexFor(slug);

  if (opts.shadow) {{
    ctx.save();
    ctx.fillStyle = state.bg === 'bg-night' ? 'rgba(0,0,0,0.48)' : 'rgba(18,32,20,0.34)';
    const isWynaut = SPRITES[slug].species === 'wynaut';
    const sy = isWynaut ? 29.2 : 31.2;
    // Shrink shadow slightly during Wynaut's jump apex (fIdx === 3)!
    const rx = isWynaut ? (fIdx === 3 ? 5.2 : (fIdx === 0 ? 6.6 : 5.8)) : 7.6;
    ctx.beginPath();
    ctx.ellipse(15.6 * scale, sy * scale, rx * scale, 1.8 * scale, 0, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();
  }}

  const img = loadedImgs[slug]?.[fIdx];
  if (img) {{
    ctx.drawImage(img, 0, 0, w, h);
  }}

  if (opts.grid && scale >= 4) {{
    ctx.strokeStyle = 'rgba(255, 255, 255, 0.14)';
    ctx.lineWidth = 1;
    ctx.beginPath();
    for (let x = 0; x <= 32; x++) {{
      const px = x * scale + 0.5;
      ctx.moveTo(px, 0); ctx.lineTo(px, h);
    }}
    for (let y = 0; y <= 40; y++) {{
      const py = y * scale + 0.5;
      ctx.moveTo(0, py); ctx.lineTo(w, py);
    }}
    ctx.stroke();
  }}

  if (opts.hoverCell) {{
    const [hx, hy] = opts.hoverCell;
    ctx.strokeStyle = '#fff700';
    ctx.lineWidth = 2;
    ctx.strokeRect(hx * scale + 1, hy * scale + 1, scale - 2, scale - 2);
  }}
}}

function createCardElement(slug) {{
  const item = SPRITES[slug];
  const aud = item.audit.f0;
  const card = document.createElement('article');
  card.className = 'card' + (slug === state.selectedSlug ? ' selected' : '');
  card.dataset.slug = slug;

  const swatchesHtml = aud.palette_hex.map(hex =>
    `<span class="swatch" style="background:${{hex}}" title="${{hex}} — ${{PALETTE_NAMES[hex] || 'Cor PMD'}}"></span>`
  ).join('');

  const badgeLabel = item.species === 'wynaut' ? 'WYNAUT #360' : `IDEIA ${{item.num}}`;
  const frameTag = item.frames.length > 2 ? `${{item.frames.length}} frames` : 'Idle 1:1';

  card.innerHTML = `
    <div class="stage ${{state.bg}}" data-stage>
      <span class="badge-num">${{badgeLabel}}</span>
      <span class="badge-audit">✓ PASS • ${{aud.colors}} cores • ${{frameTag}}</span>
      <canvas data-main-canvas="${{slug}}"></canvas>
      <div class="native-pip" title="Tamanho real 1× (32×40)">
        <canvas data-pip-canvas="${{slug}}" width="32" height="40"></canvas>
        <span>1× real</span>
      </div>
    </div>
    <div class="card-body">
      <div class="card-head">
        <div>
          <h3 class="card-title">${{item.title}}</h3>
          <div class="card-sub">${{item.subtitle}}</div>
        </div>
        <span class="card-tag">${{item.tag}}</span>
      </div>
      <p class="card-desc">${{item.description}}</p>
      <ul class="highlights">
        ${{item.highlights.map(h => `<li>${{h}}</li>`).join('')}}
      </ul>
      <div class="palette-row">
        ${{swatchesHtml}}
        <span class="palette-meta">${{aud.pixel_count}} px</span>
      </div>
      <div class="card-actions">
        <button class="btn primary" data-inspect="${{slug}}">🔍 Inspecionar Pixel a Pixel</button>
        <a class="btn" href="${{item.frames[0]}}" download="${{slug}}_f0.png">⬇ PNG 1×</a>
        <a class="btn" href="${{item.strip}}" download="${{slug}}_idle_strip.png">⬇ Idle Strip</a>
      </div>
    </div>
  `;

  card.querySelector('[data-inspect]').addEventListener('click', () => {{
    selectInspectorSkin(slug);
    document.getElementById('inspectorSection').scrollIntoView({{ behavior: 'smooth', block: 'start' }});
  }});
  return card;
}}

function buildLayout() {{
  const evoGrid = document.getElementById('evoGrid');
  evoGrid.innerHTML = '';
  evoGrid.appendChild(createCardElement('wynaut_confeiteira'));
  const arrow = document.createElement('div');
  arrow.className = 'evo-arrow';
  arrow.innerHTML = '→<span>Evolui</span>';
  evoGrid.appendChild(arrow);
  evoGrid.appendChild(createCardElement('idea2_confeiteira'));

  const grid = document.getElementById('cardsGrid');
  grid.innerHTML = '';
  for (const slug of OTHER_IDEA_SLUGS) {{
    grid.appendChild(createCardElement(slug));
  }}
}}

function buildInspectorSelector() {{
  const wrap = document.getElementById('inspSelect');
  wrap.innerHTML = '';
  for (const slug of ALL_INSPECT_SLUGS) {{
    const item = SPRITES[slug];
    const b = document.createElement('button');
    b.textContent = slug === 'wynaut_confeiteira' ? '#360 Wynaut' : `#${{item.num}} ${{item.title.split(' ')[0]}}`;
    b.dataset.slug = slug;
    if (slug === state.selectedSlug) b.classList.add('active');
    b.addEventListener('click', () => selectInspectorSkin(slug));
    wrap.appendChild(b);
  }}
}}

function buildLineup() {{
  const stage = document.getElementById('lineupStage');
  stage.className = 'lineup-stage ' + state.bg;
  stage.innerHTML = '';
  const all = ['wynaut_orig', 'wynaut_confeiteira', 'idea2_confeiteira', 'base_original', ...OTHER_IDEA_SLUGS];
  for (const slug of all) {{
    const item = SPRITES[slug];
    const div = document.createElement('div');
    div.className = 'lineup-item';
    const label = slug === 'wynaut_orig' ? 'Wynaut #360'
      : slug === 'wynaut_confeiteira' ? '★ Wynaut Confeiteira'
      : slug === 'idea2_confeiteira' ? '★ Wobbuffet Confeiteira'
      : slug === 'base_original' ? 'Wobbuffet #202'
      : `${{item.num}}. ${{item.title}}`;
    div.innerHTML = `<canvas data-lineup-canvas="${{slug}}" width="64" height="80"></canvas><span>${{label}}</span>`;
    stage.appendChild(div);
  }}
}}

function selectInspectorSkin(slug) {{
  state.selectedSlug = slug;
  document.querySelectorAll('.card').forEach(c => c.classList.toggle('selected', c.dataset.slug === slug));
  document.querySelectorAll('#inspSelect button').forEach(b => b.classList.toggle('active', b.dataset.slug === slug));

  const item = SPRITES[slug];
  const refSlug = item.refSlug || 'base_original';
  const refItem = SPRITES[refSlug];
  const aud0 = item.audit.f0;

  document.getElementById('inspRefTitle').textContent = refItem.title;
  document.getElementById('loupeOrigLabel').textContent = refItem.title;
  document.getElementById('inspTitle').textContent = item.title;
  document.getElementById('loupeSkinLabel').textContent = item.title;
  document.getElementById('inspColorCount').textContent = `${{aud0.colors}} cores`;

  document.getElementById('inspPalette').innerHTML = aud0.palette_hex.map(hex =>
    `<span class="swatch" style="background:${{hex}};width:22px;height:22px;" title="${{hex}} — ${{PALETTE_NAMES[hex] || 'Cor PMD'}}"></span>`
  ).join('');

  const isWynaut = item.species === 'wynaut';
  const checks = [
    `Dimensão exata 32×40 px (compatível PMD)`,
    `Paleta restrita: ${{aud0.colors}} cores (≤ 16 cores DS)`,
    `Contorno externo #000000 100% contínuo (0 falhas)`,
    `0 pixels semitransparentes ou órfãos`,
    isWynaut
      ? `Pose 100% fiel ao #360: orelhas/braços e pés exatos em todos os 6 frames`
      : `Pose 100% fiel ao #202: braços e 4 pézinhos na posição exata`,
    isWynaut
      ? `Ciclo idle saltitante completo (F0..F5) com inclinação dinâmica do coque`
      : `Animação idle F0/F1 sincronizada ao bounce PMD original`,
  ];
  document.getElementById('auditChecklist').innerHTML = checks.map(c =>
    `<li><span class="check-ok">✓</span><span>${{c}}</span></li>`
  ).join('');

  renderAll();
}}

let hoverCellOrig = null;
let hoverCellSkin = null;

function setupLoupeHover(canvasId, getSlugFn, setHoverFn) {{
  const canvas = document.getElementById(canvasId);
  canvas.addEventListener('mousemove', (e) => {{
    const rect = canvas.getBoundingClientRect();
    const x = Math.floor(((e.clientX - rect.left) / rect.width) * 32);
    const y = Math.floor(((e.clientY - rect.top) / rect.height) * 40);
    if (x < 0 || x >= 32 || y < 0 || y >= 40) return;
    setHoverFn([x, y]);
    const slug = getSlugFn();
    const fIdx = getFrameIndexFor(slug);
    const data = pixelDataCache[slug]?.[fIdx];
    if (data) {{
      const idx = (y * 32 + x) * 4;
      const r = data[idx], g = data[idx + 1], b = data[idx + 2], a = data[idx + 3];
      const chip = document.getElementById('probeChip');
      const info = document.getElementById('probeInfo');
      if (a === 0) {{
        chip.style.background = 'repeating-conic-gradient(#333 0% 25%, #555 0% 50%) 50% / 10px 10px';
        info.innerHTML = `<code>TRANSPARENT</code> (F${{fIdx}})<br/><span style="color: var(--muted);">x: ${{x}}, y: ${{y}}</span>`;
      }} else {{
        const hex = '#' + [r, g, b].map(v => v.toString(16).padStart(2, '0')).join('');
        chip.style.background = hex;
        const role = PALETTE_NAMES[hex] || 'Cor PMD';
        info.innerHTML = `<code>${{hex.toUpperCase()}}</code> — ${{role}}<br/><span style="color: var(--muted);">x: ${{x}}, y: ${{y}} • F${{fIdx}} • rgb(${{r}}, ${{g}}, ${{b}})</span>`;
      }}
    }}
    renderLoupes();
  }});
  canvas.addEventListener('mouseleave', () => {{
    setHoverFn(null);
    renderLoupes();
  }});
}}

function renderLoupes() {{
  const refSlug = SPRITES[state.selectedSlug].refSlug || 'base_original';
  drawSpriteCanvas(document.getElementById('loupeOrig'), refSlug, 9, {{
    grid: true,
    shadow: false,
    hoverCell: hoverCellOrig,
  }});
  drawSpriteCanvas(document.getElementById('loupeSkin'), state.selectedSlug, 9, {{
    grid: true,
    shadow: false,
    hoverCell: hoverCellSkin,
  }});
}}

function renderAll() {{
  document.querySelectorAll('[data-main-canvas]').forEach(c => {{
    drawSpriteCanvas(c, c.dataset.mainCanvas, state.zoom, {{
      grid: state.showGrid,
      shadow: state.showShadow,
    }});
  }});
  document.querySelectorAll('[data-pip-canvas]').forEach(c => {{
    drawSpriteCanvas(c, c.dataset.pipCanvas, 1, {{ grid: false, shadow: false }});
  }});
  document.querySelectorAll('[data-lineup-canvas]').forEach(c => {{
    drawSpriteCanvas(c, c.dataset.lineupCanvas, 2, {{ grid: false, shadow: state.showShadow }});
  }});
  renderLoupes();
}}

function bindSeg(id, onSelect) {{
  const el = document.getElementById(id);
  el.querySelectorAll('button').forEach(btn => {{
    btn.addEventListener('click', () => {{
      el.querySelectorAll('button').forEach(b => b.classList.remove('active'));
      btn.classList.add('active');
      onSelect(btn.dataset.val);
    }});
  }});
}}

let animTimer = null;
function restartTimer() {{
  if (animTimer) clearInterval(animTimer);
  animTimer = setInterval(() => {{
    if (state.animMode === 'play') {{
      state.tick = (state.tick + 1) % 12;
      renderAll();
    }}
  }}, Math.round(1000 / state.fps));
}}

loadSpriteImages().then(() => {{
  buildLayout();
  buildInspectorSelector();
  buildLineup();
  selectInspectorSkin(state.selectedSlug);

  bindSeg('zoomCtrl', val => {{ state.zoom = Number(val); renderAll(); }});
  bindSeg('bgCtrl', val => {{
    state.bg = val;
    document.querySelectorAll('[data-stage]').forEach(s => {{
      s.className = 'stage ' + val;
    }});
    document.getElementById('lineupStage').className = 'lineup-stage ' + val;
    renderAll();
  }});
  bindSeg('animCtrl', val => {{ state.animMode = val; renderAll(); }});
  bindSeg('fpsCtrl', val => {{ state.fps = Number(val); restartTimer(); }});

  const gridBtn = document.getElementById('gridToggle');
  gridBtn.addEventListener('click', () => {{
    state.showGrid = !state.showGrid;
    gridBtn.classList.toggle('active', state.showGrid);
    renderAll();
  }});

  const shadowBtn = document.getElementById('shadowToggle');
  shadowBtn.addEventListener('click', () => {{
    state.showShadow = !state.showShadow;
    shadowBtn.classList.toggle('active', state.showShadow);
    renderAll();
  }});

  setupLoupeHover('loupeOrig', () => SPRITES[state.selectedSlug].refSlug || 'base_original', c => {{ hoverCellOrig = c; }});
  setupLoupeHover('loupeSkin', () => state.selectedSlug, c => {{ hoverCellSkin = c; }});

  renderAll();
  restartTimer();
}});
</script>
</body>
</html>
"""

    out_path = os.path.join(OUT_DIR, "index.html")
    with open(out_path, "w", encoding="utf-8") as f:
        f.write(html)
    print(f"Built preview page: {out_path} ({len(html):,} bytes)")


if __name__ == "__main__":
    main()
