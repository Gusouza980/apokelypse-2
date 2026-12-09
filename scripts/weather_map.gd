class_name WeatherMap
extends Node

## Clima no mapa (plano 2026-12-08-clima-no-mapa). Filho do ClearingMap. Guarda quanto o clima já marcou o mapa e
## manda isso, como uniformes, para os materiais do cenário (chão, árvores e decoração) e da horda:
## - neve acumulada (chão e copas embranquecem aos poucos), vegetação seca pelo sol (grama e folhas amarelam),
##   areia assentada (véu ocre, montinhos e grãos) e chão molhado da chuva (escurece e brilha);
## - névoa: os inimigos comuns da horda esmaecem longe do jogador (horde_sheet.gdshader), sem tocar em chefes, elites
##   (são nós) nem na HUD.
## Cada marca anda para o alvo (Weather.lvl do clima dela, ou 0) em `*_in` / `*_out` s de data/weather.json "map",
## então acumula e seca devagar e some quando o clima passa. Só visual: lê Weather, não muda o jogo.
## Custo: um punhado de contas por quadro; uniformes só quando o valor muda (≥ STEP) e nada sem clima nem marca.

const GROUP := "weather_map"
const STEP := 1.0 / 512.0 ## mudança mínima para reenviar a marca aos materiais
const U_LOOK := &"wx_look"
const U_FOG := &"wx_fog"
const U_FOG_R := &"wx_fog_r"

## Próxima atualização salta direto para o alvo (cena de estresse e capturas com o clima já no máximo).
static var snap_next := false
## Névoa atual (0..1), centro (o jogador) e raio (px de mundo) além do qual o inimigo comum some: HordeRender usa para
## esconder barras de vida e marcadores dos que estão no escuro.
static var fog := 0.0
static var fog_center := Vector2.ZERO
static var fog_far := 0.0

## Marcas atuais (0..1): neve, seca, areia, molhado.
var look := Vector4.ZERO
var _sent := Vector4(-1.0, -1.0, -1.0, -1.0)
var _fog_sent := -1.0
var _cfg: Dictionary = {}
var _rate_in := Vector4.ONE
var _rate_out := Vector4.ONE
var _fog_in := 1.0
var _fog_out := 1.0
var _near := 210.0
var _far := 380.0
var _min_a := 0.1
var _map: Node
var _player: Node2D
var _horde_mats: Array[ShaderMaterial] = []
var _scene_mats: Array[ShaderMaterial] = []


func _init() -> void:
	name = "WeatherMap"


func _ready() -> void:
	add_to_group(GROUP)
	process_mode = Node.PROCESS_MODE_PAUSABLE
	Weather.ensure()
	fog = 0.0
	_cfg = Weather.cfg.get("map", {})
	_rate_in = Vector4(1.0 / _cf("snow_in", 24.0), 1.0 / _cf("dry_in", 30.0), 1.0 / _cf("sand_in", 18.0), 1.0 / _cf("wet_in", 10.0))
	_rate_out = Vector4(1.0 / _cf("snow_out", 14.0), 1.0 / _cf("dry_out", 18.0), 1.0 / _cf("sand_out", 12.0), 1.0 / _cf("wet_out", 16.0))
	_fog_in = 1.0 / _cf("fog_in", 4.0)
	_fog_out = 1.0 / _cf("fog_out", 3.0)
	_near = _cf("fog_near", 210.0)
	_far = _cf("fog_far", 380.0)
	_min_a = _cf("fog_min", 0.1)
	_map = get_parent()


func _cf(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


## Materiais que recebem a marca do clima: os do cenário (chão, árvores, decoração) e os da horda (névoa).
func add_scene_material(mat: ShaderMaterial) -> void:
	if mat != null and not _scene_mats.has(mat):
		_scene_mats.append(mat)
		_sent = Vector4(-1.0, -1.0, -1.0, -1.0)


func add_horde_material(mat: ShaderMaterial) -> void:
	if mat != null and not _horde_mats.has(mat):
		_horde_mats.append(mat)
		mat.set_shader_parameter(U_FOG_R, Vector3(_near, _far, _min_a))
		_fog_sent = -1.0


func _process(delta: float) -> void:
	step(delta)


## Alvo de cada marca agora: a intensidade do clima dela (Weather.lvl) ou 0.
func target() -> Vector4:
	var l := Weather.lvl
	match Weather.kind:
		"snow":
			return Vector4(l, 0.0, 0.0, 0.0)
		"sun":
			return Vector4(0.0, l, 0.0, 0.0)
		"sand":
			return Vector4(0.0, 0.0, l, 0.0)
		"rain":
			return Vector4(0.0, 0.0, 0.0, l)
	return Vector4.ZERO


## Avança as marcas `delta` s e manda o que mudou (separado de _process para os checks).
func step(delta: float) -> void:
	var goal := target()
	var fog_goal := Weather.lvl if Weather.kind == "fog" else 0.0
	if goal == Vector4.ZERO and look == Vector4.ZERO and fog_goal == 0.0 and fog == 0.0 and _fog_sent == 0.0 and _sent == Vector4.ZERO:
		return # sem clima e sem marca: nada a fazer
	if snap_next:
		snap_next = false
		look = goal
		fog = fog_goal
	else:
		for i in 4:
			var g: float = goal[i]
			var v: float = look[i]
			look[i] = minf(g, v + delta * _rate_in[i]) if g > v else maxf(g, v - delta * _rate_out[i])
		fog = minf(fog_goal, fog + delta * _fog_in) if fog_goal > fog else maxf(fog_goal, fog - delta * _fog_out)
	var diff := (look - _sent).abs()
	if diff.x >= STEP or diff.y >= STEP or diff.z >= STEP or diff.w >= STEP or (look == goal and look != _sent):
		_sent = look
		for m in _scene_mats:
			m.set_shader_parameter(U_LOOK, look)
	if fog > 0.0 or _fog_sent != 0.0:
		if _player == null or not is_instance_valid(_player):
			_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player != null:
			fog_center = _player.global_position
		fog_far = _far
		_fog_sent = fog
		var u := Vector3(fog_center.x, fog_center.y, fog)
		for m in _horde_mats:
			m.set_shader_parameter(U_FOG, u)


## true se o inimigo comum em `p` está escondido pela névoa (fora do raio de visão, névoa forte): HordeRender pula a
## barra de vida e o marcador dele.
static func fogged(p: Vector2) -> bool:
	return fog > 0.5 and p.distance_squared_to(fog_center) > fog_far * fog_far
