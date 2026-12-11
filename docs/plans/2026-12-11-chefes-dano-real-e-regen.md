# Chefes: dano real e pausa da regeneração (2026-12-11)

## Pedido original
"Estou achando os líderes de ginásio muito fracos, principalmente se o jogador foca muito em regeneração de vida e
defesa." O dono propôs cura a cada 3 s e uma parte do dano de líderes e chefes como dano real. Aceitou a contraproposta,
"porém com um cuidado: isso vai se aplicar apenas a regeneração e não ao roubo de vida (como no caso de planta e de
quando o jogador possui o item que cura com base no dano)".

## Resultado visível ao jogador
- Depois de levar dano (qualquer fonte, inclusive chão), a regeneração por segundo para por 3 s e volta sozinha.
  Roubo de vida (dreno da Planta, objeto que cura pelo dano), curas de golpe, cura por abate e cura do chão continuam.
- 30% do dano de líderes de ginásio, chefes, finais e lendários ignora toda redução: redução geral (melhorias e
  potenciador), defesa por categoria, clima, defesa por tipo, Maestria, traits do parceiro e escudo de folhas.
  Esquiva (Balão de Ar) e os salva-vidas (Faixa do Foco, Pluma Resistente) continuam valendo sobre o total.

## Fora de escopo
- Perigos de arena (`arena_*.gd`), armadilhas e chão do mapa: são ambiente, não golpe do chefe; seguem com redução.
- Horda comum, elites e evento da Colmeia (o rei da Colmeia sem `over` é elite): sem dano real.

## Contexto do jogo web
Desvio intencional: o web não tem dano real nem pausa da regeneração (`js/entities/player.js` regen e `hurt`).

## Números (data/balance.json, bloco `boss`)
| chave | valor | uso |
|---|---|---|
| `true_frac` | 0,3 | parte real do dano de chefe |
| `regen_pause` | 3,0 s | pausa da regeneração por dano levado |

Conta: dano levado = `amount × true_frac` + (`amount × (1 − true_frac)` × reduções). Com 80% de redução, 100 → 44
(antes 20).

## Passos
1. `Charmander.hurt(..., true_frac)`: separa a parte real antes das reduções e soma depois; o escudo de folhas não
   corta a parte real. `hurt` e `hurt_area` ligam `regen_block`; o `_physics_process` só soma `regen_total()` com ele
   zerado.
2. Fontes de chefe passam `Balance.boss_true_frac`: `boss_shot.gd` (Mewtwo, chefes de marco), `legend_hazards.gd`
   (golpes de líder e lendário), `gym_mon.gd` (investida), `wild_enemy.gd` (toque quando `_big()`: grupos boss,
   legend, finale; inclui membros de ginásio) e `hive_king.gd` (ferrões do final, via `EnemyShots.true_k`).
3. Check `tools/check_boss_true_damage.gd`.

## Critérios de aceite
- [x] Golpe de chefe com 80% de redução: 44; comum: 20 (check).
- [x] Tiro de chefe em `EnemyShots`: 44; tiro comum: 20 (check).
- [x] Regeneração parada 2 s depois do dano, de volta depois de 3 s; roubo de vida cura durante a pausa (check).
- [ ] Toque de chefe, investida de líder e `BossShot`: só revisados no código (mesma chamada), sem check próprio.
- [ ] Sentir em jogo: não jogado à mão; o bot não mede isso (memória: o bot não mede buffs).
- Desempenho: sem mudança em laço de massa além de um `PackedFloat32Array` a mais em `EnemyShots`; estresse não rodado.
