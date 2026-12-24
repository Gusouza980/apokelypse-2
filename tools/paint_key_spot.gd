extends "res://tools/pixel_painter.gd"

## Atlas do item enterrado (scripts/key_spot.gd; plano 2026-12-22-kanto-mapas-secretos, S2v): assets/maps/key_spot.png.
## Colunas 0 a 2: brilho das frestas (apagado, meio, forte). Linhas 0 a 4: a cova, de terra remexida a buraco aberto com os
## dentes à vista. Célula de 64 × 48 px de arte, centro em (32, 26). Na linha 5, torrões que voam (6 de 8 × 8).
## Gerar com godot --headless --script tools/paint_key_spot.gd e reimportar.
const W := 64
const H := 48
const SOIL: Array[Color] = [Color("24170f"), Color("3b2618"), Color("573923"), Color("7a5232"), Color("9e7044"), Color("c4955e")]
const GOLD: Array[Color] = [Color("7a4a10"), Color("c0801a"), Color("f0b52e"), Color("ffe16a"), Color("fffbd8")]
const LEAF: Array[Color] = [Color("20351f"), Color("3d6130"), Color("6b8f3e"), Color("8a5a2a"), Color("b8813a")]


func _initialize() -> void:
	atlas = Image.create(W * 3, H * 5 + 8, false, Image.FORMAT_RGBA8)
	clip = Rect2i(-32, -26, W, H)
	for stage in 5:
		for glow in 3:
			origin = Vector2i(glow * W + 32, stage * H + 26)
			rng.seed = 9100
			pit(stage, glow)
	clip = Rect2i(-4, -4, 8, 8)
	for k in 6:
		origin = Vector2i(k * 8 + 4, H * 5 + 4)
		clod(k)
	atlas.save_png("res://assets/maps/key_spot.png")
	quit()


func _h(x: int, y: int, s: int) -> float:
	return PmdHash.unit(x, y, s)


func pit(stage: int, glow: int) -> void:
	# Terra remexida: mancha irregular com torrões, mais larga conforme a cova abre.
	var wide := 19 + stage * 2
	var deep := 9 + stage
	for y in range(-deep - 3, deep + 4):
		for x in range(-wide - 4, wide + 5):
			var d := float(x * x) / (wide * wide) + float(y * y) / (deep * deep) + (_h(x >> 1, y >> 1, 401) - 0.5) * 0.55
			if d > 1.0:
				continue
			var tone := 2 if d < 0.55 else 1
			var lump := _h(x >> 2, y >> 1, 402)
			if lump > 0.72:
				tone += 1
			elif lump < 0.2:
				tone -= 1
			dot(x, y, SOIL[clampi(tone, 0, 5)])
	# Torrões na borda, com luz em cima.
	for k in 13 + stage * 3:
		var a := k * 2.399
		var r := 0.72 + _h(k, 1, 403) * 0.34
		var cx := roundi(cos(a) * wide * r)
		var cy := roundi(sin(a) * deep * r)
		var s := 1 + int(_h(k, 2, 403) * 2.6)
		oval(cx, cy + 1, s + 1, maxi(1, s), SOIL[0])
		oval(cx, cy, s, maxi(1, s - 1), SOIL[3])
		dot(cx - 1, cy - 1, SOIL[5])
		dot(cx, cy - 1, SOIL[4])
	if stage == 0:
		# Montinho fresco no meio, rachado: é dele que a luz sai.
		for y in range(-8, 4):
			var w := int(12.0 * sqrt(maxf(0.0, 1.0 - pow((y - 2) / 10.0, 2.0))))
			for x in range(-w, w + 1):
				var lit := -float(x) / 14.0 - float(y) / 9.0 + (_h(x >> 1, y >> 1, 404) - 0.5) * 0.8
				dot(x, y, SOIL[clampi(int(2.6 + lit * 1.8), 1, 5)])
		for x in range(-12, 13):
			dot(x, 4, SOIL[0])
	else:
		# A cova: parede de trás clara, fundo escuro.
		var hw := 6 + stage * 3
		var hh := 3 + stage
		oval(0, 0, hw + 1, hh + 1, SOIL[4])
		oval(0, 1, hw, hh, SOIL[0])
		for x in range(-hw + 1, hw):
			var top := -int(hh * sqrt(maxf(0.0, 1.0 - float(x * x) / (hw * hw))))
			for j in 2 + stage / 2:
				dot(x, top + 1 + j, SOIL[2 if j < 2 else 1])
	# Frestas douradas.
	var seams: Array[PackedInt32Array] = [PackedInt32Array([-9, 0, -3, -4]), PackedInt32Array([-3, -4, 2, -1]), PackedInt32Array([2, -1, 9, -3]), PackedInt32Array([2, -1, 0, 3]), PackedInt32Array([-3, -4, -1, -8]),
		PackedInt32Array([-19, 3, -13, 1]), PackedInt32Array([13, 4, 20, 2]), PackedInt32Array([-8, 8, -2, 7]), PackedInt32Array([9, -9, 14, -7])]
	for k in seams.size():
		if stage > 0 and k < 5:
			continue
		var q := seams[k]
		var bright := glow + (1 if k < 5 else 0)
		line(q[0], q[1] + 1, q[2], q[3] + 1, SOIL[0])
		line(q[0], q[1], q[2], q[3], GOLD[clampi(bright + 1, 0, 4)])
	if stage > 0:
		# O ouro no fundo: primeiro só um canto, depois a dentadura.
		var show := stage
		var rows: Array[String] = ["..kkkkkkkkkkk..", ".kpppppppppppk.", "kpyhyhyhyhyhypk", "kpyyoyyoyyoyypk", ".kkokkokkokkkk.", "kpyyoyyoyyoyypk", "kppyyoyyoyyoppk", ".kdpppppppppdk.", "..kkkkkkkkkkk.."]
		var pal := {"k": Color("2a1410"), "p": Color("d8697a"), "d": Color("a03e52"), "y": GOLD[3 if glow > 0 else 2], "h": GOLD[4 if glow > 0 else 3], "o": GOLD[1]}
		for j in rows.size():
			for i in rows[j].length():
				if j < show * 2 + 1 and pal.has(rows[j][i]):
					dot(i - 7, j - 3 + (4 - show), pal[rows[j][i]])
		for k in 5: # terra que ainda cobre a frente
			if show < 4:
				oval(-6 + k * 3, 4, 2, 1, SOIL[2 + k % 2])
		var hw := 6 + stage * 3
		for k in 4 + glow * 3: # reflexo na parede da cova
			var a := PI + PI * (k + 0.5) / (4.0 + glow * 3.0)
			dot(roundi(cos(a) * (hw + 1)), roundi(sin(a) * (4 + stage)), GOLD[2 + (k + glow) % 2])
	# Folhas por cima da terra: é chão de mata.
	for k in 9:
		var a := k * 2.1 + 0.4
		var x := roundi(cos(a) * (wide - 1))
		var y := roundi(sin(a) * (deep + 1))
		var c := LEAF[1 + k % 4]
		box(x - 1, y, 4, 2, LEAF[0])
		box(x - 1, y, 3, 1, c)
		dot(x + 1, y - 1, c)


func clod(k: int) -> void:
	var r := 2 + k % 2
	oval(0, 0, r, r, SOIL[1])
	oval(0, 0, r - 1, r - 1, SOIL[3 + k % 2])
	box(-1, -1, 2, 1, SOIL[5])
	if k == 5:
		oval(0, 0, 2, 1, GOLD[3])
		dot(-1, -1, GOLD[4])
