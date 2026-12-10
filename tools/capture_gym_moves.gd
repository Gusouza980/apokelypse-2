extends SceneTree

## Quadros dos golpes dos Pokémon dos líderes (plano docs/plans/2026-12-10-ataques-dos-lideres.md, passo visual): monta a
## cena de estresse num ginásio (sem horda), um corpo de teste com o sprite do Pokémon e um GymMon como em
## tools/check_gym_moves.gd, e para cada TIPO lança cada padrão (um golpe por padrão; o tipo sem aquele padrão usa um golpe
## de outro tipo com o padrão trocado para este tipo) com brain.call("_cast", move, 3). Salva uma folha por tipo em
## docs/gym-moves/<tipo>.png: 12 padrões, cada um com o meio do aviso (em cima) e o golpe (embaixo).
## Precisa de janela (não roda headless).
## Uso:
##   godot --fixed-fps 60 --path . -s res://tools/capture_gym_moves.gd [-- --only=fire] [--site=pewter_gym] [--out=pasta]
##         [--bench=1]
## --bench=1: não salva; o pior caso (rain + mines + nova + spin + homing + quake no nível 5, ~30 perigos) de alguns tipos,
## com os perigos visíveis e escondidos: imprime o tempo de quadro e o _draw (µs). Rodar com
## __GL_SYNC_TO_VBLANK=0 --disable-vsync.

const PATTERNS: Array[String] = ["fan", "beam", "cone", "burst", "rain", "nova", "pulse", "mines", "vortex", "quake", "spin", "homing"]
const BODY_SRC := "extends Node2D\nvar speed := 60.0\nvar hp := 100.0\nvar max_hp := 100.0\nvar radius := 16.0\nvar side := 0\nvar hold_t := 0.0\n"
const BODY_AT := Vector2(-210.0, -70.0) ## corpo em relação ao jogador
const CELL := Vector2i(440, 330) ## recorte de cada quadro na folha
## Golpe: s depois do aviso (o meio do golpe de cada padrão).
const STRIKE_AT := {"fan": 0.08, "beam": 0.14, "cone": 0.1, "burst": 0.1, "rain": 0.1, "nova": 0.22, "pulse": 0.1,
	"mines": 0.7, "vortex": 0.7, "quake": 0.07, "spin": 0.5, "homing": 0.7}
const BENCH_TYPES: Array[String] = ["fire", "electric", "ground", "water", "psychic", "bug"]
const BENCH_MIX: Array[String] = ["rain", "mines", "nova", "spin", "homing", "quake"]

var _out := "res://docs/gym-moves"
var _only := ""
var _site := "pewter_gym"
var _bench := false
var _started := false
var _done := false
var _stress: Node
var _player: Node2D
var _body: Node2D
var _brain: Node
var _hz: LegendHazards
var _hold := Vector2.ZERO


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
		elif a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--site="):
			_site = a.substr(7)
		elif a.begins_with("--bench="):
			_bench = a.substr(8) != "0"
	root.get_node("SaveGame").set("enabled", false)
	var numbers: Variant = load("res://scripts/damage_numbers.gd")
	numbers.enabled = false
	root.get_node("Rng").set("fixed_seed", 5)
	seed(5)


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	if _brain != null:
		_brain.set("_rest", 1.0e9) # sem sorteio próprio: só os golpes que a captura lança
	if _player != null and _hold != Vector2.ZERO:
		_player.global_position = _hold
		_player.set("velocity", Vector2.ZERO)
	if _body != null and _hold != Vector2.ZERO:
		_body.global_position = _hold + BODY_AT
	return _done


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _secs(s: float) -> void:
	await _frames(maxi(1, int(round(s * 60.0))))


func _run() -> void:
	var cfg := root.get_node("RunConfig")
	cfg.set("site", _site)
	cfg.set("mode", "normal")
	cfg.set("threat", Regions.threat_of(_site))
	_stress = (load("res://scenes/stress_horde.tscn") as PackedScene).instantiate()
	_stress.set("quit_when_done", false)
	_stress.set("duration", 99999.0)
	_stress.set("count", 0)
	_stress.set("player_fires", false)
	_stress.set("floaters", false)
	root.add_child(_stress)
	await _frames(30)
	_player = _stress.find_child("Charmander", true, false) as Node2D
	if _player == null:
		push_error("sem jogador")
		return _end()
	_player.set("dev_god", true)
	_hold = _player.global_position
	Gyms.ensure()
	# corpo de teste com o sprite do Weezing (o ás de Fuchsia) no mesmo nó do jogador
	_body = Node2D.new()
	var bs := GDScript.new()
	bs.source_code = BODY_SRC
	bs.reload()
	_body.set_script(bs)
	var spr := Sprite2D.new()
	spr.name = "Sprite"
	spr.texture = load("res://assets/pokemon/110/Idle.png")
	spr.hframes = 11 # data/sprites_meta.json: Idle 32×64, 11 quadros × 8 direções
	spr.vframes = 8
	spr.scale = Vector2(2.0, 2.0)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.offset = Vector2(0.5, -3.5) # âncora (ax, ay) = (15,5; 35,5)
	_body.add_child(spr)
	_player.get_parent().add_child(_body)
	_body.global_position = _hold + BODY_AT
	var member := Gyms.of("fuchsia_gym").team[3]
	_brain = (load("res://scripts/gym_mon.gd") as GDScript).new()
	_body.add_child(_brain)
	_brain.call("setup", member, 1.0, 1.0, Color.WHITE, 7)
	_hz = _brain.get("hazards")
	await _frames(60)
	if _bench:
		await _run_bench()
		return _end()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	for t: String in Gyms.move_pool.keys():
		if _only != "" and t != _only:
			continue
		await _sheet(t)
	_end()


## Golpe do tipo `t` com o padrão `pat`; sem um, o primeiro golpe de outro tipo com o padrão, trocado para o tipo `t`.
func _move_of(t: String, pat: String) -> Gyms.Move:
	for mv: Gyms.Move in Gyms.move_pool[t]:
		if mv.pattern == pat:
			return mv
	for t2: String in Gyms.move_pool.keys():
		for mv: Gyms.Move in Gyms.move_pool[t2]:
			if mv.pattern == pat:
				var c := Gyms.Move.new()
				c.copy_from(mv)
				c.type = t
				c.id = "%s(%s)" % [mv.id, t]
				return c
	return null


func _sheet(t: String) -> void:
	var sheet := Image.create_empty(CELL.x * 6, CELL.y * 4, false, Image.FORMAT_RGBA8)
	for p in PATTERNS.size():
		var pat := PATTERNS[p]
		var mv := _move_of(t, pat)
		_hz.clear()
		await _frames(12)
		_brain.set("_dash_phase", 0)
		_brain.call("_cast", mv, 3)
		var tele := 0.0
		for i in _hz.count:
			tele = maxf(tele, float(_hz.tele[i]))
		var col := p % 6
		var row := (p / 6) * 2
		await _secs(tele * 0.6)
		_blit(sheet, await _grab(), col, row)
		await _secs(tele * 0.4 + float(STRIKE_AT[pat]))
		_blit(sheet, await _grab(), col, row + 1)
		print("GYMCAP %s %s (%s) perigos=%d art=%dus" % [t, pat, mv.id, _hz.count, _hz.art.draw_usec if _hz.art else -1])
	var path := "%s/%s.png" % [_out, t]
	sheet.save_png(path)
	print("GYMCAP salvo %s" % path)


func _grab() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


## Recorte centrado entre o corpo e o jogador (a câmera segue o jogador, no centro da tela).
func _blit(sheet: Image, img: Image, col: int, row: int) -> void:
	var mid := root.get_viewport().get_canvas_transform() * (_hold + BODY_AT * 0.45 + Vector2(10.0, 30.0))
	var src := Rect2i(Vector2i(mid) - CELL / 2, CELL)
	src = src.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	sheet.blit_rect(img, src, Vector2i(col * CELL.x, row * CELL.y))


## Pior caso: vários padrões ao mesmo tempo no nível 5, com os perigos visíveis e escondidos.
func _run_bench() -> void:
	for t in BENCH_TYPES:
		var on_ms := PackedFloat32Array()
		var off_ms := PackedFloat32Array()
		var art_us := PackedFloat32Array()
		var most := 0
		for r in 2:
			for vis in [true, false]:
				_hz.clear()
				_hz.visible = vis
				await _frames(20)
				for pat in BENCH_MIX:
					_brain.set("_dash_phase", 0)
					_brain.call("_cast", _move_of(t, pat), 5)
				var last := Time.get_ticks_usec()
				var f := 0
				while _hz.busy() > 0 and f < 3000:
					await process_frame
					var now := Time.get_ticks_usec()
					if f > 3:
						(on_ms if vis else off_ms).append(float(now - last) / 1000.0)
						if vis and _hz.art != null:
							art_us.append(float(_hz.art.draw_usec))
							most = maxi(most, _hz.art.drawn)
					last = now
					f += 1
		_hz.visible = true
		print("GYMBENCH %-9s visíveis %s | escondidos %s | Δmédio %+.2f ms | _draw médio %.0f µs máx %.0f µs | perigos máx %d" % [
			t, _stats(on_ms), _stats(off_ms), _avg(on_ms) - _avg(off_ms), _avg(art_us), _max(art_us), most])
	print("GYMBENCH janela %dx%d gpu=\"%s\"" % [root.size.x, root.size.y, RenderingServer.get_video_adapter_name()])


func _stats(v: PackedFloat32Array) -> String:
	if v.is_empty():
		return "-"
	var s := v.duplicate()
	s.sort()
	return "avg=%.2f p95=%.2f max=%.2f ms (n=%d)" % [_avg(v), s[int(s.size() * 0.95)], s[s.size() - 1], s.size()]


func _avg(v: PackedFloat32Array) -> float:
	var t := 0.0
	for x in v:
		t += x
	return t / maxf(1.0, float(v.size()))


func _max(v: PackedFloat32Array) -> float:
	var m := 0.0
	for x in v:
		m = maxf(m, x)
	return m


func _end() -> void:
	print("GYM_CAPTURE_DONE")
	_done = true
	quit()
