extends RefCounted

## Tabela de tempos da entrada do Articuno, "O Gelo que Respira" (roteiro no plano
## docs/plans/2026-12-11-articuno-pixel-art.md). Segundos desde a chegada à Câmara Funda das Ilhas Espuma
## (fim da viagem pela fenda). articuno_intro.gd (diretor) e articuno_grotto.gd (arena) leem daqui: um
## número só por evento. A chegada da geada a cada texel está gravada na arte (tools/gen_articuno_art.py:
## FROST_KEYS, na janela FROST_T abaixo).

## Um quadro de tela (os clarões contam em quadros, não em fade).
const FRAME := 1.0 / 60.0

# 1. Silêncio da gruta (0–3,2 s)
const WALK0 := 0.2 ## o parceiro começa a subir a rampa do sul…
const WALK1 := 3.2 ## …e para no lago, em PARTNER_AT
const STEP := 0.32 ## s entre um passo e outro
const ICE_ON := 2.35 ## o primeiro passo no gelo (até aqui, pedra molhada)
const DRIPS: Array[float] = [0.30, 0.95, 1.50, 2.20, 2.75, 3.40, 4.05] ## gotas dos pingentes
const DRIP_FALL := 0.55 ## s da gota no ar até o respingo
const BREATH0 := 1.0 ## baforadas de vapor do parceiro (até END)
const BREATH_EVERY := 1.1
const PAN_DOWN := Vector2(1.3, 2.4) ## a câmera desce da cachoeira até o parceiro

# 2. O gelo canta (3,2–6 s)
const SING := 3.3 ## o último passo faz o gelo cantar: um anel sai dos pés do parceiro…
const SING_FOR := 0.9 ## …e corre até SING_R
const SING_R := 420.0
const CAM_LAKE_T := Vector2(3.3, 3.9) ## a câmera recua para o lago
const ANSWER := 4.15 ## o anel bate na cachoeira: um brilho sobe pela face dela (4 degraus)
const ANSWER_FOR := 0.32
const FROST_T := Vector2(4.3, 8.4) ## janela da chegada da geada em frost.png
const DRIP_FREEZE := 4.8 ## a gota congela no ar e cai como cristal; não pinga mais
const FREEZE_FALL := 0.7 ## s do cristal girando até tilintar no chão

# 3. A respiração (6–9 s)
const EXHALE: Array[float] = [6.0, 7.4] ## a cachoeira expira: névoa rola para o sul, a geada salta
const EXHALE_FOR := 1.1
const CURRENT_STOP := Vector2(6.6, 7.2) ## a corrente sob o gelo desacelera e para
const AIR_SNOW := 6.8 ## os primeiros grãos de neve no feixe do teto, quase parados
const HEART: Array[float] = [7.7, 8.25] ## batidas dentro do gelo
const PAN_FALLS := Vector2(8.4, 9.0) ## a câmera sobe para a cachoeira
const EYE := 8.8 ## um olho brilha dentro do gelo (3 quadros aceso, 3 degraus apagando)

# 4. O ar para (9–10,4 s)
const HUSH := 9.0 ## silêncio total; a neve para no ar; a cena escurece um degrau
const CRACK: Array[float] = [9.2, 9.65, 10.05] ## rachaduras 1–3 na face da cachoeira
const VAPOR := 10.3 ## um fio de vapor frio escapa da rachadura maior

# 5. O despertar (10,4–12 s)
const BURST := 10.4 ## clarão (2 quadros cheios + 4 degraus), a cachoeira estoura, 48 lascas
const SHARD_LAND := Vector2(10.6, 11.0) ## as lascas tocam o chão…
const SHARD_REST := 11.8 ## …e param de deslizar
const THAW := Vector2(10.6, 11.15) ## a cor volta do peito para fora (6 degraus)
const WINGS := 11.2 ## abre as asas de uma vez (quadro branco)
const CRY := 11.3 ## o grito, com 3 ecos da gruta
const SNOW := Vector2(11.4, 12.0) ## a neve parada volta a cair e engrossa

# 6. O voo da nevasca (12–15,2 s)
const TAKEOFF := 12.0 ## sai da alcova
## Instantes dos pontos da volta rasante (articuno_grotto.LAP).
const LAP_T: Array[float] = [12.0, 12.6, 13.15, 13.4, 13.8, 14.4]
const CAM_WIDE_T := Vector2(12.0, 12.7) ## a câmera abre para a volta
const PASS := 13.4 ## passa sobre o parceiro
const HOVER := 14.4 ## para pairando diante do parceiro
const SETTLE := 14.4 ## a geada dá um último brilho em varredura e assenta fosca
const SETTLE_FOR := 0.5
const MUSIC := 14.4
const TITLE := 14.6
const END := 15.2 ## o controle volta
