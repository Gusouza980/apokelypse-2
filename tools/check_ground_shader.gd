extends SceneTree

## Chão por local (GroundShader): cada variante guarda só os estilos dela e desenha o mesmo pixel do shader inteiro.
## Uso: godot --headless --path . --script res://tools/check_ground_shader.gd
## Com janela e `-- --pixels`: compara os 18 estilos com o shader inteiro, no mesmo quadro, num mapa sorteado de chão, muro e
## líquido com árvores e canais de dados (o clima e a Liga entram também). Compila o shader inteiro: leva uns 20 s sem cache.

const SIZE := Vector2i(900, 600)
var _failed := false


func _initialize() -> void:
	_test.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		push_error(msg)
		_failed = true


func _test() -> void:
	var sites: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(SiteTheme.PATH)) as Dictionary)["sites"]
	for id: String in sites:
		var theme := SiteTheme.of(id)
		var styles := GroundShader.styles_of(theme)
		_check(styles.has(theme.ground_style) and (styles.size() == 1) == (id != "elite_four"), "%s: estilos %s" % [id, styles])
		var code := GroundShader.code_of(styles)
		_check(code.contains("ground_style ==") == (styles.size() > 1), "%s: comparação de estilo fora de lugar" % id)
		_check((code.count("true") > GroundShader.BASE.code.count("true")) == (styles.size() == 1 and theme.ground_style > 0), "%s: o estilo dele ficou de fora" % id)
		_check(GroundShader.of(styles) == GroundShader.of(styles), "%s: variante refeita" % id)
	if "--pixels" in OS.get_cmdline_user_args():
		await _pixels()
	if not _failed:
		print("GROUND_SHADER_OK")
	quit(int(_failed))


func _pixels() -> void:
	var img := Image.create(80, 80, false, Image.FORMAT_RGBA8)
	for y in 80:
		for x in 80:
			var h := PmdHash.unit(x / 3, y / 3, 5)
			img.set_pixel(x, y, Color8(0 if h < 0.6 else (1 if h < 0.85 else 2), 1 if PmdHash.unit(x, y, 6) < 0.1 else 0,
				int(PmdHash.unit(x, y, 7) * 6.0), int(PmdHash.unit(x / 4, y / 4, 8) * 4.0)))
	var tex := ImageTexture.create_from_image(img)
	var whole := _view(GroundShader.BASE, tex)
	for style in 18:
		await _compare("estilo %d" % style, whole, _view(GroundShader.of(PackedInt32Array([style])), tex), style, -1)
	var league := GroundShader.styles_of(SiteTheme.of("elite_four"))
	var shared := _view(GroundShader.of(league), tex)
	for hall in league.size() - 1:
		await _compare("Liga, câmara %d" % hall, whole, shared, league[hall + 1], hall)


func _view(shader: Shader, tex: Texture2D) -> Array:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("map_tex", tex)
	mat.set_shader_parameter("reliefs", load("res://assets/maps/league_reliefs.png"))
	mat.set_shader_parameter("wx_look", Vector4(0.3, 0.2, 0.0, 0.2))
	mat.set_shader_parameter("f_moss", PackedVector3Array([Vector3(0.1, 0.08, 0.09), Vector3(0.2, 0.15, 0.14), Vector3(0.3, 0.24, 0.2), Vector3(0.42, 0.34, 0.3), Vector3(0.6, 0.5, 0.44)]))
	mat.set_shader_parameter("f_litter", PackedVector3Array([Vector3(0.2, 0.16, 0.3), Vector3(0.7, 0.3, 0.2), Vector3(0.3, 0.7, 0.5), Vector3(0.9, 0.86, 0.6)]))
	var view := SubViewport.new()
	view.size = SIZE
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var quad := ColorRect.new()
	quad.size = Vector2(SIZE)
	quad.material = mat
	view.add_child(quad)
	root.add_child(view)
	return [view, mat]


func _compare(label: String, a: Array, b: Array, style: int, hall: int) -> void:
	for v: Array in [a, b]:
		(v[1] as ShaderMaterial).set_shader_parameter("ground_style", style)
		(v[1] as ShaderMaterial).set_shader_parameter("hall", hall)
	for k in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var x := (a[0] as SubViewport).get_texture().get_image().get_data()
	var y := (b[0] as SubViewport).get_texture().get_image().get_data()
	var wrong := 0
	var tones := {}
	for i in range(0, x.size(), 4):
		if x[i] != y[i] or x[i + 1] != y[i + 1] or x[i + 2] != y[i + 2]:
			wrong += 1
		if i % 4000 == 0:
			tones[x[i]] = true
	print("%s: %d px diferentes, %d tons" % [label, wrong, tones.size()])
	_check(wrong == 0 and tones.size() > 3, "%s: o chão mudou" % label)
