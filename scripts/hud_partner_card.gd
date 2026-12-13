extends HudPiece

## Cartão do Pokémon (canto superior esquerdo da HUD da run, plano 2026-12-03-hud-da-run): retrato do parceiro
## (quadro de frente da folha Idle) num palco da cor do tipo, nome, tipos em chips, a evolução, o nível num
## selo dourado, a vida numa barra grossa com o número dentro e a experiência numa barra fina.
##
## Vida: verde → amarelo → vermelho (HudKit.hp_color). Ao levar dano, a barra pisca e segura o trecho perdido,
## mais claro, que escoa depois de TRAIL_HOLD s. Com vida baixa (≤ HudKit.HP_LOW_AT), a barra pulsa e o cartão
## ganha um contorno vermelho que respira. Subir de nível faz o selo brilhar; ganhar XP pulsa a barra fina.
## Embaixo do cartão, o chip do Mar das Chamas / Espessura (blaze_mul do jogador) quando está ativo.

const SIZE := Vector2(324, 92)
const PORTRAIT := Rect2(12, 12, 68, 68)
const BADGE := Rect2(250, 12, 62, 28)
const NAME_AT := Vector2(88, 31)
const NAME_MAX_W := 156.0
const TYPES_AT := Vector2(88, 37)
const HP_BAR := Rect2(88, 54, 224, 18)
const XP_BAR := Rect2(88, 76, 224, 8)
const TRAIL_HOLD := 0.35 ## s que o trecho de dano recente espera antes de escoar
const TRAIL_SPEED := 0.8 ## fração da barra por segundo que o trecho escoa
const FLASH_TIME := 0.14 ## piscada da barra ao levar dano
const SHINE_TIME := 0.8 ## brilho do selo ao subir de nível
const PULSE_TIME := 0.25 ## pulso da barra de XP ao ganhar experiência
const LOW_BEAT := 6.0 ## rad/s do pulso de vida baixa

static var _evo_at: Dictionary = {}

var _dex := -1
var _name := ""
var _name_size := 16
var _types := PackedStringArray()
var _type_labels := PackedStringArray()
var _type_colors := PackedColorArray()
var _evo_text := ""
var _evo_level := 0 ## nível em que a espécie evolui (0 = não evolui); o aviso some ao chegar nele
var _portrait: Texture2D
var _portrait_dst := Rect2()
var _stage := Color()

var _hp := -1.0
var _max_hp := -1.0
var _down := false
var _frac := 1.0
var _trail := 1.0
var _hold := 0.0
var _flash := 0.0
var _hp_text := ""
var _low_t := 0.0

var _level := -1
var _level_text := ""
var _level_size := 16
var _shine := 0.0
var _xp := -1.0
var _xp_next := -1
var _xp_frac := 0.0
var _pulse := 0.0

var _blaze_on := false
var _blaze_type := ""
var _blaze_text := ""
var _blaze_color := Color()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = Vector2(10, 10)
	size = SIZE


func tick(delta: float) -> void:
	var p: Node = hud.player
	if p == null:
		return
	var dirty := false
	var dex := int(p.get("species"))
	if dex != _dex:
		_set_species(dex)
		dirty = true
	var hp := float(p.get("hp"))
	var mx := maxf(1.0, float(p.get("max_hp")))
	var down := bool(p.get("down"))
	if hp != _hp or mx != _max_hp or down != _down:
		var frac := clampf(hp / mx, 0.0, 1.0)
		if _hp >= 0.0 and frac < _frac - 0.0001:
			_trail = maxf(_trail, _frac)
			_hold = TRAIL_HOLD
			_flash = FLASH_TIME
		if frac > _trail:
			_trail = frac
		_frac = frac
		_hp = hp
		_max_hp = mx
		_down = down
		_hp_text = "CAIU" if down else "%d/%d" % [ceili(hp), roundi(mx)]
		dirty = true
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
		dirty = true
	if _trail > _frac:
		if _hold > 0.0:
			_hold -= delta
		else:
			_trail = maxf(_frac, _trail - TRAIL_SPEED * delta)
			dirty = true
	if _frac <= HudKit.HP_LOW_AT and not _down:
		_low_t += delta
		dirty = true
	elif _low_t != 0.0:
		_low_t = 0.0
		dirty = true
	var r: Node = hud.run
	if r:
		var level := int(r.get("level"))
		if level != _level:
			if _level >= 0 and level > _level:
				_shine = SHINE_TIME
			_level = level
			_level_text = str(level)
			# Três dígitos cabem no selo em 12 px.
			_level_size = 16 if HudKit.text_width(UiStyle.bold, _level_text, 16) <= BADGE.size.x - 30.0 else 12
			dirty = true
		var xp := float(r.get("xp"))
		var nxt := int(r.get("xp_next"))
		if xp != _xp or nxt != _xp_next:
			if _xp >= 0.0 and xp > _xp:
				_pulse = PULSE_TIME
			_xp = xp
			_xp_next = nxt
			_xp_frac = 0.0 if nxt <= 0 else clampf(xp / float(nxt), 0.0, 1.0)
			dirty = true
	if _shine > 0.0:
		_shine = maxf(0.0, _shine - delta)
		dirty = true
	if _pulse > 0.0:
		_pulse = maxf(0.0, _pulse - delta)
		dirty = true
	var on := p.has_method("blaze_mul") and float(p.call("blaze_mul")) > 1.0
	var pinch := str(p.get("pinch_type"))
	if on != _blaze_on or pinch != _blaze_type:
		_blaze_on = on
		_blaze_type = pinch
		_blaze_text = blaze_text(p)
		_blaze_color = UiIcons.type_color(pinch)
		dirty = true
	if dirty:
		queue_redraw()


## "<Tipo> +35%" enquanto o Mar das Chamas (ou o equivalente do tipo) está ativo; "" fora dele.
func blaze_text(p: Node) -> String:
	if not p.has_method("blaze_mul") or float(p.call("blaze_mul")) <= 1.0:
		return ""
	return "%s +35%%" % MoveText.type_name(str(p.get("pinch_type")))


func _set_species(dex: int) -> void:
	_dex = dex
	var mon := Stats.mon_of(dex)
	_name = str(mon.get("name", "Pokémon")).to_upper()
	_name_size = 16
	while _name_size > 10 and HudKit.text_width(UiStyle.bold, _name, _name_size) > NAME_MAX_W:
		_name_size -= 2
	_types.clear()
	_type_labels.clear()
	_type_colors.clear()
	for t in mon.get("types", []):
		_types.append(str(t))
		_type_labels.append(MoveText.type_name(str(t)).to_upper())
		_type_colors.append(UiIcons.type_color(str(t)))
	_stage = _type_colors[0] if not _type_colors.is_empty() else UiStyle.PANEL_HI
	if _evo_at.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/evo.json"))
		if parsed is Dictionary:
			for key: Variant in (parsed as Dictionary).keys():
				var row: Variant = (parsed as Dictionary)[key]
				if row is Dictionary and (row as Dictionary).has("at"):
					_evo_at[int(str(key))] = int((row as Dictionary)["at"])
	_evo_level = int(_evo_at.get(dex, 0))
	_evo_text = "" if _evo_level <= 0 else "EVOLUI NV %d" % _evo_level
	_load_portrait(dex)


## Quadro 0 da linha de frente da folha Idle, recortado no que tem pixel e ampliado em escala inteira.
func _load_portrait(dex: int) -> void:
	var save := get_node_or_null("/root/SaveGame")
	# A skin é a da run (o jogador a resolve ao começar e ao evoluir; Skins.for_run).
	var p: Node = hud.player if hud != null else null
	var skin := str(p.get("run_skin")) if p != null and p.get("run_skin") != null else ""
	_portrait = HudKit.idle_portrait(dex, save != null and bool(save.call("partner_shiny")), skin)
	if _portrait:
		_portrait_dst = HudKit.portrait_rect(_portrait, PORTRAIT, 12.0, 6.0)


func _draw() -> void:
	HudKit.paint(_paint)


## Uma passada (HudKit.pass_id): formas, contornos ou textos.
func _paint() -> void:
	var card := Rect2(Vector2.ZERO, SIZE)
	HudKit.plate(self, card)
	if _low_t > 0.0 and HudKit.shapes():
		var beat := 0.5 + 0.5 * sin(_low_t * LOW_BEAT)
		draw_rect(card.grow(HudKit.PX), Color(HudKit.HP_LOW, 0.35 + beat * 0.5), false, HudKit.PX)
	_paint_portrait()
	_paint_badge()
	HudKit.text(self, UiStyle.bold, NAME_AT, _name, _name_size, UiStyle.TEXT, 0, 0)
	var x := TYPES_AT.x
	for i in _type_labels.size():
		x += HudKit.chip(self, Vector2(x, TYPES_AT.y), _type_labels[i], 8, _type_colors[i].darkened(0.15), Color.WHITE, 14.0) + 4.0
	if _evo_text != "" and _level < _evo_level:
		HudKit.text(self, UiStyle.bold, Vector2(x + 4.0, TYPES_AT.y + 11.0), _evo_text, 8, UiStyle.MUTED, 0, 0)
	_paint_hp()
	var xp_col := HudKit.XP_FILL.lerp(HudKit.XP_FILL_HI, _pulse / PULSE_TIME)
	HudKit.bar(self, XP_BAR, _xp_frac, _xp_frac, xp_col)
	if _blaze_text != "":
		HudKit.chip(self, Vector2(0, SIZE.y + 6.0), _blaze_text, 10, _blaze_color.darkened(0.2), Color.WHITE, 20.0)
	# O retrato (textura) por último na passada das formas: os retângulos ficam todos numa chamada de desenho.
	if _portrait and HudKit.shapes():
		var tint := Color.WHITE
		if _flash > 0.0:
			tint = Color(1.0, 0.55, 0.5)
		draw_texture_rect(_portrait, _portrait_dst, false, tint)


func _paint_portrait() -> void:
	if not HudKit.shapes():
		return
	HudKit.well(self, PORTRAIT, _stage.darkened(0.72))
	var floor_r := Rect2(PORTRAIT.position.x + HudKit.PX, PORTRAIT.end.y - 16.0, PORTRAIT.size.x - HudKit.PX * 2.0, 14.0)
	draw_rect(floor_r, _stage.darkened(0.5))
	draw_rect(Rect2(floor_r.position, Vector2(floor_r.size.x, HudKit.PX)), _stage.darkened(0.3))
	if _portrait:
		var feet := Rect2(_portrait_dst.position.x + _portrait_dst.size.x * 0.2, _portrait_dst.end.y - 4.0, _portrait_dst.size.x * 0.6, 6.0)
		draw_rect(feet, Color(0, 0, 0, 0.35))


func _paint_badge() -> void:
	var core := BADGE.grow(-HudKit.PX * 2.0)
	if HudKit.shapes():
		draw_rect(BADGE, HudKit.INK)
		draw_rect(BADGE.grow(-HudKit.PX), UiStyle.GOLD.darkened(0.15))
		draw_rect(core, Color("2a1d0c"))
		draw_rect(Rect2(core.position, Vector2(core.size.x, HudKit.PX)), Color("4a3415"))
		if _shine > 0.0:
			var u := _shine / SHINE_TIME
			draw_rect(core, Color(1.0, 0.97, 0.8, u * 0.55))
			draw_rect(BADGE.grow(HudKit.PX * (1.0 + (1.0 - u))), Color(UiStyle.GOLD, u), false, HudKit.PX)
	HudKit.text(self, UiStyle.bold, Vector2(core.position.x + 4.0, core.position.y + 15.0), "NV", 8, UiStyle.MUTED, 0, 0)
	HudKit.text(self, UiStyle.bold, Vector2(core.end.x - 3.0, core.position.y + (18.0 if _level_size == 16 else 16.0)), _level_text, _level_size, UiStyle.GOLD, 2, 0)


func _paint_hp() -> void:
	var flash := _flash / FLASH_TIME
	if _low_t > 0.0:
		flash = maxf(flash, (0.5 + 0.5 * sin(_low_t * LOW_BEAT)) * 0.4)
	HudKit.bar(self, HP_BAR, _frac, _trail, HudKit.hp_color(_frac), flash, 0)
	HudKit.text(self, UiStyle.bold, Vector2(HP_BAR.position.x + 6.0, HP_BAR.position.y + 13.0), "PS", 8, UiStyle.GOLD, 0, 4)
	HudKit.text(self, UiStyle.bold, Vector2(HP_BAR.end.x - 6.0, HP_BAR.position.y + 14.0), _hp_text, 12, Color.WHITE, 2, 4)
