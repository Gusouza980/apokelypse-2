extends SceneTree

## Verificação automatizada do sistema de Álbum TCG + Baú de Vitória (plano 2026-12-09-album-tcg).
## Uso: godot --headless --path /home/gustavo/godot-projects/apokelypse-2-tcg --script res://tools/check_tcg.gd

var _failures := 0


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("FAIL: " + msg)
		print("  [FAIL] " + msg)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== check_tcg: iniciando ===")
	_check_catalog_and_assets()
	_check_save_and_migration()
	_check_rarity_distribution_and_chest()
	await _check_ui_and_integration()

	if _failures == 0:
		print("check_tcg_OK")
		quit(0)
	else:
		print("=== check_tcg: FAILED (%d erros) ===" % _failures)
		quit(1)


func _check_catalog_and_assets() -> void:
	TcgCollection.reload_cache()
	var sets := TcgCollection.sets()
	_assert(sets.size() == 177, "Esperados 177 sets, veio %d" % sets.size())
	_assert(TcgCollection.total_cards() == 20811, "Esperadas 20811 cartas, veio %d" % TcgCollection.total_cards())

	var base_set := TcgCollection.set_by_id("base1")
	var sv151 := TcgCollection.set_by_id("sv3pt5")
	_assert(not base_set.is_empty() and int(base_set.get("total", 0)) == 102, "base1 precisa ter 102 cartas")
	_assert(not sv151.is_empty() and int(sv151.get("total", 0)) == 207, "sv3pt5 precisa ter 207 cartas")

	var missing_files := 0
	for s: Variant in sets:
		var sd := s as Dictionary
		for c: Variant in (sd.get("cards", []) as Array):
			var cd := c as Dictionary
			var img_path := str(cd.get("image", ""))
			if not img_path.ends_with(".webp") or not FileAccess.file_exists(img_path):
				missing_files += 1
	_assert(missing_files == 0, "Arquivos WebP ausentes: %d" % missing_files)

	# Verifica carregamento sob demanda via TcgArt
	var sample_tex := TcgArt.load_card_texture("res://assets/tcg/base1/base1-4.webp")
	_assert(sample_tex != null and sample_tex.get_width() > 100, "Charizard base1-4 precisa carregar via TcgArt.load_card_texture")
	_assert(TcgArt.card_back() != null, "TcgArt.card_back não pode ser null")
	_assert(TcgArt.empty_slot_icon() != null, "TcgArt.empty_slot_icon não pode ser null")
	_assert(TcgArt.binder_ring() != null, "TcgArt.binder_ring não pode ser null")
	_assert(TcgArt.victory_chest_closed() != null, "TcgArt.victory_chest_closed não pode ser null")
	_assert(TcgArt.victory_chest_lid() != null, "TcgArt.victory_chest_lid não pode ser null")
	_assert(TcgArt.victory_chest_body() != null, "TcgArt.victory_chest_body não pode ser null")
	_assert(TcgArt.coin_pile() != null, "TcgArt.coin_pile não pode ser null")
	for t: String in TcgCollection.TIER_ORDER:
		_assert(TcgArt.rarity_icon(t) != null, "rarity_icon(%s) não pode ser null" % t)
	print("  [OK] Catálogo (%d sets, %d cartas) e TcgArt verificados" % [sets.size(), TcgCollection.total_cards()])


func _check_save_and_migration() -> void:
	var save_node: Node = root.get_node("SaveGame")
	var fresh: Dictionary = save_node.call("new_save")
	_assert(fresh.has("tcg") and (fresh["tcg"] is Dictionary), "new_save() precisa conter chave 'tcg'")
	var legacy := {"v": 3, "coins": 500, "owned": {"4": {"at": 1, "from": "starter"}}, "partner": 4, "custom_keep": 42}
	var mig: Dictionary = save_node.call("migrate", legacy)
	_assert(mig.has("tcg") and int((mig["tcg"] as Dictionary).get("chests_opened", -1)) == 0, "migrate() precisa inicializar 'tcg'")
	_assert(int(mig.get("custom_keep", 0)) == 42, "migrate() não pode apagar chaves existentes")

	var g1 := TcgCollection.grant_card(mig, "base1-4", 1000)
	_assert(bool(g1.get("is_new", false)) and int(g1.get("count", 0)) == 1 and int(g1.get("refund_coins", -1)) == 0, "1a obtenção precisa ser nova sem reembolso")
	var g2 := TcgCollection.grant_card(mig, "base1-4", 2000)
	_assert(not bool(g2.get("is_new", true)) and int(g2.get("count", 0)) == 2 and int(g2.get("refund_coins", 0)) > 0, "2a obtenção precisa incrementar count e dar reembolso")
	_assert(TcgCollection.owned_in_set(mig, "base1") == 1, "owned_in_set(base1) precisa ser 1")
	_assert(TcgCollection.owned_total(mig) == 1, "owned_total precisa ser 1")
	print("  [OK] SaveGame new_save/migrate e TcgCollection.grant_card verificados")


func _check_rarity_distribution_and_chest() -> void:
	var save_node: Node = root.get_node("SaveGame")
	var save: Dictionary = save_node.call("new_save")
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261209

	var counts := {"common": 0, "uncommon": 0, "rare": 0, "holo": 0, "ultra": 0, "secret": 0}
	var coin_prizes := 0
	var card_prizes := 0
	var dup_refunds := 0

	for i in 800:
		var res := TcgCollection.roll_victory_chest(save, "normal", rng)
		_assert(not res.is_empty(), "roll_victory_chest não pode retornar vazio")
		var items: Array = res.get("items", [])
		_assert(items.size() == 3, "Baú normal deve sortear 3 prêmios")
		var has_card := false
		var has_coins := false
		for it: Variant in items:
			var d := it as Dictionary
			if str(d.get("kind", "")) == "coins":
				has_coins = true
				coin_prizes += 1
				_assert(int(d.get("amount", 0)) > 0, "Prêmio de moedas precisa ser > 0")
			else:
				has_card = true
				card_prizes += 1
				var tier := str(d.get("tier", ""))
				counts[tier] = int(counts.get(tier, 0)) + 1
				if not bool(d.get("is_new", true)):
					dup_refunds += int(d.get("refund_coins", 0))
		_assert(has_card and has_coins, "Cada baú deve garantir >=1 carta e >=1 prêmio de moedas")

	_assert(int((save["tcg"] as Dictionary).get("chests_opened", 0)) == 800, "chests_opened deve contabilizar 800")
	_assert(coin_prizes > 0 and card_prizes > 0 and dup_refunds > 0, "Sorteio deve gerar moedas, cartas e reembolsos de repetidas")
	_assert(counts["common"] > counts["uncommon"], "common (%d) > uncommon (%d)" % [counts["common"], counts["uncommon"]])
	_assert(counts["uncommon"] > counts["rare"], "uncommon (%d) > rare (%d)" % [counts["uncommon"], counts["rare"]])
	_assert(counts["rare"] > counts["holo"], "rare (%d) > holo (%d)" % [counts["rare"], counts["holo"]])
	_assert(counts["holo"] > counts["ultra"], "holo (%d) > ultra (%d)" % [counts["holo"], counts["ultra"]])
	_assert(counts["ultra"] > counts["secret"], "ultra (%d) > secret (%d)" % [counts["ultra"], counts["secret"]])
	print("  [OK] Distribuição de raridades em 800 baús: ", counts)


func _check_ui_and_integration() -> void:
	# Semeia algumas cartas no SaveGame em memória para testar slots ocupados e vazios
	var save := root.get_node_or_null("SaveGame")
	if save:
		var sdata: Dictionary = save.call("data")
		TcgCollection.grant_card(sdata, "base1-1", 1000) # Alakazam Holo
		TcgCollection.grant_card(sdata, "base1-4", 1001) # Charizard Holo
		TcgCollection.grant_card(sdata, "sv3pt5-205", 1002) # Mew ex Hyper Rare (secret)

	# 1. Testa TcgAlbumUi
	var album_script := load("res://scripts/tcg_album_ui.gd") as Script
	_assert(album_script != null, "tcg_album_ui.gd precisa compilar")
	var album: Control = album_script.new()
	album.size = Vector2(1056, 720)
	root.add_child(album)
	await process_frame
	album.call("open")
	_assert(album.call("current_set_id") == "base1", "Álbum deve iniciar no primeiro set (base1)")
	album.call("open_set", "base1") # o álbum abre na seleção de sets; o fichário 3x3 vem ao abrir um set
	_assert(album.call("slot_count") == 9, "Página 0 de base1 deve mostrar 9 slots")
	_assert(album.call("total_pages") == 12, "base1 (102 cartas) deve ter 12 páginas (ceil(102/9))")
	_assert(album.call("selected_card_id") == "base1-1", "1o slot selecionado deve ser base1-1")
	album.call("go_page", 1)
	_assert(album.call("current_page") == 1, "go_page(1) deve ir para página 1")
	album.call("set_filter", "owned")
	_assert(album.call("slot_count") == 2, "Filtro 'owned' em base1 deve mostrar 2 cartas obtidas")
	album.call("select_set", "sv3pt5")
	_assert(album.call("current_set_id") == "sv3pt5", "select_set('sv3pt5') deve trocar para 151")
	_assert(album.call("slot_count") == 1, "Filtro 'owned' em sv3pt5 deve mostrar 1 carta obtida")
	album.queue_free()

	# 2. Testa TcgVictoryChest e RunEndUi (vitória vs derrota)
	var end_script := load("res://scripts/run_end_ui.gd") as Script
	_assert(end_script != null, "run_end_ui.gd precisa compilar")
	var end_ui: CanvasLayer = end_script.new()
	root.add_child(end_ui)
	await process_frame
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var chest_payload := TcgCollection.roll_victory_chest(save.call("data") as Dictionary, "hard", rng)
	var payout_win := {
		"coins": 320,
		"total_coins": 1500,
		"parts": {"time": 120, "kills": 150, "bosses": 50, "start": 0},
		"tcg_chest": chest_payload,
	}
	end_ui.call("show_result", true, "15:00", 24, 980, payout_win)
	var vc: TcgVictoryChest = end_ui.call("tcg_chest")
	_assert(vc != null and vc.visible and vc.call("is_pending_open"), "Na vitória o Baú de Vitória deve aparecer fechado aguardando abertura")
	_assert(vc.call("reward_count") == 4, "Baú no Difícil deve ter 4 recompensas")
	vc.call("open_chest")
	_assert(vc.call("is_opened") and not vc.call("is_pending_open"), "open_chest() deve marcar o baú como aberto")

	# Na derrota, o baú não deve aparecer
	end_ui.call("show_result", false, "04:12", 8, 120, {"coins": 50, "total_coins": 1550, "parts": {"time": 30, "kills": 20, "bosses": 0, "start": 0}})
	_assert(not vc.visible, "Na derrota o Baú de Vitória deve ficar oculto")
	end_ui.queue_free()

	# 3. Testa TitleScreen + abertura do Álbum TCG pelo Acampamento
	var title_scene := load("res://scenes/title.tscn") as PackedScene
	if title_scene:
		var title := title_scene.instantiate()
		root.add_child(title)
		await process_frame
		title.call("open_tcg")
		await process_frame
		title.call("back_to_title")
		title.queue_free()

	print("  [OK] TcgAlbumUi, TcgVictoryChest, RunEndUi e TitleScreen verificados")
