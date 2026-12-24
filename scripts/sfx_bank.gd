class_name SfxBank
extends Node

## Quem toca os efeitos (plano 2026-12-08-som, "sons de combate"). Filho do AudioDirector; só existe com som ligado.
## Uma vez por quadro (`flush`) esvazia a fila do `Sfx` (contadores por id): respeita o MIN_GAP de cada efeito (do web:
## hit 45 ms, faint 60, xp 35, coin 50, golpe 70 por forma, hover 40, break 60), um teto de disparos por quadro, e toca num
## pool FIXO de VOICES tocadores (24, o teto do web); sem voz livre, rouba a mais antiga de prioridade igual ou menor.
## Vários pedidos do mesmo efeito no quadro viram um som mais forte (+até 6 dB) e, nas mortes e acertos em massa, uma
## segunda voz com outra variação. O xp sobe de tom em sequência (combo do web: +1 semitom por coleta em até 0,45 s, até 24).
##
## Ajuste fácil: GAP_MS, GAIN_DB, PRIORITY, VARIANTS, JITTER, SHOT_DB, VOICES, MAX_PER_FRAME, AGG_MAX_DB.

const DIR := "res://assets/audio/sfx/"
const VOICES := 24
const MAX_PER_FRAME := 8
const AGG_MAX_DB := 6.0
const SHOT_DB := -3.0 ## golpes lançados: são muitos, ficam um pouco abaixo
const SHOT_GAP_MS := 70.0
const SHOT_PRIORITY := 1
const SHOT_VARIANTS := 3
const XP_WINDOW := 0.45
const XP_MAX := 24
## Por efeito (ordem do enum de Sfx). Variações = quantos arquivos <nome>_<v>.wav.
const VARIANTS := {Sfx.HIT: 3, Sfx.HURT: 2, Sfx.FAINT: 3, Sfx.BREAK: 2}
const GAP_MS := {Sfx.HIT: 45.0, Sfx.FAINT: 60.0, Sfx.XP: 35.0, Sfx.COIN: 50.0, Sfx.HOVER: 40.0, Sfx.BREAK: 60.0,
	Sfx.HURT: 120.0, Sfx.HEAL: 150.0, Sfx.TEMPLE_BELL: 380.0, Sfx.TEMPLE_CREAK: 900.0, Sfx.WIND_GUST: 700.0, Sfx.FLOOD: 500.0}
const DEFAULT_GAP_MS := 30.0
const GAIN_DB := {Sfx.HIT: -2.0, Sfx.FAINT: -1.0, Sfx.XP: -2.0}
## 0 = descartável (acerto), 1 = comum, 2 = importante, 3 = fanfarra/UI/jogador (nunca é roubado por menos).
const PRIORITY := {Sfx.HIT: 0, Sfx.FAINT: 1, Sfx.XP: 1, Sfx.COIN: 1, Sfx.BREAK: 2, Sfx.HURT: 3, Sfx.HEAL: 2}
const DEFAULT_PRIORITY := 3
const JITTER := {Sfx.HIT: 0.08, Sfx.FAINT: 0.06, Sfx.BREAK: 0.05, Sfx.COIN: 0.02}
const SHOT_JITTER := 0.05

var plays := 0 ## sons tocados (checks e estresse)
var dropped_gap := 0
var dropped_voice := 0
var _voices: Array[AudioStreamPlayer] = []
var _v_start := PackedFloat64Array()
var _v_pri := PackedInt32Array()
var _streams: Array = [] ## id → Array[AudioStream] (variações)
var _last := PackedFloat64Array() ## ms do último disparo por chave de intervalo
var _gap := PackedFloat32Array()
var _gain := PackedFloat32Array()
var _pri := PackedInt32Array()
var _jit := PackedFloat32Array()
var _gap_key := PackedInt32Array()
var _pending: Dictionary = {} ## caminho → [id, variação]
var _xp_combo := 0
var _xp_t := -1e9
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	Sfx.reset()
	_streams.resize(Sfx.TOTAL)
	_last.resize(Sfx.TOTAL)
	_last.fill(-1e9)
	_gap.resize(Sfx.TOTAL)
	_gain.resize(Sfx.TOTAL)
	_pri.resize(Sfx.TOTAL)
	_jit.resize(Sfx.TOTAL)
	_gap_key.resize(Sfx.TOTAL)
	for id in Sfx.TOTAL:
		_streams[id] = []
		_gap_key[id] = id
		if id < Sfx.COUNT:
			_gap[id] = float(GAP_MS.get(id, DEFAULT_GAP_MS))
			_gain[id] = float(GAIN_DB.get(id, 0.0))
			_pri[id] = int(PRIORITY.get(id, DEFAULT_PRIORITY))
			_jit[id] = float(JITTER.get(id, 0.0))
			for v in int(VARIANTS.get(id, 1)):
				_request(DIR + "%s_%d.wav" % [Sfx.NAMES[id], v], id, v)
		elif id >= Sfx.SHOT_BASE:
			var s := id - Sfx.SHOT_BASE
			var k := s / Sfx.TYPES.size()
			var t := s % Sfx.TYPES.size()
			_gap[id] = SHOT_GAP_MS
			_gap_key[id] = Sfx.SHOT_BASE + k * Sfx.TYPES.size() # como o web: o intervalo é por forma ('shot' + kind)
			_gain[id] = SHOT_DB
			_pri[id] = SHOT_PRIORITY
			_jit[id] = SHOT_JITTER
			for v in SHOT_VARIANTS:
				_request(DIR + "shot_%s_%s_%d.wav" % [Sfx.KINDS[k], Sfx.TYPES[t], v], id, v)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.name = "Voz%d" % i
		p.bus = &"Sfx"
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_voices.append(p)
	_v_start.resize(VOICES)
	_v_start.fill(-1e9)
	_v_pri.resize(VOICES)
	_v_pri.fill(0)


func _exit_tree() -> void:
	for p in _voices:
		p.stop()
		p.stream = null
	_streams.clear()


## Atualiza o que a câmera vê e toca a fila do quadro.
func flush() -> void:
	_collect()
	_update_view()
	if Sfx.dirty_n == 0:
		return
	var now := float(Time.get_ticks_msec())
	var budget := MAX_PER_FRAME
	for k in Sfx.dirty_n:
		var id := Sfx.dirty[k]
		var n := Sfx.pend[id]
		Sfx.pend[id] = 0
		if budget <= 0:
			dropped_voice += n
			continue
		var key := _gap_key[id]
		if now - _last[key] < _gap[id]:
			dropped_gap += n
			continue
		_last[key] = now
		var vars: Array = _streams[id]
		if vars.is_empty():
			continue
		var agg := minf(AGG_MAX_DB, 20.0 * log(1.0 + 0.35 * log(float(n)) / log(2.0)) / log(10.0)) if n > 1 else 0.0
		var pitch := 1.0 + _rng.randf_range(-_jit[id], _jit[id])
		if id == Sfx.XP:
			_xp_combo = mini(_xp_combo + mini(n, 3), XP_MAX) if (now - _xp_t) < XP_WINDOW * 1000.0 else 0
			_xp_t = now
			pitch = pow(2.0, float(_xp_combo) / 12.0)
		var v := _rng.randi_range(0, vars.size() - 1)
		if _play(vars[v] as AudioStream, _gain[id] + agg, pitch, _pri[id], now):
			budget -= 1
		# Massa (muitas mortes/acertos no quadro): segunda voz com outra variação, um pouco mais grave.
		if n >= 6 and vars.size() > 1 and budget > 0 and (id == Sfx.FAINT or id == Sfx.HIT):
			if _play(vars[(v + 1) % vars.size()] as AudioStream, _gain[id] + agg - 3.0, pitch * 0.94, _pri[id], now):
				budget -= 1
	Sfx.dirty_n = 0


func _play(stream: AudioStream, gain_db: float, pitch: float, pri: int, now: float) -> bool:
	var best := -1
	var oldest := INF
	for i in VOICES:
		if not _voices[i].playing:
			best = i
			break
		if _v_pri[i] <= pri and _v_start[i] < oldest:
			oldest = _v_start[i]
			best = i
	if best < 0:
		dropped_voice += 1
		return false
	var p := _voices[best]
	p.stream = stream
	p.volume_db = gain_db
	p.pitch_scale = pitch
	p.play()
	_v_start[best] = now
	_v_pri[best] = pri
	plays += 1
	return true


## Zera os intervalos (checks).
func reset_gaps() -> void:
	_last.fill(-1e9)


func voices_playing() -> int:
	var c := 0
	for p in _voices:
		if p.playing:
			c += 1
	return c


func loaded() -> bool:
	return _pending.is_empty()


func _update_view() -> void:
	var vp := get_viewport()
	var cam := vp.get_camera_2d() if vp != null else null
	if cam == null:
		Sfx.view = Rect2(-1e9, -1e9, 2e9, 2e9)
		return
	var size := vp.get_visible_rect().size / cam.zoom
	Sfx.view = Rect2(cam.get_screen_center_position() - size * 0.5, size).grow(Sfx.VIEW_MARGIN)


func _request(path: String, id: int, v: int) -> void:
	if not ResourceLoader.exists(path):
		push_warning("SfxBank: falta %s" % path)
		return
	if ResourceLoader.load_threaded_request(path) == OK:
		_pending[path] = [id, v]


func _collect() -> void:
	if _pending.is_empty():
		return
	for path: String in _pending.keys():
		var st := ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		var idv: Array = _pending[path]
		_pending.erase(path)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			(_streams[int(idv[0])] as Array).append(ResourceLoader.load_threaded_get(path))
