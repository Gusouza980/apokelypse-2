extends Node2D

## Cura, ímã, bomba e ticket. O cristal de experiência continua em xp_gem.gd.

const Icon := preload("res://scripts/pixel_icon.gd")
## Fichas de chefe (plano 2026-12-08-cartas-de-nivel, C4): halo que respira e um anel que se abre, na cor da ficha, e
## um texto flutuante ao pegar. Peça solta (poucas por run), não é massa.
const TOKEN_GLOW := {"rrTok": Color("5fe08a"), "banTok": Color("ff5f6d")}
const TOKEN_TEXT := {"rrTok": "+1 troca", "banTok": "+1 veto"}
const GLOW_R := 15.0 ## raio do halo (px de mundo)
const GLOW_BREATH := 3.0 ## o halo cresce e encolhe isto
const GLOW_PERIOD := 1.4 ## s de uma respiração e de um anel
const RING_FROM := 12.0
const RING_TO := 26.0
const BOB := 2.0 ## a ficha sobe e desce isto (px)
const TOKEN_FLOAT := Vector2(-30.0, -56.0) ## canto do texto em relação ao jogador
const TOKEN_FONT := 14
## Item ativo (A4): altura de flutuação do ícone, sombra no chão e a coluna de luz do raro e do épico.
const ACTIVE_FLOAT := 6.0
const ACTIVE_SHADOW_Y := 9.0
const ACTIVE_BEAM := 34.0
const ACTIVE_BEAM_STEPS := 4
## Objeto equipável (B5): altura de flutuação, meio-lado da ficha octogonal e do losango do chão.
const HELD_FLOAT := 8.0
const HELD_TOKEN := 15.0
const HELD_RUNE := 17.0
## Moeda (plano 2026-12-08-baus-e-mapa-do-tesouro, B6; web pickup.js:21, 177, 196): disco dourado que gira (elipse
## que estreita: largura max(0,25, |cos(t·0,9)|) com t = 4·s), quica |sin(t·0,8)|·3 px, halo #b8860b a 30% e sombra
## no chão. Do port: o halo é dourado claro em dois discos (o #b8860b do web some no chão de terra) e um brilho em
## cruz quando a face fica de frente.
const COIN_R := 5.5
const COIN := Color("ffd23f")
const COIN_DEEP := Color("b8860b")
const COIN_LITE := Color("fff4b0")
const COIN_CLOCK := 4.0 ## t do web por segundo
const COIN_SPIN := 0.9
const COIN_BOUNCE := 0.8
const COIN_HOP := 3.0

## Item-chave no chão (_draw_key): passos por respiração, raios do anel de traços em cada passo, meio-tamanho da poça de
## luz, altura da seta e o quanto ela sobe em cada passo (px de mundo).
const KEY_STEPS := 8
const KEY_RINGS: Array[Vector2] = [Vector2(30, 18), Vector2(38, 23), Vector2(46, 28)]
const KEY_DASHES := 14
const KEY_POOL := Vector2(34, 20)
const KEY_MARK_Z := 12
const KEY_MARK_Y := -24.0
const KEY_BOB: Array[float] = [0.0, 0.0, 2.0, 4.0, 6.0, 6.0, 4.0, 2.0]

## Som de cada coleta (game.js PICK_SFX: item = objeto segurado, active = ativo).
const PICK_SFX := {"coin": Sfx.COIN, "heal": Sfx.HEAL, "bomb": Sfx.BREAK, "magnet": Sfx.CONFIRM, "ticket": Sfx.SHINY,
	"ticket10": Sfx.LEGEND, "held": Sfx.LEGEND, "rrTok": Sfx.CONFIRM, "banTok": Sfx.SELECT, "active": Sfx.CLICK, "key": Sfx.LEGEND}
var kind := "heal"
var pulled := false
var value := 1 ## moedas (só no kind "coin")
var key_id := "" ## item-chave (só no kind "key", KeyItems.drop)
var _vel := Vector2.ZERO
var _glow := Color.TRANSPARENT ## cor do brilho (só nas fichas de chefe)
var _t := 0.0
var _mark: Sprite2D ## seta sobre o item-chave
var _key_floor := -1 ## o item-chave tem peça de chão: -1 ainda não visto

static var _pool_tex: Texture2D


func setup(drop_kind: String) -> void:
	kind = drop_kind
	add_to_group("pickup") # o Superímã (active_bag.gd) puxa todos
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_glow = TOKEN_GLOW.get(kind, Color.TRANSPARENT)
	if kind == "key":
		_mark = Sprite2D.new()
		_mark.texture = Icon.texture("key_mark")
		_mark.scale = Vector2(2, 2)
		_mark.z_index = KEY_MARK_Z
		add_child(_mark)
	queue_redraw()


func _process(delta: float) -> void:
	if kind == "coin":
		if _t == 0.0:
			# Fase própria por moeda (pela posição): as que caem juntas não giram em uníssono.
			_t = fmod(absf(global_position.x * 0.13 + global_position.y * 0.07), TAU)
		_t += delta * COIN_CLOCK
		queue_redraw()
	elif _glow.a > 0.0 or kind == "active" or kind == "held" or kind == "key":
		_t = fmod(_t + delta, GLOW_PERIOD)
		queue_redraw()
		if _mark != null:
			_mark.visible = not pulled
			_mark.position = Vector2(1.0, KEY_MARK_Y - 12.0 - KEY_BOB[_key_step()])
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var magnet := 78.0
	var got: Variant = player.get("magnet")
	if got != null:
		magnet = float(got)
	# Tickets: ímã × "Ímã de tickets" do treinador (pickup.js:148, ticketMagnet).
	if kind == "ticket" or kind == "ticket10" or kind == "rrTok" or kind == "banTok":
		var boost: Variant = player.get("ticket_magnet")
		if boost != null:
			magnet *= float(boost)
	var aim := player.global_position - global_position
	var dist := aim.length()
	if pulled or dist < magnet:
		pulled = true
		var safe := maxf(dist, 1.0)
		var pull := 240.0 + 1400.0 / safe
		var wish := aim / safe * pull
		_vel = wish + (_vel - wish) * exp(-7.0 * delta)
		global_position += _vel * delta
	if dist < 16.0:
		_collect(player)


func _collect(player: Node) -> void:
	Sfx.ui(int(PICK_SFX.get(kind, Sfx.CLICK)))
	if kind == "heal":
		var max_hp := float(player.get("max_hp"))
		player.set("hp", minf(max_hp, float(player.get("hp")) + max_hp * 0.3))
	elif kind == "magnet":
		var host: Node = get_tree().get_first_node_in_group("world")
		if host:
			_pull_tree(host)
	elif kind == "ticket" or kind == "ticket10":
		var cfg := get_tree().root.get_node_or_null("RunConfig")
		if cfg and cfg.has_method("add_ticket"):
			cfg.call("add_ticket", kind == "ticket10")
	elif kind == "active":
		_collect_active(player)
	elif kind == "held":
		_collect_held(player)
	elif kind == "key":
		KeyItems.find(get_tree(), key_id)
	elif kind == "coin":
		var run_coin := get_tree().get_first_node_in_group("run")
		if run_coin and run_coin.has_method("add_coins"):
			run_coin.call("add_coins", value)
	elif kind == "rrTok" or kind == "banTok":
		var run_node := get_tree().get_first_node_in_group("run")
		if run_node and run_node.has_method("add_token"):
			run_node.call("add_token", kind)
		DamageNumbers.emit(get_tree(), player.global_position + TOKEN_FLOAT, str(TOKEN_TEXT[kind]), TOKEN_FONT, TOKEN_GLOW[kind], true)
	elif kind == "bomb":
		_boom(player.global_position)
		var run := get_tree().get_first_node_in_group("run")
		var rank := int(run.level) if run else 1
		var boom := 60.0 + float(rank) * 14.0
		# Centro a até 560 px (sem o raio do alvo). Raro: um buffer por bomba basta.
		var foes := PackedInt32Array()
		foes.resize(Combat.MAX_REFS)
		var n := Combat.each_in_circle(player.global_position, 560.0, foes)
		for k in n:
			if Combat.pos(foes[k]).distance_to(player.global_position) <= 560.0:
				Combat.hurt(foes[k], boom, "Bomba")
	queue_free()


## Item ativo (value = índice em ActiveItems): vai para a bolsa; cheia, a bolsa pede a troca.
func _collect_active(player: Node) -> void:
	var bag := ActiveBag.of(get_tree())
	if bag == null or value < 0 or value >= ActiveItems.ids.size():
		return
	var col := ActiveItems.color_of(value)
	if bag.offer(value):
		DamageNumbers.emit(get_tree(), player.global_position + TOKEN_FLOAT, "+ %s" % ActiveItems.names[value], TOKEN_FONT, col, true)


## Objeto equipável: equipa se couber (senão abre a troca) e avança a missão "Encontre um objeto".
func _collect_held(player: Node) -> void:
	var bag := HeldBag.of(get_tree())
	if bag == null or value < 0 or value >= HeldItems.ids.size():
		return
	var col := HeldItems.color_of(value)
	var journal := get_node_or_null("/root/Journal")
	if journal != null:
		journal.call("note_item")
	if bag.offer(value):
		DamageNumbers.emit(get_tree(), player.global_position + TOKEN_FLOAT, "+ %s" % HeldItems.names[value], TOKEN_FONT, col, true)


## Objeto equipável (plano 2026-12-08-itens, B5). Para não confundir com o item ativo (halo redondo, anel que se abre e
## coluna de luz), o objeto pousa num LOSANGO de luz no chão (achatado como o anel de uso), com quatro pontas que pulsam
## para fora, e o ícone (UiIcons.held_icon, 12 × 12 em 24 px) flutua dentro de uma ficha octogonal escura com a borda na
## cor da raridade, a mesma ficha da HUD. O lendário ganha quatro raios dourados que giram atrás da ficha e cintilas.
func _draw_held() -> void:
	if value < 0 or value >= HeldItems.ids.size():
		return
	var col := HeldItems.color_of(value)
	var legend := HeldItems.rarities[value] == 3
	var phase := _t / GLOW_PERIOD
	var breath := 0.5 - 0.5 * cos(phase * TAU)
	var lift := -HELD_FLOAT - BOB * 2.0 * breath
	# Losango no chão (achatado): miolo translúcido, contorno e as pontas que se afastam a cada respiração.
	draw_set_transform(Vector2(0.0, ACTIVE_SHADOW_Y), 0.0, Vector2(1.0, 0.45))
	var d := HELD_RUNE + 2.0 * breath
	var rune := PackedVector2Array([Vector2(0, -d), Vector2(d, 0), Vector2(0, d), Vector2(-d, 0)])
	draw_colored_polygon(rune, Color(col, 0.16 + 0.1 * breath))
	rune.append(rune[0])
	draw_polyline(rune, Color(col.lightened(0.3), 0.55 + 0.3 * breath), 2.0)
	var tip := d + 4.0 + 6.0 * phase
	var tip_col := Color(col.lightened(0.4), 0.8 * (1.0 - phase))
	for k in 4:
		var dir := Vector2.from_angle(float(k) * PI * 0.5)
		draw_rect(Rect2(dir * tip - Vector2(2, 2), Vector2(4, 4)), tip_col)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_set_transform(Vector2(0.0, ACTIVE_SHADOW_Y), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, 8.0 - 2.0 * breath, Color(0, 0, 0, 0.3))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var c := Vector2(0.0, lift).round()
	if legend:
		for k in 4:
			var ang := _t / GLOW_PERIOD * PI * 0.5 + float(k) * PI * 0.5
			var dir := Vector2.from_angle(ang)
			var side := dir.orthogonal() * 4.0
			draw_colored_polygon(PackedVector2Array([c + side, c + dir * (30.0 + 4.0 * breath), c - side]), Color(UiStyle.GOLD, 0.28 + 0.12 * breath))
		draw_circle(c, GLOW_R + 4.0 + GLOW_BREATH * breath, Color(UiStyle.GOLD, 0.12 + 0.08 * breath))
	draw_circle(c, GLOW_R + GLOW_BREATH * breath, Color(col, 0.12 + 0.1 * breath))
	# Ficha octogonal (sombra, tinta, borda da raridade, miolo escuro).
	_held_octagon(c + Vector2(1, 2), HELD_TOKEN, Color(0, 0, 0, 0.4))
	_held_octagon(c, HELD_TOKEN, Color("1a0f08"))
	_held_octagon(c, HELD_TOKEN - 2.0, col)
	_held_octagon(c, HELD_TOKEN - 4.0, col.darkened(0.72))
	var tex := UiIcons.held_icon(value)
	draw_texture_rect(tex, Rect2(c + Vector2(-12.0, -11.0), Vector2(24, 24)), false, Color(0, 0, 0, 0.45))
	draw_texture_rect(tex, Rect2(c + Vector2(-12.0, -12.0), Vector2(24, 24)), false)
	if legend:
		for k in 3:
			var a := phase * TAU + float(k) * TAU / 3.0
			var p := (c + Vector2(cos(a) * 19.0, sin(a) * 12.0)).round()
			var s := 1.0 + 1.5 * absf(sin(a * 1.5 + phase * TAU))
			draw_rect(Rect2(p - Vector2(s, 0.5), Vector2(s * 2.0, 1.0)), Color(1, 1, 0.8, 0.9))
			draw_rect(Rect2(p - Vector2(0.5, s), Vector2(1.0, s * 2.0)), Color(1, 1, 0.8, 0.9))


## Item-chave (KeyItems), peça única da run. Fica CAÍDO no piso, e não flutuando num halo como as fichas: a peça de chão
## ("key_<id>_floor" em pixel_icon.gd; sem ela, o ícone) com a sombra de contato na própria silhueta, sobre uma poça de luz
## pontilhada. Para achar de longe, um anel de traços corre o chão a cada respiração e uma seta dourada paira em cima
## (`_mark`, nó à parte para ficar acima da horda); tudo anda em passos de 2 px. Puxado pelo ímã, sai do chão e vira o ícone.
func _draw_key() -> void:
	var floor_id := "key_%s_floor" % key_id
	var tex := Icon.texture(floor_id) if not pulled and _key_lies(floor_id) else UiIcons.key_icon(key_id)
	var size := tex.get_size() * 2.0
	var at := (-size * 0.25).round() * 2.0
	if pulled:
		draw_texture_rect(tex, Rect2(at + Vector2(0, 6), size), false, Color(0, 0, 0, 0.35))
		draw_texture_rect(tex, Rect2(at, size), false)
		return
	var step := _key_step()
	draw_texture_rect(_key_pool(), Rect2(-KEY_POOL, KEY_POOL * 2.0), false, Color(UiStyle.GOLD, 0.5 if step < KEY_RINGS.size() else 0.36))
	if step < KEY_RINGS.size():
		var ring := KEY_RINGS[step]
		var ring_col := Color(COIN_LITE, 0.95 - 0.28 * float(step))
		for k in KEY_DASHES:
			var p := Vector2.from_angle((float(k) + 0.5) / float(KEY_DASHES) * TAU) * ring
			draw_rect(Rect2((p * 0.5).round() * 2.0 - Vector2(3, 1), Vector2(6, 2)), ring_col)
	draw_texture_rect(tex, Rect2(at + Vector2(2, 4), size), false, Color(0, 0, 0, 0.45))
	draw_texture_rect(tex, Rect2(at, size), false)


func _key_step() -> int:
	return int(_t / GLOW_PERIOD * float(KEY_STEPS)) % KEY_STEPS


## A peça de chão existe para este item (guardado: _draw_key roda por quadro).
func _key_lies(floor_id: String) -> bool:
	if _key_floor < 0:
		_key_floor = 1 if Icon.has(floor_id) else 0
	return _key_floor == 1


## Poça de luz no piso: elipse pontilhada (xadrez de 1 px de arte, mais aberto na borda), feita uma vez.
static func _key_pool() -> Texture2D:
	if _pool_tex != null:
		return _pool_tex
	var w := int(KEY_POOL.x)
	var h := int(KEY_POOL.y)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in h:
		for x in w:
			var d := Vector2((float(x) + 0.5) / float(w) - 0.5, (float(y) + 0.5) / float(h) - 0.5).length() * 2.0
			var dot := (x + y) % 2 == 0 if d < 0.72 else (x % 2 == 0 and (y + x / 2) % 2 == 0)
			if d < 1.0 and dot:
				img.set_pixel(x, y, Color.WHITE)
	_pool_tex = ImageTexture.create_from_image(img)
	return _pool_tex


## Octógono de meio-lado `half` em volta de `c` (cantos cortados em 3 px), sem alocar Array.
func _held_octagon(c: Vector2, half: float, col: Color) -> void:
	var cut := 3.0
	draw_rect(Rect2(c.x - half + cut, c.y - half, (half - cut) * 2.0, half * 2.0), col)
	draw_rect(Rect2(c.x - half, c.y - half + cut, half * 2.0, (half - cut) * 2.0), col)


func _pull_tree(n: Node) -> void:
	if n.get("pulled") != null:
		n.set("pulled", true)
	for child in n.get_children():
		_pull_tree(child)


func _boom(at: Vector2) -> void:
	var host: Node = get_tree().get_first_node_in_group("world")
	if host == null:
		return
	var flash := Node2D.new()
	flash.set_script(preload("res://scripts/bomb_flash.gd"))
	host.add_child(flash)
	flash.global_position = at


func _draw() -> void:
	if kind == "coin":
		_draw_coin()
		return
	if kind == "active":
		_draw_active()
		return
	if kind == "held":
		_draw_held()
		return
	if kind == "key":
		_draw_key()
		return
	var tex := Icon.texture(kind)
	var lift := 0.0
	if _glow.a > 0.0:
		var phase := _t / GLOW_PERIOD
		var breath := 0.5 - 0.5 * cos(phase * TAU)
		draw_circle(Vector2.ZERO, GLOW_R + GLOW_BREATH * breath, Color(_glow, 0.14 + 0.12 * breath))
		draw_circle(Vector2.ZERO, GLOW_R * 0.7 + GLOW_BREATH * breath, Color(_glow, 0.18 + 0.14 * breath))
		draw_arc(Vector2.ZERO, lerpf(RING_FROM, RING_TO, phase), 0.0, TAU, 24, Color(_glow, 0.6 * (1.0 - phase)), 1.5)
		lift = -BOB * breath
	draw_texture_rect(tex, Rect2(-12, -12 + lift, 24, 24), false)


## Item ativo (plano 2026-12-08-itens, A4): o ícone do item (UiIcons, 12 × 12 em 24 px) flutua sobre um halo na cor da
## raridade que respira, com o anel que se abre das fichas de chefe e a sombra no chão. Raro e épico ganham uma coluna
## de luz fraca acima (lidos de longe); o épico, dois brilhos que giram em volta. Tudo no _draw do próprio pickup.
func _draw_active() -> void:
	if value < 0 or value >= ActiveItems.ids.size():
		return
	var col := ActiveItems.color_of(value)
	var rarity := ActiveItems.rarities[value]
	var phase := _t / GLOW_PERIOD
	var breath := 0.5 - 0.5 * cos(phase * TAU)
	var lift := -ACTIVE_FLOAT - BOB * 2.0 * breath
	# Sombra no chão: encolhe quando o item sobe.
	draw_set_transform(Vector2(0.0, ACTIVE_SHADOW_Y), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, 10.0 - 2.0 * breath, Color(0, 0, 0, 0.3))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if rarity >= 1:
		for k in ACTIVE_BEAM_STEPS:
			var f := float(k) / float(ACTIVE_BEAM_STEPS)
			var w := lerpf(10.0, 4.0, f)
			draw_rect(Rect2(-w * 0.5, lift - 12.0 - ACTIVE_BEAM * (f + 1.0 / ACTIVE_BEAM_STEPS), w, ACTIVE_BEAM / ACTIVE_BEAM_STEPS), Color(col, 0.16 * (1.0 - f) * (0.7 + 0.3 * breath)))
	var c := Vector2(0.0, lift)
	draw_circle(c, GLOW_R + 2.0 + GLOW_BREATH * breath, Color(col, 0.14 + 0.1 * breath))
	draw_circle(c, GLOW_R * 0.75 + GLOW_BREATH * breath, Color(col, 0.2 + 0.14 * breath))
	draw_arc(c, lerpf(RING_FROM, RING_TO + 4.0, phase), 0.0, TAU, 24, Color(col.lightened(0.3), 0.7 * (1.0 - phase)), 1.5)
	if rarity >= 2:
		for k in 2:
			var ang := phase * TAU + PI * float(k)
			var p := (c + Vector2(cos(ang) * 17.0, sin(ang) * 7.0)).round()
			draw_rect(Rect2(p - Vector2(1.5, 1.5), Vector2(3.0, 3.0)), Color(col.lightened(0.6), 0.9))
	# Sombra de 1 px (o ícone escurecido logo abaixo) para ler sobre a grama clara.
	var tex := UiIcons.stat_icon(ActiveItems.icons[value])
	draw_texture_rect(tex, Rect2(c + Vector2(-12.0, -11.0), Vector2(24, 24)), false, Color(0, 0, 0, 0.45))
	draw_texture_rect(tex, Rect2(c + Vector2(-12.0, -12.0), Vector2(24, 24)), false)


func _draw_coin() -> void:
	var r := COIN_R
	var lift := absf(sin(_t * COIN_BOUNCE)) * COIN_HOP
	var face := absf(cos(_t * COIN_SPIN))
	var sx := maxf(0.25, face)
	var c := Vector2(0.0, -lift)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, r * 0.9, Color(0, 0, 0, 0.28))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_circle(c, r * 2.0, Color(COIN, 0.18))
	draw_circle(c, r * 1.4, Color(COIN, 0.16))
	draw_set_transform(c, 0.0, Vector2(sx, 1.0))
	draw_circle(Vector2.ZERO, r, COIN)
	draw_circle(Vector2.ZERO, r * 0.5, COIN_DEEP)
	draw_arc(Vector2.ZERO, r - 0.5, PI * 0.95, PI * 1.55, 6, COIN_LITE, 1.0)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if face > 0.92:
		# Brilho: cruz curta no canto de cima da face, só quando ela fica de frente.
		var g := (face - 0.92) / 0.08
		var at := c + Vector2(-r * 0.45, -r * 0.5)
		var arm := 1.0 + 3.0 * g
		draw_rect(Rect2(at.x - arm, at.y - 0.5, arm * 2.0, 1.0), Color(1, 1, 1, g))
		draw_rect(Rect2(at.x - 0.5, at.y - arm, 1.0, arm * 2.0), Color(1, 1, 1, g))
