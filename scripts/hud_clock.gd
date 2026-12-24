extends HudPiece

## Placar do topo (HUD da run, plano 2026-12-03-hud-da-run): uma placa de madeira em três casas. No meio, o
## tempo da run grande e o limite ("/15:00", ou a duração do local com final próprio, SiteTheme.run_s) pequeno, com uma trilha que enche até o chefe final e marca os
## chefes de marco (vermelho: ainda vem; dourado: já passou). À esquerda, os derrotados; à direita, os tickets.
## Pendurada embaixo, a plaquinha do modo (Fácil, Normal, Difícil) na cor dele, com o nome do local do mapa na frente.
## No chefe final, o meio mostra o tempo de luta contra o Mewtwo; na arena da fenda, o tempo que resta nela.

const RunDirectorScript := preload("res://scripts/run_director.gd")
const RiftScript := preload("res://scripts/rift_system.gd")
const MODE_NAME: Dictionary = preload("res://scripts/run_end_ui.gd").MODE_NAME
const MODE_COLOR := {"easy": Color("3f8f4a"), "normal": Color("b8862a"), "hard": Color("b0402f")}
## s até o final (run_director.run_s: 15:00 com o Mewtwo, ou a duração do local com final próprio; plano kanto K2).
var limit := 900.0
var _finale_label := "MEWTWO"
var _theme: SiteTheme
var _stage := -1
var _wave := -1
const SIZE := Vector2(392, 60)
const LEFT := Rect2(6, 6, 112, 48)
const MID := Rect2(120, 6, 152, 48)
const RIGHT := Rect2(274, 6, 112, 48)
const TRACK := Rect2(134, 40, 124, 8)
const TAB_H := 18.0
const FINALE_TINT := Color("d6b4ff")
const RIFT_TINT := Color("e2d0ff")

var _secs := -1
var _view := "" ## "run", "finale" ou "rift"
var _time_text := ""
var _limit_text := ""
var _time_color := UiStyle.GOLD
var _track := 0.0
var _kills := -1
var _kills_text := ""
var _kills_size := 16
var _tickets := -1
var _tickets_text := ""
var _mode := ""
var _site := ""
var _mode_text := ""
var _mode_w := 0.0
var _fist: Texture2D
var _ticket: Texture2D


func _ready() -> void:
	anchor_left = 0.5
	anchor_right = 0.5
	offset_left = -SIZE.x * 0.5
	offset_right = SIZE.x * 0.5
	offset_top = 8.0
	offset_bottom = 8.0 + SIZE.y
	_fist = UiIcons.stat_icon("fist")
	_ticket = UiIcons.stat_icon("ticket")


## Texto do tempo como aparece (para os checks).
func time_text() -> String:
	return _time_text


func tick(_delta: float) -> void:
	var r: Node = hud.run
	if r == null:
		return
	var dirty := false
	var th: SiteTheme = r.get("theme")
	if th != _theme:
		_theme = th
		limit = th.run_s if th != null else 900.0
		_finale_label = th.finale_clock() if th != null else "MEWTWO"
		_secs = -1
	var view := "run"
	var secs := floori(float(r.get("time")))
	var stage := int(r.get("league_stage")) if th != null and th.finale == SiteTheme.FINALE_LEAGUE else -1
	var wave := -1
	if stage >= 0:
		var chamber := Gyms.league[stage]
		limit = chamber.horde_s
		secs = floori(float(r.get("league_elapsed")))
		wave = int(r.get("league_wave")) if not hud.finale_up else -1
		if stage != _stage:
			_finale_label = chamber.leader.to_upper()
			_secs = -1
	var left := -1.0
	var rift: Node = hud.rift
	if rift and rift.has_method("arena_left"):
		left = float(rift.call("arena_left"))
	if left >= 0.0:
		view = "rift"
		secs = ceili(left)
	elif hud.finale_up and (stage >= 0 or secs >= int(limit)):
		view = "finale"
		if stage < 0:
			secs -= int(limit)
			if _view != view and th != null: # o final pode ter sido escolhido durante a run (Safári, Torre Queimada)
				_finale_label = th.finale_clock()
	if secs != _secs or view != _view:
		_secs = secs
		_view = view
		_time_text = HudKit.mmss(secs)
		match view:
			"rift":
				_limit_text = "FENDA"
				_time_color = RIFT_TINT
				_track = clampf(1.0 - left / RiftScript.ARENA_TIME, 0.0, 1.0)
			"finale":
				_limit_text = _finale_label
				_time_color = FINALE_TINT
				_track = 1.0
			_:
				_limit_text = "/" + HudKit.mmss(int(limit))
				_time_color = UiStyle.GOLD
				_track = clampf(float(secs) / limit, 0.0, 1.0)
		dirty = true
	var kills := int(r.get("kills"))
	if kills != _kills:
		_kills = kills
		_kills_text = UiStyle.thousands(kills)
		_kills_size = 16
		while _kills_size > 10 and HudKit.text_width(UiStyle.bold, _kills_text, _kills_size) > LEFT.size.x - 44.0:
			_kills_size -= 2
		dirty = true
	var cfg: Node = hud.cfg
	var tickets := int(cfg.get("tickets")) if cfg else 0
	if tickets != _tickets:
		_tickets = tickets
		_tickets_text = str(tickets)
		dirty = true
	var mode := str(cfg.get("mode")) if cfg else "easy"
	var site := str(cfg.get("site")) if cfg else ""
	if mode != _mode or site != _site or stage != _stage or wave != _wave:
		_stage = stage
		_wave = wave
		_mode = mode
		_site = site
		_mode_text = str(MODE_NAME.get(mode, "Fácil")).to_upper()
		# Local do mapa regional (plano kanto, K1): o nome vai na mesma plaquinha.
		var where: Regions.Site = Regions.site(site)
		if stage >= 0:
			var g := Gyms.league[stage]
			var progress := "ONDA %d/%d" % [wave + 1, g.waves.size()] if wave >= 0 else "DUELO"
			_mode_text = "%d/%d · %s · %s · %s" % [stage + 1, Gyms.league.size(), g.leader.to_upper(), progress, _mode_text]
		elif where:
			_mode_text = "%s · %s" % [where.name.to_upper(), _mode_text]
		_mode_w = HudKit.text_width(UiStyle.bold, _mode_text, 10) + 20.0
		dirty = true
	if dirty:
		queue_redraw()


func _draw() -> void:
	HudKit.paint(_paint)


## Uma passada (HudKit.pass_id): formas, contornos ou textos.
func _paint() -> void:
	# Plaquinha do modo, atrás da placa (aparece pendurada embaixo).
	var tab := Rect2((SIZE.x - _mode_w) * 0.5, SIZE.y - 4.0, _mode_w, TAB_H + 4.0)
	if HudKit.shapes():
		var tint: Color = MODE_COLOR.get(_mode, MODE_COLOR["easy"])
		draw_rect(Rect2(tab.position + Vector2(HudKit.PX, HudKit.PX + 1.0), tab.size), HudKit.SHADOW)
		draw_rect(tab, HudKit.INK)
		draw_rect(tab.grow(-HudKit.PX), tint)
		draw_rect(Rect2(tab.position.x + HudKit.PX, tab.end.y - HudKit.PX * 2.0, tab.size.x - HudKit.PX * 2.0, HudKit.PX), tint.darkened(0.3))
	HudKit.text(self, UiStyle.bold, Vector2(SIZE.x * 0.5, tab.end.y - 6.0), _mode_text, 10, Color.WHITE, 1, 0)
	HudKit.plate(self, Rect2(Vector2.ZERO, SIZE))
	if HudKit.shapes():
		# Divisórias entre as três casas.
		draw_rect(Rect2(LEFT.end.x, LEFT.position.y + 6.0, HudKit.PX, LEFT.size.y - 12.0), HudKit.INK)
		draw_rect(Rect2(RIGHT.position.x - HudKit.PX, LEFT.position.y + 6.0, HudKit.PX, LEFT.size.y - 12.0), HudKit.INK)
		_paint_track()
	_count(LEFT, _fist, "DERROTADOS", _kills_text, _kills_size)
	_count(RIGHT, _ticket, "TICKETS", _tickets_text, 16)
	# Tempo: grande e o limite pequeno, centrados juntos.
	var tw := HudKit.text_width(UiStyle.bold, _time_text, 24)
	var lw := HudKit.text_width(UiStyle.bold, _limit_text, 10)
	var x0 := MID.position.x + (MID.size.x - tw - lw - 6.0) * 0.5
	HudKit.text(self, UiStyle.bold, Vector2(x0, 33), _time_text, 24, _time_color, 0, 0)
	HudKit.text(self, UiStyle.bold, Vector2(x0 + tw + 6.0, 33), _limit_text, 10, UiStyle.MUTED, 0, 0)


func _count(box: Rect2, icon: Texture2D, caption: String, value: String, value_size: int) -> void:
	HudKit.icon(self, icon, Vector2(box.position.x + 8.0, box.position.y + 12.0), 24.0)
	HudKit.text(self, UiStyle.bold, Vector2(box.position.x + 38.0, box.position.y + 17.0), caption, 8, UiStyle.MUTED, 0, 0)
	HudKit.text(self, UiStyle.bold, Vector2(box.position.x + 38.0, box.position.y + 37.0), value, value_size, UiStyle.TEXT, 0, 0)


func _paint_track() -> void:
	var fill := Color("e0a040")
	if _view == "finale":
		fill = FINALE_TINT.darkened(0.2)
	elif _view == "rift":
		fill = RIFT_TINT.darkened(0.3)
	HudKit.bar(self, TRACK, _track, _track, fill)
	var inner := TRACK.grow(-HudKit.PX)
	if _view == "run":
		for slot: Dictionary in RunDirectorScript._MARKS:
			var at := float(slot["at"])
			if at >= limit:
				continue
			var x := inner.position.x + floorf(inner.size.x * at / limit / HudKit.PX) * HudKit.PX
			var passed := float(_secs) >= at
			draw_rect(Rect2(x - HudKit.PX, TRACK.position.y - HudKit.PX * 2.0, HudKit.PX * 3.0, TRACK.size.y + HudKit.PX * 4.0), HudKit.INK)
			draw_rect(Rect2(x, TRACK.position.y - HudKit.PX, HudKit.PX, TRACK.size.y + HudKit.PX * 2.0), UiStyle.GOLD if passed else HudKit.HP_LOW)
	# O chefe final na ponta da trilha.
	var end := Rect2(TRACK.end.x - HudKit.PX, TRACK.position.y - HudKit.PX * 2.0, HudKit.PX * 4.0, TRACK.size.y + HudKit.PX * 4.0)
	draw_rect(end, HudKit.INK)
	draw_rect(end.grow(-HudKit.PX), FINALE_TINT)
