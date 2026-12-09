class_name AllyMeta
extends RefCounted

## O que uma captura rendeu (plano companheiros-captura, T3): espécie, IV, raridade do vínculo e traits. Sorteado no
## acerto da captura (AllyTeam.roll_meta), mostrado na cena e na tela de comparação e entregue ao time se o jogador
## ficar com ele.

var dex := 0
var mon_name := ""
var iv := PackedInt32Array()
var bond := 0
var traits: Array[AllyTrait] = []
## Golpes sorteados para ele (ids de data/moves.json), conhecidos antes de ele entrar no time para a comparação.
var attacks: Array[String] = []
var buffs: Array[String] = []
## Ficou no time? (false = soltado; vale para o resumo do fim da run, T6)
var kept := false
## O companheiro que esta captura virou (null se foi solta ou já saiu do time): a forma final lê dele.
var ally: Node2D
## Lendário capturado (fenda ou Difícil; plano 2026-12-09-captura-de-lendarios): não vira companheiro, não tem
## vínculo nem traits; só vai para a coleção no fim da run, como as capturas de companheiro. `from` = origem no save.
var legend := false
var from := "ally"


## Alguma trait lendária? (a cena acende raios dourados com o vínculo ou uma trait lendária)
func has_legendary_trait() -> bool:
	for t in traits:
		if t.rarity >= 4:
			return true
	return false


func is_legendary() -> bool:
	return bond >= 3 or has_legendary_trait()
