#!/usr/bin/env python3
"""Conta de referência do dano médio por segundo dos Pokémon de um integrante da Liga, antes (sorteio por tipo) e depois
(kit fixo). Plano docs/plans/2026-12-12-elite-quatro-ataques.md, §3.2 (meta: 100–110% do antes na Normal) e §13.

Modelo (o mesmo dos dois lados, por isso a razão é o que vale):
- cada lançamento acerta UMA vez com o seu k (leque, chuva e bolas simultâneas contam uma vez). Só contam várias vezes os
  acertos em sequência: passos de combo (e a guarda que termina num golpe), marcas (`n`), ondas do `radial_waves` e a
  segunda parede do Surfar na fase 3; minas × 0,5, `spin` × 0,6 e `vortex` × 0,4 (um tique, como no código); canal e espelho 0 (o espelho
  vale 2 × a média dos outros: duas imagens com k 0,5 nos 2 golpes seguintes).
- Agatha (E3): dano fixo (`fixed`) vale fixed ÷ (dmg × 1,6 × 1,4) em k, SEM o fator de barras (P5); o passo `if_confused`
  (Comedor de Sonhos) conta × 0,5 (sai só com o jogador confuso); as iscas (`fakes`) não contam; salvas do `volley` e
  linhas do `edge_lines` contam uma a uma (acertos em sequência; `n_phase3` dá as salvas na fase 3); escuridão 0; a arena
  que encolhe conta um tique.
- Lance (E4): raios do `strikes` e travessias do `rush` contam um a um; a Dança do Dragão (canal) vale 0 e o ganho de
  ritmo dela não entra (como o Fortalecer).
- antes: um golpe de k médio da lista dos tipos a cada `every` ÷ fator de barras (× 0,6 na fúria do ás);
- depois: sorteio por peso (× 1,6 no recém-liberado), ciclo = duração do golpe (como GymMon._kit_cast) + `rest` ×
  dificuldade ÷ min(fator, bar_cd_cap) (× 0,6 na fúria; × 0,7 depois do Quebra-Concha) + `recover`;
- o dano dos dois lados × fator de barras (cumulativo na equipe); cada barra vale 1/3 da luta (duas metades, para a fúria
  do ás abaixo de 50%).
Saída em "k por segundo": × dmg × 1,6 (nível 5) × 1,4 (ameaça) × dificuldade dá o dano por segundo.
Uso: python3 tools/elite_dps.py [estágio 0..3]
"""
import json
import os
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
E4 = json.load(open(os.path.join(ROOT, "data/elite_four.json")))
GM = json.load(open(os.path.join(ROOT, "data/gym_moves.json")))
DEX = {x["dex"]: x for x in json.load(open(os.path.join(ROOT, "data/pokedex.json")))}
GYMS = json.load(open(os.path.join(ROOT, "data/gyms.json")))
CAP = E4["bar_cd_cap"]
BB = E4["bar_bonus"]
TELE_MIN = E4["tele_min"]
RAGE_CD = GYMS["frame"]["ace"]["cd_k"] if "frame" in GYMS and "ace" in GYMS["frame"] else 0.6
ACT = 0.25  # GymMon.ACT


def tele(mv):
    return max(TELE_MIN, mv.get("tele", 0.6))


def hits(mv, kit, phase=1, fixed_k=0.0):
    """k somado do lançamento; com `fixed_k` > 0 devolve só a parte de dano fixo (já em k), sem barras."""
    c = mv.get("cast")
    if c in ("combo", "guard"):
        return sum(hits(kit[s["use"]], kit, phase, fixed_k) * (0.5 if kit[s["use"]].get("if_confused") else 1.0)
                   for s in mv.get("steps", []))
    if c in ("channel", "mirror", "dark"):
        return 0.0
    if fixed_k > 0.0:
        return mv.get("fixed", 0.0) * fixed_k
    if mv.get("fixed", 0.0) > 0.0:
        return 0.0
    k = mv.get("k", 1.0)
    if c == "volley":
        return k * (mv["n_phase3"] if phase >= 3 and mv.get("n_phase3", 0) > 0 else mv.get("waves", 1))
    if c in ("edge_lines", "strikes", "rush"):
        return k * mv.get("n", 1)
    if c == "marks":
        return k * mv.get("n", 1)
    if c == "radial_waves":
        return k * mv.get("waves", 1)
    if c == "mines":
        return k * 0.5
    if c == "spin":
        return k * 0.6
    if c == "vortex":
        return k * 0.4
    return k


def dur(mv, kit, phase):
    c = mv.get("cast")
    t = tele(mv)
    if c == "dash":
        return t + mv.get("act", ACT)
    if c in ("combo", "guard"):
        end = 0.0
        for s in mv.get("steps", []):
            sub = kit[s["use"]]
            end = max(end, s["at"] + tele(sub) + sub.get("act", ACT))
        return max(t if c == "guard" else 0.0, end)
    if c == "beam_sweep":
        return t + mv.get("act", 0.9)
    if c == "rot_cone":
        return t + mv.get("act", 2.0)
    if c == "radial_waves":
        return t + mv.get("beat", 0.55) * (mv.get("waves", 1) - 1) + 0.3
    if c == "channel":
        return mv["channel"]["secs"]
    if c == "marks":
        return mv.get("beat", 0.5) * (mv.get("n", 1) - 1) + t + 0.22
    if c == "mind_wave":
        return t + mv.get("r1", 420) / mv.get("speed", 445)
    if c == "spin":
        return t + mv.get("act", 1.5)
    if c == "mirror":
        return t
    if c == "fissures":
        return t + mv.get("beat", 0.3) * (mv.get("n", 1) - 1) + mv.get("act", 0.6)
    if c in ("cage", "coil"):
        return t + mv.get("act", 2.6 if c == "cage" else 2.4)
    if c == "wave_wall":
        two = phase >= 3 and mv.get("n_phase3", 0) >= 2
        return t + 0.6 + (mv.get("beat", 0.9) if two else 0.0)
    if c == "sectors_close":
        return t * 2.0 + 0.5 + 1.7
    if c in ("blink", "blink_behind"):
        return max(t, 0.25) + mv.get("act", ACT)
    if c == "decoys":
        return max(t, 0.25) + mv.get("act", 0.35)
    if c == "dark":
        return t
    if c == "shrink":
        return t + mv.get("act", 1.0)
    if c == "volley":
        v = mv["n_phase3"] if phase >= 3 and mv.get("n_phase3", 0) > 0 else mv.get("waves", 1)
        return t + mv.get("beat", 0.3) * (v - 1)
    if c == "edge_lines":
        return t + mv.get("beat", 0.45) * (mv.get("n", 1) - 1) + 0.24
    if c == "edge_converge":
        return t + mv.get("stagger", 0.12) * (mv.get("n", 1) - 1) + 0.3
    if c == "strikes":
        return mv.get("beat", 0.5) * mv.get("n", 1) + t
    if c == "rush":
        return t + mv.get("beat", 0.55) * (mv.get("n", 1) - 1) + mv.get("act", 0.24)
    return t + mv.get("act", ACT)  # padrões de ginásio, salto e demais: aviso + `act`


def main():
    stage = int(sys.argv[1]) if len(sys.argv) > 1 else 0
    lead = E4["leaders"][stage]
    print("%-6s %8s %8s %6s" % ("dex", "antes", "depois", "%"))
    for j, m in enumerate(lead["team"]):
        every = m["moves"]["every"]
        ace = j == len(lead["team"]) - 1
        pool = [x for t in DEX[m["dex"]]["types"] for x in GM["types"].get(t, [])]
        kbar = sum(x["k"] for x in pool) / len(pool)
        before = after = 0.0
        for bar in range(3):
            bf = 1 + BB * (3 * j + bar)
            for half in (0, 1):
                angry = ace and (bar * 2 + half) >= 3
                before += kbar * bf / (every / bf * (RAGE_CD if angry else 1.0)) / 6.0
                if "kit" not in m:
                    continue
                kit = {x["id"]: x for x in m["kit"]}
                phase = bar + 1
                cand = [x for x in m["kit"] if not x.get("sub") and not x.get("opener") and x.get("phase", 1) <= phase
                        and (not x.get("rage") or angry)]
                w = [x.get("weight", 1.0) * (1.6 if phase > 1 and x.get("phase", 1) == phase else 1.0) for x in cand]
                buff = 0.7 if any(x.get("opener") and x.get("phase", 1) <= phase for x in m["kit"]) else 1.0
                plain = [(wi, x) for wi, x in zip(w, cand) if x.get("cast") != "mirror"]
                avg = sum(wi * hits(x, kit, phase) for wi, x in plain) / max(1e-9, sum(wi for wi, _ in plain))
                fk = 1.0 / (m["moves"]["dmg"] * 1.6 * 1.4)  # dano fixo em k (P5: sem ameaça nem barras)
                eh = et = 0.0
                for wi, x in zip(w, cand):
                    h = 2.0 * avg if x.get("cast") == "mirror" else hits(x, kit, phase)
                    eh += wi * hits(x, kit, phase, fk)  # parte fixa: não multiplica pelo fator de barras
                    if x.get("cast") == "wave_wall" and phase >= 3 and x.get("n_phase3", 0) >= 2:
                        h *= 2.0
                    rest = x.get("rest", every) * buff / min(bf, CAP) * (RAGE_CD if angry else 1.0)
                    eh += wi * h * bf
                    et += wi * (dur(x, kit, phase) + rest + x.get("recover", 0.0))
                after += eh / et / 6.0
        pct = "%5.0f%%" % (100.0 * after / before) if after > 0.0 else "     -"
        print("%-6d %8.3f %8.3f %s" % (m["dex"], before, after, pct))


if __name__ == "__main__":
    main()
