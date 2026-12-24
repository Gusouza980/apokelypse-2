class_name EcruteakFall
extends FallMarks

## O chão falso sob o jogador, comum ao teatro (EcruteakCandles) e à arena do Morty (ArenaEcruteak): pisar nele racha as tábuas por
## um instante, tempo de recuar; quem fica cai, perde uma fração da vida e volta ao último piso firme, com graça. Quem voa não cai.
## O dono diz se um ponto é falso (`fake`).

const BITS := preload("res://assets/maps/ecruteak_bits.png")
const Parts := preload("res://scripts/fx_particles.gd")

signal fell

var crack := 0.0 ## s sobre o chão falso
var hold := 0.0 ## s em que nada cai (depois de o chão trocar)
var safe := Vector2.ZERO
var falling := false
var falls := 0 ## checks
var _host: Object
var _warn := 0.32
var _pct := 0.08
var _tick := 0
var _wanted := PackedInt32Array() ## folhas a caminho (warm)
var _at := Vector2.ZERO


func setup(host: Object, c: Dictionary, start: Vector2) -> void:
	_host = host
	_warn = float(c["warn_s"])
	_pct = float(c["pct"])
	safe = start
	tint = Color(0.44, 0.36, 0.72)


## Carrega em segundo plano as folhas de quem pode cair, para a primeira queda de cada espécie não travar o quadro.
func warm(dexes: PackedInt32Array) -> void:
	for dex in dexes:
		if not _books.has(dex) and not _wanted.has(dex) and _meta.has(str(dex)):
			_wanted.append(dex)
			ResourceLoader.load_threaded_request("res://assets/pokemon/%d/Walk.png" % dex)


func _warm_step() -> void:
	var dex := _wanted[-1]
	var path := "res://assets/pokemon/%d/Walk.png" % dex
	if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_LOADED:
		return
	_wanted.remove_at(_wanted.size() - 1)
	var walk: Dictionary = _meta[str(dex)]["Walk"]
	_books[dex] = [ResourceLoader.load_threaded_get(path), Vector2(float(walk["w"]), float(walk["h"]))]


func step(delta: float, player: Node2D) -> void:
	if not _wanted.is_empty():
		_warm_step()
	hold = maxf(0.0, hold - delta)
	if falling:
		return
	_tick += 1
	var p := player.global_position
	if bool(_host.call("fake", p)):
		if hold > 0.0 or VioletRide.flies(player):
			return
		if crack == 0.0:
			Sfx.at(Sfx.TEMPLE_CREAK, p)
			Parts.burst(get_tree(), Parts.DEBRIS, p, 5, 90.0, -PI * 0.5, 2.4, Color("ab8f98"), 3.0, 0.4, p.y + 14.0)
		crack += delta
		_at = p
		if crack >= _warn:
			_fall(player)
		return
	crack = maxf(0.0, crack - delta * 2.0)
	if _tick % 6 == 0:
		for q: Vector2 in [Vector2(34, 0), Vector2(-34, 0), Vector2(0, 34), Vector2(0, -34)]:
			if bool(_host.call("fake", p + q)):
				return
		safe = p


func _fall(player: Node2D) -> void:
	falling = true
	falls += 1
	crack = 0.0
	fall(int(player.get("species")), player.global_position, Vector2.DOWN)
	player.visible = false
	player.call("hurt_area", float(player.get("max_hp")) * _pct, "Queda")
	player.call("grace", 1.4) # depois do dano: a graça barra qualquer golpe
	Sfx.at(Sfx.BREAK, player.global_position)
	fell.emit()
	ScreenFade.play(get_tree(), 0.32, 0.12, 0.3, back)


func back() -> void:
	falling = false
	var player := get_tree().get_first_node_in_group("player") as Node2D if is_inside_tree() else null
	if player == null:
		return
	player.visible = true
	var map := get_tree().get_first_node_in_group("clearing_map")
	var at := clear_of(_firm(safe))
	player.global_position = map.call("push_out", at, 12.0) if map != null else at
	player.set("velocity", Vector2.ZERO)


## Fora das peças do mapa: um biombo pode ter parado ali. As bases são discos em fila, por isso as repetições, sempre para o sul.
static func clear_of(at: Vector2) -> Vector2:
	for k in 8:
		if not Obstacles.blocks(at, 12.0):
			break
		at = Obstacles.push(at + Vector2(0, 5), 13.0)
	return at


## O último piso firme, ou o mais perto dele se a troca de cena o fez falso.
func _firm(at: Vector2) -> Vector2:
	if not bool(_host.call("fake", at)):
		return at
	for ring in range(1, 12):
		for k in 16:
			var p := at + Vector2.from_angle(k * TAU / 16.0) * ring * 32.0
			if not bool(_host.call("fake", p)) and not Obstacles.blocks(p, 12.0):
				return p
	return at


func _busy() -> bool:
	return crack > 0.0


func _draw() -> void:
	if crack > 0.0:
		var f := clampi(int(crack / _warn * 3.0), 0, 2)
		draw_texture_rect_region(BITS, Rect2((_at * 0.5).round() * 2.0 - Vector2(32, 28), Vector2(64, 64)), Rect2(64 + f * 32, 40, 32, 32))
	super()
