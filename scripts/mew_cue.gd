extends RefCounted

## Tabela de tempos da entrada do Mew, "O Jogo da Imitação" (roteiro do dono no plano
## docs/plans/2026-12-04-mew-jogo-da-imitacao.md). Segundos desde a chegada ao Jardim das Pegadas
## (fim da viagem pela fenda). mew_intro.gd (diretor) e mew_garden.gd (arena) leem daqui: um número
## só por evento.

# 1. Duas pontas de orelha (0–3 s)
const ENTER1 := 1.5 ## o parceiro termina de entrar pelo sul
const PEEK0 := 1.05 ## a cópia põe a cabeça para fora pela esquerda
const PEEK_OUT := 1.2
const PEEK_BACK := 1.55 ## vê o jogador e se recolhe…
const OVERSHOOT := 1.7 ## …e sobra metade do corpo do outro lado
const SCOOT0 := 2.0 ## percebe e se arrasta alguns pixels para a esquerda
const SCOOT1 := 2.25 ## agora é a cabeça que ficou de fora de novo
## A cauda que escapa por trás do cristal: só o som (um chicote fino que ninguém vê). A cauda
## desenhada saiu a pedido do dono; o sprite real do Mew já tem cauda.
const TAIL0 := 2.45

# 2. A brincadeira (3–6,7 s)
const COME0 := 3.05 ## a cópia desiste de se esconder e vem ao centro
const COME1 := 3.75
const TURN_L_P := 3.9 ## o parceiro vira para a esquerda; a cópia meio segundo depois
const TURN_L_C := 4.4
const TURN_R_P := 4.75
const TURN_R_C := 5.25
const HOP_P := 5.35 ## terceiro movimento: os dois saltam…
const HOP_C := 5.45
const HOP_LAND := 5.75 ## …e pousam juntos (dois tufos de pólen cada)
const TILT0 := 6.0 ## a cópia espera e inclina a cabeça
const TILT1 := 6.45

# 3. O salto do templo (6,7–9,7 s)
const SQUAT := 6.7
const JUMP := 6.85
const APEX := 7.3
const LEAVES0 := 6.9 ## primeiro as folhas
const PEBBLES0 := 7.2 ## depois os seixos
const BLOCKS0 := 7.5 ## por último os blocos enormes da borda
const BLOCKS_UP := 8.7
const LOOK_L := 8.35 ## no alto, olha para um lado…
const LOOK_R := 8.7 ## …e para o outro
const LOOK_F := 9.05
const WIND_OFF0 := 8.45 ## o vento cessa
const WIND_OFF1 := 8.85
const MEW_CALL := 9.1 ## no silêncio, o primeiro "Mew"

# 4. A revelação (9,75–12,45 s)
const FLIP0 := 9.75 ## cambalhota no ar
const SWAP := 10.15 ## de cabeça para baixo: a silhueta encolhe e vira Mew
const FLIP1 := 10.6 ## termina a volta com o rosto invertido
const HOLD1 := 11.1 ## meio segundo de pose
const BUBBLE0 := 11.1 ## a bolha se forma às costas
const SIT := 11.35 ## Mew se deixa cair sentado
const SINK := 11.55 ## a bolha afunda com o peso…
const LAUNCH := 11.7 ## …e o lança até o cristal
const POP := 11.86
const PERCH := 12.25 ## pousa na ponta polida
const BLOCKS_LAND := 12.45 ## os blocos encaixam: um único som grave

# 5. Quem imita quem? (12,45–14,6 s)
const TILT_M := 12.7 ## Mew inclina a cabeça para a esquerda
const TILT_P := 13.2 ## o parceiro imita, meio segundo depois
const TRILL := 13.45
const THROW := 13.7 ## Mew se joga de costas do cristal
const GLIDE := 14.15 ## sai da queda já flutuando sobre a metade norte
const MUSIC := 14.15
const TITLE := 14.2
const END := 14.6 ## o jogador recupera o controle
const LAST_LEAF := 15.4 ## a última folha pousa já com a luta começada
