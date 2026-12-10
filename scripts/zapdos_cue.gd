extends RefCounted

## Tabela de tempos da entrada do Zapdos, "A Carga do Raio" (roteiro do dono no plano
## docs/plans/2026-12-11-correcoes-2.md, item 4). Segundos desde a chegada à Usina da Ilha do Trovão
## (fim da viagem pela fenda). zapdos_intro.gd (diretor) e zapdos_stadium.gd (arena) leem daqui: um
## número só por evento. Os tempos da carga no piso também estão gravados na arte (tools/gen_zapdos_art.py:
## FEED_N, OUTER_T, RING_T, INNER_T, EMBLEM_LIT; a janela de codificação é CODE_T/EMBLEM_T abaixo).

## Um quadro de tela (os clarões contam em quadros, não em fade).
const FRAME := 1.0 / 60.0

# 1. Silêncio carregado (0–3 s)
const WALK0 := 0.15 ## o parceiro começa a entrar pela passarela do sul (passos metálicos)
const WALK1 := 2.6 ## …e para no meio da laje
const STEP := 0.3 ## s entre um passo e outro
const THUNDER_FAR := 0.55 ## trovão distante (um clarão dentro das nuvens lá embaixo)
## A luz de emergência da sala de turbinas (o plano de abertura mostra a fachada): (acende, apaga) — pisca,
## falha e morre.
const ALARM: Array[Vector2] = [Vector2(0.35, 0.6), Vector2(0.85, 1.05), Vector2(1.25, 1.31), Vector2(1.38, 1.42), Vector2(1.55, 1.58)]
const PAN_DOWN := 1.25 ## a câmera desce da sala de turbinas até o parceiro
const PAN_N := 2.6 ## a câmera sobe até o pára-raios norte

# 2. Primeiro raio (3–6 s)
const STRIKE1 := 3.1 ## o relâmpago acerta o pára-raios norte (clarão de 2 quadros)
const THUNDER1 := 3.38 ## o trovão chega com atraso curto
const CODE_T := Vector2(3.1, 6.1) ## janela de codificação da chegada da carga em circuit.png
const EMBLEM_T := Vector2(5.9, 7.0) ## janela do emblema em circuit.png
## Quando a carga chega a cada pára-raios (N, L, S, O): o norte pelo raio; os outros pelo anel de fora,
## no sentido horário (mesmos números de gen_zapdos_art.py: OUTER_T 3,35–4,35 + 0,1 s de cabo).
const ROD_HIT: Array[float] = [3.12, 3.7, 3.95, 4.2]
## O anel de fora acende de 3,35 a 4,35 s; os de dentro chegam pelos raios em sequência.
const RING_T: Array[float] = [3.35, 4.45, 4.95, 5.45, 5.85]
const CHARGE1 := 6.0 ## o circuito inteiro aceso
const PAN_C := 3.35 ## a câmera desce acompanhando a carga

# 3. A carga (6–9 s)
const EMBLEM0 := 6.0 ## o emblema da ave de raios se desenha no chão…
const EMBLEM1 := 6.85 ## …até a ponta das asas
const ARCS0 := 6.55 ## arcos pulam entre os pára-raios e o altar
## A esfera do altar acende por dentro, em degraus: (meio, cheio).
const ORB1 := 6.9
const ORB2 := 7.8
const STATIC0 := 7.0 ## faíscas sobem do corpo do parceiro
const SWIRL0 := 7.2 ## as nuvens acima giram para o centro
const RAIN_UP := 7.6 ## a chuva sobe de volta em fiapos de faísca

# 4. Antecipação (9–10,2 s)
const SUCK := 9.0 ## tudo é sugado: o circuito apaga de uma vez, as luzes morrem
const BLACK := 9.12 ## blackout e silêncio total (corta zumbido e chuva)
const THREAD0 := 9.55 ## um fio de luz branco desce do céu até a esfera…
const THREAD1 := 10.15

# 5. O raio (10,2–12 s)
const BOLT := 10.2 ## a descarga colossal no altar: clarão de 3 quadros, onda de choque, tremor seco
const SHOCK1 := 10.75 ## a onda de choque chega à borda da laje
const SIL0 := 10.22 ## a silhueta de raio aparece empoleirada no altar…
const SOLID := 10.6 ## …o contorno se solidifica em penas amarelas…
const COLOR1 := 10.95 ## …e ganha as cores do sprite
const WINGS := 11.2 ## abre as asas com um estalo (faíscas rasgando para os lados)
const CRY := 11.26 ## o grito
const THUNDER2 := 11.62 ## o trovão chega por último

# 6. Voo rasante (12–15,2 s)
const LEAP := 12.0 ## agacha e salta do altar
## Os três trocos em ângulo reto do mergulho: início de cada troco (o último termina em PASS_END).
const LEGS: Array[float] = [12.12, 12.46, 12.8]
const PASS := 13.0 ## passa rente ao parceiro
const PASS_END := 13.2
const RICOCHET := 13.5 ## ricocheteia no pára-raios leste
const RISE := 13.95 ## sobe…
const HOVER := 14.45 ## …e para pairando diante do altar
const SETTLE := 14.5 ## a fiação acende uma última vez e assenta em brilho fosco
const MATTE := 14.95
const MUSIC := 14.45
const TITLE := 14.6
const END := 15.2 ## o controle volta antes do primeiro ataque
