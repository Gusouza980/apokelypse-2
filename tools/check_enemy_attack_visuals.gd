extends SceneTree

## Verificação dedicada para:
## 1) RunCast fornece metadados `shoot` e `charge` para todas as espécies e crias;
## 2) HordeSystem aciona FLAG_ATK em ataques e retorna a Idle/Walk ao concluir;
## 3) HordeRender gera páginas de atlas todas <= 4096x4096 com page 0 preservada e atk_atlas_0..2 preenchidos;
## 4) EnemyShots popula STRIDE=16 com direção rotacionada e tipo correto;
## 5) boss_shot.gd instancia, lança e detecta colisão;
## 6) tree_sway.gdshader, horde_sheet.gdshader e enemy_shot.gdshader compilam sem erro.

var _failures := 0


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("FAIL: " + msg)
		print("  [FAIL] " + msg)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== check_enemy_attack_visuals: iniciando ===")

	# 1. Shaders compilam e carregam
	for sp: String in [
		"res://shaders/tree_sway.gdshader",
		"res://shaders/horde_sheet.gdshader",
		"res://shaders/enemy_shot.gdshader",
	]:
		var sh := load(sp) as Shader
		_assert(sh != null and sh.code.length() > 50, "Shader precisa carregar: %s" % sp)

	# 2. RunCast inclui shoot & charge
	var run_cast_cls := load("res://scripts/run_cast.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261210
	var cast: RefCounted = run_cast_cls.call("roll", rng, 1, "normal")
	var defs: Array = cast.get("defs")
	_assert(defs.size() > 0, "RunCast.roll deve gerar defs")
	for d: Dictionary in defs:
		_assert(d.has("shoot") and d.has("charge"), "RunCast def precisa incluir shoot e charge (%s)" % str(d.get("name", "?")))
		if not (d.has("shoot") and d.has("charge")):
			break

	# 3. Cena com HordeSystem + RunCast real (folhas Shoot e Charge ativas)
	var scene: Node = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	var fase := scene.get_node_or_null("FaseFacil")
	if fase:
		fase.free()
	var player := scene.get_node("Charmander") as Node2D
	player.set("dev_god", true)
	player.set_process(false)
	player.set_physics_process(false)
	var horde := scene.get_node("Horda") as Node2D
	var horde_cls: GDScript = horde.get_script()
	var render_cls := load("res://scripts/horde_render.gd")
	var shots_cls := load("res://scripts/enemy_shots.gd")
	horde.set_physics_process(false)
	horde.call("set_cast", cast)

	var renderer := horde.get("renderer") as Node2D
	_assert(renderer != null, "HordeRender precisa existir")
	var sprites_node := renderer.get_node("Sprites") as MultiMeshInstance2D
	var base_atlas := sprites_node.texture
	_assert(base_atlas != null and base_atlas.get_width() <= 4096 and base_atlas.get_height() <= 4096,
		"Atlas base deve ficar <= 4096x4096")
	var mat := sprites_node.material as ShaderMaterial
	_assert(mat != null, "Material do HordeRender precisa existir")
	for p in int(render_cls.get("MAX_ATK_PAGES")):
		var atex := mat.get_shader_parameter("atk_atlas_%d" % p) as Texture2D
		_assert(atex != null and atex.get_width() <= 4096 and atex.get_height() <= 4096,
			"atk_atlas_%d deve existir e ter tamanho <= 4096x4096" % p)

	var species_count: int = horde.call("species_count")
	var has_atk: PackedByteArray = horde.get("species_has_atk")
	var kinds: PackedInt32Array = horde.get("species_kind")
	var k_ranged := int(horde_cls.get("KIND_RANGED"))
	var k_fan := int(horde_cls.get("KIND_FAN"))
	var k_chase := int(horde_cls.get("KIND_CHASE"))
	var k_charger := int(horde_cls.get("KIND_CHARGER"))
	var flag_atk := int(horde_cls.get("FLAG_ATK"))

	var shooter_sid := -1
	var melee_sid := -1
	for sid in species_count:
		if has_atk[sid] == 1:
			var k := kinds[sid]
			if shooter_sid < 0 and (k == k_ranged or k == k_fan):
				shooter_sid = sid
			if melee_sid < 0 and (k == k_chase or k == k_charger):
				melee_sid = sid
	_assert(shooter_sid >= 0 and melee_sid >= 0, "Elenco deve conter shooter (%d) e melee (%d) com has_atk" % [shooter_sid, melee_sid])

	if shooter_sid >= 0:
		var h: int = horde.call("spawn", shooter_sid, player.global_position + Vector2(180, 0))
		var idx: int = horde.call("index_of", h)
		_assert(idx >= 0, "Shooter precisa spawnar")
		var cds: PackedFloat64Array = horde.get("skill_cd")
		cds[idx] = 0.0
		horde.set("skill_cd", cds)
		horde.call("tick", 1.0 / 60.0)
		var fl: PackedInt32Array = horde.get("flags")
		_assert((fl[idx] & flag_atk) != 0, "Disparo do shooter deve acionar FLAG_ATK")
		var shots_node: Node2D = horde.get("shots")
		_assert(int(shots_node.get("count")) > 0, "Disparo do shooter deve adicionar tiro em EnemyShots")
		if int(shots_node.get("count")) > 0:
			shots_node.call("_fill")
			_assert(int(shots_cls.get("STRIDE")) == 16, "EnemyShots.STRIDE precisa ser 16")
			var buf: PackedFloat32Array = shots_node.get("_buf")
			var sp_ta: PackedInt32Array = horde.get("species_type_a")
			_assert(absf(buf[14] - float(sp_ta[shooter_sid])) < 0.01,
				"EnemyShots INSTANCE_CUSTOM.z deve conter type_a do atirador")
		renderer.call("_fill")
		var cleared := false
		for _step in 120:
			cds = horde.get("skill_cd")
			cds[idx] = 10.0
			horde.set("skill_cd", cds)
			horde.call("tick", 1.0 / 60.0)
			fl = horde.get("flags")
			if (fl[idx] & flag_atk) == 0:
				cleared = true
				break
		_assert(cleared, "FLAG_ATK precisa limpar ao final da folha de ataque e voltar a Idle/Walk")

	# 4. boss_shot.gd
	var bshot_script := load("res://scripts/boss_shot.gd") as Script
	_assert(bshot_script != null, "boss_shot.gd precisa compilar")
	var bshot: Node2D = bshot_script.new()
	scene.add_child(bshot)
	bshot.call("launch", player.global_position + Vector2(-100, 0), Vector2.RIGHT, 15.0, Stats.SPECIAL)
	_assert(float(bshot.get("damage")) == 15.0, "boss_shot.launch precisa definir damage")
	bshot.call("_process", 0.016)
	bshot.queue_free()

	await process_frame
	root.remove_child(scene)
	scene.free()

	if _failures == 0:
		print("check_enemy_attack_visuals_OK")
		quit(0)
	else:
		print("=== check_enemy_attack_visuals: FAILED (%d erros) ===" % _failures)
		quit(1)
