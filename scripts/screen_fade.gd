class_name ScreenFade
extends CanvasLayer

## Escurecer curto da tela (mudança de lugar na run): escurece em `out` s, chama `mid` com a tela preta, segura e volta. O
## jogador fica preso e a salvo enquanto dura.

var _rect := ColorRect.new()
var _t := 0.0
var _out := 0.35
var _hold := 0.2
var _in := 0.4
var _mid := Callable()
var _done := false


static func play(tree: SceneTree, out: float, hold: float, back: float, mid: Callable) -> ScreenFade:
	var f := ScreenFade.new()
	f._out = out
	f._hold = hold
	f._in = back
	f._mid = mid
	tree.current_scene.add_child(f) if tree.current_scene != null else tree.root.add_child(f)
	var player := tree.get_first_node_in_group("player")
	if player != null:
		player.set("hide_t", out + hold)
		player.set("daze_t", out + hold)
		player.set("_hurt_cd", out + hold + back + 0.6)
	return f


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_rect.color = Color(0.01, 0.02, 0.05, 0.0)
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)


func _physics_process(delta: float) -> void:
	_t += delta
	var a := clampf(_t / _out, 0.0, 1.0) if _t < _out + _hold else 1.0 - clampf((_t - _out - _hold) / _in, 0.0, 1.0)
	_rect.color.a = floorf(a * 6.0) / 6.0 # em passos, como o resto do jogo
	if not _done and _t >= _out:
		_done = true
		if _mid.is_valid():
			_mid.call()
	if _t >= _out + _hold + _in:
		queue_free()
