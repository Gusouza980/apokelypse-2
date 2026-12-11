# Menos tremor de tela e opacidade dos golpes

## Pedido original
Reduzir bastante o tremor de tela de alguns golpes (golpe de pedra deixava a tela ilegível); opção de opacidade dos
ataques nas configurações; refazer os golpes de fogo em pixel art (plano `2026-12-10-fogo-pixel-art.md`).

## Resultado visível
- `CameraFollow.kick` aplica 30 % da amplitude (`KICK_K`) e o teto caiu para 3 px (`SHAKE_MAX`); o `rumble` dos elites não mudou.
- Configurações (acampamento e pausa): "Opacidade dos golpes" alterna 100 → 75 → 50 → 25 %, salva em `settings.cfg` (`attack_opacity`).

## Desenho
- Uniforme global de shader `attack_alpha` (`project.godot` → `[shader_globals]`), escrito por `GameSettings._apply_attack_opacity`.
- Todo shader de golpe do jogador (`fx_*` exceto evolução/status/distorção de vento, `shot_blob`, `leaf_orbit`, `psy_shock`,
  `overheat_charge`, partículas) multiplica o alfa logo após o `COLOR =`: `COLOR *= attack_alpha` nos `blend_premul_alpha`,
  `COLOR.a *= attack_alpha` nos demais. Shader novo de golpe deve fazer o mesmo.

## Verificação
`tools/check_attack_opacity.gd` (ciclo, save, texto, shaders carregam); os 132 shaders compilam em janela real;
estresse abre sem erro de shader. Não medido: aparência com 25 % em jogo.
