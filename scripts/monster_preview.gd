extends Node2D

## Cena de teste dos atlas de monstros autorais (tools/build_monster_atlas.py), no cenário da run e ao
## lado de um Charmander (referência de tamanho). Começa em modo demonstração: cada animação toca por
## DEMO_SECS, na ordem DEMO_ORDER, e repete (ataque e dano reiniciam; a queda fica caída até o fim); a
## cada volta da lista a vista troca (frente, lado, costas...). Vistas: frente (andando para baixo), costas
## (andando para cima) e lado (andando para os lados; o atlas olha para a direita e a esquerda espelha).
## Setas assumem o controle (andar/parar); 1-5 forçam idle/walk/attack/hurt/faint; Espaço ataca, H machuca,
## F desmaia, R levanta; V troca a vista; T alterna entre a versão nova e a antiga dos atlas; N troca de monstro; D volta à demonstração; +/- mudam o zoom.

const PmdSprite := preload("res://scripts/pmd_sprite.gd")
const ClearingMap := preload("res://scripts/clearing_map.gd")
const MONSTERS_DIR := "res://assets/monsters"
## Monstros testáveis (N alterna): pastas de cada vista, da versão atual para as antigas (T alterna).
## Vista sem versão antiga repete a pasta.
const MONSTERS := {
	"Borrifo": {"front": ["front"], "side": ["side"], "back": ["back"]},
	"Onixara": {"front": ["front"], "side": ["side"], "back": ["back"]},
	"Lumepega": {"front": ["front_v2", "front"], "side": ["side_v2", "side"], "back": ["back"]},
}
const VIEWS: Array[String] = ["front", "side", "back"]
const SPEED := 60.0
const DEMO_SECS := 6.0
const DEMO_ORDER: Array[String] = ["idle", "walk", "attack", "hurt", "faint"]
const WALK_RANGE := 90.0 ## na demonstração do andar: vai e volta (seno) por esta distância, para cima e para baixo
const REPLAY_PAUSE := 400.0 ## ms de pausa entre repetições do ataque e do dano na demonstração
const GAME_VIEW_W := 1130.0 ## largura de mundo visível no jogo (camera_follow.gd)
const START := Vector2(40, -60)
const CHARMANDER_AT := Vector2(-40, -60)

var _tex: Dictionary = {} ## vista -> Texture2D
var _meta: Dictionary = {} ## vista -> Dictionary do JSON
var _view := "front"
var _flip := false
var _monster := "Borrifo"
var _variant := 0
var _actor: Node2D
var _sprite: Sprite2D
var _ref: PmdSprite
var _label: Label
var _cam: Camera2D
var _anim := "idle"
var _frame := 0
var _clock := 0.0 ## ms no quadro atual
var _locked := false ## ataque, dano e queda manuais tocam uma vez e travam o movimento até acabar
var _demo := true
var _demo_index := 0
var _demo_t := 0.0
var _pause := 0.0


func _ready() -> void:
	for view in VIEWS:
		_load_view(view)
	y_sort_enabled = true
	var grade := CanvasModulate.new() # o mesmo tom da clareira (slice_clearing.tscn)
	grade.color = Color(0.98, 0.94, 0.88)
	add_child(grade)
	var map := Node2D.new()
	map.z_index = -1
	map.set_script(ClearingMap)
	add_child(map)
	var ref_at := Node2D.new()
	ref_at.position = CHARMANDER_AT
	add_child(ref_at)
	_ref = PmdSprite.new()
	ref_at.add_child(_ref)
	_actor = Node2D.new()
	_actor.position = START
	add_child(_actor)
	_sprite = Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.region_enabled = true
	_sprite.centered = false
	_actor.add_child(_sprite)
	_cam = Camera2D.new()
	var zoom := get_viewport().get_visible_rect().size.x / GAME_VIEW_W
	_cam.zoom = Vector2(zoom, zoom)
	add_child(_cam)
	_cam.make_current()
	var ui := CanvasLayer.new()
	add_child(ui)
	_label = Label.new()
	_label.position = Vector2(12, 8)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	ui.add_child(_label)
	play(DEMO_ORDER[0])


func _dir(view: String) -> String:
	var dirs: Array = (MONSTERS[_monster] as Dictionary)[view]
	return str(dirs[_variant % dirs.size()])


func _load_view(view: String) -> void:
	var base := "%s/%s/%s/%s_atlas" % [MONSTERS_DIR, _monster, _dir(view), view]
	_tex[view] = load(base + ".png") as Texture2D
	_meta[view] = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))


func play(anim: String) -> void:
	_sprite.texture = _tex[_view]
	_sprite.flip_h = _flip
	_anim = anim
	_frame = 0
	_clock = 0.0
	_pause = 0.0
	_apply()


func _apply() -> void:
	var meta: Dictionary = _meta[_view]
	var cell := int(meta["cell"])
	var info: Dictionary = meta["anims"][_anim]
	_sprite.region_rect = Rect2(_frame * cell, int(info["row"]) * cell, cell, cell)
	var anchor: Array = meta["anchor"]
	_sprite.offset = -Vector2(float(anchor[0]), float(anchor[1]))
	_label.text = "%s %s / %s%s  quadro %d/%d  %s" % [_monster, _dir(_view), _anim, " (espelhado)" if _flip else "", _frame + 1, int(info["frames"]), "(demonstração)" if _demo else "(manual)"]


func _process(delta: float) -> void:
	_ref.advance(delta)
	# Só o teclado: o ui_* também lê o analógico do controle, que com folga tira a demonstração do automático.
	var dir := Vector2(float(Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_UP))).normalized()
	if dir != Vector2.ZERO and not _locked:
		_demo = false
	if _demo:
		_run_demo(delta)
	elif not _locked:
		_actor.position += dir * SPEED * delta
		var want := "walk" if dir != Vector2.ZERO else "idle"
		if dir.x != 0.0:
			_set_view("side", dir.x < 0.0)
		elif dir.y != 0.0:
			_set_view("front" if dir.y > 0.0 else "back", false)
		if want != _anim:
			play(want)
	_tick(delta)
	_cam.position = _actor.position


## Troca de vista sem reiniciar a animação em curso (só a folha e o espelho).
func _set_view(view: String, flip: bool) -> void:
	if view == _view and flip == _flip:
		return
	_view = view
	_flip = flip
	_sprite.texture = _tex[_view]
	_sprite.flip_h = _flip
	_apply()


func _run_demo(delta: float) -> void:
	_demo_t += delta
	if _demo_t >= DEMO_SECS:
		_demo_t = 0.0
		_demo_index = (_demo_index + 1) % DEMO_ORDER.size()
		if _demo_index == 0:
			_view = VIEWS[(VIEWS.find(_view) + 1) % VIEWS.size()]
			_flip = false
		_actor.position = START
		play(DEMO_ORDER[_demo_index])
	if _anim == "walk":
		var wave := WALK_RANGE * sin(TAU * _demo_t / DEMO_SECS)
		if _view == "side":
			_actor.position.x = START.x + wave
			_set_view("side", cos(TAU * _demo_t / DEMO_SECS) < 0.0)
		else:
			_actor.position.y = START.y + wave
			_set_view("front" if cos(TAU * _demo_t / DEMO_SECS) > 0.0 else "back", false)


func _tick(delta: float) -> void:
	if _pause > 0.0:
		_pause -= delta * 1000.0
		if _pause <= 0.0:
			play(_anim)
		return
	_clock += delta * 1000.0
	var info: Dictionary = _meta[_view]["anims"][_anim]
	var ms: Array = info["ms"]
	while _clock >= float(ms[_frame]):
		_clock -= float(ms[_frame])
		if _frame + 1 < int(info["frames"]):
			_frame += 1
		elif bool(info["loop"]):
			_frame = 0
		elif _anim == "faint":
			_clock = 0.0 # fica caído no último quadro até acabar o tempo (demo) ou apertar R
			return
		elif _demo:
			_pause = REPLAY_PAUSE # repete o ataque/dano depois de uma pausa
			return
		else:
			_locked = false
			play("idle")
			return
		_apply()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var names := {KEY_1: "idle", KEY_2: "walk", KEY_3: "attack", KEY_4: "hurt", KEY_5: "faint",
		KEY_SPACE: "attack", KEY_H: "hurt", KEY_F: "faint"}
	if names.has(key.keycode):
		_demo = false
		play(str(names[key.keycode]))
		_locked = _anim in ["attack", "hurt", "faint"]
	elif key.keycode == KEY_T:
		_variant = (_variant + 1) % 2
		for view in VIEWS:
			_load_view(view)
		play(_anim)
	elif key.keycode == KEY_N:
		var monsters := MONSTERS.keys()
		_monster = str(monsters[(monsters.find(_monster) + 1) % monsters.size()])
		_variant = 0
		for view in VIEWS:
			_load_view(view)
		play(_anim)
	elif key.keycode == KEY_V:
		_demo = false
		_set_view(VIEWS[(VIEWS.find(_view) + 1) % VIEWS.size()], false)
	elif key.keycode == KEY_R:
		_demo = false
		_locked = false
		play("idle")
	elif key.keycode == KEY_D:
		_demo = true
		_demo_t = 0.0
		_demo_index = 0
		_view = VIEWS[0]
		_flip = false
		_locked = false
		_actor.position = START
		play(DEMO_ORDER[0])
	elif key.keycode == KEY_EQUAL or key.keycode == KEY_KP_ADD:
		_cam.zoom *= 1.25
	elif key.keycode == KEY_MINUS or key.keycode == KEY_KP_SUBTRACT:
		_cam.zoom /= 1.25
