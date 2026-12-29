class_name PmdSprite
extends Sprite2D

## Folha SpriteCollab do Charmander (dex 4).
## Colunas = quadros, linhas = 8 direções, pés no (ax, ay).
## Escala 2: 1 px de arte = 2 px de mundo, igual a G.Sprites.PX.

const ART := 2.0
const SHEETS := {
	"Idle": {"w": 32, "h": 40, "n": 4, "r": 8, "d": [12, 8, 8, 8], "ax": 15.5, "ay": 23.5},
	"Walk": {"w": 32, "h": 32, "n": 4, "r": 8, "d": [6, 8, 6, 8], "ax": 15.5, "ay": 19.5},
	"Shoot": {"w": 32, "h": 40, "n": 10, "r": 8, "d": [2, 2, 2, 2, 2, 2, 2, 2, 2, 2], "ax": 16.5, "ay": 23.5},
	"Charge": {"w": 32, "h": 40, "n": 10, "r": 8, "d": [2, 2, 2, 2, 2, 2, 2, 2, 2, 2], "ax": 16.5, "ay": 23.5},
}

var _relief_mat: ShaderMaterial
var facing := 0
var dex := 4
## Folha brilhante (plano 2026-12-08-shinies): trocar de versão descarta as texturas já carregadas. Espécie sem folha brilhante usa a normal.
var shiny := false:
	set(value):
		if value == shiny:
			return
		shiny = value
		_textures.clear()
		var had := _skin_book.is_empty()
		_skin_geometry()
		if _cur != "":
			if had != _skin_book.is_empty():
				_start(_cur if _book().has(_cur) else "Idle", false)
			else:
				texture = _texture_for(_cur)
## Skin (plano 2026-12-12-skins-e-shinies-do-web, F2): só o Pokémon do jogador a usa. Folhas em assets/pokemon/<dex>/<id>/
## (Skins.sheet_path), carregadas sob demanda; sem a skin nesta forma, a folha comum. Trocar descarta as texturas já carregadas.
var skin := "":
	set(value):
		if value == skin:
			return
		skin = value
		_textures.clear()
		_skin_geometry()
		if _cur != "":
			_start(_cur if _book().has(_cur) else "Idle", false)
var _skin_book: Dictionary = {} ## geometria própria da skin nesta forma (Giratina Halloween); vazio = a da forma
var _skin_mul := 1.0 ## escala visual da folha da skin (Skins.visual_scale), por cima de art_mul
var _extra: Dictionary = {}
## Forma mega (mega_sprites.gd): `dex` passa a ser o da pedra e as folhas vêm de mega/. `art_mul` é a escala visual extra da forma.
var mega := false
var art_mul := 1.0

var _base := "Idle"
var _cur := ""
var _frame := 0
var _time := 0.0
var _speed := 1.0
var _once := false
var _done := false
var _held := false
var look_lock := -1 ## só visual: direção da folha no lugar de `facing` (a investida que olha para onde voa); −1 = solta
var _textures := {}
## Pose do corpo (plano golpes-eletrico-normal, T3b): deslocamento em px e achatamento em volta
## dos pés, somados ao quadro da folha.
var _pose_offset := Vector2.ZERO
var _pose_scale := Vector2.ONE
var _anchor := Vector2.ZERO
## Inclinação de cinemática (set_tilt): ângulo e pivô em px a partir dos pés.
var _tilt := 0.0
var _tilt_pivot := Vector2.ZERO


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	centered = false
	loop("Idle", 1.0)


func use_relief(player := false, shadow: CanvasItem = null) -> void:
	var map := get_tree().get_first_node_in_group("clearing_map")
	if map == null or not map.has_method("relief_texture"):
		return
	var field := map.call("relief_texture") as Texture2D
	if field == null:
		return
	_relief_mat = ShaderMaterial.new()
	_relief_mat.shader = preload("res://shaders/relief_actor.gdshader")
	_relief_mat.set_shader_parameter("field", field)
	if shadow != null:
		shadow.material = _relief_mat.duplicate()
	_relief_mat.set_shader_parameter("behind", 0.40 if player else 0.0)
	_relief_mat.set_shader_parameter("rim", player and SiteTheme.current().site in [PlantLayout.SITE, CeladonLayout.SITE, FuchsiaLayout.SITE, SafariLayout.SITE, SeafoamLayout.SITE, VictoryLayout.SITE, SproutLayout.SITE, VioletLayout.SITE, AlphLayout.SITE, GoldenrodLayout.SITE, AzaleaLayout.SITE, EcruteakLayout.SITE, CianwoodLayout.SITE, BurnedLayout.SITE, MahoganyLayout.SITE, OlivineLayout.SITE, RageLayout.SITE, WhirlLayout.SITE, BlackthornLayout.SITE, BellLayout.SITE, SilverLayout.SITE])
	_relief_mat.set_shader_parameter("meadow", SiteTheme.current().site in [SafariLayout.SITE, CeladonLayout.SITE, FuchsiaLayout.SITE])
	material = _relief_mat
	_place()


func set_hover_depth(hover: bool) -> void:
	if _relief_mat != null:
		_relief_mat.set_shader_parameter("above", hover)


func use_mon(species: int, idle: Dictionary, walk: Dictionary) -> void:
	use_line(species, {"Idle": idle, "Walk": walk})


func use_line(species: int, book: Dictionary) -> void:
	dex = species
	_extra = book
	_textures.clear()
	_skin_geometry()
	_cur = ""
	_once = false
	loop("Idle", 1.0)


## Folhas próprias, fora de assets/pokemon (os recrutas da Equipe Rocket, plano kanto K6): `book` = anim -> quadros (o
## mesmo formato de data/sprites_meta.json) e `paths` = anim -> caminho da folha. Começa em Idle.
func use_sheets(book: Dictionary, paths: Dictionary) -> void:
	dex = -1
	_extra = book
	_textures.clear()
	for anim: Variant in paths.keys():
		_textures[anim] = load(str(paths[anim])) as Texture2D
	_cur = ""
	_once = false
	loop("Idle", 1.0)


## Troca para a forma mega de `stone_dex`: folhas, quadros e escala; começa em Idle.
func use_mega(stone_dex: int) -> void:
	mega = true
	art_mul = MegaSprites.visual_scale(stone_dex)
	use_line(stone_dex, MegaSprites.book(stone_dex))
	_place()


func _book() -> Dictionary:
	if not mega and not _skin_book.is_empty():
		return _skin_book
	return SHEETS if dex == 4 and not mega else _extra


## Geometria e escala da skin na forma atual (Skins.book e Skins.visual_scale; a mega tem as suas).
func _skin_geometry() -> void:
	_skin_book = {}
	_skin_mul = 1.0
	if mega or skin == "":
		return
	var eff := Skins.effective(skin, shiny)
	if eff != "":
		_skin_book = Skins.book(dex, eff)
		_skin_mul = Skins.visual_scale(dex, eff)
	_place()


## Prende o sprite num quadro (as asas caídas do Moltres Exposto) até `release_frame`.
func hold_frame(anim: String, frame: int) -> void:
	_start(anim, false)
	_frame = frame
	_apply_frame()
	_held = true


func release_frame() -> void:
	if _held:
		_held = false
		_start(_base, false)


func loop(anim: String, spd: float = 1.0) -> void:
	_base = anim
	if _held:
		return
	if not _once and _cur != anim:
		_start(anim, false)
	if not _once:
		_speed = spd


func play(anim: String, spd: float) -> void:
	if _held:
		return
	_start(anim, true)
	_speed = spd


func is_busy() -> bool:
	return _once and not _done


func progress() -> float:
	if not _book().has(_cur):
		return 1.0
	var durs: Array = _book()[_cur].d
	var total := 0.0
	var before := 0.0
	for i in durs.size():
		var dur := float(durs[i])
		total += dur
		if i < _frame:
			before += dur
	if total <= 0.0:
		return 1.0
	return (before + _time) / total


func anim_length(anim: String) -> float:
	var meta: Dictionary = _book()[anim] if _book().has(anim) else _book()["Idle"]
	var total := 0.0
	for dur in meta.d:
		total += float(dur)
	return total / 60.0


func advance(delta: float) -> void:
	if _cur == "" or not _book().has(_cur) or _done or _held:
		return
	var meta: Dictionary = _book()[_cur]
	var durs: Array = meta.d
	if durs.is_empty() or float(durs[_frame]) <= 0.0:
		return
	_time += delta * 60.0 * _speed
	var guard := 0
	while _time >= float(durs[_frame]) and guard < 64:
		guard += 1
		_time -= float(durs[_frame])
		_frame += 1
		if _frame >= int(meta.n):
			if _once:
				_start(_base, false)
				_speed = 1.0
				return
			_frame = 0
		if _frame >= durs.size() or float(durs[_frame]) <= 0.0:
			_time = 0.0
			return
	_apply_frame()


static func dir_from_angle(angle: float) -> int:
	# js/core/sprites.js dirFromAngle: 0 baixo … 2 direita … 4 cima … 6 esquerda.
	var n := int(round((PI * 0.5 - angle) / (PI * 0.25)))
	return posmod(n, 8)


func _start(anim: String, once: bool) -> void:
	_cur = anim if _book().has(anim) else "Idle"
	_frame = 0
	_time = 0.0
	_once = once
	_done = false
	texture = _texture_for(_cur)
	_apply_frame()


func _texture_for(anim: String) -> Texture2D:
	if _textures.has(anim):
		return _textures[anim]
	var path := ""
	if skin != "":
		path = Skins.sheet_path(dex, skin, anim, shiny, mega)
	else:
		path = MegaSprites.sheet_path(dex, anim, shiny) if mega else PokemonSprites.sheet_path(dex, anim, shiny)
	var tex := load(path) as Texture2D
	if tex == null:
		push_error("Folha ausente: %s" % path)
	_textures[anim] = tex
	return tex


func _apply_frame() -> void:
	if texture == null or not _book().has(_cur):
		return
	var meta: Dictionary = _book()[_cur]
	var w := int(meta.w)
	var h := int(meta.h)
	var row := mini(facing if look_lock < 0 else look_lock, int(meta.r) - 1)
	var col := mini(_frame, int(meta.n) - 1)
	region_enabled = true
	region_rect = Rect2(col * w, row * h, w, h)
	centered = false
	_anchor = Vector2(float(meta.ax), float(meta.ay))
	_place()


## Avanço, pulo e achatamento do golpe; (0, 0) e (1, 1) voltam ao normal.
func set_pose(offset_px: Vector2, squash: Vector2) -> void:
	if offset_px == _pose_offset and squash == _pose_scale:
		return
	_pose_offset = offset_px
	_pose_scale = squash
	_place()


## Folha da espécie atual (quadros, durações, âncora), para quem precisa desenhar o mesmo Pokémon
## (a cópia do parceiro na entrada do Mew, docs/plans/2026-12-04-mew-jogo-da-imitacao.md).
func sheet_book() -> Dictionary:
	return _book()


## Inclina o corpo `angle` rad em volta de `pivot` (px a partir dos pés): a cabeça tomba para o
## lado. 0 volta ao normal. Usado só nas cinemáticas.
func set_tilt(angle: float, pivot: Vector2) -> void:
	if angle == _tilt and pivot == _tilt_pivot:
		return
	_tilt = angle
	_tilt_pivot = pivot
	_place()


func _place() -> void:
	var art := ART * art_mul * _skin_mul
	scale = Vector2(art, art) * _pose_scale
	# O canto do quadro, escalado, deixa o pixel (ax, ay) na origem (os pés).
	var at := -_anchor * art * _pose_scale + _pose_offset
	if _tilt != 0.0:
		at = _tilt_pivot + (at - _tilt_pivot).rotated(_tilt)
	rotation = _tilt
	position = at
	if _relief_mat != null:
		_relief_mat.set_shader_parameter("pivot", transform.affine_inverse().origin)
