class_name ChestField
extends RefCounted

## Liga os baús do mapa na run (plano 2026-12-08-baus-e-mapa-do-tesouro, B1–B3): sorteio por tile do web
## (WorldGen.chest_at) com o Cazatesoros da run. Chamado uma vez no começo da run; com o mapa infinito (plano
## 2026-12-08-mapa-infinito) os baús entram e saem com os pedaços em volta do jogador (PropStream).


static func spawn(host: Node) -> void:
	if host == null:
		return
	var stream := PropStream.of(host)
	if stream.chests_on:
		return
	# O Cazatesoros vem direto dos perks do Pokémon da run (o `begin_run` do jogador ainda pode não ter rodado).
	var dex := int(RunConfig.dex)
	stream.chest_mul = (Upgrades.perks_for(dex) as Upgrades.Perks).chest_mul
	stream.chests_on = true
	stream.refresh_now()
