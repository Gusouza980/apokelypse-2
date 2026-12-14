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
## --league=<estágio> (0 Lorelei … 3 Lance; plano 2026-12-12-elite-quatro-ataques §6): os kits fixos da Liga. Cada golpe de
## topo de cada Pokémon do integrante sai com GymMon._kit_start (fase 3; o de fúria com o ás enfurecido), com o sprite do
## próprio Pokémon; folha em docs/elite-four-moves/<integrante>.png, duas linhas por Pokémon (aviso em cima, golpe
## embaixo), uma coluna por golpe, e o cartão de apresentação em <integrante>-cartao.png. Com --bench=1: todos os golpes
## de ataque do Pokémon ao mesmo tempo (pior caso), visíveis e escondidos.
## --clone=1 (com --wide=1; fatia K1v): cada golpe também é repetido por GymMon.mimic de um ponto ao lado do jogador, como
## fazem os clones de fumaça da arena de Veneno; salva <líder>-clone.png (o repetido tem de sair igual ao verdadeiro).
## --gym=<local> (ex.: pewter_gym; plano 2026-12-14-lideres-padrao-elite, fatia B1v): o mesmo para um líder de ginásio com
## kit fixo (fase 2; o de fúria com o ás enfurecido). Folhas em docs/gym-moves/<líder>.png, <líder>-animacao.png (com
## --anim=1), <líder>-sinais.png e <líder>-cartao.png; com --bench=1, o pior caso por Pokémon.
## Sem --bench, também <integrante>-sinais.png (fatia E1v): os sinais do corpo de cada Pokémon postos à mão (Frio no
## jogador, guarda, canal, Exposto, concha rachada, arco do salto, Espelho, pista da investida), um quadro por sinal.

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
var _league := -1
var _pin_body := true ## a captura dos kits solta o corpo (investida e salto andam)
var _league_out := LEAGUE_OUT ## --out troca (testes)
var _wide := false ## --wide=1: só os quadros de tela inteira (<integrante>-tela.png)
var _move := "" ## --move=<id>: no --bench da Liga, só este golpe (achar o que pesa)
var _anim := false ## --anim=1: só a tira de quadros em sequência (<integrante>-animacao.png)
var _gym_site := "" ## --gym=<local>: os kits de um líder de ginásio no lugar de um integrante da Liga
var _out_set := false
var _clone := false ## --clone=1: cada golpe é repetido de um ponto ao lado (GymMon.mimic: o clone de fumaça da arena de Veneno)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
		elif a.begins_with("--out="):
			_out = a.substr(6)
			_league_out = _out
			_out_set = true
		elif a.begins_with("--anim="):
			_anim = a.substr(7) != "0"
		elif a.begins_with("--wide="):
			_wide = a.substr(7) != "0"
		elif a.begins_with("--clone="):
			_clone = a.substr(8) != "0"
		elif a.begins_with("--site="):
			_site = a.substr(7)
		elif a.begins_with("--bench="):
			_bench = a.substr(8) != "0"
		elif a.begins_with("--move="):
			_move = a.substr(7)
		elif a.begins_with("--league="):
			_league = int(a.substr(9))
		elif a.begins_with("--gym="):
			_gym_site = a.substr(6)
			_site = _gym_site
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
	if _body != null and _hold != Vector2.ZERO and _pin_body:
		_body.global_position = _hold + BODY_AT
	return _done


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _secs(s: float) -> void:
	await _frames(maxi(1, int(round(s * 60.0))))


## A tela cheia salva nas Configurações do jogador muda a escala da câmera, o recorte das células e o custo medido:
## janela fixa de 1280 × 720 (de novo antes de cada medição, porque as Configurações podem reaplicar a tela cheia).
func _fix_window() -> void:
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	if DisplayServer.window_get_size() != Vector2i(1280, 720):
		DisplayServer.window_set_size(Vector2i(1280, 720))
	await _frames(10)


func _run() -> void:
	await _fix_window()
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
	await _fix_window()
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
	if _league >= 0 or _gym_site != "":
		await _run_league()
		return _end()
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


# --- Kits da Liga (--league) ---

const LEAGUE_OUT := "res://docs/elite-four-moves"
## s depois do aviso em que o golpe aparece no meio (pelo cast); o que não está aqui usa 0,1.
const KIT_STRIKE := {"rot_cone": 0.6, "beam_sweep": 0.4, "wave_wall": 0.9, "radial_waves": 0.8, "mines": 0.7, "spin": 0.8,
	"homing": 0.7, "rain": 0.15, "marks": 0.05, "mind_wave": 0.35, "nova": 0.22, "fan": 0.12, "sectors_close": 0.15,
	"leap": 0.05, "dash": 0.25, "cage": 0.6, "coil": 1.0,
	"decoys": 0.1, "blink": 0.1, "blink_behind": 0.1, "shrink": 1.3, "volley": 0.25, "edge_lines": 0.5,
	"edge_converge": 0.6, "dark": 0.5,
	"beam": 0.2, "cone": 0.12, "dive": 0.05, "drift_zones": 0.8, "strikes": 0.45, "orbit_launch": 0.45, "vortex": 0.9,
	"rush": 0.62} # Lance (fatia E4): a Velocidade Extrema no meio da 2ª travessia


## Corpo novo com o sprite (Idle) do Pokémon `m` e um GymMon com o kit dele.
func _league_body(m: Gyms.Member, color: Color) -> void:
	if _body != null:
		_brain.get("hazards").clear()
		_body.queue_free()
		await _frames(2)
	var meta: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json")) as Dictionary)[str(m.dex)]["Idle"]
	_body = Node2D.new()
	var bs := GDScript.new()
	bs.source_code = BODY_SRC
	bs.reload()
	_body.set_script(bs)
	var spr := Sprite2D.new()
	spr.name = "Sprite"
	var tex := load("res://assets/pokemon/%d/Idle.png" % m.dex) as Texture2D
	spr.texture = tex
	spr.hframes = int(tex.get_width() / float(meta["w"]))
	spr.vframes = int(meta["r"])
	spr.scale = Vector2(2.0, 2.0) * m.scale / 1.5
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.offset = Vector2(float(meta["w"]) * 0.5 - float(meta["ax"]), float(meta["h"]) * 0.5 - float(meta["ay"]))
	_body.add_child(spr)
	_player.get_parent().add_child(_body)
	_body.global_position = _hold + BODY_AT
	_body.set("max_hp", m.hp)
	_body.set("hp", m.hp)
	_brain = (load("res://scripts/gym_mon.gd") as GDScript).new()
	_body.add_child(_brain)
	_brain.call("setup", m, 1.0, 1.0, color, -1)
	_hz = _brain.get("hazards")
	var ctx: Object = _brain.get("_ctx")
	ctx.set("center", _hold)
	ctx.set("arena_r", 388.0)
	# Fase 3 (todos os golpes liberados; nos ginásios, a última fase); o ás fica em fúria para o golpe final.
	_body.set("hp", m.hp * 0.3 - 1.0)
	_brain.call("_update_bars" if m.bars > 1 else "_update_phase")
	await _frames(10)


## O corpo volta ao lugar, sem perigos nem operação em curso.
func _league_reset() -> void:
	_hz.clear()
	_brain.get("_ctx").get("tl").call("clear")
	_brain.set("op", 0)
	_brain.set("_busy_t", 0.0)
	_brain.set("_cur", -1)
	_brain.set("_dash_phase", 0)
	_body.visible = true
	_body.set("hold_t", 0.0)
	_body.global_position = _hold + BODY_AT
	# Agatha: sem escuridão nem cópias do golpe anterior
	_brain.set("dark_t", 0.0)
	_brain.set("dark_wait", 0.0)
	_brain.set("decoy_t", PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]))
	_player.set("conf_t", 0.0)


func _run_league() -> void:
	var g := Gyms.of(_gym_site) if _gym_site != "" else Gyms.league[_league]
	var who := g.leader.to_lower()
	who = who.get_slice(" ", who.get_slice_count(" ") - 1) # "lt. surge" → "surge" (nome de arquivo e chave dos tempos)
	if _gym_site != "" and not _out_set:
		_league_out = _out # os líderes de ginásio ficam com as folhas por tipo (docs/gym-moves)
	_pin_body = false
	if _bench:
		await _league_bench(g)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_league_out))
	if _only == "sinais": # só a folha dos sinais do corpo
		await _league_signs(g, who)
		return
	if _anim:
		await _league_anim(g, who)
		return
	if _wide:
		await _league_wide(g, who)
		return
	var cols := 0
	for m in g.team:
		var top := 0
		for mv in m.kit:
			top += 0 if mv.sub else 1
		cols = maxi(cols, top)
	var sheet := Image.create_empty(CELL.x * maxi(1, cols), CELL.y * 2 * g.team.size(), false, Image.FORMAT_RGBA8)
	for j in g.team.size():
		var m: Gyms.Member = g.team[j]
		if m.kit.is_empty() or (_only != "" and m.name != _only): # --only=<Pokémon>: só a linha dele
			continue
		await _league_body(m, Gyms.shot_color(g.badge_type))
		var col := 0
		for i in m.kit.size():
			var mv: Gyms.Move = m.kit[i]
			if mv.sub:
				continue
			_league_reset()
			await _frames(6)
			_brain.set("angry", mv.rage)
			if mv.cast == Gyms.C_MIRROR or mv.cast == Gyms.C_GUARD or mv.cast == Gyms.C_CHANNEL:
				pass
			var tele: float = _brain.call("_tele_of", mv, Gyms.lvl_dmg.size())
			if not bool(_brain.call("_kit_start", i)):
				push_error("%s não saiu" % mv.id)
				continue
			var dur: float = float(_brain.get("_busy_t"))
			var name := Gyms.CAST_NAMES[mv.cast]
			var t1 := tele * 0.6
			var t2 := tele + float(KIT_STRIKE.get(name, 0.1))
			if mv.cast == Gyms.C_COMBO or mv.cast == Gyms.C_GUARD or mv.cast == Gyms.C_CHANNEL:
				t1 = minf(0.5, dur * 0.3)
				t2 = dur * 0.78
			elif mv.cast == Gyms.C_SECTORS_CLOSE:
				t2 = tele * 2.0 + 0.5 + 0.4 # o anel fechando sobre as placas
			elif mv.cast == Gyms.C_MIRROR:
				t2 = tele + 0.4
			await _secs(t1)
			_blit(sheet, await _grab(), col, j * 2)
			await _secs(maxf(0.02, t2 - t1))
			_blit(sheet, await _grab(), col, j * 2 + 1)
			print("E4CAP %s %s col=%d %s (%s) perigos=%d" % [g.leader, m.name, col, mv.id, name, _hz.count])
			col += 1
			await _secs(maxf(0.0, dur - t2) + 0.3)
	var path := "%s/%s.png" % [_league_out, who]
	sheet.save_png(path)
	print("E4CAP salvo %s" % path)
	if _only != "":
		return
	await _league_signs(g, who)
	# Cartão de apresentação (a linha da regra).
	_hz.clear()
	var layer := CanvasLayer.new()
	layer.layer = 50
	root.add_child(layer)
	var card := GymIntro.new()
	layer.add_child(card)
	card.play(g)
	await _secs(1.4)
	var img := await _grab()
	img.save_png("%s/%s-cartao.png" % [_league_out, who])
	print("E4CAP salvo %s/%s-cartao.png" % [_league_out, who])
	layer.queue_free()


## Tira de quadros em sequência (--anim=1; plano 2026-12-12 §17): para os golpes de movimento, 6 instantes (s desde o
## lançamento) lado a lado, uma linha por golpe, para conferir que a animação conta a história (preparo, golpe, eco).
const ANIM_AT := {
	"iron-tail": [0.3, 0.62, 0.74, 0.86, 0.97, 1.2],
	"earthquake": [0.4, 0.82, 1.0, 1.4, 1.95, 2.4],
	"low-kick": [0.3, 0.62, 0.75, 0.9, 1.1, 1.65],
	"seismic-toss": [0.5, 1.0, 1.6, 2.02, 2.12, 2.4],
	"rock-tomb": [0.5, 0.95, 1.15, 1.24, 1.34, 1.6],
	"mach-combo": [0.3, 0.52, 0.62, 0.72, 0.9, 1.25],
	"dynamic-punch": [0.3, 0.8, 0.97, 1.08, 1.2, 1.5],
	"hi-jump-kick": [0.4, 0.7, 0.85, 0.93, 1.05, 1.35],
	"rolling-kick": [0.35, 0.66, 0.74, 0.85, 1.0, 1.26],
	"stretch-kick": [0.25, 0.48, 0.56, 0.7, 0.98, 1.55],
	"cross-chop": [0.3, 0.66, 0.74, 0.82, 0.92, 1.15],
	"four-arms": [0.3, 0.52, 0.6, 0.95, 1.36, 1.7],
	# Agatha (§19)
	"shadow-punch": [0.12, 0.3, 0.5, 0.57, 0.68, 0.95],
	"confuse-ray": [0.3, 0.5, 0.7, 1.0, 1.4, 1.8],
	"toxic": [0.25, 0.5, 0.7, 1.5, 4.7, 5.0],
	"double-team": [0.12, 0.35, 0.66, 0.74, 0.9, 1.25],
	"supersonic": [0.3, 0.55, 0.62, 0.75, 0.95, 1.2],
	"swoop": [0.3, 0.7, 1.0, 1.4, 2.2, 2.6],
	"poison-fang": [0.3, 0.5, 0.7, 0.9, 1.2, 1.6],
	"zubat-swarm": [0.4, 1.3, 1.55, 1.75, 1.95, 2.2],
	"night-shade": [0.3, 0.6, 0.72, 0.85, 1.25, 1.75],
	"lick": [0.12, 0.35, 0.47, 0.55, 0.63, 0.85],
	"hypnosis": [0.4, 0.75, 1.0, 1.4, 2.0, 2.8],
	"glare": [0.3, 0.55, 0.62, 0.75, 0.95, 1.2],
	"strike": [0.2, 0.42, 0.55, 0.9, 1.2, 1.4],
	"wrap": [0.4, 0.85, 1.2, 2.0, 3.0, 3.5],
	"gunk-shot": [0.4, 0.75, 0.84, 1.0, 1.35, 1.9],
	"shed-skin": [0.3, 0.8, 1.15, 1.24, 1.4, 1.7],
	"shadow-ball": [0.4, 0.74, 0.85, 1.0, 1.2, 1.5],
	"sludge-bomb": [0.4, 0.72, 0.78, 0.9, 1.1, 1.4],
	"dream-eater": [3.2, 3.5, 3.62, 3.7, 3.85, 4.1],
	"phantom-parade": [0.2, 0.6, 0.75, 1.2, 1.65, 2.6],
	# Lance (§21); "<id>@ace": a versão do ás (o Ultraje do Dragonite, com a onda das garras no fim)
	"hyper-beam": [0.4, 1.0, 1.12, 1.35, 1.65, 1.9],
	"dragon-rage": [0.3, 0.55, 0.8, 1.2, 1.8, 2.4],
	"bite": [0.25, 0.5, 0.7, 0.86, 0.95, 1.15],
	"hurricane": [0.4, 0.75, 0.9, 1.5, 2.6, 2.95],
	"thunder-wave": [0.3, 0.6, 0.72, 0.85, 1.0, 1.15],
	"tail-slam": [0.3, 0.55, 0.64, 0.72, 0.8, 1.0],
	"hyper-beam-sweep": [0.5, 0.95, 1.02, 1.4, 1.9, 2.2],
	"dragon-dance": [0.3, 0.6, 0.9, 1.2, 1.7, 2.0],
	"aqua-tail": [0.4, 0.7, 0.82, 0.95, 1.4, 1.6],
	"hyper-beam-twin": [0.5, 0.88, 0.96, 1.2, 1.45, 1.9],
	"outrage": [0.3, 0.6, 0.8, 1.3, 1.7, 3.3],
	"outrage@ace": [3.2, 3.6, 3.86, 3.94, 4.1, 4.6],
	"sky-dive": [0.3, 0.7, 0.86, 0.96, 1.05, 1.3],
	"ancient-power": [0.4, 0.85, 1.0, 1.3, 1.8, 2.4],
	"rock-slide": [0.3, 0.6, 0.76, 0.9, 1.1, 1.4],
	"wing-attack": [0.2, 0.45, 0.6, 0.75, 0.95, 1.2],
	"sky-beam": [0.15, 0.5, 0.95, 1.05, 1.3, 1.7],
	"hyper-beam-triple": [0.5, 1.1, 1.17, 1.4, 1.7, 1.95],
	"thunder": [0.3, 0.56, 0.64, 0.75, 1.1, 1.3],
	"draco-meteor": [0.4, 0.8, 0.92, 1.05, 1.4, 2.4],
	"extreme-speed": [0.3, 0.58, 0.64, 0.72, 0.9, 1.25],
	# Brock (plano 2026-12-14, B1v); "<id>@<líder>": o mesmo id com outros tempos no kit do líder
	"rollout": [0.35, 0.7, 0.85, 1.05, 1.22, 1.45],
	"rock-throw": [0.2, 0.42, 0.58, 0.72, 0.8, 1.05],
	"magnitude": [0.4, 0.8, 0.93, 1.1, 1.35, 1.6],
	"rock-tomb@brock": [0.4, 0.75, 1.2, 1.55, 1.68, 2.2],
	"bind@brock": [0.4, 0.8, 1.2, 2.0, 3.0, 3.4],
	"bide": [0.8, 2.3, 3.0, 3.25, 3.5, 3.9],
	"x-scissor": [0.3, 0.6, 0.67, 0.75, 0.84, 1.1],
	"aqua-jet": [0.3, 0.65, 0.78, 0.95, 1.12, 1.35],
	"rock-slide@brock": [0.3, 0.65, 0.8, 0.95, 1.2, 1.6],
	"blade-dance": [0.5, 0.9, 1.5, 1.6, 2.2, 2.45],
	# Misty (fatia M1v)
	"water-gun@misty": [0.3, 0.6, 0.68, 0.8, 0.95, 1.2],
	"headache@misty": [0.4, 0.8, 0.95, 1.1, 1.25, 1.5],
	"bubbles@misty": [0.35, 0.65, 1.2, 3.0, 4.5, 4.8],
	"rapid-spin@misty": [0.3, 0.6, 0.8, 1.0, 1.25, 1.5],
	"swift@misty": [0.3, 0.55, 0.8, 1.2, 1.6, 2.4],
	"recover@misty": [0.4, 1.2, 2.2, 2.42, 2.55, 2.75],
	"surf@misty": [0.4, 0.75, 1.2, 1.8, 2.6, 3.4],
	"crunch-leap@misty": [0.3, 0.7, 0.84, 0.95, 1.1, 1.35],
	"hydro-pump@misty": [0.4, 0.7, 0.85, 1.2, 1.7, 1.95],
	"maelstrom@misty": [0.5, 1.2, 1.9, 2.3, 2.42, 2.7],
	# Lt. Surge (fatia S1v)
	"rollout@surge": [0.3, 0.6, 0.8, 1.0, 1.2, 1.5],
	"electro-ball@surge": [0.3, 0.5, 0.9, 1.8, 3.5, 5.62],
	"self-destruct@surge": [0.8, 2.2, 2.8, 3.13, 3.3, 3.6],
	"quick-attack@surge": [0.3, 0.55, 0.7, 0.85, 1.0, 1.25],
	"thunder@surge": [0.25, 0.48, 0.54, 0.7, 0.9, 1.5],
	"iron-tail@surge": [0.3, 0.55, 0.64, 0.74, 0.86, 1.1],
	"thunderbolt@surge": [0.35, 0.65, 0.72, 0.85, 1.0, 1.2],
	"discharge@surge": [0.35, 0.65, 0.8, 1.0, 1.2, 1.4],
	"volt-tackle@surge": [0.4, 0.75, 0.95, 1.15, 1.35, 1.6],
	"storm@surge": [0.4, 0.56, 1.0, 1.8, 2.3, 2.5],
	# Erika (fatia E1v)
	"vine-whip@erika": [0.2, 0.45, 0.58, 0.64, 0.76, 1.05],
	"entangle@erika": [0.3, 0.55, 0.64, 1.5, 2.7, 3.05],
	"synthesis@erika": [0.5, 1.4, 2.2, 2.44, 2.56, 2.75],
	"razor-leaf@erika": [0.3, 0.5, 0.62, 0.9, 1.3, 2.3],
	"acid@erika": [0.12, 0.34, 0.52, 0.62, 0.8, 1.6],
	"swallow@erika": [0.2, 0.6, 0.72, 1.2, 1.9, 2.2],
	"petal-dance@erika": [0.3, 0.55, 0.62, 1.3, 2.4, 2.75],
	"stun-spore@erika": [0.3, 0.55, 0.9, 2.5, 4.9, 5.2],
	"solar-beam@erika": [0.3, 0.8, 1.15, 1.22, 1.4, 1.7],
	"garden-fury@erika": [0.4, 0.9, 1.6, 1.92, 2.1, 2.95],
	# Koga (fatia K1v)
	"sludge@koga": [0.1, 0.3, 0.5, 0.62, 0.8, 1.6],
	"smog@koga": [0.3, 0.55, 0.9, 2.5, 5.0, 5.3],
	"gas-burst@koga": [0.3, 0.55, 0.7, 1.0, 1.4, 2.2],
	"psybeam@koga": [0.3, 0.6, 0.67, 0.75, 0.9, 1.15],
	"poison-powder@koga": [0.3, 0.55, 0.64, 0.8, 1.0, 1.3],
	"silver-wind@koga": [0.3, 0.6, 0.67, 0.78, 0.9, 1.15],
	"sludge-wave@koga": [0.3, 0.6, 0.7, 0.9, 1.1, 1.3],
	"body-slam@koga": [0.3, 0.55, 0.68, 0.72, 0.85, 1.3],
	"acid-armor@koga": [0.5, 1.5, 2.2, 2.52, 2.66, 2.95],
	"toxic-mines@koga": [0.2, 0.45, 0.6, 1.5, 5.2, 5.7],
	"smoke-strike@koga": [0.15, 0.4, 0.56, 0.64, 0.8, 1.1],
	"explosion@koga": [0.6, 2.0, 2.8, 3.12, 3.25, 3.6],
	"ninja-art@koga": [0.4, 1.0, 1.28, 2.4, 2.8, 3.1],
	# Sabrina (fatia Sa1v)
	"psybeam@sabrina": [0.15, 0.35, 0.5, 0.58, 0.7, 1.0],
	"teleport@sabrina": [0.1, 0.25, 0.42, 0.52, 0.62, 0.9],
	"kinesis@sabrina": [0.15, 0.35, 0.55, 0.7, 1.2, 2.0],
	"future-sight@sabrina": [0.3, 0.7, 0.88, 0.94, 1.4, 1.9],
	"barrier@sabrina": [0.2, 0.45, 0.6, 1.5, 2.8, 2.95],
	"confusion@sabrina": [0.15, 0.35, 0.5, 0.6, 0.75, 1.0],
	"mirror@sabrina": [0.2, 0.5, 0.7, 2.0, 6.1, 6.3],
	"mime-act@sabrina": [0.3, 0.7, 1.05, 1.3, 1.42, 1.65],
	"signal-beam@sabrina": [0.2, 0.5, 0.62, 0.9, 1.3, 1.6],
	"sleep-powder@sabrina": [0.2, 0.5, 0.7, 2.5, 4.9, 5.2],
	"bug-buzz@sabrina": [0.2, 0.45, 0.6, 1.1, 1.7, 2.4],
	"quiver-dance@sabrina": [0.3, 1.0, 1.8, 2.15, 2.3, 2.5],
	"psychic@sabrina": [0.2, 0.5, 0.7, 0.95, 1.3, 1.5],
	"spoon-volley@sabrina": [0.2, 0.45, 0.55, 0.8, 1.1, 1.4],
	"recover@sabrina": [0.3, 1.0, 1.8, 2.15, 2.3, 2.5],
	"trick-room@sabrina": [0.3, 0.65, 0.9, 1.5, 2.5, 6.5],
	"prophecy@sabrina": [0.5, 0.92, 1.3, 1.42, 2.5, 3.0],
	# Blaine (fatia Bl1v)
	"ember@blaine": [0.15, 0.4, 0.56, 0.75, 1.0, 1.4],
	"fire-fang@blaine": [0.25, 0.55, 0.68, 0.8, 1.2, 2.2],
	"flame-wheel@blaine": [0.2, 0.45, 0.6, 1.2, 2.0, 2.5],
	"howl@blaine": [0.4, 1.0, 1.7, 1.95, 2.1, 2.3],
	"flame-charge@blaine": [0.2, 0.45, 0.7, 0.95, 1.2, 2.0],
	"stomp@blaine": [0.2, 0.5, 0.62, 0.75, 0.95, 1.2],
	"fire-spin@blaine": [0.25, 0.55, 0.7, 1.2, 1.9, 2.2],
	"wildfire@blaine": [0.4, 0.8, 1.2, 1.8, 2.05, 2.4],
	"megahorn@blaine": [0.2, 0.4, 0.6, 0.85, 1.05, 1.3],
	"fire-blast@blaine": [0.2, 0.45, 0.57, 0.7, 0.85, 1.1],
	"heat-wave@blaine": [0.2, 0.45, 0.6, 0.8, 1.0, 1.2],
	"gallop@blaine": [0.2, 0.4, 0.5, 0.62, 0.8, 1.15],
	"extreme-speed@blaine": [0.2, 0.4, 0.6, 0.8, 1.0, 1.3],
	"flamethrower@blaine": [0.25, 0.55, 0.7, 1.2, 2.0, 2.4],
	"eruption@blaine": [0.25, 0.5, 0.6, 0.9, 1.5, 2.2],
	"inferno@blaine": [0.4, 0.8, 0.95, 1.2, 1.9, 3.0],
	"volcano-king@blaine": [0.4, 0.8, 1.7, 2.3, 2.7, 3.0],
	# Giovanni (fatia G1v)
	"horn-charge@giovanni": [0.2, 0.4, 0.6, 0.8, 1.05, 1.3],
	"bulldoze@giovanni": [0.2, 0.5, 0.6, 0.72, 0.9, 1.2],
	"rock-blast@giovanni": [0.15, 0.4, 0.52, 0.7, 0.95, 1.3],
	"stampede@giovanni": [0.3, 0.7, 1.5, 2.4, 2.62, 2.9],
	"dig@giovanni": [0.5, 1.0, 1.3, 1.45, 1.58, 1.9],
	"mud-bomb@giovanni": [0.2, 0.45, 0.58, 0.75, 0.95, 1.2],
	"magnitude@giovanni": [0.2, 0.5, 0.62, 0.8, 1.0, 1.2],
	"triple-threat@giovanni": [0.3, 0.5, 0.8, 1.6, 1.95, 2.5],
	"body-slam@giovanni": [0.2, 0.45, 0.58, 0.68, 0.85, 1.1],
	"poison-sting@giovanni": [0.2, 0.42, 0.6, 0.9, 1.2, 1.6],
	"earth-power@giovanni": [0.25, 0.48, 0.62, 0.9, 1.3, 1.8],
	"toxic-cage@giovanni": [0.3, 0.6, 1.2, 1.5, 1.7, 2.6],
	"megahorn@giovanni": [0.2, 0.4, 0.6, 0.8, 1.0, 1.25],
	"sludge-bomb@giovanni": [0.2, 0.45, 0.58, 0.75, 1.0, 2.0],
	"thrash@giovanni": [0.25, 0.48, 0.7, 1.4, 2.2, 2.7],
	"poison-quake@giovanni": [0.3, 0.6, 1.0, 1.5, 1.75, 2.0],
	"horn-drill@giovanni": [0.2, 0.5, 0.62, 0.9, 1.3, 1.6],
	"rock-wrecker@giovanni": [0.25, 0.55, 0.63, 0.72, 0.9, 1.2],
	"stone-edge@giovanni": [0.25, 0.48, 0.6, 0.85, 1.3, 2.0],
	"fissure-arena@giovanni": [0.4, 0.8, 0.95, 1.15, 1.9, 2.8],
	"scorched-earth@giovanni": [0.4, 0.72, 1.3, 1.7, 2.3, 2.75],
}
## Quadros de tela inteira (--wide=1; <integrante>-tela.png): golpes do tamanho da arena, que não cabem no recorte.
const WIDE_AT := {
	"mean-look": [0.6, 0.95, 1.5, 2.6],
	"nightmare": [0.5, 1.4, 1.62, 3.0],
	"phantom-parade": [0.5, 0.78, 1.25, 2.2],
	"zubat-swarm": [0.5, 0.9, 1.3, 1.7],
	"double-team": [0.12, 0.45, 0.76, 0.9],
	# Lance (§21)
	"twister": [0.6, 1.3, 2.5, 6.2],
	"hurricane": [0.5, 1.2, 2.0, 3.0],
	"thunder-wave": [0.5, 0.8, 1.0, 1.15],
	"hyper-beam-sweep": [0.9, 1.2, 1.7, 2.1],
	"sky-beam": [0.2, 0.9, 1.1, 1.6],
	"hyper-beam-triple": [1.0, 1.2, 1.5, 1.8],
	"thunder": [0.5, 0.7, 1.2, 2.3],
	"draco-meteor": [0.6, 0.95, 1.3, 1.9],
	"extreme-speed": [0.5, 0.66, 1.2, 1.78],
	# Brock (B1v): os anéis em volta do corpo não cabem no recorte
	"magnitude": [0.6, 0.95, 1.15, 1.35],
	"bind@brock": [0.6, 1.2, 2.2, 3.1],
	"bide": [2.2, 3.0, 3.35, 3.6],
	# Misty (M1v): o que é do tamanho da arena
	"bubbles@misty": [0.5, 1.5, 3.0, 4.8],
	"surf@misty": [0.5, 1.2, 2.0, 2.8],
	"hydro-pump@misty": [0.5, 0.9, 1.3, 1.7],
	"maelstrom@misty": [0.6, 1.5, 2.3, 2.45],
	# Lt. Surge (S1v): o que é do tamanho da arena ou vem do alto
	"self-destruct@surge": [2.2, 2.9, 3.14, 3.3],
	"thunder@surge": [0.48, 0.56],
	"discharge@surge": [0.6, 1.0],
	"storm@surge": [0.56, 2.3],
	# Erika (E1v): o que é do tamanho da arena
	"entangle@erika": [0.5, 1.4],
	"swallow@erika": [0.6, 1.3],
	"petal-dance@erika": [0.5, 1.4],
	"stun-spore@erika": [0.5, 2.2],
	"solar-beam@erika": [1.1, 1.24],
	"garden-fury@erika": [1.6, 1.94],
	# Koga (K1v): o que é do tamanho da arena
	"smog@koga": [0.5, 2.5],
	"gas-burst@koga": [0.5, 1.4],
	"psybeam@koga": [0.6, 0.75],
	"silver-wind@koga": [0.6, 0.78],
	"sludge-wave@koga": [0.6, 1.0],
	"acid-armor@koga": [2.2, 2.6],
	"explosion@koga": [2.9, 3.2],
	"ninja-art@koga": [2.4, 2.9],
	# Sabrina (Sa1v): o que é do tamanho da arena
	"psybeam@sabrina": [0.4, 0.6],
	"kinesis@sabrina": [0.5, 1.2],
	"barrier@sabrina": [0.45, 1.5],
	"mime-act@sabrina": [1.05, 1.42],
	"signal-beam@sabrina": [0.5, 0.9],
	"bug-buzz@sabrina": [0.45, 1.4],
	"psychic@sabrina": [0.5, 1.0],
	"spoon-volley@sabrina": [0.45, 0.9],
	"trick-room@sabrina": [0.65, 2.5],
	"prophecy@sabrina": [1.3, 3.0],
	# Blaine (Bl1v): o que é do tamanho da arena (o Inferno também com o aro que fecha)
	"flame-wheel@blaine": [0.45, 1.2],
	"heat-wave@blaine": [0.45, 0.85],
	"gallop@blaine": [0.4, 0.55],
	"flamethrower@blaine": [0.55, 1.2],
	"inferno@blaine": [0.8, 1.0, 2.2, 3.0],
	"volcano-king@blaine": [2.7, 3.0],
	# Giovanni (G1v): o que é do tamanho da arena (o Abalo também com o aro que fecha)
	"bulldoze@giovanni": [0.5, 0.65],
	"magnitude@giovanni": [0.5, 0.8],
	"earth-power@giovanni": [0.48, 0.9],
	"toxic-cage@giovanni": [0.6, 1.5],
	"thrash@giovanni": [0.48, 1.4],
	"poison-quake@giovanni": [1.0, 1.8],
	"horn-drill@giovanni": [0.5, 0.9],
	"stone-edge@giovanni": [0.48, 1.0],
	"fissure-arena@giovanni": [0.8, 1.0, 2.0, 2.8],
	"scorched-earth@giovanni": [1.7, 2.75],
}


## Chave de ANIM_AT (ou WIDE_AT) do golpe `id` de `m`: a do líder ("<id>@<líder>"), a do ás ("<id>@ace") ou o próprio id.
func _anim_key(m: Gyms.Member, id: String, who: String, table: Dictionary = ANIM_AT) -> String:
	if table.has(id + "@" + who):
		return id + "@" + who
	return id + ("@ace" if m.ace and table.has(id + "@ace") else "")


func _league_anim(g: Gyms.Gym, who: String) -> void:
	var rows: Array[Image] = []
	var seen := {}
	for m in g.team:
		if m.kit.is_empty() or (_only != "" and m.name != _only):
			continue
		var todo: PackedInt32Array = []
		for i in m.kit.size():
			var key := _anim_key(m, m.kit[i].id, who)
			if ANIM_AT.has(key) and not m.kit[i].sub and not seen.has(key):
				seen[key] = true
				todo.append(i)
		if todo.is_empty():
			continue
		await _league_body(m, Gyms.shot_color(g.badge_type))
		for i in todo:
			var times: Array = ANIM_AT[_anim_key(m, m.kit[i].id, who)]
			var row := Image.create_empty(CELL.x * times.size(), CELL.y, false, Image.FORMAT_RGBA8)
			_league_reset()
			await _frames(6)
			_brain.set("angry", m.kit[i].rage)
			if not bool(_brain.call("_kit_start", i)):
				push_error("%s não saiu" % m.kit[i].id)
				continue
			if m.kit[i].id == "dream-eater":
				await _secs(2.6)
				_player.set("conf_t", 2.0) # a mordida só sai com o jogador confuso
				_player.set("velocity", Vector2.ZERO)
			var done := 156 if m.kit[i].id == "dream-eater" else 0
			for k in times.size():
				var want := int(round(float(times[k]) * 60.0))
				await _frames(maxi(1, want - done))
				done = maxi(want, done + 1)
				_blit(row, await _grab(), k, 0)
			rows.append(row)
			print("E4ANIM %s %s" % [m.name, m.kit[i].id])
			await _secs(2.5)
	if rows.is_empty():
		return
	var sheet := Image.create_empty(rows[0].get_width(), CELL.y * rows.size(), false, Image.FORMAT_RGBA8)
	for k in rows.size():
		sheet.blit_rect(rows[k], Rect2i(Vector2i.ZERO, rows[k].get_size()), Vector2i(0, k * CELL.y))
	var path := "%s/%s-animacao.png" % [_league_out, who]
	sheet.save_png(path)
	print("E4CAP salvo %s" % path)


## Índice do golpe Espelho no kit de `m` (-1 sem ele).
func mirror_of(m: Gyms.Member) -> int:
	for i in m.kit.size():
		if m.kit[i].cast == Gyms.C_MIRROR:
			return i
	return -1


## Quadros de tela inteira (1280 × 720 cada, 2 por linha) dos golpes de WIDE_AT.
func _league_wide(g: Gyms.Gym, who: String) -> void:
	var shots: Array[Image] = []
	var seen := {}
	for m in g.team:
		if m.kit.is_empty() or (_only != "" and m.name != _only):
			continue
		var todo: PackedInt32Array = []
		for i in m.kit.size():
			# --clone=1: só os golpes de padrão (os que o clone repete)
			var want_it := WIDE_AT.has(_anim_key(m, m.kit[i].id, who, WIDE_AT)) if not _clone else PATTERNS.has(m.kit[i].pattern)
			if _clone and mirror_of(m) >= 0: # Espelho no kit: os golpes que as imagens repetem (os de padrão e o combo com passo de padrão)
				want_it = want_it or m.kit[i].cast == Gyms.C_COMBO
			if want_it and not m.kit[i].sub and not seen.has(m.kit[i].id):
				seen[m.kit[i].id] = true
				todo.append(i)
		if todo.is_empty():
			continue
		await _league_body(m, Gyms.shot_color(g.badge_type))
		for i in todo:
			var tele_c: float = _brain.call("_tele_of", m.kit[i], Gyms.lvl_dmg.size())
			var times: Array = [tele_c * 0.8, tele_c + 0.17] if _clone else WIDE_AT[_anim_key(m, m.kit[i].id, who, WIDE_AT)]
			var mir := mirror_of(m) if _clone else -1
			if mir >= 0 and m.kit[i].cast == Gyms.C_COMBO:
				var last_at: float = m.kit[i].steps_at[m.kit[i].steps_at.size() - 1] # o último passo (o golpe de padrão)
				times = [last_at + 0.45, last_at + 0.72]
			_league_reset()
			await _frames(6)
			_brain.set("angry", m.kit[i].rage)
			if mir >= 0: # o Espelho de verdade: as imagens aparecem e repetem o golpe seguinte
				_brain.call("_kit_start", mir)
				await _secs(0.9)
			if not bool(_brain.call("_kit_start", i)):
				push_error("%s não saiu" % m.kit[i].id)
				continue
			if _clone and mir < 0: # o clone repete de onde está (à direita e acima do jogador), com a cor da fumaça
				_brain.call("mimic", _hold + Vector2(230.0, -150.0), m.kit[i], 0.5, Color(0.74, 0.62, 0.86))
			var done := 0
			for k in times.size():
				var want := int(round(float(times[k]) * 60.0))
				await _frames(maxi(1, want - done))
				done = maxi(want, done + 1)
				var img := await _grab()
				img.convert(Image.FORMAT_RGBA8)
				shots.append(img)
			print("E4WIDE %s %s" % [m.name, m.kit[i].id])
			await _secs(6.0)
	if shots.is_empty():
		return
	var sz := shots[0].get_size()
	var sheet := Image.create_empty(sz.x * 2, sz.y * ceili(float(shots.size()) / 2.0), false, Image.FORMAT_RGBA8)
	for k in shots.size():
		sheet.blit_rect(shots[k], Rect2i(Vector2i.ZERO, sz), Vector2i((k % 2) * sz.x, (k / 2) * sz.y))
	var path := "%s/%s-%s.png" % [_league_out, who, "clone" if _clone else "tela"]
	sheet.save_png(path)
	print("E4CAP salvo %s" % path)


## Sinais do corpo (E1v): para cada Pokémon, os estados que o kit dele tem, postos direto no GymMon, com o Frio no
## jogador. Folha de 4 colunas.
func _league_signs(g: Gyms.Gym, who: String) -> void:
	var cells: Array[Image] = []
	var names: PackedStringArray = []
	for j in g.team.size():
		var m: Gyms.Member = g.team[j]
		if m.kit.is_empty():
			continue
		await _league_body(m, Gyms.shot_color(g.badge_type))
		var states: PackedStringArray = ["exposto"]
		for mv in m.kit:
			match mv.cast:
				Gyms.C_GUARD:
					states.append("guarda")
				Gyms.C_CHANNEL:
					states.append("concha" if mv.channel_done == Gyms.DONE_SMASH else "canal")
				Gyms.C_LEAP:
					states.append("salto")
				Gyms.C_MIRROR:
					states.append("espelho")
				Gyms.C_DASH:
					if not mv.sub and not states.has("pista"):
						states.append("pista")
				Gyms.C_BURROW:
					if not states.has("cavar"):
						states.append("entrada")
						states.append("cavar")
				Gyms.C_COMBO:
					# Ritmo (E2v): os pontos de batida; combo de investidas (Sequência Mach) também mostra a pista.
					if m.rule != null and m.rule.beat_pips and not states.has("ritmo"):
						states.append("ritmo")
					if not mv.steps_use.is_empty() and m.kit[mv.steps_use[0]].cast == Gyms.C_DASH and not states.has("pista"):
						states.append("pista")
			if mv.fall > 0.0 and not states.has("queda"):
				states.append("queda")
			# Agatha (E3v, §19): Engano no corpo (verdadeiro com sombra × isca pontilhada), sumiço, pele, clone e escuro.
			if mv.cast == Gyms.C_DECOYS:
				states.append("engano")
				states.append("sumico")
			if mv.shed:
				states.append("pele")
			if mv.clones:
				states.append("clone")
			if mv.cast == Gyms.C_DARK:
				states.append("escuro")
			# Lance (E4v, §21): Recarga, cambaleio, asas do Ataque de Asa e o sumiço em rajada.
			if mv.recharge and not states.has("recarga"):
				states.append("recarga")
			if mv.dazed:
				states.append("cambaleio")
			if mv.cast == Gyms.C_DASH and mv.width > 0.0:
				states.append("asa")
			if mv.cast == Gyms.C_RUSH or (mv.cast == Gyms.C_BLINK and mv.width > 0.0):
				states.append("sumico")
		for st in states:
			_league_reset()
			_brain.set("frost", 1 + cells.size() % 2)
			_brain.set("_frost_t", 99.0)
			_brain.set("_taken_base", 1.0)
			_brain.set("_mirror_t", 0.0)
			_brain.set("beat_n", 0)
			_brain.set("fallen", false)
			_brain.set("buff_stacks", 0)
			await _frames(4)
			match st:
				"exposto":
					var plain: Gyms.Move = m.kit[0]
					for mv in m.kit:
						if not mv.recharge and not mv.dazed and mv.recover > 0.0:
							plain = mv
							break
					_brain.call("_begin_op", 5, plain, 9.0)
				"recarga", "cambaleio":
					for mv in m.kit:
						if (mv.recharge and st == "recarga") or (mv.dazed and st == "cambaleio"):
							_brain.call("_begin_op", 5, mv, 9.0)
							break
				"asa":
					for i in m.kit.size():
						var mk := m.kit[i]
						if mk.cast == Gyms.C_DASH and mk.width > 0.0:
							_brain.call("_kit_start", i)
							break
				"guarda":
					_brain.call("_begin_op", 3, m.kit[0], 9.0)
				"canal":
					for mv in m.kit:
						if mv.cast == Gyms.C_CHANNEL:
							_brain.call("_begin_op", 4, mv, _g_secs(mv))
							_brain.set("buff_stacks", 2 if mv.channel_done == Gyms.DONE_BUFF_DMG or mv.channel_done == Gyms.DONE_BUFF_CD else 0)
				"ritmo":
					# 4 tempos, 3 já bateram (o último acabou de acender), o finalizador ainda por vir.
					var at := PackedFloat32Array([0.0, 0.4, 0.8, 1.2, 0.0, 0.0, 0.0, 0.0])
					_brain.set("beat_at", at)
					_brain.set("beat_n", 4)
					_brain.set("beat_big", 3)
					_brain.set("beat_lit", 3)
					_brain.set("beat_t", 0.86)
				"queda":
					_brain.call("_begin_op", 5, m.kit[0], 9.0)
					_brain.set("fallen", true)
					_brain.set("beat_n", 0)
				"entrada", "cavar":
					for mv in m.kit:
						if mv.cast == Gyms.C_BURROW:
							_brain.call("_begin_op", 1, mv, mv.tele - (mv.sink * 0.7 if st == "entrada" else mv.sink + 0.9))
							_brain.set("_op_hide", mv.tele - mv.sink)
							_brain.set("_op_mv", mv)
							if st == "cavar":
								var trail := PackedVector2Array()
								trail.resize(16)
								var from := _body.global_position
								for k in 12:
									trail[k] = from + Vector2(16.0 * float(k), 5.0 * float(k))
								_brain.set("dig_trail", trail)
								_brain.set("dig_n", 12)
								_brain.set("_op_at", from + Vector2(16.0 * 12.0, 60.0))
								_body.visible = false
							break
				"concha":
					_brain.set("_taken_base", 1.25)
				"engano":
					_brain.call("_decoy_push", _body.global_position + Vector2(84.0, 0.0), 1, 9.0, 0)
				"pele":
					_brain.call("_decoy_push", _body.global_position + Vector2(84.0, 0.0), 2, 1.6, 0)
				"clone":
					_brain.call("_decoy_push", _body.global_position + Vector2(84.0, 0.0), 3, 9.0, 2)
				"escuro":
					_brain.set("dark_t", 9.0)
				"sumico":
					_brain.set("_blink_from", _body.global_position)
					_brain.set("blink_to", _body.global_position + Vector2(84.0, 10.0))
					_brain.set("_op_at", _body.global_position + Vector2(84.0, 10.0))
					_brain.call("_begin_op", 2, m.kit[0], 0.2)
					_body.visible = false
				"salto":
					for mv in m.kit:
						if mv.cast == Gyms.C_LEAP:
							_brain.call("_begin_op", 1, mv, mv.lock * 0.45)
							_brain.set("_op_fly", true)
							_brain.set("_op_from", _body.global_position)
							_brain.set("_op_land", _body.global_position + Vector2(90.0, 20.0))
							_brain.set("_op_at", _body.global_position + Vector2(90.0, 20.0))
				"espelho":
					var p := _hold
					_brain.set("_mirror_a", p + Vector2(-60.0, -110.0))
					_brain.set("_mirror_b", p + Vector2(60.0, 110.0))
					_brain.set("_mirror_t", 6.0)
				"pista":
					for i in m.kit.size():
						var mk := m.kit[i]
						var dash_combo := mk.cast == Gyms.C_COMBO and not mk.steps_use.is_empty() and m.kit[mk.steps_use[0]].cast == Gyms.C_DASH
						if (mk.cast == Gyms.C_DASH or dash_combo) and not mk.sub:
							_brain.call("_kit_start", i)
							break
			if st == "ritmo" or st == "queda" or st == "cavar" or st == "entrada":
				_brain.set("_rest", 1.0e9)
			await _frames(3 if st == "salto" or st == "entrada" or st == "cavar" or st == "ritmo" else (6 if st == "sumico" else (42 if st == "asa" else 18)))
			var img := await _grab()
			# Recorte de meia célula em volta do corpo, ampliado 2× sem filtro: os sinais são de 1 a 3 pixels de arte.
			var half := CELL / 2
			var cell := Image.create_empty(half.x, half.y, false, Image.FORMAT_RGBA8)
			# Lance: sprites altos (Gyarados) e sinais em cima da cabeça (fumaça, espirais): o recorte sobe
			var mid := root.get_viewport().get_canvas_transform() * (_hold + BODY_AT + Vector2(40.0, -64.0 if _league == 3 else -24.0))
			var src := Rect2i(Vector2i(mid) - half / 2, half).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
			img.convert(Image.FORMAT_RGBA8)
			cell.blit_rect(img, src, Vector2i.ZERO)
			cell.resize(CELL.x, CELL.y, Image.INTERPOLATE_NEAREST)
			cells.append(cell)
			names.append("%s:%s" % [m.name, st])
			_brain.set("op", 0)
			_brain.set("dark_t", 0.0)
			_brain.set("decoy_t", PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]))
			_brain.set("_op_fly", false)
			_brain.set("fallen", false)
			_brain.set("beat_n", 0)
			_body.visible = true
			await _frames(4)
	var cols := 4
	var rows := ceili(float(cells.size()) / float(cols))
	var sheet := Image.create_empty(CELL.x * cols, CELL.y * rows, false, Image.FORMAT_RGBA8)
	for k in cells.size():
		sheet.blit_rect(cells[k], Rect2i(Vector2i.ZERO, CELL), Vector2i((k % cols) * CELL.x, (k / cols) * CELL.y))
	var path := "%s/%s-sinais.png" % [_league_out, who]
	sheet.save_png(path)
	print("E4CAP salvo %s (%s)" % [path, ", ".join(names)])
	_brain.set("frost", 0)


func _g_secs(mv: Gyms.Move) -> float:
	return mv.channel_secs if mv.channel_secs > 0.0 else mv.tele


## Pior caso por Pokémon: todos os golpes de ataque juntos (fase 3, ás em fúria), visíveis e escondidos.
func _league_bench(g: Gyms.Gym) -> void:
	for m in g.team:
		if m.kit.is_empty() or (_only != "" and m.name != _only): # --only=<Pokémon>: só ele
			continue
		await _league_body(m, Gyms.shot_color(g.badge_type))
		await _fix_window()
		_brain.set("angry", m.ace)
		var on_ms := PackedFloat32Array()
		var off_ms := PackedFloat32Array()
		var art_us := PackedFloat32Array()
		var most := 0
		for r in 2:
			for vis in [true, false]:
				_league_reset()
				_hz.visible = vis
				await _frames(20)
				_brain.set("_ev_t", 0.0)
				for i in m.kit.size():
					var mv: Gyms.Move = m.kit[i]
					if mv.sub or mv.cast in [Gyms.C_DASH, Gyms.C_LEAP, Gyms.C_DIVE, Gyms.C_BURROW, Gyms.C_BLINK, Gyms.C_BLINK_BEHIND, Gyms.C_GUARD, Gyms.C_CHANNEL, Gyms.C_MIRROR]:
						continue
					if _move != "" and mv.id != _move:
						continue
					_brain.set("_dash_phase", 0)
					_brain.call("_kit_cast", i)
				var last := Time.get_ticks_usec()
				var f := 0
				var tl: Object = _brain.get("_ctx").get("tl")
				while (_hz.busy() > 0 or int(tl.get("left")) > 0) and f < 3000:
					await process_frame
					var now := Time.get_ticks_usec()
					if f > 3:
						(on_ms if vis else off_ms).append(float(now - last) / 1000.0)
						if vis and _hz.art != null:
							art_us.append(float(_hz.art.draw_usec))
						most = maxi(most, _hz.count)
					last = now
					f += 1
		_hz.visible = true
		print("E4BENCH %-10s visíveis %s | escondidos %s | Δmédio %+.2f ms | _draw médio %.0f µs máx %.0f µs | perigos máx %d" % [
			m.name, _stats(on_ms), _stats(off_ms), _avg(on_ms) - _avg(off_ms), _avg(art_us), _max(art_us), most])
	print("E4BENCH janela %dx%d gpu=\"%s\"" % [root.size.x, root.size.y, RenderingServer.get_video_adapter_name()])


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
