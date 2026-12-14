# Balanceamento de dificuldade, vitaminas e prêmio do Fácil (2026-12-14)

Registro das decisões do dono para poder voltar atrás. A coluna **antes** é o valor que estava no jogo até a v0.1.18.

## Pedido original
"Aumente a quantidade normal de spawn para 125 e a difícil para 145. Aumente a vida de selvagens no modo difícil para 70%
e de chefes para 400%. No normal, aumente a dos selvagens para 40% e dos chefes para 160%. No difícil, aumente o dano real
dos boss para 70%. No normal será 40%. No difícil, aumente a velocidade dos selvagens e chefes para 20% e o ritmo dos
chefes para 40%. No difícil, aumente o dano dos selvagens para 35% e dos chefes para 100%. Reduza os status das vitaminas
de defesa de 10 para 5. Diminua a premiação do modo fácil para 0.3 ao invés de 0.5."

Base das porcentagens (resposta do dono): **todas sobre ×1,00**, não sobre o Normal.

## Valores (`data/difficulty.json`)
| modo | chave | antes | depois |
|---|---|---|---|
| Normal | `wild.spawn` | 1,15 | 1,25 |
| Normal | `wild.hp` | 1,25 | 1,40 |
| Normal | `boss.hp` | 1,00 | 2,60 |
| Normal | `boss.true_frac` | 0,3 | 0,4 |
| Difícil | `wild.spawn` | 1,35 | 1,45 |
| Difícil | `wild.hp` | 1,70 | 1,70 (já era +70%) |
| Difícil | `wild.dmg` | 1,50 | **1,35** (+35% sobre ×1,00 **reduz** o que havia) |
| Difícil | `wild.spd` | 1,10 | 1,20 |
| Difícil | `boss.hp` | 1,80 | 5,00 |
| Difícil | `boss.dmg` | 1,40 | 2,00 |
| Difícil | `boss.spd` | 1,10 | 1,20 |
| Difícil | `boss.cd` (ritmo +40% = 1 / 1,4) | 0,82 | 0,7143 |
| Difícil | `boss.true_frac` | 0,3 | 0,7 |
| Fácil | `reward.tickets` | 0,5 | 0,3 |

A tela do mapa mostra o Difícil comparado ao Normal: vida dos selvagens +21%, vida de chefes +92%.

`wild.alive_cap` (96 / 110 / 128 vivos) não mudou: o spawn maior enche a arena mais depressa, mas o teto é o mesmo.

## Vitaminas (`data/vitamins.json`)
Ferro (Defesa) e Zinco (Def. Especial): 10 → 5 por dose. Teto de 10 doses inalterado.

## Mudanças de código que acompanham
- **Chefes de marco** (os do relógio, antes do final) passam a levar `boss.hp/dmg/spd/cd` no Normal e no Difícil. Antes só
  levavam a velocidade dos selvagens, apesar de `difficulty.json` já dizer que eram chefes. No Fácil,
  `boss.milestones: false` os deixa como estavam. Para desfazer no Normal/Difícil, pôr `false`.
- **Dano real** saiu de `data/balance.json` (`boss.true_frac`, 0,3) e passou para cada dificuldade em `difficulty.json`
  (`Balance.boss_true_frac` lê a dificuldade da run).

## Não mudou
- Moedas do Fácil (×0,6): o pedido citou 0,5, que era o valor dos tickets.
- Lendários da fenda: nunca levaram os multiplicadores de chefe (só o dano real, que agora segue a dificuldade).
- Termômetro de poder (`data/regions.json` `power.mode_mul`): não recalibrado.

## Como voltar atrás
1. Trocar os valores pela coluna "antes" e pôr `boss.milestones: false` nos três modos.
2. Vitaminas: `amount` e `desc` de volta para 10.
3. Rodar `tools/export_economy.gd` (o prêmio em tickets vai para as regras do servidor).
4. Atualizar os checks: `check_difficulty`, `check_boss_true_damage`, `check_title_t2`, `check_title_t3`,
   `check_vitamin_stats`.

## Servidor
`supabase/functions/economy/rules.js` foi regerado. A Edge Function **não foi publicada** (o dono ainda não autorizou).

## Verificação
Suíte completa: 333 checks, 2 falhas (`check_title_t2`/`t3` esperavam a vida antiga do chefe final); corrigidos e
repetidos, passaram. Equilíbrio não jogado nem medido (o bot e o estresse não foram rodados).
