extends RefCounted

## Tabela de tempos da entrada do Articuno, "A Fita Azul da Nevasca" (roteiro do dono no plano
## docs/plans/2026-12-04-articuno-fita-azul-da-nevasca.md). Segundos desde a chegada ao Passo das Fitas
## (fim da viagem pela fenda). articuno_intro.gd (diretor) e articuno_pass.gd (arena) leem daqui: um
## número só por evento.

# 1. O vento muda (0–3 s)
const WALK1 := 5.3 ## o parceiro sobe a trilha desde o sul (cascalho sob os pés) e para aqui
const TAC: Array[float] = [0.75, 1.45] ## a fita vermelha da entrada bate frouxa na estaca: tac… tac…
const SNAP := 1.9 ## de repente ela estica na horizontal e fica assim…
const SNAP_WAVE := 0.75 ## …e as outras fazem o mesmo, da borda leste até o centro, neste intervalo
const GUST_FAR := 2.35 ## a primeira rajada passa ao longe
const PEAK_A := 2.6 ## um dos picos some atrás de uma faixa branca…
const PEAK_B := 3.1 ## …meio segundo depois, o outro
const GRAINS := 3.3 ## os primeiros grãos de neve atravessam o mirante e riscam a terra

# 2. A trilha desaparece (3–6 s)
const STORM0 := 3.5 ## a nevasca entra pela direita
const STORM1 := 5.4 ## nevasca cheia
const WAKE := 4.05 ## a rajada encontra as estacas: atrás de cada uma fica uma faixa de terra exposta
const WAKE_FILL := 4.95 ## na rajada seguinte, até essa faixa começa a sumir
const NEXT_OUT := 4.45 ## a próxima fita vermelha some por um instante…
const NEXT_BACK := 4.75 ## …reaparece mais fraca…
const NEXT_GONE := 5.15 ## …e desaparece de vez

# 3. O rastro que não obedece ao vento (6–9 s; o dono trocou a fita azul por cristais de gelo)
const BLUE0 := 6.0 ## um rastro de cristais de gelo passa perto do parceiro, junto à estaca mais próxima
const BLUE_GO := 6.9 ## avança (contra o vento) para o paredão oeste…
const BLUE_STOP := 7.35 ## …para…
const BLUE_BACK := 7.6 ## …e volta um pouco, quase tocando o parceiro
const STEPS: Array[float] = [7.75, 8.05, 8.35] ## três passos automáticos atrás dela
const SHELTER := 8.5 ## o abrigo do paredão: o assobio diminui, a neve cai quase na vertical
const RISE0 := 8.75 ## o rastro se ergue: primeiro a ponta…
const LOOK_UP := 9.25 ## …o parceiro levanta a cabeça…
const RISE1 := 9.9 ## …depois um caminho comprido que leva o olhar ao norte

# 4. Articuno abre as asas (9–13 s)
const CAM_UP := 9.05 ## a câmera acompanha a curva azul para cima, até a metade norte
const SIL0 := 9.85 ## entre duas cortinas de neve aparece a silhueta, descendo
const TAIL_C := 10.25 ## a cor chega primeiro na cauda (azul profundo)…
const MERGE0 := 10.3 ## os cristais chegam ao Articuno e giram em volta do corpo…
const MERGE1 := 10.95 ## …e se apagam (nenhuma cauda falsa: só a do sprite)
const BODY_C := 10.7 ## …depois o peito claro…
const CREST_C := 11.15 ## …por último a crista
const WINGS := 11.75 ## abre as duas asas de uma vez para frear: golpe seco de ar
const SWEEP1 := 12.4 ## as duas frentes de neve terminam de varrer o mirante
const ICE0 := 11.9 ## a neve varrida revela a terra molhada congelada…
const ICE1 := 12.6 ## …o centro é uma placa azul de gelo
const CRY := 12.15 ## o chamado, cristalino, diante dos dois picos
const CLEAR := 11.8 ## por um segundo o mirante inteiro fica visível (os picos voltam)

# 5. O convite (13–16 s)
const LAND0 := 12.85 ## desce para a borda norte…
const LAND := 13.4 ## …pousa…
const STEP_ICE := 14.0 ## o parceiro sai do abrigo e dá um passo: toque no piso congelado
const LOOK := 14.35 ## Articuno volta a cabeça para ele
const BATTLE := 14.85 ## recolhe a cauda e assume posição de batalha
const MUSIC := 14.9
const TITLE := 14.8
const END := 16.0 ## o controle volta antes do primeiro ataque
