class_name SiteEvent
extends Node

## Evento próprio de um local do mapa regional (plano docs/plans/2026-12-09-kanto.md, fatias K2 e K6). Filho "Event" do
## RunDirector, criado por `make` quando o tema do local tem `event.id` (SiteTheme). Aqui mora só o calendário comum
## (o port não tem a janela de eventos global do web, js/systems/events.js; ver o Registro K2): o 1º em `first` s, depois a
## cada every_lo..every_hi s (somados aos `secs` do evento), nunca com chefe vivo (marco, final, fenda) nem a menos de
## `clear_of_mark` s do próximo chefe de marco ou do final (RunDirector.next_boss_at); se não pode, tenta de novo em `retry` s.
## Cada evento (HiveEvent, MoonDance, HeistEvent, MarowakEvent) diz como começa (`begin`), se está em curso (`active`) e o
## que faz enquanto dura (`_tick_active`). Sorteios no stream `Rng.elite` (o mesmo dos elites). Números em
## data/site_themes.json (`events`), lidos uma vez em `_setup` para variáveis tipadas.

## Nome do nó no RunDirector ("Hive" na Colmeia, como na K2).
const NAME := "Event"

## Quantos eventos começaram (checks).
var started_n := 0
## Só o evento próprio do local anda o relógio da bênção (SiteBoon); o Meowth ladrão e as emboscadas não.
var ticks_boon := false

var _run: Node
var _cfg: Dictionary = {}
var _next := 0.0
var _first := 150.0
var _every_lo := 170.0
var _every_hi := 210.0
var _retry := 8.0
var _clear := 35.0
var _secs := 30.0

static var _books: Dictionary = {}
static var _hovers: Dictionary = {}


## O evento do id dos dados (null se o id não é conhecido).
static func make(id: String) -> SiteEvent:
	var ev: SiteEvent = null
	match id:
		"hive":
			ev = HiveEvent.new()
		"moon_dance":
			ev = MoonDance.new()
		"heist":
			ev = HeistEvent.new()
		"marowak":
			ev = MarowakEvent.new()
		"power_grid":
			ev = PowerGrid.new()
		"safari_hunt":
			ev = SafariHunt.new()
		"seafoam_tide":
			ev = SeafoamTide.new()
		"victory_climb":
			ev = VictoryClimb.new()
		"sprout_sway":
			ev = SproutSway.new()
		"violet_wind":
			ev = VioletWind.new()
		"alph_words":
			ev = AlphWords.new()
		"goldenrod_roll":
			ev = GoldenrodRoll.new()
		"ecruteak_candles":
			ev = EcruteakCandles.new()
		"cianwood_sluice":
			ev = CianwoodSluice.new()
		"azalea_webs":
			ev = AzaleaWebs.new()
		"burned_hunt":
			ev = BurnedHunt.new()
		"mahogany_cold":
			ev = MahoganyCold.new()
		"olivine_beacon":
			ev = OlivineBeacon.new()
		"rage_tide":
			ev = RageTide.new()
		"whirl_tide":
			ev = WhirlTide.new()
		"blackthorn_tide":
			ev = BlackthornTide.new()
		"bell_song":
			ev = BellSong.new()
		"silver_climb":
			ev = SilverClimb.new()
	if ev != null:
		ev.name = "Hive" if id == "hive" else NAME
		ev.ticks_boon = true
	return ev


func _ready() -> void:
	_run = get_parent()
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if ticks_boon:
		SiteBoon.reset()
	_cfg = _config()
	if _cfg.is_empty():
		set_physics_process(false)
		return
	# `first` em s, ou [lo, hi] sorteado (o Meowth ladrão do web: THIEF_FIRST).
	var f: Variant = _cfg["first"]
	_first = Rng.elite.randf_range(float(f[0]), float(f[1])) if f is Array else float(f)
	_every_lo = float(_cfg["every_lo"])
	_every_hi = float(_cfg["every_hi"])
	_retry = float(_cfg["retry"])
	_clear = float(_cfg["clear_of_mark"])
	_secs = float(_cfg["secs"])
	_next = _first
	_setup(_cfg)


## Números do calendário e do evento: o evento próprio do tema (os nós do Meowth ladrão e das emboscadas leem o bloco deles).
func _config() -> Dictionary:
	return SiteTheme.current().event_cfg


## Leitura dos números do evento (uma vez).
func _setup(_c: Dictionary) -> void:
	pass


## Evento em curso.
func active() -> bool:
	return false


## Começa o evento agora (calendário, checks e painel DEV). Devolve o ator principal, ou null se não achou onde pô-lo.
func begin(_t: float) -> Node2D:
	return null


## Um passo do evento em curso.
func _tick_active(_delta: float) -> void:
	pass


## Segundo da run em que o próximo evento tenta começar.
func next_at() -> float:
	return _next


func _physics_process(delta: float) -> void:
	if ticks_boon:
		SiteBoon.tick(delta)
	if _run == null or str(_run.get("state")) != "playing":
		return
	if active():
		_tick_active(delta)
		return
	var t := float(_run.get("time"))
	if t < _next:
		return
	if _blocked(t):
		_next = t + _retry
		return
	if begin(t) == null:
		_next = t + _retry


## Chefe vivo ou chefe chegando: o evento espera.
func _blocked(t: float) -> bool:
	if Combat.boss_alive(&"milestone") or Combat.boss_alive(&"finale") or Combat.boss_alive(&"boss"):
		return true
	if get_tree().get_first_node_in_group("rift_hold") != null:
		return true
	return _run.has_method("next_boss_at") and float(_run.call("next_boss_at", t)) - t < _clear


## O evento começou no segundo `t`: conta e marca o próximo.
func _scheduled(t: float) -> void:
	started_n += 1
	_next = t + _secs + Rng.elite.randf_range(_every_lo, _every_hi)


func _announce(text: String, secs: float, tone := "") -> void:
	if _run != null and _run.has_method("announce") and is_inside_tree():
		_run.call("announce", text, secs, tone)


func _player() -> Node2D:
	return get_tree().get_first_node_in_group("player") as Node2D


func _horde() -> HordeSystem:
	return get_tree().get_first_node_in_group("horde") as HordeSystem


## Ponto de chão livre a `lo`..`hi` px de `from` (até 16 tentativas no stream dos elites); NAN se não achou. `margin`:
## folga em volta (px) que também precisa estar livre.
func free_spot(from: Vector2, lo: float, hi: float, margin := 0.0) -> Vector2:
	var map := get_tree().get_first_node_in_group("clearing_map")
	for _k in 16:
		var ang := Rng.elite.randf() * TAU
		var d := Rng.elite.randf_range(lo, hi)
		var at := from + Vector2(cos(ang) * d, sin(ang) * d * 0.8)
		if map == null:
			return at
		if bool(map.call("solid", at)):
			continue
		if margin > 0.0 and (bool(map.call("solid", at + Vector2(margin, 0))) or bool(map.call("solid", at - Vector2(margin, 0)))
				or bool(map.call("solid", at + Vector2(0, margin * 0.75))) or bool(map.call("solid", at - Vector2(0, margin * 0.75)))):
			continue
		return at
	return Vector2(NAN, NAN)


## Folhas Idle/Walk de `dex` (data/sprites_meta.json, lido uma vez para todos os atores dos locais).
static func book(dex: int) -> Dictionary:
	if _books.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
		_books = parsed if parsed is Dictionary else {"_": {}}
	return _books.get(str(dex), {})


## `dex` flutua no sprite (data/hovers.json, o hv=1 do web): passa por cima de muro, árvore e água.
static func hovers(dex: int) -> bool:
	if _hovers.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/hovers.json"))
		_hovers[-1] = true
		if parsed is Dictionary:
			for d: Variant in (parsed as Dictionary).get("dex", []):
				_hovers[int(d)] = true
	return _hovers.has(dex)
