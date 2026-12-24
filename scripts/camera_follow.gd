extends Camera2D

## Presa no Charmander. A vista segue o jogo web (js/core/camera.js, _applyScale): nunca menos que
## 1130 × 618 px de mundo; o que sobra na janela, em qualquer proporção, mostra mais mapa.
## Sem limites: o mapa é infinito (plano 2026-12-08-mapa-infinito).

const VIEW_W := 1130.0
const MIN_VIEW_H := 618.0


func _ready() -> void:
	_fit_view()
	# A resolução pode mudar no meio da partida (menu de pausa).
	get_viewport().size_changed.connect(_fit_view)
	position = Vector2.ZERO
	make_current()


## Zoom de repouso para uma vista de `view` px de tela lógica.
static func zoom_for(view: Vector2) -> Vector2:
	var z := minf(view.x / VIEW_W, view.y / MIN_VIEW_H)
	return Vector2(z, z)


func _fit_view() -> void:
	zoom = zoom_for(get_viewport().get_visible_rect().size)


# ---------------------------------------------------------------- tremor (plano golpes-eletrico-normal, T3b)

## Tremor curto dos golpes pesados: amplitude em px que decai rápido. Só visual (RNG próprio).
const SHAKE_DECAY := 9.0 ## por segundo (exponencial)
const SHAKE_MAX := 3.0
const KICK_K := 0.3 ## os golpes pesados tremiam demais (a tela ficava ilegível): os `kick` chegam a 30 %
var _shake := 0.0
## Torre Sprout: a vista pende com o piso (SproutSway), em px. Soma com os tremores.
var lean := Vector2.ZERO
var _shake_rng := RandomNumberGenerator.new()


## Dá um tranco de `amount` px na câmera atual (× KICK_K; soma com o que ainda treme, até SHAKE_MAX).
static func kick_in(tree: SceneTree, amount: float) -> void:
	var cam := tree.root.get_viewport().get_camera_2d() if tree else null
	if cam and cam.has_method("kick"):
		cam.call("kick", amount)


func kick(amount: float) -> void:
	_shake = minf(SHAKE_MAX, _shake + amount * KICK_K)


# ---------------------------------------------------------------- tremor sustentado (plano 2026-12-08-elites, E3)

## Canal contínuo (grito do elite): amplitude fixa por `secs` s, sem decair, e some nos últimos RUMBLE_FADE s. O
## movimento é uma soma de senos de 6 a 11 Hz (balanço pesado, não chiado aleatório). Soma com o `kick`, teto RUMBLE_MAX.
const RUMBLE_MAX := 12.0
const RUMBLE_FADE := 0.3
var _rumble := 0.0
var _rumble_left := 0.0
var _rumble_t := 0.0
## Amplitude do tremor (kick + canal contínuo) no último quadro, em px (checks).
var shake_now := 0.0


static func rumble_in(tree: SceneTree, amp: float, secs: float) -> void:
	var cam := tree.root.get_viewport().get_camera_2d() if tree else null
	if cam and cam.has_method("rumble"):
		cam.call("rumble", amp, secs)


## Treme `amp` px por `secs` s; um pedido mais forte ou mais longo prevalece sobre o que está correndo.
func rumble(amp: float, secs: float) -> void:
	if _rumble_left <= 0.0 or amp >= _rumble:
		_rumble = minf(RUMBLE_MAX, amp)
	_rumble_left = maxf(_rumble_left, secs)


func _process(delta: float) -> void:
	var r := 0.0
	if _rumble_left > 0.0:
		_rumble_left -= delta
		_rumble_t += delta
		r = _rumble * clampf(_rumble_left / RUMBLE_FADE, 0.0, 1.0)
	if _shake <= 0.05 and r <= 0.05:
		if offset != lean:
			offset = lean
		_shake = 0.0
		shake_now = 0.0
		return
	var t := _rumble_t
	var sway := Vector2(sin(t * 37.0) * 0.6 + sin(t * 61.0 + 1.3) * 0.4, sin(t * 43.0 + 2.1) * 0.6 + sin(t * 71.0 + 0.4) * 0.4)
	offset = lean + Vector2(_shake_rng.randf_range(-1.0, 1.0), _shake_rng.randf_range(-1.0, 1.0)) * _shake + sway * r
	shake_now = _shake + r
	_shake *= exp(-SHAKE_DECAY * delta)
