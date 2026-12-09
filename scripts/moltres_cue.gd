extends RefCounted

## Tabela de tempos da entrada do Moltres, "A Última Volta da Chama" (roteiro do dono no plano
## docs/plans/2026-12-04-moltres-ultima-volta-da-chama.md). Segundos desde a chegada ao Estádio das
## Cinzas (fim da viagem pela fenda). moltres_intro.gd (diretor) e moltres_stadium.gd (arena) leem
## daqui: um número só por evento.

# 1. A brasa larga sozinha (0–3 s)
const WALK1 := 2.6 ## o parceiro termina de entrar pelo sul (passa pela tocha em ~0,7 s)
const GUST := 0.5 ## a rajada: as bandeirolas estalam…
const PLUCK := 0.62 ## …e arranca a última brasa do pavio
const DROP := 0.98 ## a brasa cai na pista…
const BOUNCE := 1.18 ## …quica uma vez…
const RUN0 := 1.18 ## …e começa a correr rente ao chão, pela raia de dentro
const LEAVES := 1.9 ## na primeira curva o vento leva folhas secas para fora do estádio

# 2. Uma volta diante das arquibancadas vazias (3–6 s)
const CLAPS0 := 3.0 ## palmas espaçadas; em poucos segundos, a arquibancada inteira
const LAP1 := 4.45 ## a volta se completa: a brasa abandona a pista…
const CROSS1 := 5.15 ## …cruza o campo em diagonal até o pé da escadaria norte
const HOPS := 6 ## saltos de degrau em degrau
const STAIRS1 := 5.8
const INTO := 6.0 ## o último salto cai dentro da pira; as palmas cessam
const RING := 6.35 ## outra vez a argola no mastro

# 3. A chama vira erupção (6–10,3 s; direção do dono, que prevalece sobre o roteiro original)
const CATCH := 6.45 ## uma pequena chama amarela pega no fundo da taça
const ERUPT0 := 6.9 ## a chama cresce: tremor, brilho no bronze, rugido
const SIL0 := 7.5 ## a silhueta começa a aparecer e sumir entre as línguas de fogo
const CREST := 8.1 ## o penacho e os olhos acendem primeiro
const ERUPT_PEAK := 9.0 ## o jorro no máximo: pedaços incandescentes, fumaça, luz laranja no estádio
## Pulsos de explosão em estágios: cada um sobe o jorro, cospe jorros laterais e bombas
## incandescentes, engole a silhueta por um instante e a devolve mais nítida.
const PULSES: Array[float] = [7.25, 7.85, 8.45, 9.0, 9.45]
const SIL1 := 9.45 ## a silhueta inteira, firme dentro do fogo
const SUCK := 9.8 ## antecipação: ele se encolhe, o fogo é sugado para dentro…
const HUSH := 10.2 ## …silêncio
const TAIL0 := 10.55 ## o fogo rasgado escorre escadaria abaixo como líquido em chamas (a cauda de fogo)
const TAIL1 := 11.6 ## a frente chega ao pé da escada e se espalha pela pista

# 4. As asas se abrem com força (10,35–12,5 s)
const BEAT := 10.35 ## abre as asas de uma vez e dispersa as chamas: onda de choque, clarão, canto
const SONG := 10.4 ## o canto longo, com eco das montanhas
const COLOR1 := 11.3 ## sai da erupção já com as cores do sprite
const SETTLE0 := 10.9 ## desce até a borda da taça…
const SETTLE1 := 11.7 ## …e fica pousado, asas abertas
const SWEEP1 := 11.15 ## as duas frentes de cinza terminam de varrer o campo
const TABLEAU0 := 11.4 ## a imagem principal: pira, mosaico e jogador no mesmo quadro…
const TABLEAU1 := 12.5 ## …por um segundo

# 5. O voo rasante (12,6–15,2 s)
const LEAP := 12.6 ## salta da pira
const PASS := 13.25 ## vira o corpo de lado e passa pelo parceiro
const TORCH := 13.47 ## a ponta da asa cruza a tocha caída: o pavio volta a acender
const HALF1 := 14.6 ## meia volta pela pista até parar diante da pira
const MUSIC := 14.55
const TITLE := 14.65
const END := 15.2 ## o controle volta antes do primeiro ataque
