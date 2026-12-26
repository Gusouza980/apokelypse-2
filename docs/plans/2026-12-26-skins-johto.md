# Skins de recompensa de Johto

**Pedido:** visuais de prêmio em Johto como os de Kanto (Cobre, Savana, Aurora, Campeão), "focando mais em um recolor bem
feito e detalhado do que criar uma sprite do zero". Sem peças novas no desenho (o Pikachu de boné foi recusado). A linha
evolutiva inteira tem a skin, inclusive Magikarp, Pichu e Raichu: a run começa na forma inicial.

**Resultado para o jogador:** seis visuais novos (13 formas), cada um com versão brilhante e cores de golpe próprias.

| Visual | Formas | Local | Como ganha |
|---|---|---|---|
| Sineiro | 69, 70, 71 | Torre Sprout | Normal ou Difícil |
| Brasa Velha | 155, 156, 157 | Torre Queimada | Normal ou Difícil |
| Tempestade | 129, 130 | Lago da Fúria | Normal ou Difícil |
| Vitral | 250 | Torre Sino | só no Difícil |
| Abissal | 249 | Ilhas Redemoinho | só no Difícil |
| Cume (Crepúsculo) | 172, 25, 26 | Monte Prateado | Normal ou Difícil |

Quem já venceu o local recebe na próxima vitória que cumpra a regra.

**Como é feito:** `tools/paint_port_skins.py` pinta por paleta e por região as quatro folhas de cada forma, com contorno e
geometria originais. `data/skins_port.json` tem as cores dos golpes; `data/regions.json` tem o prêmio (`first_reward.skin` e
`hard_skin`). A ficha diz o local (`how.via = "site"`), porque Johto não tem lugar secreto. Desvio do web: não existem lá.

**Fora de escopo:** formas mega (usam a folha mega comum), MTs e tickets de Johto.

**Aceite:** `check_skins`, `check_secret_rewards` (`_johto`), `ECONOMY_OK`, suíte inteira; capturas com
`tools/capture_secret_rewards.gd --dex=N`; prancha em `docs/skins-johto/previa.png`.
**Pendente:** o dono jogar; publicar a função `economy` antes da release (`rules.js` mudou).
