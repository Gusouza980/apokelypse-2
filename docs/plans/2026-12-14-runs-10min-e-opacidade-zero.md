# Runs de 10 minutos e golpes em 0 %

## Pedido original
"Adicionar a opção de 0% de opacidade e diminuir o tempo das runs de 12 minutos para 10 (as de 8 pode manter)."

## Resultado visível
- "Opacidade dos golpes" (acampamento e pausa) alterna 100 → 75 → 50 → 25 → 0 %. Em 0 % os golpes do jogador não aparecem
  (o dano é o mesmo); tiros inimigos, avisos de área e indicadores de estado continuam visíveis.
- Floresta de Viridian, Monte Lua, Esconderijo Rocket, Torre Pokémon e Elite 4 passam de 720 s para 600 s.
  Os ginásios (480 s) e a Caverna Cerúlea (660 s) não mudam.

## Fora de escopo
- Balanceamento da horda, dos elites, das missões e das conquistas.

## Desenho
- Opacidade: `0` em `GameSettings.ATTACK_OPACITIES`. Os shaders dos golpes evoluídos (`fx_evo`, `fx_normal_evo`,
  `fx_psy_venom_evo`) e o ar distorcido (`fx_wind_haze`) passaram a usar `attack_alpha`; antes ficavam de fora e
  continuariam visíveis em 0 %.
- Duração: `duration_s` em `data/regions.json` (desvio do web, a pedido do dono).
- Chefes de marco (240, 360, 540, 720 s): o marco sai no máximo 120 s antes do fim (`RunDirector.mark_at`). Na run de
  10 min os chefes saem aos 4:00, 6:00 e 8:00 (antes 9:00). Nas de 8 e 11 min nada muda.
- Elite 4: o tempo de horda é dividido pelos 4 líderes (150 s cada, antes 180 s; 3 ondas de 50 s).
- Servidor: `supabase/functions/economy/rules.js` foi regenerado (`tools/export_economy.gd`). **A Edge Function precisa
  ser publicada antes da release**, senão o servidor recusa as vitórias de 10 min (`unverified_win`). Publicar antes é
  seguro: o jogo antigo (12 min) continua passando pela regra de 10 min.

## Efeitos que ficam para decidir
- Elites de dois afixos começam aos 10:00 e o segundo elite aos 12:00 (`data/elite.json`): não aparecem nas runs de 10 min.
- Missão semanal "Aguente 12/15 minutos" e conquistas de 15/20 minutos ficam mais difíceis (o relógio para na luta do líder).

## Critérios de aceite
- `check_attack_opacity` e a suíte de checks sem falha.
