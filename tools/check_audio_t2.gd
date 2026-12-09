extends SceneTree

## Sons de combate (plano 2026-12-08-som, "sons de combate").
## Uso: godot --headless --path . --script res://tools/check_audio_t2.gd
## Confere: em headless o Sfx fica desligado (disparos não contam); todos os efeitos e os 378 sons de golpe (7 formas × 18
## tipos × 3) carregam, mono, curtos e sem loop; todo golpe de data/moves.json tem som (menos trail), e a lista dos sem
## som sai no log; com um SfxBank de teste: MIN_GAP (por efeito e, nos golpes, por forma), orçamento por quadro, teto de
## vozes, agregação de mortes (20 no quadro = 1–2 sons), corte fora da câmera e o combo de tom do xp.

const DIR := "res://assets/audio/sfx/"

var _fail := ""
var _frame := 0
var _dir: Node
var _bank: Node


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		_headless_checks()
		_file_checks()
		_coverage_checks()
		_dir = (load("res://scripts/audio_director.gd") as GDScript).new()
		_dir.set("allow_headless", true)
		root.add_child(_dir)
		_bank = _dir.get("sfx_bank")
		return false
	if _frame < 400 and _bank != null:
		_bank.call("_collect")
		if not bool(_bank.call("loaded")):
			return false
	_bank_checks()
	_dir.free()
	Sfx.on = false
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("AUDIO_T2_OK")
		quit()
	return true


func _headless_checks() -> void:
	_check(not Sfx.on, "Sfx ligado em headless")
	Sfx.reset()
	Sfx.at(Sfx.HIT, Vector2.ZERO)
	Sfx.ui(Sfx.CONFIRM)
	Sfx.shot({"kind": "projectile", "type": "fire"}, Vector2.ZERO)
	_check(Sfx.queued == 0 and Sfx.dirty_n == 0, "disparo contou em headless")
	var d: Node = root.get_node("AudioDirector")
	_check(d.get_node_or_null("Sfx") == null, "SfxBank criado em headless")


func _file_checks() -> void:
	_check(Sfx.NAMES.size() == Sfx.COUNT, "NAMES (%d) e enum (%d) diferentes" % [Sfx.NAMES.size(), Sfx.COUNT])
	var bank_script := load("res://scripts/sfx_bank.gd") as GDScript
	var variants: Dictionary = bank_script.get("VARIANTS")
	for id in Sfx.COUNT:
		for v in int(variants.get(id, 1)):
			_wav(DIR + "%s_%d.wav" % [Sfx.NAMES[id], v], 2.5)
	for k: String in Sfx.KINDS:
		for t: String in Sfx.TYPES:
			for v in 3:
				_wav(DIR + "shot_%s_%s_%d.wav" % [k, t, v], 0.6)


func _wav(path: String, max_secs: float) -> void:
	var s := load(path) as AudioStreamWAV
	if s == null:
		_check(false, "não carregou %s" % path)
		return
	_check(s.get_length() > 0.02 and s.get_length() <= max_secs and not s.stereo and s.loop_mode != AudioStreamWAV.LOOP_FORWARD, "%s: %.2f s estéreo=%s loop=%d" % [path, s.get_length(), s.stereo, s.loop_mode])


func _coverage_checks() -> void:
	var moves: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
	var silent: Array[String] = []
	var kinds := {}
	for id: String in (moves as Dictionary):
		var m: Variant = moves[id]
		if not m is Dictionary:
			continue
		var kind := str((m as Dictionary).get("kind", ""))
		var type := str((m as Dictionary).get("type", ""))
		kinds[kind] = true
		if Sfx.shot_id(kind, type) < 0:
			silent.append("%s (%s)" % [id, kind])
			if not Sfx.SILENT_KINDS.has(kind):
				_check(false, "golpe sem som: %s kind %s" % [id, kind])
		elif not Sfx.TYPES.has(type):
			_check(false, "golpe %s com tipo desconhecido %s" % [id, type])
	print("golpes sem som (kind trail, como no web): %s; kinds com som: %d" % [", ".join(silent), kinds.size() - 1])
	# Lançadores próprios do fogo (charmander.gd): Brasa = projétil, Lança-chamas = jato; o Giro de Fogo é contínuo e não soa.
	_check(Sfx.shot_id("projectile", "fire") >= 0 and Sfx.shot_id("jet", "fire") >= 0, "fogo sem som")


func _bank_checks() -> void:
	var b := _bank
	_check(b != null and Sfx.on, "SfxBank de teste não ligou")
	if b == null:
		return
	b.call("flush") # esvazia o que sobrou
	_reset_gap()
	# MIN_GAP: dois acertos em quadros seguidos (menos de 45 ms) → o segundo cai.
	var p0 := int(b.get("plays"))
	Sfx.ui(Sfx.HIT)
	b.call("flush")
	Sfx.ui(Sfx.HIT)
	b.call("flush")
	_check(int(b.get("plays")) == p0 + 1 and int(b.get("dropped_gap")) >= 1, "MIN_GAP do acerto: %d tocados" % (int(b.get("plays")) - p0))
	# Golpes: o intervalo é por forma (web 'shot' + kind): projétil de água logo depois de projétil de fogo cai.
	_reset_gap()
	p0 = int(b.get("plays"))
	Sfx.ui(Sfx.shot_id("projectile", "fire"))
	b.call("flush")
	Sfx.ui(Sfx.shot_id("projectile", "water"))
	Sfx.ui(Sfx.shot_id("melee", "water"))
	b.call("flush")
	_check(int(b.get("plays")) == p0 + 2, "intervalo por forma: %d tocados (esperado 2)" % (int(b.get("plays")) - p0))
	# Agregação: 20 mortes no mesmo quadro → 1–2 sons.
	_reset_gap()
	p0 = int(b.get("plays"))
	for i in 20:
		Sfx.ui(Sfx.FAINT)
	b.call("flush")
	var agg := int(b.get("plays")) - p0
	_check(agg >= 1 and agg <= 2, "20 mortes viraram %d sons" % agg)
	# Orçamento por quadro e teto de vozes: 40 golpes diferentes num quadro → no máximo MAX_PER_FRAME; vários quadros → ≤ 24 vozes.
	var budget := int((b.get_script() as GDScript).get("MAX_PER_FRAME"))
	var voices := int((b.get_script() as GDScript).get("VOICES"))
	for round_ in 6:
		_reset_gap()
		p0 = int(b.get("plays"))
		for k in Sfx.KINDS.size():
			for t in 6:
				Sfx.ui(Sfx.SHOT_BASE + k * Sfx.TYPES.size() + t + round_)
		b.call("flush")
		_check(int(b.get("plays")) - p0 <= budget, "quadro tocou %d (orçamento %d)" % [int(b.get("plays")) - p0, budget])
	_check(int(b.call("voices_playing")) <= voices, "vozes %d > %d" % [int(b.call("voices_playing")), voices])
	# Fora da câmera não conta.
	Sfx.view = Rect2(0, 0, 100, 100)
	var q := Sfx.queued
	Sfx.at(Sfx.HIT, Vector2(500, 500))
	Sfx.shot({"kind": "melee", "type": "fire"}, Vector2(500, 500))
	_check(Sfx.queued == q and Sfx.culled >= 1, "som fora da tela contou")
	Sfx.at(Sfx.HIT, Vector2(50, 50))
	_check(Sfx.queued == q + 1, "som na tela não contou")
	b.call("flush") # o flush reescreve a vista (sem câmera: tudo)
	# Combo do xp: coletas seguidas sobem um semitom cada.
	for i in 3:
		_reset_gap()
		Sfx.ui(Sfx.XP)
		b.call("flush")
	_check(int(b.get("_xp_combo")) == 2, "combo do xp %d" % int(b.get("_xp_combo")))


func _reset_gap() -> void:
	_bank.call("reset_gaps")


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
