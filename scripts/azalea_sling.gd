class_name AzaleaSling
extends RefCounted

## O estilingue de teia do Ginásio de Azalea (plano docs/plans/2026-12-24-johto.md, J4), comum à estufa (AzaleaWebs) e à arena do
## Bugsy (arena_azalea.gd). Só movimento, sem botão: quem anda contra uma teia a estica (PUXA); a mira aponta do jogador para o
## meio da teia e andar de lado a gira (MIRA); parar de andar, ou voltar, dispara (SOLTA). Voando, o jogador não apanha e só para
## no fim do alcance ou numa parede. Uma teia por vez; depois de disparar ela fica frouxa `rest_s` e não prende ninguém.
## Quem usa chama `tick` uma vez por passo de física e lê `event`. Números no bloco `sling` do JSON.

enum { NONE, GRAB, LAUNCH, LAND, BUMP, DROP } ## o que aconteceu no último `tick`
const PLAYER_R := 12.0
const EDGE := 24.0 ## px do poste em que a teia já não cede
const SEE := 260.0 ## só testa teias a menos disto do jogador
const LIFT := Vector2(0, -6) ## a linha da teia fica no meio da base do poste

var mid := PackedVector2Array()
var along := PackedVector2Array() ## rumo do poste esquerdo ao direito
var half := PackedFloat32Array()
var rest := PackedFloat32Array() ## s até a teia prender de novo
var cut := PackedByteArray() ## 1: cortada (só na arena)
var shake := PackedFloat32Array() ## 1 no disparo, cai a 0
var _side := PackedFloat32Array() ## lado em que o jogador estava de cada teia

var event := NONE
var held := -1 ## teia esticada
var into := Vector2.ZERO ## rumo em que o jogador empurra
var stretch := 0.0 ## 0 a 1
var ready_ := false ## já esticou o mínimo: soltar dispara
var aim := Vector2.ZERO
var aim_len := 0.0 ## px até onde o voo vai (até a parede)
## Alvo que atrai a mira (casulo maduro, Pokémon do líder): a menos de `_lock` rad dele, a mira trava nele. INF: nenhum.
var lure := Vector2.INF
var locked := false
var flying := false
var fly_dir := Vector2.ZERO
var fly_from := Vector2.ZERO
var fly_web := -1
var launches := 0
var _left := 0.0
var _through := 0.0 ## px do voo até passar da própria teia: ali os postes dela não seguram ninguém
var _was := Vector2.INF
var _min := 30.0
var _max := 96.0
var _fly_lo := 240.0
var _fly_hi := 620.0
var _speed := 1150.0
var _rest_s := 5.0
var _drag := 0.7
var _swing := 0.4
var _lock := 0.4


func setup(c: Dictionary) -> void:
	_min = float(c["min_pull"])
	_max = float(c["max_pull"])
	_fly_lo = float(c["fly_min"])
	_fly_hi = float(c["fly_max"])
	_speed = float(c["speed"])
	_rest_s = float(c["rest_s"])
	_drag = float(c["drag"])
	_swing = float(c["swing"])
	_lock = float(c["lock"])


## Teia entre os pés de dois postes.
func add(a: Vector2, b: Vector2) -> void:
	mid.append((a + b) * 0.5 + LIFT)
	along.append((b - a).normalized())
	half.append(a.distance_to(b) * 0.5)
	rest.append(0.0)
	cut.append(0)
	shake.append(0.0)
	_side.append(0.0)


func size() -> int:
	return mid.size()


func usable(w: int) -> bool:
	return rest[w] <= 0.0 and cut[w] == 0


func normal(w: int) -> Vector2:
	return Vector2(-along[w].y, along[w].x)


## Larga tudo (o final começou, o jogador caiu ou foi atingido).
func drop() -> void:
	held = -1
	stretch = 0.0
	ready_ = false
	locked = false
	flying = false
	_was = Vector2.INF


## Para onde o desenho estica a teia `w`: o jogador, ou o meio dela.
func pull_point(w: int, at: Vector2) -> Vector2:
	return at + LIFT if w == held else mid[w]


func tick(delta: float, player: Node2D, map: Node) -> void:
	event = NONE
	for w in rest.size():
		rest[w] = maxf(0.0, rest[w] - delta)
		shake[w] = maxf(0.0, shake[w] - delta * 1.6)
	var p := player.global_position
	if _was != Vector2.INF and p.distance_squared_to(_was) > 160.0 * 160.0: # levado para outro lugar (checks, fenda)
		drop()
		_side.fill(0.0)
	if flying:
		_fly(delta, player, map)
	elif held >= 0:
		_pull(player, map)
	else:
		_watch(player)
	_was = player.global_position


## Procura a teia que o jogador acabou de encostar.
func _watch(player: Node2D) -> void:
	var p := player.global_position + LIFT
	var axis: Vector2 = player.call("_axis")
	for w in mid.size():
		var off := p - mid[w]
		if off.length_squared() > SEE * SEE:
			_side[w] = 0.0
			continue
		var d := off.dot(normal(w))
		var s := _side[w]
		if absf(d) > 8.0:
			_side[w] = signf(d)
		if s == 0.0 or not usable(w) or absf(off.dot(along[w])) > half[w] - EDGE:
			continue
		if d * s < 6.0 and axis.dot(normal(w)) * s < -0.3:
			held = w
			into = normal(w) * -s
			stretch = 0.0
			ready_ = false
			event = GRAB
			return


func _pull(player: Node2D, map: Node) -> void:
	var w := held
	var p := player.global_position + LIFT
	var off := p - mid[w]
	var deep := off.dot(into)
	var axis: Vector2 = player.call("_axis")
	var push := axis.dot(into)
	if axis.length_squared() < 0.01 or push < -0.3:
		if stretch * _max >= _min:
			_launch(player)
		else:
			_side[w] = signf(deep) * signf(into.dot(normal(w))) if absf(deep) > 8.0 else 0.0
			held = -1
			stretch = 0.0
			event = DROP
		return
	# A teia segura: quanto mais esticada, menos cede; e não deixa escorregar para fora dos postes.
	var before := (_was + LIFT - mid[w]).dot(into) if _was != Vector2.INF else deep
	if deep > before:
		deep = before + (deep - before) * (1.0 - _drag * clampf(before / _max, 0.0, 1.0))
	deep = clampf(deep, 0.0, _max)
	var room := half[w] - EDGE
	var side := clampf(off.dot(along[w]), -room, room)
	player.global_position = map.call("push_out", mid[w] + into * deep + along[w] * side - LIFT, PLAYER_R)
	stretch = deep / _max
	ready_ = deep >= _min
	aim = (-into * maxf(deep, 1.0) - along[w] * side * _swing).normalized()
	var far := lerpf(_fly_lo, _fly_hi, stretch)
	locked = false
	if lure != Vector2.INF:
		var to := lure - player.global_position
		if to.length() < _fly_hi and absf(aim.angle_to(to)) < _lock:
			aim = to.normalized()
			far = to.length() + 30.0
			locked = ready_
	_through = clampf((maxf(deep, 0.0) + 40.0) / maxf(0.3, -aim.dot(into)), 0.0, 200.0)
	aim_len = _clear(player.global_position, aim, far, map, _through)


## Px livres até a primeira parede ou peça.
func _clear(from: Vector2, d: Vector2, most: float, map: Node, start := 18.0) -> float:
	var r := start
	while r < most:
		if bool(map.call("solid", from + d * (r + PLAYER_R))):
			return r
		r += 18.0
	return most


func _launch(player: Node2D) -> void:
	event = LAUNCH
	launches += 1
	flying = true
	fly_dir = aim
	fly_from = player.global_position
	fly_web = held
	_left = maxf(aim_len, _fly_lo) # aim_len para na parede; o voo confere de novo
	rest[held] = _rest_s
	shake[held] = 1.0
	_side.fill(0.0)
	held = -1
	stretch = 0.0
	ready_ = false


func _fly(delta: float, player: Node2D, map: Node) -> void:
	var step := minf(_left, _speed * delta)
	var to := player.global_position + fly_dir * step
	var out: Vector2 = to if _through > 0.0 else map.call("push_out", to, PLAYER_R)
	_through -= step
	_left -= step
	player.set("brace_t", maxf(float(player.get("brace_t")), delta * 1.5)) # quem anda agora é o voo
	player.call("grace", 0.25)
	player.global_position = out
	if out.distance_squared_to(to) > 9.0:
		flying = false
		event = BUMP
	elif _left <= 0.0:
		flying = false
		event = LAND
