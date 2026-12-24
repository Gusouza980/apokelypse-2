class_name LegendHazardArt
extends RefCounted

## Desenho dos perigos dos lendários (plano docs/plans/2026-12-10-ataques-dos-lendarios.md, passo visual).
## Cada perigo visível vira UM quad (no referencial do perigo: +x = direção do golpe) e os números dele vão para uma
## textura de dados (SLOTS linhas × TEXELS texels RGBAF, enviada uma vez por quadro; as BLOCK_ROWS linhas seguintes
## guardam os bloqueadores). O shader da família lê o slot pelo UV.x, refaz a forma exata da área que fere (mesma conta
## de LegendHazards._overlaps) numa grade de mundo de PX = 2 (pixel de arte) e pinta o aviso e o golpe de cada skin em
## pixel art (paleta curta do tipo, contorno escuro, pontilhado ordenado).
## Os golpes dos Pokémon dos líderes (skins SK_GYM0 + tipo, GymMon._mark) vão para a família de ginásio
## (shaders/gym_hazard.gdshader, um estilo por tipo; T1.x leva o estilo em GYM_STYLES e não a skin).
## Uma família de shader por tipo (gelo/básico, elétrico, fogo, psíquico), cada uma num canvas item filho do
## LegendHazards com o seu material: os quads de uma família se juntam num lote só. Zero alocação por perigo: os arrays
## do quad e a imagem são pré-alocados.
## Os cristais que o chefe cria (LegendHazards.blockers com blocker_temp = 1: Ruptura do Mew, Barreira do Mewtwo) também
## são desenhados aqui, na família do chefe: sobem do chão, racham a cada golpe absorvido e estilhaçam quando o raio vai a 0.

const SHADERS: Array[Shader] = [
	preload("res://shaders/legend_hazard.gdshader"), # 0: Articuno e básico
	preload("res://shaders/legend_elec.gdshader"), # 1: Zapdos
	preload("res://shaders/legend_fire.gdshader"), # 2: Moltres
	preload("res://shaders/legend_psy.gdshader"), # 3: Mew
	preload("res://shaders/legend_mewtwo.gdshader"), # 4: Mewtwo
	preload("res://shaders/gym_hazard.gdshader"), # 5: golpes dos líderes de ginásio (um estilo por tipo)
	preload("res://shaders/elite_hazard_lorelei.gdshader"), # 6: kits da Liga (o shader do integrante: set_elite_stage)
]
## Shader da família ELITE_FAMILY por integrante (0 Lorelei … 3 Lance): cada duelo só usa o do integrante dele, e um
## shader só com os motivos dele custa menos na GPU que um com os quatro (fatia E2v, plano 2026-12-12 §16).
const ELITE_SHADERS: Array[Shader] = [
	preload("res://shaders/elite_hazard_lorelei.gdshader"),
	preload("res://shaders/elite_hazard_bruno.gdshader"),
	preload("res://shaders/elite_hazard_agatha.gdshader"),
	preload("res://shaders/elite_hazard_lance.gdshader"),
	preload("res://shaders/gym_hazard_brock.gdshader"), # 4: kits do Brock (líderes no padrão da Liga, plano 2026-12-14)
	preload("res://shaders/gym_hazard_misty.gdshader"), # 5: kits da Misty
	preload("res://shaders/gym_hazard_surge.gdshader"), # 6: kits do Lt. Surge
	preload("res://shaders/gym_hazard_erika.gdshader"), # 7: kits da Erika
	preload("res://shaders/gym_hazard_koga.gdshader"), # 8: kits do Koga
	preload("res://shaders/gym_hazard_sabrina.gdshader"), # 9: kits da Sabrina
	preload("res://shaders/gym_hazard_blaine.gdshader"), # 10: kits do Blaine
	preload("res://shaders/gym_hazard_giovanni.gdshader"), # 11: kits do Giovanni
	preload("res://shaders/gym_hazard_plant.gdshader"), # 12: chefe da Usina (final `legend`)
	preload("res://shaders/gym_hazard_safari.gdshader"), # 13: os cinco raros da Zona Safari (final `legend`)
	preload("res://shaders/gym_hazard_frost.gdshader"), # 14: Articuno das Ilhas Espuma (final `legend`)
	preload("res://shaders/gym_hazard_pyre.gdshader"), # 15: Moltres da Estrada Vitória (final `legend`)
	preload("res://shaders/gym_hazard_sprout.gdshader"), # 16: Ancião Li, da Torre Sprout (final `legend`)
	preload("res://shaders/gym_hazard_violet.gdshader"), # 17: Falkner, do Ginásio de Violet (final `legend`)
	null, # 18: reservado ao Ginásio de Azalea
	preload("res://shaders/gym_hazard_goldenrod.gdshader"), # 19: Whitney, do Ginásio de Goldenrod (final `legend`)
	null, # 20: reservado à Torre Queimada
	preload("res://shaders/gym_hazard_ecruteak.gdshader"), # 21: Morty, do Ginásio de Ecruteak (final `legend`)
	preload("res://shaders/gym_hazard_cianwood.gdshader"), # 22: Chuck, do Ginásio de Cianwood (final `legend`)
]
## Atlas de motivos do integrante (uniform `motifs` do shader dele; null = o shader não usa). Bruno: fatia §17 do plano
## 2026-12-12 (tools/make_elite_bruno_motifs.py).
const ELITE_ATLAS: Array[Texture2D] = [null, preload("res://assets/vfx/elite_bruno_motifs.png"),
	preload("res://assets/vfx/elite_agatha_motifs.png"), preload("res://assets/vfx/elite_lance_motifs.png"),
	preload("res://assets/vfx/gym_brock_motifs.png"), preload("res://assets/vfx/gym_misty_motifs.png"),
	preload("res://assets/vfx/gym_surge_motifs.png"), preload("res://assets/vfx/gym_erika_motifs.png"),
	preload("res://assets/vfx/gym_koga_motifs.png"), preload("res://assets/vfx/gym_sabrina_motifs.png"),
	preload("res://assets/vfx/gym_blaine_motifs.png"), preload("res://assets/vfx/gym_giovanni_motifs.png"),
	preload("res://assets/vfx/plant_volt_motifs.png"), preload("res://assets/vfx/safari_motifs.png"),
	preload("res://assets/vfx/frost_motifs.png"), preload("res://assets/vfx/pyre_motifs.png"),
	preload("res://assets/vfx/sprout_motifs.png"), preload("res://assets/vfx/violet_motifs.png"),
	null, preload("res://assets/vfx/goldenrod_motifs.png"),
	null, preload("res://assets/vfx/ecruteak_motifs.png"),
	preload("res://assets/vfx/cianwood_motifs.png")]
## Bruno (§17): quanto o quad de cada skin (ordem B_* de shaders/elite_bruno.gdshaderinc) cresce além da forma, para os
## desenhos que saem dela (punho armado na borda, pedras que saltam, nuvens de poeira), e quanto sobe (o que cai do alto).
const BRUNO_PAD: PackedFloat32Array = [26.0, 50.0, 60.0, 30.0, 0.0, 104.0, 104.0, 104.0, 104.0, 0.0, 30.0, 50.0, 50.0, 30.0,
	30.0, 24.0, 20.0, 22.0, 96.0, 24.0, 40.0, 104.0, 104.0, 20.0, 30.0, 20.0, 40.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const BRUNO_SKY: PackedFloat32Array = [0.0, 200.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 110.0, 0.0, 0.0, 230.0, 60.0, 0.0,
	0.0, 0.0, 70.0, 0.0, 200.0, 0.0, 0.0, 0.0, 0.0, 0.0, 70.0, 0.0, 200.0, 0.0, 0.0, 0.0, 0.0, 0.0]
## Agatha (§19): o mesmo, na ordem A_* de shaders/elite_agatha.gdshaderinc (punho armado na borda, morcego maior que a
## bola, lodo que cai do alto, mandíbula que fecha de cima e de baixo).
const AGATHA_PAD: PackedFloat32Array = [104.0, 22.0, 12.0, 40.0, 0.0, 8.0, 22.0, 34.0, 30.0, 30.0, 0.0, 0.0, 10.0, 34.0,
	44.0, 44.0, 20.0, 44.0, 64.0, 40.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const AGATHA_SKY: PackedFloat32Array = [0.0, 0.0, 130.0, 0.0, 0.0, 0.0, 0.0, 0.0, 40.0, 0.0, 0.0, 0.0, 0.0, 0.0,
	200.0, 0.0, 0.0, 200.0, 60.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const AGATHA_STAGE := 2
## Lance (§21): o mesmo, na ordem L_* de shaders/elite_lance.gdshaderinc (orbe e faíscas do Hiper-raio, setas da
## varredura, mandíbulas, funil do tornado, nuvem e raio, meteoro que desce em diagonal, o Aerodactyl que mergulha).
const LANCE_PAD: PackedFloat32Array = [16.0, 26.0, 16.0, 16.0, 16.0, 24.0, 8.0, 40.0, 12.0, 34.0, 30.0, 36.0, 30.0, 36.0,
	30.0, 14.0, 44.0, 14.0, 60.0, 34.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const LANCE_SKY: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 50.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
	150.0, 0.0, 200.0, 126.0, 140.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const LANCE_STAGE := 3
## Brock (plano 2026-12-14, fatia B1v): o mesmo, na ordem GB_* de shaders/gym_brock.gdshaderinc (braço e pedra do
## Arremesso, punhos da Magnitude, muralha e pedregulhos, cabeça do Onix, pedregulhos do estouro, foices, torrões da
## pista). BROCK_THROW: o quad do Arremesso vai do corpo ao alvo (a pedra voa de um ao outro).
const BROCK_PAD: PackedFloat32Array = [100.0, 0.0, 26.0, 50.0, 34.0, 30.0, 44.0, 96.0, 30.0, 40.0, 44.0, 40.0, 0.0, 0.0,
	0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const BROCK_SKY: PackedFloat32Array = [0.0, 0.0, 0.0, 200.0, 0.0, 0.0, 0.0, 200.0, 0.0, 0.0, 0.0, 30.0, 0.0, 0.0,
	0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const BROCK_STAGE := 4
const BROCK_THROW := 0
## Misty (fatia M1v): o mesmo, na ordem GM_* de shaders/gym_misty.gdshaderinc (orbe no bico e respingo no fim do jato,
## bolhinhas atrás da bolha, meias-luas do giro, divisas do vão, coroa de respingo; a cachoeira do Bote cai do alto).
const MISTY_PAD: PackedFloat32Array = [34.0, 0.0, 26.0, 40.0, 8.0, 0.0, 26.0, 30.0, 40.0, 26.0, 30.0, 0.0, 0.0, 0.0,
	0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const MISTY_SKY: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 200.0, 0.0, 0.0, 200.0, 0.0, 0.0, 0.0,
	0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const MISTY_STAGE := 5
## Lt. Surge (fatia S1v): o mesmo, na ordem SG_* de shaders/gym_surge.gdshaderinc (a bola-fantasma e a estática fora da
## pista, a fumaça da explosão, o aro de eletricidade da Investida Trovão, os raios que caem sobre o anel da Tempestade;
## a nuvem e o raio do Trovão vêm do alto: SG_SKY do shader).
const SURGE_PAD: PackedFloat32Array = [44.0, 14.0, 20.0, 40.0, 34.0, 16.0, 30.0, 34.0, 30.0, 76.0, 16.0, 64.0, 0.0, 0.0,
	0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const SURGE_SKY: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0, 0.0, 190.0, 0.0, 0.0, 0.0, 0.0, 190.0, 0.0, 0.0, 0.0,
	0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const SURGE_STAGE := 6
## Erika (fatia E1v): o mesmo, na ordem EK_* de shaders/gym_erika.gdshaderinc (o tufo e as folhas do chicote, as folhas
## e flores da cerca, o sol em cima da Tangela, a folha maior que a bola, o arco do Ácido, as pétalas fora da faixa, o
## sol na flor do Raio Solar). No Ácido (ERIKA_ACID) o quad deita do corpo ao alvo, como no Arremesso do Brock.
const ERIKA_PAD: PackedFloat32Array = [16.0, 14.0, 0.0, 10.0, 70.0, 8.0, 10.0, 16.0, 10.0, 44.0, 16.0, 44.0, 0.0, 0.0,
	0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const ERIKA_SKY: PackedFloat32Array = [0.0, 0.0, 40.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
	0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const ERIKA_STAGE := 7
const ERIKA_ACID := 4
## Koga (fatia K1v): o mesmo, na ordem KG_* de shaders/gym_koga.gdshaderinc (o arco do Lodo, os gomos da nuvem, os aros
## nos olhos da Venomoth, as escamas que caem do alto, as meias-luas, os pingos da Pancada, a fumaça de onde sai o Golpe
## de Fumaça, a fumaça da Explosão, as shurikens do anel). No Lodo (KOGA_LOB) o quad deita de quem lança ao alvo.
const KOGA_PAD: PackedFloat32Array = [70.0, 8.0, 6.0, 4.0, 44.0, 12.0, 6.0, 8.0, 30.0, 0.0, 30.0, 8.0, 76.0, 16.0,
	40.0, 8.0, 76.0, 12.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const KOGA_SKY: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0, 0.0, 96.0, 0.0, 0.0, 130.0, 20.0, 0.0, 70.0, 0.0, 0.0,
	0.0, 70.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const KOGA_STAGE := 8
const KOGA_LOB := 0
## Sabrina (fatia Sa1v): o mesmo, na ordem SB_* de shaders/gym_sabrina.gdshaderinc (a colher que entorta na mão, o corpo
## que remonta, as colheres que giram em volta do Kadabra antes de sair, a coluna de luz da Previsão, as mãos e os cacos
## da parede, a moldura do Espelho, a mão gigante, as setas do Feixe Sinal). Na Confusão e na Cena Muda (SABRINA_CONF,
## SABRINA_SLAP) o quad deita de quem lança (o Mr. Mime ou uma imagem do Espelho) ao alvo.
const SABRINA_PAD: PackedFloat32Array = [44.0, 40.0, 20.0, 96.0, 8.0, 30.0, 12.0, 30.0, 16.0, 30.0, 10.0, 6.0, 0.0, 20.0,
	12.0, 0.0, 0.0, 8.0, 40.0, 20.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const SABRINA_SKY: PackedFloat32Array = [0.0, 0.0, 40.0, 0.0, 70.0, 0.0, 0.0, 60.0, 70.0, 0.0, 30.0, 0.0, 20.0, 0.0,
	0.0, 30.0, 0.0, 70.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const SABRINA_STAGE := 9
const SABRINA_CONF := 6
const SABRINA_SLAP := 8
## Blaine (fatia Bl1v): o mesmo, na ordem BL_* de shaders/gym_blaine.gdshaderinc (a mandíbula aberta em volta do pouso, as
## línguas da Roda de Fogo, os arcos do Uivo acima da cabeça, o chifre na frente da corrida, o 大 no meio da cruz, as
## chamas na frente da Onda de Calor, o Rapidash na entrada da travessia, os traços de lado do Lança-Chamas, a coluna de
## fogo da Erupção, as labaredas do Inferno).
const BLAINE_PAD: PackedFloat32Array = [8.0, 26.0, 0.0, 12.0, 30.0, 14.0, 0.0, 12.0, 44.0, 26.0, 26.0, 20.0, 16.0, 30.0,
	20.0, 36.0, 30.0, 16.0, 20.0, 40.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const BLAINE_SKY: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0, 50.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
	110.0, 0.0, 0.0, 0.0, 130.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const BLAINE_STAGE := 10
## Giovanni (fatia G1v): o mesmo, na ordem GV_* de shaders/gym_giovanni.gdshaderinc (o chifre na frente da corrida, as
## patas dos lados do corpo, a bola de lama e o pedregulho que caem do alto, as pedras na frente da onda, o que brota das
## fendas em pé (as lâminas de pedra são as mais altas), os espinhos da cerca, a garra na ponta, a broca e os traços de
## lado, as pedras do Abalo).
const GIOVANNI_PAD: PackedFloat32Array = [44.0, 12.0, 4.0, 16.0, 30.0, 26.0, 16.0, 50.0, 40.0, 14.0, 50.0, 60.0, 68.0, 30.0,
	0.0, 30.0, 50.0, 26.0, 26.0, 50.0, 90.0, 36.0, 30.0, 50.0, 50.0, 26.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const GIOVANNI_SKY: PackedFloat32Array = [0.0, 60.0, 0.0, 30.0, 150.0, 0.0, 30.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 150.0,
	0.0, 0.0, 0.0, 0.0, 0.0, 190.0, 0.0, 0.0, 0.0, 190.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const GIOVANNI_STAGE := 11
## Chefe da Usina (S1g): o mesmo, na ordem ZP_* de shaders/gym_plant.gdshaderinc (a sombra de asas abertas e o raio que
## desce com o mergulho, a broca na frente do corpo, a ponta de lança, as penas do leque, o raio-lâmina que cai do alto).
const PLANT_PAD: PackedFloat32Array = [30.0, 110.0, 50.0, 30.0, 24.0]
const PLANT_SKY: PackedFloat32Array = [120.0, 0.0, 0.0, 0.0, 200.0]
const PLANT_STAGE := 12
## Zona Safari (S2v): o mesmo, na ordem SF_* de shaders/gym_safari.gdshaderinc (chifres, punhos e pinças na frente da
## corrida, as lajes das fendas, os bois da manada, os socos, ovos e pedregulhos que caem do alto, a foice na ponta).
const SAFARI_PAD: PackedFloat32Array = [100.0, 40.0, 20.0, 30.0, 70.0, 90.0, 50.0, 30.0, 40.0, 100.0, 30.0, 20.0, 64.0, 60.0,
	10.0, 14.0, 10.0, 100.0, 10.0, 30.0]
const SAFARI_SKY: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 10.0, 160.0, 190.0, 0.0, 90.0, 0.0, 0.0, 0.0,
	0.0, 0.0, 0.0, 0.0, 0.0, 190.0]
const SAFARI_STAGE := 13
## Articuno das Ilhas Espuma (S3g): o mesmo, na ordem ZF_* de shaders/gym_frost.gdshaderinc (as lascas que espirram das
## lanças, a proa de gelo na frente do corpo, a sombra e as garras, a crista do anel, a pedra que cai do alto).
const FROST_PAD: PackedFloat32Array = [24.0, 90.0, 34.0, 40.0, 24.0]
const FROST_SKY: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0, 250.0]
const FROST_STAGE := 14
## Moltres da Estrada Vitória (S4g): o mesmo, na ordem ZM_* de shaders/gym_pyre.gdshaderinc (a proa de ar e as esteiras do
## voo, a lâmina na asa, ele de bico no céu, a vaga do anel, o carvão que cai do alto).
const PYRE_PAD: PackedFloat32Array = [70.0, 30.0, 30.0, 40.0, 24.0]
const PYRE_SKY: PackedFloat32Array = [0.0, 0.0, 330.0, 0.0, 260.0]
const PYRE_STAGE := 15
## Ancião Li (Torre Sprout): os sete primeiros são os da Erika; depois, na ordem SO_K_* de shaders/gym_sprout.gdshaderinc, as
## raízes, a semente que cai, as garras na ponta da pista, o olho sobre a cabeça, a pena e a pena que desce a pique.
const SPROUT_PAD: PackedFloat32Array = [16.0, 14.0, 0.0, 10.0, 70.0, 8.0, 10.0, 60.0, 40.0, 60.0, 64.0, 30.0, 40.0]
const SPROUT_SKY: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 30.0, 230.0, 0.0, 0.0, 0.0, 240.0]
const SPROUT_STAGE := 16
## Falkner (Ginásio de Violet), na ordem VF_K_* de shaders/gym_violet.gdshaderinc: o mesmo, para as cabeças, garras, funil e aves.
const VIOLET_PAD: PackedFloat32Array = [30.0, 14.0, 64.0, 70.0, 26.0, 34.0, 60.0, 26.0, 16.0, 30.0, 40.0, 70.0, 16.0, 34.0, 60.0]
const VIOLET_SKY: PackedFloat32Array = [0.0, 0.0, 130.0, 0.0, 170.0, 0.0, 0.0, 90.0, 0.0, 0.0, 60.0, 0.0, 0.0, 230.0, 260.0]
const VIOLET_STAGE := 17
## Whitney (Ginásio de Goldenrod), na ordem GF_K_* de shaders/gym_goldenrod.gdshaderinc.
const GOLDENROD_PAD: PackedFloat32Array = [30.0, 60.0, 60.0, 70.0, 64.0, 70.0, 36.0, 20.0, 124.0, 60.0, 80.0, 30.0]
const GOLDENROD_SKY: PackedFloat32Array = [0.0, 240.0, 230.0, 0.0, 20.0, 0.0, 0.0, 0.0, 0.0, 270.0, 110.0, 0.0]
const GOLDENROD_STAGE := 19
## Morty (Ginásio de Ecruteak), na ordem EK_K_* de shaders/gym_ecruteak.gdshaderinc.
const ECRUTEAK_PAD: PackedFloat32Array = [50.0, 80.0, 40.0, 90.0, 80.0, 64.0, 90.0, 40.0, 40.0, 90.0, 64.0, 40.0, 40.0, 40.0]
const ECRUTEAK_SKY: PackedFloat32Array = [0.0, 0.0, 0.0, 130.0, 0.0, 0.0, 0.0, 0.0, 90.0, 0.0, 0.0, 110.0, 90.0, 0.0]
const ECRUTEAK_STAGE := 21
## Chuck (Ginásio de Cianwood), na ordem CN_K_* de shaders/gym_cianwood.gdshaderinc.
const CIANWOOD_PAD: PackedFloat32Array = [60.0, 40.0, 40.0, 40.0, 64.0, 40.0, 40.0, 60.0, 40.0, 60.0, 40.0, 60.0, 30.0, 40.0]
const CIANWOOD_SKY: PackedFloat32Array = [0.0, 0.0, 150.0, 0.0, 0.0, 0.0, 0.0, 0.0, 70.0, 0.0, 0.0, 0.0, 80.0, 170.0]
const CIANWOOD_STAGE := 22
const GYM_FAMILY := 5
const ELITE_FAMILY := 6
## Ordem dos estilos em shaders/gym_hazard.gdshader (TY_*); o índice de Journal.types é convertido por nome.
const GYM_STYLES: Array[String] = ["normal", "fire", "water", "grass", "electric", "ice", "fighting", "poison", "ground",
	"flying", "psychic", "bug", "rock", "ghost", "dragon", "dark", "steel", "fairy"]
const SLOTS := 64 ## perigos desenhados ao mesmo tempo (o cérebro põe no máximo ~40); = SLOTS do shader
const TEXELS := 5
const BLOCK_ROWS := 3 ## linhas extras da textura para os bloqueadores (TEXELS por linha)
const PAD := 10.0 ## margem do quad além da forma: contorno de 1 pixel de arte e enfeites
const SHARD_TRAIL := 34.0 ## rastro do estilhaço (px atrás da bola)
const SHADOW_TRAIL := 50.0 ## rastro da Bola Sombra do Mewtwo
const SHARD_RAY := 70.0 ## no aviso, o rumo pontilhado do estilhaço vai até aqui
const SPLASH := 34.0 ## respingo no bloqueador da linha que parou (px além do fim do feixe)
const SKY := 210.0 ## raio da Trovoada e brasa da Chuva de Brasas caem de até SKY px acima do círculo
const GHOST_UP := 66.0 ## a cópia falsa do Mew flutua até GHOST_UP px acima do círculo
const GHOST_BOX := 52.0 ## meia-caixa (px) em volta da origem da linha do Clone para o fantasma do Mewtwo
const CLONE_REACH := 500.0 ## linha do Clone mais curta que isto sai de um clone (legend_brain._cast_clones: 420 × 620)
const SIEGE_SLIDE := 40.0 ## no aviso do Cerco, o eco de cada esfera vem de até SIEGE_SLIDE px de fora
const SK_CRYSTAL_BLOCK := 100 ## skin interna: cristal temporário da Ruptura e da Barreira
const BREAK_SHOW := 0.5 ## s que os cacos do cristal quebrado ficam na tela

## Material de gelo (mantido para LegendHazards._draw; o nó em si não desenha nada: os quads vão para os filhos).
var material: ShaderMaterial
var draw_usec := 0 ## custo do último _draw (CPU), para a medição em tools/capture_legend_attacks.gd
var drawn := 0

var _mats: Array[ShaderMaterial] = []
var _items: Array[RID] = []
var _extra_items: Array[RID] = [] ## retângulos do prewarm com materiais de fora
var _used := PackedByteArray()
var _img: Image
var _tex: ImageTexture
var _quad := PackedVector2Array()
var _uv := PackedVector2Array()
var _col := PackedColorArray()
var _warm := 0 ## quadros de aquecimento já desenhados
var _warm_family := -1
var _warm_tries := 0
var _parented := false
var _gym_style := PackedInt32Array() ## índice em Journal.types -> estilo do shader de ginásio (GYM_STYLES)
# Cristais temporários: instante em que apareceram e quebraram (s do relógio de física), raio original.
var _blk_born := PackedFloat32Array()
var _blk_gone := PackedFloat32Array()
var _blk_r0 := PackedFloat32Array()


func _init() -> void:
	_img = Image.create_empty(TEXELS, SLOTS + BLOCK_ROWS, false, Image.FORMAT_RGBAF)
	_tex = ImageTexture.create_from_image(_img)
	for sh in SHADERS:
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("data", _tex)
		_mats.append(m)
		var it := RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_material(it, m.get_rid())
		_items.append(it)
	material = _mats[0]
	_mats[GYM_FAMILY].set_shader_parameter("type_col", _gym_colors())
	_used.resize(SHADERS.size())
	_quad.resize(4)
	_uv.resize(4)
	_col.resize(4)
	_col.fill(Color.WHITE)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for it in _items:
			RenderingServer.free_rid(it)
		for it in _extra_items:
			RenderingServer.free_rid(it)


## Integrante da Liga destes perigos: a família elite passa a usar o shader dele.
func set_elite_stage(stage: int) -> void:
	if stage >= 0 and stage < ELITE_SHADERS.size() and _mats[ELITE_FAMILY].shader != ELITE_SHADERS[stage]:
		_mats[ELITE_FAMILY].shader = ELITE_SHADERS[stage]
		_mats[ELITE_FAMILY].set_shader_parameter("data", _tex)
		if ELITE_ATLAS[stage] != null:
			_mats[ELITE_FAMILY].set_shader_parameter("motifs", ELITE_ATLAS[stage])


static func family_of(sk: int) -> int:
	if sk >= LegendHazards.SK_E4_0:
		return ELITE_FAMILY
	if sk >= LegendHazards.SK_GYM0:
		return GYM_FAMILY
	if sk >= LegendHazards.SK_SHADOW_BALL:
		return 4
	if sk >= LegendHazards.SK_FAN:
		return 3
	if sk >= LegendHazards.SK_FLARE:
		return 2
	if sk >= LegendHazards.SK_SHOCK:
		return 1
	return 0


## Cor base de cada estilo de ginásio (data/type_color.json), na ordem de GYM_STYLES.
func _gym_colors() -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(GYM_STYLES.size())
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/type_color.json"))
	for k in GYM_STYLES.size():
		var c := Color.from_string(str((d as Dictionary).get(GYM_STYLES[k], "#b0a99f")) if d is Dictionary else "#b0a99f", Color.GRAY)
		out[k] = Vector3(c.r, c.g, c.b)
	return out


## Tabela Journal.types -> estilo (feita uma vez, no 1º desenho). Sem o diário, a ordem de GYM_STYLES.
func _gym_styles(hz: Node) -> void:
	_gym_style.resize(LegendHazards.GYM_TYPES)
	var journal := hz.get_node_or_null("/root/Journal")
	var names: Array = journal.get("types") if journal != null else []
	for j in LegendHazards.GYM_TYPES:
		var k := GYM_STYLES.find(str(names[j])) if j < names.size() else -1
		_gym_style[j] = k if k >= 0 else j


static func _family_of_dex(dex: int) -> int:
	match dex:
		145:
			return 1
		146:
			return 2
		151:
			return 3
		150:
			return 4
	return 0


func _now() -> float:
	return float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second)


func draw(hz: LegendHazards) -> void:
	var t0 := Time.get_ticks_usec()
	if not _parented:
		_parented = true
		_gym_styles(hz)
		for it in _items:
			RenderingServer.canvas_item_set_parent(it, hz.get_canvas_item())
	for f in _items.size():
		if _used[f] != 0:
			RenderingServer.canvas_item_clear(_items[f])
			_used[f] = 0
	var n := 0
	var siege_at := Vector2.INF # centro do Cerco do Mewtwo (média das esferas), achado na 1ª esfera do quadro
	for i in hz.count:
		var tm: float = hz.t[i]
		if tm < 0.0:
			continue
		if n >= SLOTS:
			break
		var k: int = hz.kind[i]
		var sk: int = hz.skin[i]
		var at: Vector2 = hz.pos[i]
		var ax := Vector2.RIGHT
		var len := 0.0
		var flag := 0.0
		# Caixa no referencial do perigo: x0..x1 ao longo de ax, y0..y1 na perpendicular (y < 0 = "acima" no círculo).
		var x0 := 0.0
		var x1 := 0.0
		var hy := 0.0
		var y0 := 0.0
		match k:
			LegendHazards.LINE:
				ax = hz.dir[i]
				len = hz.cut[i] if hz.cut[i] < LegendHazards.FAR else hz.reach[i]
				flag = 1.0 if hz.cut_by[i] >= 0 and len < hz.reach[i] else 0.0
				if sk >= LegendHazards.SK_E4_0 and hz.tag[i] != 0 and hz.kind[i] == LegendHazards.LINE and hz.spin[i] != 0.0:
					flag = 2.0 # giro que vai inverter (Dança Gélida na fase 3): a seta pisca
				var w: float = hz.rad[i] * 0.5
				x0 = -w - PAD
				x1 = len + w + PAD + SPLASH * flag
				hy = w + PAD + SPLASH * 0.6 * flag
				if sk == LegendHazards.SK_FAN:
					x0 = minf(x0, -18.0) # círculo rosa na boca do leque
					hy = maxf(hy, 18.0)
				elif sk == LegendHazards.SK_CLONE:
					x0 = minf(x0, -GHOST_BOX) # o fantasma do Mewtwo em pé na origem
					hy = maxf(hy, GHOST_BOX)
				elif sk == LegendHazards.SK_BARRIER and flag > 0.5:
					x1 = hz.reach[i] + PAD # a sombra segura atrás do cristal vai até o alcance
				elif sk == LegendHazards.SK_CONFUSE:
					hy += 20.0 # setas de lado: para onde o feixe varre
			LegendHazards.CONE:
				ax = hz.dir[i]
				var half := minf(hz.rad[i], PI)
				var r: float = hz.reach[i]
				x0 = minf(-PAD, r * cos(half) - PAD)
				x1 = r + PAD
				hy = (r * sin(half) if half < PI * 0.5 else r) + PAD
			LegendHazards.CIRCLE:
				x1 = hz.rad[i] + PAD
				x0 = -x1
				hy = x1
				if sk >= LegendHazards.SK_GYM0:
					flag = float(hz.flags[i]) # zona (minas) e puxão (vórtice) mudam o desenho
				elif sk == LegendHazards.SK_THUNDER or sk == LegendHazards.SK_EMBER or sk == LegendHazards.SK_STORM:
					y0 = -SKY
				elif sk == LegendHazards.SK_DECOY:
					y0 = -maxf(hy, GHOST_UP)
				elif sk == LegendHazards.SK_SIEGE:
					# +x aponta para o centro do cerco; o quad vai do eco (atrás) até o arco seguro (na frente)
					if siege_at == Vector2.INF:
						siege_at = _siege_center(hz)
					var to_c := siege_at - at
					ax = to_c.normalized() if to_c.length_squared() > 1.0 else Vector2.RIGHT
					len = to_c.length()
					x0 = -(hz.rad[i] + SIEGE_SLIDE + PAD)
					x1 = maxf(x1, len - (len - hz.rad[i] - 6.0) * 0.86 + PAD)
			LegendHazards.RING:
				ax = Vector2.from_angle(hz.gap_a[i])
				var uu := clampf((tm - hz.tele[i]) / maxf(hz.act[i], 0.001), 0.0, 1.0)
				len = lerpf(hz.ring0[i], hz.reach[i], 0.0 if tm < hz.tele[i] else uu)
				flag = hz.gap_h[i]
				var big := len
				if sk == LegendHazards.SK_PSY_RING or sk == LegendHazards.SK_RUPTURE or sk == LegendHazards.SK_MIND_WAVE \
						or sk == LegendHazards.SK_PULSE or sk >= LegendHazards.SK_GYM0:
					big = maxf(len, hz.reach[i]) # o corredor seguro e as sombras vão até o raio final
				if sk == LegendHazards.SK_RUPTURE:
					flag = float(_write_blockers(hz))
				x1 = big + hz.thick[i] * 0.5 + PAD
				x0 = -x1
				hy = x1
			LegendHazards.BOLT:
				var v: Vector2 = hz.vel[i]
				ax = v.normalized() if v.length_squared() > 0.01 else Vector2.RIGHT
				var rb: float = hz.rad[i]
				if sk == LegendHazards.SK_SHADOW_BALL:
					flag = v.length() # velocidade do rastro em px/s
				x0 = -rb - (SHADOW_TRAIL if sk == LegendHazards.SK_SHADOW_BALL else SHARD_TRAIL) - PAD
				x1 = (rb * 1.6 if tm >= hz.tele[i] else (156.0 if sk == LegendHazards.SK_SHADOW_BALL else SHARD_RAY)) + PAD
				hy = rb * 1.6 + PAD
		var face := ax # o eixo que o shader vê (o quad do círculo fica reto; o desenho aponta para `dir`)
		if sk >= LegendHazards.SK_E4_0:
			if k == LegendHazards.CIRCLE:
				face = hz.dir[i] # de quem golpeia para o alvo (GymMon._face)
				len = hz.reach[i] # e a distância entre os dois
			var e := sk - LegendHazards.SK_E4_0
			var stage := e / LegendHazards.E4_PER_STAGE
			if stage == 1 or stage == AGATHA_STAGE or stage == LANCE_STAGE:
				var en := e % LegendHazards.E4_PER_STAGE
				var pad := BRUNO_PAD[en] if stage == 1 else (AGATHA_PAD[en] if stage == AGATHA_STAGE else LANCE_PAD[en])
				x0 -= pad
				x1 += pad
				hy += pad
				if k == LegendHazards.CIRCLE:
					y0 = -hy - (BRUNO_SKY[en] if stage == 1 else (AGATHA_SKY[en] if stage == AGATHA_STAGE else LANCE_SKY[en]))
			elif stage == BROCK_STAGE:
				var en := e % LegendHazards.E4_PER_STAGE
				x0 -= BROCK_PAD[en]
				x1 += BROCK_PAD[en]
				hy += BROCK_PAD[en]
				if k == LegendHazards.CIRCLE:
					y0 = -hy - BROCK_SKY[en]
					if en == BROCK_THROW:
						ax = face # o quad deita do corpo ao alvo
						x0 -= len
			elif stage == MISTY_STAGE:
				var en := e % LegendHazards.E4_PER_STAGE
				x0 -= MISTY_PAD[en]
				x1 += MISTY_PAD[en]
				hy += MISTY_PAD[en]
				if k == LegendHazards.CIRCLE:
					y0 = -hy - MISTY_SKY[en]
			elif stage == SURGE_STAGE:
				var en := e % LegendHazards.E4_PER_STAGE
				x0 -= SURGE_PAD[en]
				x1 += SURGE_PAD[en]
				hy += SURGE_PAD[en]
				if k == LegendHazards.CIRCLE:
					y0 = -hy - SURGE_SKY[en]
			elif stage == ERIKA_STAGE:
				var en := e % LegendHazards.E4_PER_STAGE
				x0 -= ERIKA_PAD[en]
				x1 += ERIKA_PAD[en]
				hy += ERIKA_PAD[en]
				if k == LegendHazards.CIRCLE:
					y0 = -hy - ERIKA_SKY[en]
					if en == ERIKA_ACID:
						ax = face # o quad deita do corpo ao alvo
						x0 -= len
			elif stage == KOGA_STAGE:
				var en := e % LegendHazards.E4_PER_STAGE
				x0 -= KOGA_PAD[en]
				x1 += KOGA_PAD[en]
				hy += KOGA_PAD[en]
				if k == LegendHazards.CIRCLE:
					y0 = -hy - KOGA_SKY[en]
					if en == KOGA_LOB:
						ax = face # o quad deita de quem lança (o Koffing ou o clone) ao alvo
						x0 -= len
			elif stage == SABRINA_STAGE:
				var en := e % LegendHazards.E4_PER_STAGE
				x0 -= SABRINA_PAD[en]
				x1 += SABRINA_PAD[en]
				hy += SABRINA_PAD[en]
				if k == LegendHazards.CIRCLE:
					y0 = -hy - SABRINA_SKY[en]
					if en == SABRINA_CONF or en == SABRINA_SLAP:
						ax = face # o quad deita de quem lança (o Mr. Mime ou uma imagem do Espelho) ao alvo
						x0 -= len
			elif stage == BLAINE_STAGE:
				var en := e % LegendHazards.E4_PER_STAGE
				x0 -= BLAINE_PAD[en]
				x1 += BLAINE_PAD[en]
				hy += BLAINE_PAD[en]
				if k == LegendHazards.CIRCLE:
					y0 = -hy - BLAINE_SKY[en]
			elif stage == GIOVANNI_STAGE:
				var en := e % LegendHazards.E4_PER_STAGE
				x0 -= GIOVANNI_PAD[en]
				x1 += GIOVANNI_PAD[en]
				hy += GIOVANNI_PAD[en]
				if k == LegendHazards.CIRCLE:
					y0 = -hy - GIOVANNI_SKY[en]
			elif stage == PLANT_STAGE:
				var en := e % LegendHazards.E4_PER_STAGE
				x0 -= PLANT_PAD[en]
				x1 += PLANT_PAD[en]
				hy += PLANT_PAD[en]
				if k == LegendHazards.CIRCLE:
					y0 = -hy - PLANT_SKY[en]
			elif stage == SAFARI_STAGE:
				var en := e % LegendHazards.E4_PER_STAGE
				x0 -= SAFARI_PAD[en]
				x1 += SAFARI_PAD[en]
				hy += SAFARI_PAD[en]
				if k == LegendHazards.CIRCLE:
					y0 = -hy - SAFARI_SKY[en]
			elif stage == FROST_STAGE:
				var en := e % LegendHazards.E4_PER_STAGE
				x0 -= FROST_PAD[en]
				x1 += FROST_PAD[en]
				hy += FROST_PAD[en]
				if k == LegendHazards.CIRCLE:
					y0 = -hy - FROST_SKY[en]
			elif stage == PYRE_STAGE:
				var en := e % LegendHazards.E4_PER_STAGE
				x0 -= PYRE_PAD[en]
				x1 += PYRE_PAD[en]
				hy += PYRE_PAD[en]
				if k == LegendHazards.CIRCLE:
					y0 = -hy - PYRE_SKY[en]
			elif stage == SPROUT_STAGE:
				var en := e % LegendHazards.E4_PER_STAGE
				x0 -= SPROUT_PAD[en]
				x1 += SPROUT_PAD[en]
				hy += SPROUT_PAD[en]
				if k == LegendHazards.CIRCLE:
					y0 = -hy - SPROUT_SKY[en]
					if en == ERIKA_ACID:
						ax = face
						x0 -= len
			elif stage == VIOLET_STAGE:
				var en := e % LegendHazards.E4_PER_STAGE
				x0 -= VIOLET_PAD[en]
				x1 += VIOLET_PAD[en]
				hy += VIOLET_PAD[en]
				if k == LegendHazards.CIRCLE:
					y0 = -hy - VIOLET_SKY[en]
			elif stage == GOLDENROD_STAGE:
				var en := e % LegendHazards.E4_PER_STAGE
				x0 -= GOLDENROD_PAD[en]
				x1 += GOLDENROD_PAD[en]
				hy += GOLDENROD_PAD[en]
				if k == LegendHazards.CIRCLE:
					y0 = -hy - GOLDENROD_SKY[en]
			elif stage == ECRUTEAK_STAGE:
				var en := e % LegendHazards.E4_PER_STAGE
				x0 -= ECRUTEAK_PAD[en]
				x1 += ECRUTEAK_PAD[en]
				hy += ECRUTEAK_PAD[en]
				if k == LegendHazards.CIRCLE:
					y0 = -hy - ECRUTEAK_SKY[en]
			elif stage == CIANWOOD_STAGE:
				var en := e % LegendHazards.E4_PER_STAGE
				x0 -= CIANWOOD_PAD[en]
				x1 += CIANWOOD_PAD[en]
				hy += CIANWOOD_PAD[en]
				if k == LegendHazards.CIRCLE:
					y0 = -hy - CIANWOOD_SKY[en]
		if y0 == 0.0:
			y0 = -hy
		var c: Color = hz.tint[i]
		_img.set_pixel(0, n, Color(at.x, at.y, face.x, face.y))
		var sk_out := float(sk)
		var sgn := signf(hz.spin[i])
		if sk >= LegendHazards.SK_E4_0:
			sk_out = float(sk - LegendHazards.SK_E4_0)
			if (sk - LegendHazards.SK_E4_0) / LegendHazards.E4_PER_STAGE == AGATHA_STAGE:
				# Engano (§19): o shader da Agatha recebe os flags na skin; a isca leva a densidade do pontilhado (o alfa
				# da tinta, Rule.fake_alpha) no campo extra (as iscas são círculos, linhas e bolas, que não o usam).
				var fl: int = hz.flags[i]
				if (fl & LegendHazards.F_FAKE) != 0:
					sk_out += 256.0
					flag = c.a
				elif (fl & LegendHazards.F_SHADOW) != 0:
					sk_out += 512.0
		elif sk >= LegendHazards.SK_GYM0:
			sk_out = float(_gym_style[sk - LegendHazards.SK_GYM0])
		elif hz.league:
			sgn += 4.0 # skin de lendário num golpe da Liga: sai tingida (legend_common: hz_league)
		_img.set_pixel(1, n, Color(sk_out, float(k), sgn, tm))
		_img.set_pixel(2, n, Color(hz.rad[i], hz.reach[i], hz.thick[i], len))
		_img.set_pixel(3, n, Color(c.r, c.g, c.b, flag))
		# Semente estável enquanto o perigo vive (o índice muda no swap-remove): o rumo da bola e do tornado, a posição do
		# círculo parado, ou a direção fixa do setor das estacas. Os que giram (nevasca, sopro) são únicos por ataque.
		var sd := 0.0
		if k == LegendHazards.BOLT:
			sd = hz.vel[i].angle()
		elif k == LegendHazards.CIRCLE:
			sd = hz.vel[i].angle() if hz.vel[i] != Vector2.ZERO else fposmod(at.x * 0.0137 + at.y * 0.0071, 64.0)
			if sk == LegendHazards.SK_DECOY:
				sd = hz.thick[i] # 1 = a cópia verdadeira
		elif k == LegendHazards.LINE and sk == LegendHazards.SK_CLONE:
			sd = 1.0 if hz.reach[i] < CLONE_REACH else 0.0 # 1 = sai de um clone (fantasma na origem)
		elif k == LegendHazards.CONE and hz.spin[i] == 0.0 and (hz.flags[i] & LegendHazards.F_AIM) == 0:
			sd = ax.angle()
		_img.set_pixel(4, n, Color(hz.ring0[i], sd, hz.tele[i], hz.act[i]))
		_put(hz, family_of(sk), n, at, ax, x0, x1, y0, hy)
		n += 1
	n = _draw_crystals(hz, n)
	drawn = n
	if _warm < 2:
		_warm_up(hz, n)
	if n > 0:
		_tex.update(_img)
	draw_usec = Time.get_ticks_usec() - t0


## Centro do Cerco: média das esferas do Mewtwo vivas (legend_brain._cast_siege põe as oito em volta do jogador).
func _siege_center(hz: LegendHazards) -> Vector2:
	var sum := Vector2.ZERO
	var c := 0
	for j in hz.count:
		if hz.skin[j] == LegendHazards.SK_SIEGE:
			sum += hz.pos[j]
			c += 1
	return sum / float(maxi(c, 1))


## Quad (x0..x1) × (y0..y1) no referencial (at, ax) para a família `f`, slot `n`.
func _put(hz: LegendHazards, f: int, n: int, at: Vector2, ax: Vector2, x0: float, x1: float, y0: float, y1: float) -> void:
	var ay := Vector2(-ax.y, ax.x)
	_quad[0] = hz.to_local(at + ax * x0 + ay * y0)
	_quad[1] = hz.to_local(at + ax * x1 + ay * y0)
	_quad[2] = hz.to_local(at + ax * x1 + ay * y1)
	_quad[3] = hz.to_local(at + ax * x0 + ay * y1)
	var slot := Vector2(float(n), 0.0)
	_uv[0] = slot
	_uv[1] = slot
	_uv[2] = slot
	_uv[3] = slot
	RenderingServer.canvas_item_add_primitive(_items[f], _quad, _col, _uv, RID())
	_used[f] = 1


## Bloqueadores (postes, pilares, cristais) nas linhas depois dos slots: a Ruptura recorta a onda atrás deles.
func _write_blockers(hz: LegendHazards) -> int:
	var nb := mini(hz.blockers.size(), BLOCK_ROWS * TEXELS)
	for b in nb:
		var bk: Vector3 = hz.blockers[b]
		_img.set_pixel(b % TEXELS, SLOTS + b / TEXELS, Color(bk.x, bk.y, bk.z, float(hz.blocker_temp[b])))
	return nb


## Cristais da Ruptura (bloqueadores criados pelo chefe): um quad por cristal na família psíquica.
func _draw_crystals(hz: LegendHazards, n: int) -> int:
	var nb := hz.blockers.size()
	if nb == 0:
		return n
	if _blk_born.size() != nb:
		var old := _blk_born.size()
		_blk_born.resize(nb)
		_blk_gone.resize(nb)
		_blk_r0.resize(nb)
		for b in range(old, nb):
			_blk_born[b] = -1.0
			_blk_gone[b] = -1.0
			_blk_r0[b] = 0.0
		if nb < old:
			_blk_born.fill(-1.0)
			_blk_gone.fill(-1.0)
	var now := _now()
	for b in nb:
		if hz.blocker_temp[b] == 0:
			continue
		var bk: Vector3 = hz.blockers[b]
		if bk.z > 0.0 and _blk_born[b] < 0.0:
			_blk_born[b] = now
			_blk_gone[b] = -1.0
			_blk_r0[b] = bk.z
		elif bk.z <= 0.0 and _blk_born[b] >= 0.0 and _blk_gone[b] < 0.0:
			_blk_gone[b] = now
		if _blk_born[b] < 0.0:
			continue
		var gone := now - _blk_gone[b] if _blk_gone[b] >= 0.0 else -1.0
		if gone > BREAK_SHOW:
			_blk_born[b] = -1.0 # some de vez; se o índice voltar a ter raio, nasce de novo
			continue
		if n >= SLOTS:
			break
		var r0: float = _blk_r0[b]
		var at := Vector2(bk.x, bk.y)
		_img.set_pixel(0, n, Color(at.x, at.y, 1.0, 0.0))
		_img.set_pixel(1, n, Color(float(SK_CRYSTAL_BLOCK), -1.0, 0.0, now - _blk_born[b]))
		_img.set_pixel(2, n, Color(r0, hz.blocker_hp[b], 0.0, gone))
		_img.set_pixel(3, n, Color(1.0, 1.0, 1.0, 0.0))
		_img.set_pixel(4, n, Color(0.0, float(b), 0.35, 0.0))
		var side := r0 + PAD + 22.0
		# na família do chefe dono (Mew 3, Mewtwo 4); antes de saber o dono, a do Mew
		_put(hz, _warm_family if _warm_family >= 3 else 3, n, at, Vector2.RIGHT, -side, side, -(r0 * 3.0 + PAD + 22.0), r0 * 0.7 + PAD + 14.0)
		n += 1
	return n


## Aquecimento: na 1ª vez que o nó desenha, um quad de 2 px no centro da tela com um perigo vazio (raio negativo: o
## shader descarta tudo), no material da família deste lendário, por 2 quadros — o shader compila (ou sai do cache) na
## entrada da luta, não no meio do 1º aviso. Só roda nos primeiros quadros, fora do laço quente.
func _warm_up(hz: LegendHazards, n: int) -> void:
	if _warm_family < 0 and String(hz.name).begins_with("GymHazards"): # GymMon (irmãos viram GymHazards2...)
		_warm_family = GYM_FAMILY
	if _warm_family < 0:
		var dex := _owner_dex(hz)
		if dex == 0 and n == 0 and _warm_tries < 30:
			_warm_tries += 1
			_redraw_next_frame(hz) # o cérebro ainda não recebeu o setup: tenta no próximo quadro
			return
		_warm_family = _family_of_dex(dex)
	_warm += 1
	if n < SLOTS:
		var cam := hz.get_viewport().get_camera_2d()
		var mid := cam.get_screen_center_position() if cam != null else hz.global_position
		_warm_slot(n, mid)
		_put(hz, _warm_family, n, mid, Vector2.RIGHT, -1.0, 1.0, -1.0, 1.0)
		for f in hz.warm_families: # GymMon da Liga: elite e as de lendário do kit, aquecidas junto
			if f != _warm_family and f >= 0 and f < _items.size():
				_put(hz, f, n, mid, Vector2.RIGHT, -1.0, 1.0, -1.0, 1.0)
		_tex.update(_img)
	if _warm < 2:
		_redraw_next_frame(hz)


## Slot vazio de aquecimento em `n`: raio negativo (o shader de toda família descarta tudo).
func _warm_slot(n: int, at: Vector2) -> void:
	_img.set_pixel(0, n, Color(at.x, at.y, 1.0, 0.0))
	_img.set_pixel(1, n, Color(0.0, float(LegendHazards.CIRCLE), 0.0, 0.0))
	_img.set_pixel(2, n, Color(-50.0, 0.0, 0.0, 0.0))
	_img.set_pixel(4, n, Color(0.0, 0.0, 1.0, 1.0))


## Aquecimento fora da luta (cartão de apresentação da Liga, com a árvore parada): um quad de 2 px no centro de `host`
## (um CanvasItem visível, coordenadas de tela) por família de `families`, com o slot vazio. Também desenha um retângulo
## transparente com cada material de `extra` (sinais do corpo). Fica até `prewarm_end` (o dono guarda a referência).
func prewarm(host: CanvasItem, families: PackedInt32Array, extra: Array[Material] = []) -> void:
	var mid := host.get_viewport_rect().size * 0.5
	_warm_slot(0, mid)
	_tex.update(_img)
	_warm = 2 # já aquecido: o draw normal não repete
	for f in families:
		if f < 0 or f >= _items.size():
			continue
		RenderingServer.canvas_item_set_parent(_items[f], host.get_canvas_item())
		_quad[0] = mid + Vector2(-1.0, -1.0)
		_quad[1] = mid + Vector2(1.0, -1.0)
		_quad[2] = mid + Vector2(1.0, 1.0)
		_quad[3] = mid + Vector2(-1.0, 1.0)
		_uv.fill(Vector2.ZERO)
		RenderingServer.canvas_item_add_primitive(_items[f], _quad, _col, _uv, RID())
	for m in extra:
		var it := RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(it, host.get_canvas_item())
		RenderingServer.canvas_item_set_material(it, m.get_rid())
		RenderingServer.canvas_item_add_rect(it, Rect2(mid, Vector2(2.0, 2.0)), Color(1.0, 1.0, 1.0, 0.0))
		_extra_items.append(it) # liberado com os outros no fim


## Dex do chefe dono destes perigos: o LegendBrain filho de um lendário da fenda (grupo "legend") ou do Mewtwo (grupo
## "finale", onde o cérebro não se chama "Brain") cujo `hazards` é este nó. 0 se ainda não achou.
func _owner_dex(hz: LegendHazards) -> int:
	for g in [&"legend", &"finale"]:
		for b in hz.get_tree().get_nodes_in_group(g):
			for c in (b as Node).get_children():
				if c.get("hazards") == hz and c.get("dex") != null:
					return int(c.get("dex"))
	return 0


## Pede outro _draw no quadro seguinte (call_deferred dentro do _draw cairia na mesma descarga da fila e repetiria sem fim).
func _redraw_next_frame(hz: LegendHazards) -> void:
	var tree := hz.get_tree()
	if tree != null and not tree.process_frame.is_connected(hz.queue_redraw):
		tree.process_frame.connect(hz.queue_redraw, CONNECT_ONE_SHOT)
