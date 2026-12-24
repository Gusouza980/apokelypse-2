class_name SafariHunt
extends SiteEvent

## Safári, o evento da Zona Safari (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, 6.2; números em
## data/site_themes.json events.safari_hunt). Dura a run toda, fora do calendário comum. A cada `area_s` s outra área fica
## ativa: só nela saem raros (SafariRare), e os tipos dela pesam mais na horda. O jogador tem `balls` Safari Balls [C], a
## isca [Z] e a pedra [X]. Aos `herd.at` s a manada de Tauros cruza o mapa (SafariHerd). O último raro que fugiu é o chefe
## final (Gyms.pick_legend); sem fuga, o Tauros.

const GROUP := "safari_hunt"
const SITE := "safari_zone"
const HUNT_ART := preload("res://assets/maps/safari_hunt.png")
const HUD_SLOT := 48.0
const ARROW_TURNS := 48.0 ## direções da seta de área
const ARROW_COLORS: Array[Color] = [Color("120c0c"), Color("e09a34"), Color("ffe08a")]
const HUD_GAP := 4.0
const HUD_ROOM := Vector2(124, 160) ## beira da tela livre da seta: placa à esquerda e cartão em cima
const HUD_KEYS: Array[String] = ["C", "Z", "X"]
const HUD_EDGE: Array[Color] = [Color("7fae45"), Color("cf4a35"), Color("aa8671")]

var stay_s := 12.0
var rustle_s := 2.0
var walk := 34.0
var hurry_r := 110.0
var hurry_k := 3.0
var flee_s := 1.2
var flee_spd := 300.0
var rock_flee_p := 0.5
var balls := 8
var _balls_max := 8
var _arrow: Array[Rect2] = []
var _arrow_tone := PackedInt32Array()
var _arrow_turn := -999
var rares: Array[SafariRare] = []
var bait: SafariBait
var herd: SafariHerd
var area := -1
var boss_dex := 128
var bait_cd := 0.0
var rock_cd := 0.0
## Checks.
var shown_n := 0
var fled_n := 0
var caught_n := 0
var herds_n := 0

var _area_s := 200.0
var _area_r := 640.0
var _at := PackedVector2Array()
var _names: Array[String] = []
var _pool: Array[PackedInt32Array] = []
var _types: Array[PackedInt32Array] = []
var _weight := 1.8
var _base_w := PackedFloat32Array()
var _every := 16.0
var _max := 2
var _dist := Vector2(150, 300)
var _spawn_t := 12.0
var _bait: Dictionary = {}
var _rock: Dictionary = {}
var _herd: Dictionary = {}
var _herd_at := PackedFloat32Array()
var _stopped := false
var _hud: Control
var _hud_layer: CanvasLayer


## O evento da run toda não traz os números do calendário comum.
func _config() -> Dictionary:
	var c := SiteTheme.current().event_cfg.duplicate()
	for key: String in ["every_lo", "every_hi", "retry", "clear_of_mark", "secs"]:
		c[key] = 0.0
	return c


func _setup(c: Dictionary) -> void:
	add_to_group(GROUP)
	balls = int(c["balls"])
	_balls_max = balls
	_area_s = float(c["area_s"])
	_area_r = float(c["area_r"])
	_weight = float(c["area_weight"])
	var journal: Array = get_node("/root/Journal").get("types")
	for a: Dictionary in c["areas"]:
		_at.append((Vector2(float(a["tile"][0]), float(a["tile"][1])) + Vector2(0.5, 0.5)) * 32.0)
		_names.append(str(a["name"]))
		_pool.append(PackedInt32Array(a["rares"]))
		var ix := PackedInt32Array()
		for t: String in a["types"]:
			ix.append(journal.find(t))
		_types.append(ix)
	boss_dex = int(c["default"])
	Gyms.pick_legend(SITE, boss_dex) # a escolha é da run: a anterior não fica
	_spawn_t = float(c["first"])
	_every = float(c["every"])
	_max = int(c["max"])
	_dist = Vector2(float(c["dist"][0]), float(c["dist"][1]))
	rustle_s = float(c["rustle_s"])
	stay_s = float(c["stay_s"])
	walk = float(c["walk"])
	hurry_r = float(c["hurry_r"])
	hurry_k = float(c["hurry_k"])
	flee_s = float(c["flee_s"])
	flee_spd = float(c["flee_spd"])
	_bait = c["bait"]
	_rock = c["rock"]
	rock_flee_p = float(_rock["flee_p"])
	_herd = c["herd"]
	for t: Variant in _herd["at"]:
		_herd_at.append(float(t))
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "SafariHud"
	_hud_layer.layer = 9
	add_child(_hud_layer)
	_hud = Control.new()
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hud.draw.connect(_draw_hud)
	_hud_layer.add_child(_hud)


func _playing() -> bool:
	return not _stopped and _run != null and str(_run.get("state")) == "playing" \
		and get_tree().get_first_node_in_group("rift_hold") == null


func _physics_process(delta: float) -> void:
	if ticks_boon:
		SiteBoon.tick(delta)
	_hud_layer.visible = _playing()
	if not _playing():
		return
	var player := _player()
	if player == null:
		return
	var t := float(_run.get("time"))
	bait_cd = maxf(0.0, bait_cd - delta)
	rock_cd = maxf(0.0, rock_cd - delta)
	var now := int(t / _area_s) % _at.size()
	if now != area:
		_open_area(now)
	if not _herd_at.is_empty() and t >= _herd_at[0]:
		_herd_at.remove_at(0)
		begin_herd()
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = 1.0
		if rares.size() < _max and player.global_position.distance_squared_to(_at[area]) < _area_r * _area_r and spawn_rare(player.global_position) != null:
			_spawn_t = _every
	_hud.queue_redraw()


func _open_area(k: int) -> void:
	var first := area < 0
	area = k
	_weigh()
	_announce(("Os raros estão na %s" if first else "Os raros foram para a %s") % _names[k], 3.0, "shiny")


## Os tipos da área ativa pesam mais na sacola da horda; os outros voltam ao peso do tema.
func _weigh() -> void:
	var horde := _horde()
	if horde == null or horde.run_cast == null:
		return
	var w := horde.run_cast.species_weight
	if _base_w.is_empty():
		_base_w = w.duplicate()
	for sid in mini(w.size(), horde.species_type_a.size()):
		var hot := _types[area].has(horde.species_type_a[sid]) or _types[area].has(horde.species_type_b[sid])
		w[sid] = _base_w[sid] * (_weight if hot else 1.0)
	horde.run_cast.species_weight = w


func area_center() -> Vector2:
	return _at[area]


func solid(at: Vector2) -> bool:
	var map := get_tree().get_first_node_in_group("clearing_map")
	return map != null and bool(map.call("solid", at))


# ---------------------------------------------------------------- raros

func spawn_rare(from: Vector2, dex := 0) -> SafariRare:
	var cap := AllyCapture.of(get_tree())
	var host := get_tree().get_first_node_in_group("world")
	if cap == null or host == null:
		return null
	var at := free_spot(from, _dist.x, _dist.y, 16.0)
	if is_nan(at.x):
		return null
	if not cap.attempted.is_connected(_on_attempted):
		cap.attempted.connect(_on_attempted)
	var pool := _pool[area]
	var id := dex if dex > 0 else pool[Rng.elite.randi_range(0, pool.size() - 1)]
	var r := SafariRare.new()
	r.name = "Raro%d" % id
	host.add_child(r)
	r.global_position = at
	r.start(self, id, str(Stats.mon_of(id).get("name", "")))
	r.fled.connect(_on_fled)
	rares.append(r)
	return r


## Saiu do capim: agora a Pokébola pode mirar nele.
func on_shown(r: SafariRare) -> void:
	shown_n += 1
	AllyCapture.of(get_tree()).stunned.append(r)
	_announce("%s saiu do capim! Vá com calma" % r.mon_name, 2.4, "good")


func take_ball() -> bool:
	if balls <= 0:
		_announce("Acabaram as Safari Balls", 2.0)
		return false
	balls -= 1
	return true


func _on_attempted(mon: StunnedMon, success: bool) -> void:
	var r := mon as SafariRare
	if r == null:
		return
	rares.erase(r)
	if success:
		caught_n += 1
	else:
		_escaped(r) # soltou-se da bola e some no capim


func _on_fled(r: SafariRare) -> void:
	rares.erase(r)
	var cap := AllyCapture.of(get_tree())
	cap.stunned.erase(r)
	if cap.near == r:
		cap.near = null
	_escaped(r)
	_announce("%s fugiu..." % r.mon_name, 2.2)


func _escaped(r: SafariRare) -> void:
	fled_n += 1
	if Gyms.pick_legend(SITE, r.dex):
		boss_dex = r.dex


# ---------------------------------------------------------------- isca, pedra e manada

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		if key.keycode == KEY_Z:
			throw_bait()
		elif key.keycode == KEY_X:
			throw_rock()
		return
	var pad := event as InputEventJoypadButton
	if pad != null and pad.pressed:
		if pad.button_index == JOY_BUTTON_LEFT_SHOULDER:
			throw_bait()
		elif pad.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			throw_rock()


## O raro à vista mais perto de `from`, até `reach` px; null se não há.
func _nearest_rare(from: Vector2, reach: float) -> SafariRare:
	var best: SafariRare = null
	var best_d := reach * reach
	for r in rares:
		var d := r.global_position.distance_squared_to(from)
		if r.catchable() and not r.in_capture and d < best_d:
			best_d = d
			best = r
	return best


## Joga a isca aos pés do raro mais perto; sem raro, `ahead` px na direção da mira. Uma isca por vez.
func throw_bait() -> bool:
	var player := _player()
	var host := get_tree().get_first_node_in_group("world")
	if not _playing() or bait_cd > 0.0 or player == null or host == null or bool(player.get("down")):
		return false
	bait_cd = float(_bait["cd"])
	var rare := _nearest_rare(player.global_position, float(_bait["range"]))
	var at := rare.global_position + Vector2(0, 6) if rare != null \
		else player.global_position + Vector2.from_angle(float(player.get("aim"))) * float(_bait["ahead"])
	if is_instance_valid(bait):
		bait.queue_free()
	bait = SafariBait.new()
	host.add_child(bait)
	bait.global_position = at
	bait.start(float(_bait["life"]), _horde(), float(_bait["horde_r"]))
	if rare != null:
		bait.eater = rare
		bait.eat_s = float(_bait["eat_s"])
		rare.eat(float(_bait["eat_s"]), float(_bait["bonus"]))
	Sfx.at(Sfx.BALL, at)
	return true


func throw_rock() -> bool:
	var player := _player()
	if not _playing() or rock_cd > 0.0 or player == null or bool(player.get("down")):
		return false
	var rare := _nearest_rare(player.global_position, float(_rock["range"]))
	if rare == null:
		return false
	rock_cd = float(_rock["cd"])
	rare.daze(float(_rock["stun_s"]), float(_rock["bonus"]))
	Sfx.at(Sfx.BREAK, rare.global_position)
	return true


## Para onde a manada aponta enquanto avisa: a isca no chão ou o jogador.
func herd_target() -> Vector2:
	if is_instance_valid(bait):
		return bait.global_position
	var player := _player()
	return player.global_position if player != null else Vector2.ZERO


func begin_herd() -> SafariHerd:
	var host := get_tree().get_first_node_in_group("world")
	var player := _player()
	var horde := _horde()
	if host == null or player == null:
		return null
	var hp_k := horde.run_cast.hp_mul(float(_run.get("time"))) if horde != null and horde.run_cast != null else 1.0
	get_tree().call_group(SafariHerd.GROUP, "queue_free") # uma manada por vez
	herd = SafariHerd.new()
	herd.name = "SafariHerd"
	host.add_child(herd)
	herd.start(self, _herd, player.global_position, Rng.elite.randf() * TAU, float(RunConfig.boss_dmg_mul()) * float(RunConfig.threat), hp_k)
	herds_n += 1
	_announce("O chão treme! Estouro da manada", float(_herd["warn"]), "boss")
	Sfx.ui(Sfx.SHAKE)
	return herd


## O final começou (GymBattle): raros, isca e manada saem; a contagem e o chefe escolhido ficam.
func stop() -> void:
	if _stopped:
		return
	_stopped = true
	_hud_layer.visible = false
	var cap := AllyCapture.of(get_tree())
	for r in rares:
		if cap != null:
			cap.stunned.erase(r)
			if cap.near == r:
				cap.near = null
		r.queue_free()
	rares.clear()
	if is_instance_valid(bait):
		bait.queue_free()
	get_tree().call_group(SafariHerd.GROUP, "queue_free")


# ---------------------------------------------------------------- placar

## Três vagas numa placa à esquerda (Safari Ball, isca, pedra), no traço da HUD: ícone, tecla e o que resta. A vaga em recarga
## escurece de cima para baixo e mostra os segundos.
func _draw_hud() -> void:
	var player := _player()
	if player == null or area < 0:
		return
	var inset := HudKit.PX * 3.0 + 4.0
	var plate := Rect2(10.0, roundf(_hud.size.y * 0.5) - 82.0, HUD_SLOT + inset * 2.0, HUD_SLOT * 3.0 + HUD_GAP * 2.0 + inset * 2.0)
	HudKit.plate(_hud, plate)
	for k in 3:
		var r := Rect2(plate.position + Vector2(inset, inset + k * (HUD_SLOT + HUD_GAP)), Vector2(HUD_SLOT, HUD_SLOT))
		var cd := 0.0 if k == 0 else (bait_cd if k == 1 else rock_cd)
		var full := 1.0 if k == 0 else float((_bait if k == 1 else _rock)["cd"])
		var spent := balls <= 0 if k == 0 else cd > 0.0
		HudKit.well(_hud, r, HudKit.WELL, HUD_EDGE[k] if not spent else HudKit.INK)
		_hud.draw_texture_rect_region(HUNT_ART, Rect2(r.position + Vector2(8, 6), Vector2(32, 32)), Rect2(128 + k * 16, 0, 16, 16), Color.WHITE if not spent else Color(0.45, 0.42, 0.45))
		if cd > 0.0:
			var h := ceilf((HUD_SLOT - 4.0) * cd / full / HudKit.PX) * HudKit.PX
			_hud.draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(HUD_SLOT - 4.0, h)), Color(0.03, 0.02, 0.03, 0.62))
			HudKit.text(_hud, UiStyle.bold, r.position + Vector2(HUD_SLOT * 0.5, 31), str(ceili(cd)), 20, Color("ffe9b0"), 1, 6)
		HudKit.keycap(_hud, Vector2(plate.end.x - 6.0, r.position.y + 14.0), HUD_KEYS[k])
	# As bolas que restam: número grande e uma conta por bola na beira de baixo da vaga.
	var slot := plate.position + Vector2(inset, inset)
	HudKit.text(_hud, UiStyle.bold, slot + Vector2(HUD_SLOT - 4.0, 18), str(balls), 16, Color("fff3cf") if balls > 2 else HudKit.HP_LOW, 2, 6)
	for i in _balls_max:
		_hud.draw_rect(Rect2(slot + Vector2(4.0 + i * 5.0, HUD_SLOT - 8.0), Vector2(4, 4)), Color("a8d05a") if i < balls else Color("33291f"))
	_draw_area_arrow(player)


## Ponta da seta na grade de 2 px, em tiras por linha: contorno, corpo e fio claro. Só é refeita quando a direção muda de passo.
func _raster_arrow(dir: Vector2) -> void:
	_arrow.clear()
	_arrow_tone.clear()
	for tone in 3:
		var edge: float = [1.4, 0.0, -2.6][tone]
		for y in range(-24, 25):
			var from := 99
			var to := -99
			for x in range(-24, 25):
				var u := Vector2(x, y).dot(dir)
				var v := absf(Vector2(x, y).dot(dir.orthogonal()))
				if u > 12.0 - edge and u < 21.0 + edge and v < (21.0 - u) * 1.1 + edge * 1.3:
					from = mini(from, x)
					to = maxi(to, x)
			if to >= from:
				_arrow.append(Rect2(from * 2.0, y * 2.0, (to - from + 1) * 2.0, 2.0))
				_arrow_tone.append(tone)


## Fora da área ativa: a Safari Ball num medalhão na borda da tela, com a ponta virada para a área e a distância.
func _draw_area_arrow(player: Node2D) -> void:
	var to := _at[area] - player.global_position
	if to.length_squared() < _area_r * _area_r:
		return
	var room := Rect2(HUD_ROOM.x, HUD_ROOM.y, _hud.size.x - HUD_ROOM.x - 60.0, _hud.size.y - HUD_ROOM.y - 130.0)
	var mid := room.get_center()
	var dir := to.normalized()
	var k := minf(room.size.x * 0.5 / maxf(absf(dir.x), 0.001), room.size.y * 0.5 / maxf(absf(dir.y), 0.001))
	var at := ((mid + dir * k) / 2.0).round() * 2.0
	var nudge := 2.0 if fmod(float(_run.get("time")), 0.7) < 0.35 else 0.0
	var turn := roundi(dir.angle() / TAU * ARROW_TURNS)
	if turn != _arrow_turn:
		_arrow_turn = turn
		_raster_arrow(Vector2.from_angle(turn * TAU / ARROW_TURNS))
	var step := (dir * nudge * 1.5 / 2.0).round() * 2.0
	for i in _arrow.size():
		var r := _arrow[i]
		_hud.draw_rect(Rect2(r.position + at + step, r.size), ARROW_COLORS[_arrow_tone[i]])
	HudKit.plate(_hud, Rect2(at - Vector2(20, 20), Vector2(40, 40)), HudKit.PANEL, false)
	_hud.draw_texture_rect_region(HUNT_ART, Rect2(at - Vector2(16, 16), Vector2(32, 32)), Rect2(128, 0, 16, 16))
	HudKit.text(_hud, UiStyle.bold, at + Vector2(0, 36), "%d m" % roundi(to.length() / 32.0), 10, Color("ffe9b0"), 1, 4)
