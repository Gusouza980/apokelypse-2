class_name StunnedMon
extends Node2D

## Pokémon selvagem atordoado que dá para capturar (plano companheiros-captura, T3; web: run-allies.js tryStun).
## Peça única (poucos de cada vez, CLAUDE.md 1.1): fica parado no lugar em que caiu por `stun_timeout` s e depois se
## recupera. O visual (estrelas, seta, anel do tempo, aviso "C") é de `stunned_mon_view.gd`; aqui mora só o estado.

signal recovered(mon: StunnedMon)

var dex := 0
var mon_name := ""
var radius := 12.0
## Tempo que resta para ele se recuperar (s) e o total.
var left := 55.0
var total := 55.0
## O jogador está perto o bastante para jogar a Pokébola (o AllyCapture atualiza).
var near := false
## Somado à chance de captura deste (Zona Safari: isca e pedra).
var bonus := 0.0
## A cena da Pokébola está com ele agora: some da tela enquanto isso.
var in_capture := false
var _sprite: PmdSprite
var _view: Node2D


func setup(species: int, display_name: String, secs: float) -> void:
	dex = species
	mon_name = display_name
	left = secs
	total = secs
	var shadow := Polygon2D.new()
	shadow.z_index = -1
	shadow.color = Color(0, 0, 0, 0.34)
	shadow.polygon = PackedVector2Array([Vector2(-16, 0), Vector2(-8, -5.8), Vector2(0, -6.7), Vector2(8, -5.8), Vector2(16, 0), Vector2(8, 5.8), Vector2(0, 6.7), Vector2(-8, 5.8)])
	add_child(shadow)
	_sprite = PmdSprite.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	if dex != 4 and meta is Dictionary and (meta as Dictionary).has(str(dex)):
		_sprite.use_line(dex, (meta as Dictionary)[str(dex)])
	_sprite.facing = 0
	_view = _new_view()
	_view.name = "View"
	add_child(_view)
	_view.call("bind", self)


func _new_view() -> Node2D:
	return (load("res://scripts/stunned_mon_view.gd") as GDScript).new()


## Tempo restante em fração (1 = acabou de cair).
func fraction() -> float:
	return clampf(left / maxf(total, 0.001), 0.0, 1.0)


func _physics_process(delta: float) -> void:
	if in_capture:
		return
	left -= delta
	_sprite.advance(delta)
	if left <= 0.0:
		recovered.emit(self)


## O sprite some durante a cena da Pokébola (ela mostra o Pokémon por conta própria).
func set_hidden_for_capture(on: bool) -> void:
	in_capture = on
	visible = not on


## Gasta o que a tentativa custa; false impede a Pokébola (o raro da Zona Safari usa as Safari Balls da run).
func spend_ball() -> bool:
	return true
