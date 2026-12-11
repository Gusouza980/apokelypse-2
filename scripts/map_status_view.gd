extends Node2D

## Indicadores das mecânicas do chão no jogador (plano docs/plans/2026-12-11-mapas-interativos.md): ícone de pixel art
## sobre a cabeça (5 × 5 px de arte, um por efeito ativo, lado a lado), o nome do efeito por FLASH_S s ao pisar pela
## primeira vez em cada trecho, tinta roxa no sprite enquanto está Envenenado e partículas de 1 px de arte (bolhas de
## veneno, círculos e gotas na água, brasas na lava, faíscas no choque, motas verdes na cura, poeira na terra/teia, esporos roxos no musgo de Fuchsia).
## Só lê o estado do jogador e do MapMechanics (`mech`); não muda nada do jogo. Nada cobre o sprite: o ícone fica acima.

const Parts := preload("res://scripts/fx_particles.gd")
const Fx := preload("res://scripts/fire_fx.gd")
const PX := 2.0
const HEAD := 32.0 ## charmander.gd VEIN_HEAD
const ICON_LIFT := 14.0
const FLASH_S := 1.8
const FLASH_AGAIN := 5.0 ## s até o mesmo nome poder aparecer de novo (poças seguidas não piscam o texto toda hora)
const PART_EVERY := 0.22
const RIPPLE_EVERY := 0.4
const PSN_TINT := Color(0.86, 0.68, 1.0)
const C_PSN := Color("#b04fe0")
const C_PSN_HI := Color("#e2a2ff")
const C_WATER := Color("#6fc3ff")
const C_WATER_HI := Color("#e6f7ff")
const C_FIRE := Color("#ff8a3d")
const C_FIRE_HI := Color("#ffd46a")
const C_SPARK := Color("#ffe14d")
const C_HEAL := Color("#7ee08a")
const C_DUST := Color("#c8b48a")
const C_MOSS := Color("#a964c4") ## musgo roxo de Fuchsia: ícone de lento e esporos na cor do musgo
const C_MOSS_HI := Color("#ecc4ff")
const C_INK := Color("#120d16")
## Ícones 5 × 5 (linha a linha, '#' = cor, '+' = luz).
const ICON_PSN := ["..+..", ".+#+.", ".###.", "#####", ".###."] # gota de veneno
const ICON_SLOW := [".....", "#.#.#", "+#+#+", ".....", "#####"] # onda e chão: lento
const ICON_SWIM := ["..+..", ".+#+.", "#.#.#", "..#..", "..#.."] # seta para cima: mais rápido
const ICON_FIRE := ["..#..", ".##+.", ".#+#.", "##+##", ".###."] # chama
const ICON_SPARK := ["..##.", ".##..", "#####", "..##.", ".##.."] # raio
const ICON_HEAL := [".....", "..#..", ".#+#.", "..#..", "....."] # cruz
const ICON_PUSH := [".....", "..#..", "####+", "..#..", "....."] # seta da correnteza
const ICON_CONF := [".###.", "#...#", "..##.", ".....", "..#.."]

var mech: Node
var _player: Node2D
var _font: Font
var _rng := RandomNumberGenerator.new() ## só visual (não gasta o RNG da run)
var _part_t := 0.0
var _ripple_t := 0.0
var _flash_t := 0.0
var _flash_text := ""
var _flash_col := Color.WHITE
var _flash_code := 0
var _flash_cool := 0.0
var _last_code := 0
var _was_psn := false
var _moss := false ## o trecho sob o jogador é musgo (look spore): o ícone de lento fica roxo
var _tinted := false
## O que está desenhado (para só pedir redesenho quando muda).
var _icons: Array[int] = []
var _sig := -1
## Checks e capturas: ícones à vista agora (0 envenenado, 1 lento, 2 nadando, 3 queimando, 4 choque, 5 cura, 6 correnteza).
var shown: PackedInt32Array = PackedInt32Array()


func _ready() -> void:
	z_index = 60
	z_as_relative = false
	_font = ThemeDB.fallback_font


func _exit_tree() -> void:
	if _tinted and is_instance_valid(_player):
		_player.modulate = Color.WHITE


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return
	global_position = _player.global_position.round()
	var code := int(mech.get("player_code")) if is_instance_valid(mech) else 0
	var hit := bool(mech.get("player_hit")) if is_instance_valid(mech) else false
	var swim := bool(mech.get("player_swim")) if is_instance_valid(mech) else false
	var psn := float(_player.get("map_psn_t")) > 0.0
	shown.resize(0)
	_moss = code != 0 and MapFx.look[code] == MapFx.LOOK_SPORE
	if psn:
		shown.append(0)
	if code != 0 and hit:
		if MapFx.slow_k[code] < 1.0 and float(_player.get("ground_k")) < 1.0:
			shown.append(1)
		var lk := MapFx.look[code]
		if lk == MapFx.LOOK_FIRE or lk == MapFx.LOOK_SPARK:
			shown.append(3 if lk == MapFx.LOOK_FIRE else 4)
		if MapFx.heal_pct[code] > 0.0:
			shown.append(5)
		if MapFx.push[code] != Vector2.ZERO:
			shown.append(6)
	if swim:
		shown.append(2)
	# Nome do efeito ao entrar num trecho novo (ou ao ser envenenado).
	_flash_cool = maxf(0.0, _flash_cool - delta)
	if code != _last_code and code != 0 and (hit or swim) and MapFx.names[code] != "" and (code != _flash_code or _flash_cool <= 0.0):
		_flash(MapFx.names[code] if not swim else "Nadando mais rápido", _icon_color(shown[shown.size() - 1] if not shown.is_empty() else 1))
		_flash_code = code
		_flash_cool = FLASH_AGAIN
	elif psn and not _was_psn and _flash_t <= 0.0:
		_flash("Envenenado", C_PSN_HI)
	_last_code = code if (hit or swim) else 0
	_was_psn = psn
	_tint(psn)
	_particles(delta, code, hit, swim, psn)
	if _flash_t > 0.0:
		_flash_t -= delta
	var sig := 0
	for s in shown:
		sig = sig * 8 + s + 1
	sig = sig * 2 + (1 if _flash_t > 0.0 else 0)
	sig = sig * 2 + (1 if _moss else 0)
	if sig != _sig or _flash_t > 0.0:
		_sig = sig
		queue_redraw()


func _flash(text: String, col: Color) -> void:
	_flash_text = text.to_upper()
	_flash_col = col
	_flash_t = FLASH_S


func _tint(psn: bool) -> void:
	if psn:
		if _player.modulate == Color.WHITE:
			_player.modulate = PSN_TINT
			_tinted = true
	elif _tinted:
		if _player.modulate == PSN_TINT:
			_player.modulate = Color.WHITE
		_tinted = false


func _particles(delta: float, code: int, hit: bool, swim: bool, psn: bool) -> void:
	var tree := get_tree()
	var p := _player.global_position
	_part_t -= delta
	_ripple_t -= delta
	var lk := MapFx.look[code] if code != 0 and (hit or swim) else MapFx.LOOK_NONE
	if lk == MapFx.LOOK_WATER and _ripple_t <= 0.0:
		_ripple_t = RIPPLE_EVERY
		Fx.spawn(tree, Fx.W_RIPPLE, p + Vector2(0, 2), Vector2(40, 20), 0.6)
	if _part_t > 0.0:
		return
	_part_t = PART_EVERY
	if psn:
		Parts.burst(tree, Parts.BUBBLE, p + Vector2(_rng.randf_range(-8.0, 8.0), -HEAD * 0.5), 1, 18.0, -PI * 0.5, 0.6, C_PSN_HI if _rng.randf() < 0.3 else C_PSN, PX, 0.8)
	match lk:
		MapFx.LOOK_FIRE:
			Parts.burst(tree, Parts.EMBER, p + Vector2(_rng.randf_range(-9.0, 9.0), -2.0), 2, 60.0, -PI * 0.5, 1.0, C_FIRE_HI, PX, 0.45)
		MapFx.LOOK_SPARK:
			Parts.burst(tree, Parts.SPARK, p + Vector2(_rng.randf_range(-9.0, 9.0), -2.0), 2, 80.0, -PI * 0.5, 1.4, C_SPARK, PX, 0.3)
		MapFx.LOOK_HEAL:
			Parts.burst(tree, Parts.MOTE, p + Vector2(_rng.randf_range(-10.0, 10.0), -4.0), 1, 30.0, -PI * 0.5, 0.8, C_HEAL, PX, 0.9)
		MapFx.LOOK_WATER:
			Parts.burst(tree, Parts.DROP, p + Vector2(_rng.randf_range(-6.0, 6.0), 0.0), 1, 70.0, -PI * 0.5, 1.2, C_WATER_HI, PX, 0.4, p.y + 4.0)
		MapFx.LOOK_POISON:
			Parts.burst(tree, Parts.BUBBLE, p + Vector2(_rng.randf_range(-8.0, 8.0), 0.0), 1, 14.0, -PI * 0.5, 0.6, C_PSN, PX, 0.6)
		MapFx.LOOK_DUST:
			Parts.burst(tree, Parts.DUST, p + Vector2(_rng.randf_range(-8.0, 8.0), 0.0), 1, 16.0, -PI * 0.5, 1.4, C_DUST, PX, 0.5)
		MapFx.LOOK_SPORE:
			Parts.burst(tree, Parts.MOTE, p + Vector2(_rng.randf_range(-10.0, 10.0), -2.0), 1, 22.0, -PI * 0.5, 1.1, C_MOSS_HI if _rng.randf() < 0.4 else C_MOSS, PX, 0.9)


func _icon_color(kind: int) -> Color:
	match kind:
		0:
			return C_PSN_HI
		2:
			return C_WATER_HI
		3:
			return C_FIRE_HI
		4:
			return C_SPARK
		5:
			return C_HEAL
	return C_MOSS_HI if _moss else C_WATER


func _draw() -> void:
	var n := shown.size()
	var top := -HEAD - ICON_LIFT
	if n > 0:
		var w := float(n) * 6.0 * PX - PX
		var x0 := roundf(-w * 0.5)
		for k in n:
			_icon(shown[k], Vector2(x0 + float(k) * 6.0 * PX, top))
	if _flash_t > 0.0 and _flash_text != "":
		var a := clampf(_flash_t / 0.4, 0.0, 1.0)
		var size := 10
		var y := top - 4.0 - (FLASH_S - _flash_t) * 6.0
		var col := Color(_flash_col, a)
		draw_string_outline(_font, Vector2(-80, y), _flash_text, HORIZONTAL_ALIGNMENT_CENTER, 160, size, 4, Color(C_INK, a))
		draw_string(_font, Vector2(-80, y), _flash_text, HORIZONTAL_ALIGNMENT_CENTER, 160, size, col)


func _icon(kind: int, at: Vector2) -> void:
	var rows: Array = ICON_SLOW
	var base := C_MOSS if _moss else C_WATER
	var hi := C_MOSS_HI if _moss else C_WATER_HI
	match kind:
		0:
			rows = ICON_PSN
			base = C_PSN
			hi = C_PSN_HI
		2:
			rows = ICON_SWIM
		3:
			rows = ICON_FIRE
			base = C_FIRE
			hi = C_FIRE_HI
		4:
			rows = ICON_SPARK
			base = C_SPARK
			hi = Color.WHITE
		5:
			rows = ICON_HEAL
			base = C_HEAL
			hi = Color.WHITE
		6:
			rows = ICON_PUSH
	# Contorno escuro de 1 px de arte em volta das células acesas, depois as cores.
	for y in 5:
		var row: String = rows[y]
		for x in 5:
			if row[x] != ".":
				draw_rect(Rect2(at + Vector2(x - 1, y - 1) * PX, Vector2(3, 3) * PX), C_INK)
	for y in 5:
		var row: String = rows[y]
		for x in 5:
			var ch := row[x]
			if ch == ".":
				continue
			draw_rect(Rect2(at + Vector2(x, y) * PX, Vector2(PX, PX)), hi if ch == "+" else base)
