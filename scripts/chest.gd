extends Node2D

## Baú do mapa (plano 2026-12-08-baus-e-mapa-do-tesouro; web world.js PROP.chest/bigchest e interact.js).
## Peça única do mapa, então é nó (poucos por run). Dois tipos:
## - SMALL: vida 22, raio 12. Registrado no Combat como objeto (grupo "prop"): todo golpe o acerta, mas a mira,
##   as contagens e as escolhas de alvo o ignoram. Ao quebrar solta 4 a 7 moedas (3), cura ou ímã e 20 de XP.
## - BIG (com cadeado): vida infinita. Abre quando o jogador fica a até max(46, raio + 24) px por OPEN_TIME s (a barra
##   volta a 1,5× se ele sair). Solta 9 moedas (4), 1 a 3 tickets, 15% de ticket ×10 e um nível de XP.
## O item sorteado do web (8% e 50%) fica de fora: o port não tem itens ativos.

const WildEnemy := preload("res://scripts/wild_enemy.gd")
const FxParticles := preload("res://scripts/fx_particles.gd")
const CameraFollow := preload("res://scripts/camera_follow.gd")
const ChestBurst := preload("res://scripts/chest_burst.gd")
const SMALL := 0
const BIG := 1
const OPEN_TIME := 3.5
const OPEN_BACK := 1.5
const REACH_MIN := 46.0
const REACH_PAD := 24.0
const PLAYER_R := 14.0
## Pé do tile: o centro em x e o fundo do tile − 4 em y (web makeProp: y = ty·TS + TS − 4).
const FOOT_Y := 28.0
## Visual (B6): golpe = clarão branco + amassado de HIT_TIME s; brilho que passa pela cinta dourada a cada TWINKLE s
## (fase sorteada pelo tile); barra de abertura em arco sobre o baú com cadeado e o aviso "fique perto" a até HINT_R px.
const HIT_TIME := 0.12
const SQUASH := Vector2(0.1, -0.12) ## escala extra (x, y) no auge do golpe
const TWINKLE := 2.6
const TWINKLE_ON := 0.4
const BAR_R := 9.0
const BAR_W := 4.0
const BAR_LIFT := 16.0 ## px acima do topo do baú
const HINT_R := 150.0
const HINT_FADE := 40.0
const HINT_FONT := 9
const HINT_TEXT := "fique perto"
const GOLD := Color("ffd23f")
const GOLD_DEEP := Color("c08a10")
const WOOD_CHIP := Color("a8703a")

var kind := SMALL
var tile := Vector2i.ZERO
var radius := 12.0
var hp := 22.0
var max_hp := 22.0
var open_t := 0.0 ## 0..OPEN_TIME: progresso da abertura do baú com cadeado
var hit_flash := 0.0
var opened := false
var _player: Node2D
var _near := INF ## distância até o jogador (só o baú com cadeado mede)
var _phase := 0.0 ## brilho: fase própria do baú
var _glint := false
var _obstacle := 0 ## id em Obstacles: o baú com cadeado fechado é sólido (corpo, tiro e caminho)


func setup(chest_kind: int, at_tile: Vector2i) -> void:
	kind = chest_kind
	tile = at_tile
	position = Vector2(float(at_tile.x * 32 + 16), float(at_tile.y * 32) + FOOT_Y)
	if kind == BIG:
		radius = 14.0
		hp = INF
		max_hp = INF
	add_to_group("chest")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_phase = PmdHash.unit(at_tile.x, at_tile.y, 77) * TWINKLE
	if kind == SMALL:
		add_to_group("prop")
		Combat.register(self)
	else:
		_obstacle = Obstacles.add(position, radius)


func _exit_tree() -> void:
	if kind == SMALL:
		Combat.unregister(self)
	elif _obstacle != 0:
		Obstacles.remove(_obstacle)
		_obstacle = 0


## Chamado pelo Combat (hurt) em todo golpe que acerta o baú pequeno.
func hurt(amount: float, _nome: String) -> void:
	if opened or kind != SMALL:
		return
	hp -= amount
	if hit_flash <= HIT_TIME * 0.5:
		# Lascas de madeira a cada golpe novo (não a cada tique de um golpe que acerta várias vezes seguidas).
		FxParticles.burst(get_tree(), FxParticles.DEBRIS, global_position - Vector2(0, 12.0), 3, 140.0, -PI * 0.5, PI * 0.8,
			WOOD_CHIP, 2.0, 0.45, global_position.y + 2.0)
	hit_flash = HIT_TIME
	queue_redraw()
	if hp <= 0.0:
		_open()


func _process(delta: float) -> void:
	# Brilho da cinta: redesenha só enquanto ele passa (e um quadro depois, para apagar).
	_phase = fmod(_phase + delta, TWINKLE)
	var on := _phase < TWINKLE_ON
	if on or _glint:
		queue_redraw()
	_glint = on


func _physics_process(delta: float) -> void:
	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - delta)
		queue_redraw()
	if kind != BIG or opened:
		return
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	var player := _player
	if player == null:
		return
	var near := player.global_position.distance_to(global_position - Vector2(0, 8.0))
	_near = near
	var reach := maxf(REACH_MIN, radius + PLAYER_R + REACH_PAD)
	var dead: bool = player.get("dead") == true
	if not dead and near < reach:
		open_t += delta
		if open_t >= OPEN_TIME:
			_open()
	elif open_t > 0.0:
		open_t = maxf(0.0, open_t - delta * OPEN_BACK)
	# Barra e aviso só aparecem perto; longe, nada muda no desenho.
	if open_t > 0.0 or near < HINT_R + 8.0:
		queue_redraw()


func _open() -> void:
	if opened:
		return
	opened = true
	Sfx.at(Sfx.CHEST, global_position)
	if _obstacle != 0:
		Obstacles.remove(_obstacle)
		_obstacle = 0
	if kind == BIG:
		var journal: Node = get_node_or_null("/root/Journal")
		if journal != null:
			journal.call("note_chest")
	var host: Node = get_tree().get_first_node_in_group("world")
	if host == null:
		queue_free()
		return
	var at := global_position
	_burst_fx(host, at)
	if kind == SMALL:
		var n := 4 + Rng.loot.randi() % 4
		for i in n:
			WildEnemy.drop_coin(host, at + Vector2(Rng.loot.randf_range(-14.0, 14.0), Rng.loot.randf_range(-10.0, 10.0)), 3)
		WildEnemy.drop_item(host, "heal" if Rng.loot.randf() < 0.5 else "magnet", at)
		WildEnemy.drop_gem(host, at, 20)
		if Rng.items.randf() < HeldItems.drop_small:
			WildEnemy.drop_held(host, false, at + Vector2(0.0, 18.0))
	else:
		for i in 9:
			WildEnemy.drop_coin(host, at + Vector2(Rng.loot.randf_range(-22.0, 22.0), Rng.loot.randf_range(-14.0, 14.0)), 4)
		if Rng.items.randf() < HeldItems.drop_big:
			WildEnemy.drop_held(host, false, at + Vector2(0.0, 18.0))
		var tickets := 1 + Rng.loot.randi() % 3
		for i in tickets:
			WildEnemy.drop_item(host, "ticket", at + Vector2(Rng.loot.randf_range(-16.0, 16.0), Rng.loot.randf_range(-10.0, 10.0)))
		if Rng.loot.randf() < 0.15:
			WildEnemy.drop_item(host, "ticket10", at + Vector2(0, -10))
		var run := get_tree().get_first_node_in_group("run")
		WildEnemy.drop_gem(host, at, int(run.get("xp_next")) if run else 60)
	queue_free()


## Estouro ao quebrar ou abrir: tampa que salta, lascas, anel dourado (chest_burst.gd), faíscas e poeira em lote
## (fx_particles.gd) e um tranco curto na câmera.
func _burst_fx(host: Node, at: Vector2) -> void:
	var fx := Node2D.new()
	fx.set_script(ChestBurst)
	host.add_child(fx)
	fx.global_position = at
	fx.call("setup", kind)
	var tree := get_tree()
	var mid := at - Vector2(0, 14.0 if kind == SMALL else 18.0)
	FxParticles.burst(tree, FxParticles.SPARK, mid, 14 if kind == SMALL else 24, 260.0, -PI * 0.5, PI * 0.9, GOLD, 2.0, 0.5, at.y + 4.0)
	FxParticles.burst(tree, FxParticles.DEBRIS, mid, 10 if kind == SMALL else 6, 200.0, -PI * 0.5, PI * 0.8,
		WOOD_CHIP if kind == SMALL else Color("8e3b2a"), 3.0, 0.7, at.y + 4.0)
	FxParticles.burst(tree, FxParticles.DUST, at, 6, 50.0, -PI * 0.5, PI, Color(0.75, 0.68, 0.55, 0.6), 4.0, 0.6)
	CameraFollow.kick_in(tree, 3.0 if kind == SMALL else 5.0)


func _draw() -> void:
	var full := ChestArt.SMALL_FULL if kind == SMALL else ChestArt.BIG_FULL
	var size := ChestArt.size_of(full)
	# Sombra no pé: elipse achatada.
	draw_set_transform(Vector2(0, -1.0), 0.0, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, size.x * 0.55, Color(0, 0, 0, 0.32))
	# Golpe: amassa a partir do pé e treme de lado, junto com o clarão.
	var k := hit_flash / HIT_TIME
	var jolt := sin(k * 18.0) * 1.5 * k
	draw_set_transform(Vector2(roundf(jolt), 0.0), 0.0, Vector2.ONE + SQUASH * k)
	var box := Rect2(-size.x * 0.5, -size.y, size.x, size.y)
	draw_texture_rect(ChestArt.tex(full), box, false)
	if kind == SMALL:
		if hp < max_hp * 0.67:
			draw_texture_rect(ChestArt.tex(ChestArt.CRACK1), box, false)
		if hp < max_hp * 0.34:
			draw_texture_rect(ChestArt.tex(ChestArt.CRACK2), box, false)
	var p := clampf(open_t / OPEN_TIME, 0.0, 1.0)
	var seam_y := box.position.y + float((ChestArt.SMALL_SEAM if kind == SMALL else ChestArt.BIG_SEAM) + 1) * ChestArt.PX
	if kind == BIG:
		# Luz escapando pela junta enquanto o cadeado cede.
		if p > 0.0:
			draw_rect(Rect2(box.position.x + 4.0, seam_y - 2.0, box.size.x - 8.0, 2.0), Color(1.0, 0.86, 0.4, 0.25 + 0.65 * p))
		var lock := ChestArt.size_of(ChestArt.LOCK)
		var shake := roundf(sin(open_t * 38.0) * 2.0 * p)
		draw_texture_rect(ChestArt.tex(ChestArt.LOCK), Rect2(Vector2(-lock.x * 0.5 + shake, seam_y - lock.y * 0.45), lock), false)
	if _phase < TWINKLE_ON:
		# Brilho: uma estrelinha de 4 pontas que passa pela cinta dourada.
		var g := _phase / TWINKLE_ON
		var at := Vector2(lerpf(-size.x * 0.35, size.x * 0.35, g), box.position.y + 6.0)
		var arm := 4.0 * sin(g * PI)
		var glow := Color(1.0, 0.97, 0.8, 0.9 * sin(g * PI))
		draw_rect(Rect2(at.x - arm, at.y - 1.0, arm * 2.0, 2.0), glow)
		draw_rect(Rect2(at.x - 1.0, at.y - arm, 2.0, arm * 2.0), glow)
	if k > 0.0:
		draw_texture_rect(ChestArt.tex(full, true), box, false, Color(1, 1, 1, 0.85 * k))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if kind != BIG or opened:
		return
	var top := Vector2(0.0, box.position.y - BAR_LIFT)
	if p > 0.0:
		# Barra de abertura: anel escuro e o arco dourado que enche de cima, no sentido do relógio.
		draw_arc(top, BAR_R, 0.0, TAU, 20, Color(0.05, 0.04, 0.08, 0.75), BAR_W + 2.0)
		draw_arc(top, BAR_R, -PI * 0.5, -PI * 0.5 + TAU * p, 20, GOLD, BAR_W)
		draw_arc(top, BAR_R - BAR_W * 0.5, -PI * 0.5, -PI * 0.5 + TAU * p, 20, GOLD_DEEP, 1.0)
	if _near < HINT_R:
		var a := clampf((HINT_R - _near) / HINT_FADE, 0.0, 1.0)
		var at := Vector2(-40.0, top.y - BAR_R - 5.0)
		draw_string_outline(UiStyle.bold, at, HINT_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 80.0, HINT_FONT, 4, Color(0, 0, 0, 0.8 * a))
		draw_string(UiStyle.bold, at, HINT_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 80.0, HINT_FONT, Color(1.0, 0.93, 0.7, a))
