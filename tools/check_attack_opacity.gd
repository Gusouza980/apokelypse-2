extends SceneTree

## Opacidade dos golpes (plano 2026-12-10-tremor-e-opacidade): a opção cicla 100→75→50→25→0→100, vai ao uniforme global
## `attack_alpha`, volta do save, todo shader `fx_*`
## de golpe usa o uniforme (menos o indicador de estado do inimigo) e todos os shaders carregam.
## Uso: godot --headless --path . --script res://tools/check_attack_opacity.gd

var _done := false


func _process(_d: float) -> bool:
	if _done:
		return true
	_done = true
	var s: Node = root.get_node("GameSettings")
	var fail := ""
	s.call("set_attack_opacity", 100)
	var seq: Array[int] = []
	for i in 5:
		s.call("next_attack_opacity")
		seq.append(int(s.call("get_attack_opacity")))
	if seq != ([75, 50, 25, 0, 100] as Array[int]):
		fail = "ciclo errado: %s" % [seq]
	s.call("set_attack_opacity", 50)
	var g: Variant = RenderingServer.global_shader_parameter_get("attack_alpha")
	if g != null and not is_equal_approx(float(g), 0.5): # no headless o renderizador não guarda globais (null)
		fail = "uniforme global fora de 0,5"
	s.call("load_file")
	if int(s.call("get_attack_opacity")) != 50:
		fail = "não voltou do save"
	if str(s.call("attack_opacity_text")) != "< 50% >":
		fail = "texto: " + str(s.call("attack_opacity_text"))
	s.call("set_attack_opacity", 0)
	s.call("load_file")
	if int(s.call("get_attack_opacity")) != 0:
		fail = "0% não voltou do save"
	s.call("set_attack_opacity", 100)
	var dir := DirAccess.open("res://shaders")
	var n := 0
	for f in dir.get_files():
		if f.ends_with(".gdshader"):
			var sh := load("res://shaders/" + f) as Shader
			if sh == null or sh.code.is_empty():
				fail = "shader não carrega: " + f
			elif f.begins_with("fx_") and f != "fx_status.gdshader" and not _uses_alpha(sh.code):
				fail = "golpe sem attack_alpha: " + f
			n += 1
	print("ATTACK_OPACITY shaders=%d %s" % [n, "OK" if fail == "" else "FALHOU " + fail])
	quit(0 if fail == "" else 1)
	return true


## O código (ou o include das partículas) multiplica pela opacidade dos golpes?
func _uses_alpha(code: String) -> bool:
	if code.contains("fx_particle_common.gdshaderinc"):
		code = FileAccess.get_file_as_string("res://shaders/fx_particle_common.gdshaderinc")
	return code.contains("*= attack_alpha")
