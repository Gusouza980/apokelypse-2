extends HudPiece

## Dock da run (HUD da run, plano 2026-12-03-hud-da-run): uma barra de madeira só, embaixo e no meio, com os
## grupos lado a lado e o nome de cada um numa plaquinha presa em cima.
## - Ataques (`max_dmg` do jogador: vagas de agora): emblema do golpe, nível em pontos, persiana de recarga, borda acesa na
##   cor do tipo quando o golpe está pronto e um lampejo quando ele sai; golpe evoluído com moldura dourada.
## - Potenciadores (`max_buf` vagas, sempre à mostra): emblema, acúmulos em pontos, o tempo que falta
##   numa barra e em segundos; vaga vazia mostra o "+". Sem acúmulo (expirou) o emblema fica apagado.
## - Melhorias (`max_stat` vagas): ícone do atributo e "n/teto" (LevelOffer.STATS). O Frenesi (syn_frenzy) acende
##   em roxo de Dragão enquanto houver acúmulo, com um ponto por acúmulo e a barra do tempo que falta.
## - Mira: keycap Q e o modo atual (mouse ou automática).
## Golpes rápidos (recarga < QUICK_CD) ficam sempre acesos, sem persiana.
## Para acrescentar um grupo (companheiros, itens), ponha uma linha em GROUPS e um caso em _fill_group.
##
## A composição (golpes, níveis, melhorias, mira) é comparada por uma assinatura inteira a cada quadro e só
## remonta as vagas quando muda; a recarga é lida por quadro e só redesenha quando muda de degrau (2 px).

const LevelOffer := preload("res://scripts/level_offer.gd")
const MoveBagScript := preload("res://scripts/move_bag.gd")
## As vagas mudam na run (melhorias do acampamento e vínculos dos companheiros: plano vagas-e-repertorio); a dock encolhe para caber na janela.
const MIN_SCALE := 0.55
const SIDE_PAD := 24.0 ## folga de cada lado da janela
const SLOT := 52.0
const SLOT_GAP := 6.0
const PAD := 6.0
const SEP := 16.0 ## entre grupos (com a divisória no meio)
const BORDER := 6.0 ## da placa até o miolo (HudKit.plate)
const HEIGHT := BORDER * 2.0 + PAD * 2.0 + SLOT
const BOTTOM := 10.0 ## folga até a borda de baixo da tela
const FIRE_FLASH := 0.18
## Golpes com recarga menor que isto (Brasa: 0,52 s) não mostram persiana nem lampejo: piscariam sem parar.
const QUICK_CD := 0.8
const FRENZY := "syn_frenzy"
const FRENZY_TINT := Color("a07cff") ## tipo Dragão (data/type_color.json)
## id, título, vagas (-1 = max_dmg, -2 = max_buf, -3 = max_stat do jogador), opcional (some quando vazio), largura fixa (0 = vagas)
const GROUPS: Array[Dictionary] = [
	{"id": "attacks", "title": "Ataques", "slots": -1},
	{"id": "buffs", "title": "Potenciadores", "slots": -2},
	{"id": "stats", "title": "Melhorias", "slots": -3},
	{"id": "aim", "title": "Mira", "slots": 1},
]

var _sig := -1
var _stat_info: Dictionary = {}
# Grupos visíveis nesta montagem.
var _group_x := PackedFloat32Array()
var _group_w := PackedFloat32Array()
var _group_title := PackedStringArray()
# Vagas em arrays paralelos (poucas, remontadas só quando a composição muda).
var _slot_x := PackedFloat32Array()
var _slot_kind := PackedStringArray() ## "", "move", "stat", "aim"
var _slot_id := PackedStringArray()
var _slot_icon: Array[Texture2D] = []
var _slot_tint := PackedColorArray()
var _slot_lvl := PackedInt32Array()
var _slot_max := PackedInt32Array()
var _slot_label := PackedStringArray()
var _slot_evolved := PackedByteArray()
var _slot_cd := PackedInt32Array() ## recarga em degraus de 2 px
var _slot_cd_secs := PackedFloat32Array() ## recarga do golpe em s, com a do jogador (cd_mul)
var _slot_flash := PackedFloat32Array()
var _slot_stacks := PackedInt32Array() ## potenciador: acúmulos de agora
var _slot_stack_max := PackedInt32Array()
var _slot_time := PackedInt32Array() ## potenciador: tempo que falta em degraus de 2 px da barra
var _slot_dur := PackedFloat32Array() ## potenciador: duração total em s
var _slot_secs := PackedInt32Array() ## potenciador: segundos que faltam (inteiro, para o texto)
var _slot_tier := PackedInt32Array() ## raridade do golpe/potenciador (0 = Comum, sem marca)
var _slot_rare := PackedColorArray() ## cor da raridade, lida na montagem (o desenho não consulta dados)
var _width := 0.0
var _k := 1.0 ## escala da dock (1 = tamanho cheio)


func _ready() -> void:
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_top = -BOTTOM - HEIGHT
	offset_bottom = -BOTTOM
	for spec: Dictionary in LevelOffer.STATS:
		_stat_info[str(spec["id"])] = spec


## Vagas como aparecem: [{kind, id, label}] (para os checks).
func slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in _slot_kind.size():
		out.append({"kind": _slot_kind[i], "id": _slot_id[i], "label": _slot_label[i], "lvl": _slot_lvl[i], "max": _slot_max[i], "tier": _slot_tier[i]})
	return out


func tick(delta: float) -> void:
	var p: Node = hud.player
	var bag: Node = hud.bag
	if p == null:
		return
	var dirty := false
	var sig := _signature(p, bag)
	if sig != _sig:
		_sig = sig
		_rebuild(p, bag)
		dirty = true
	var live: Buffs = p.get("buffs")
	for i in _slot_kind.size():
		if _slot_kind[i] == "stat":
			if _slot_id[i] == FRENZY:
				dirty = _tick_frenzy(i, p) or dirty
			continue
		if _slot_kind[i] == "buff" and live != null:
			var stacks: int = live.stacks_of(StringName(_slot_id[i]))
			var left: float = live.time_left(StringName(_slot_id[i]))
			var bar := ceili(left / maxf(0.1, _slot_dur[i]) * (SLOT - 4.0) / HudKit.PX) if stacks > 0 else 0
			var secs := ceili(left) if stacks > 0 else 0
			if stacks != _slot_stacks[i] or bar != _slot_time[i] or secs != _slot_secs[i]:
				_slot_stacks[i] = stacks
				_slot_time[i] = bar
				_slot_secs[i] = secs
				dirty = true
			continue
		if _slot_kind[i] != "move" or _slot_cd_secs[i] < QUICK_CD:
			continue
		var cd := float(p.call("cooldown_frac", _slot_id[i])) if p.has_method("cooldown_frac") else 0.0
		var step := ceili(cd * (SLOT - 4.0) / HudKit.PX)
		if step != _slot_cd[i]:
			if step > _slot_cd[i] + 4:
				_slot_flash[i] = FIRE_FLASH
			_slot_cd[i] = step
			dirty = true
		if _slot_flash[i] > 0.0:
			_slot_flash[i] = maxf(0.0, _slot_flash[i] - delta)
			dirty = true
	if dirty:
		queue_redraw()


## Frenesi: acúmulos de agora e o tempo que falta (em degraus de 2 px da barra), lidos do jogador; true se mudou.
func _tick_frenzy(i: int, p: Node) -> bool:
	var nv: Variant = p.get("frenzy_n")
	var tv: Variant = p.get("frenzy_t")
	var n := int(nv) if nv != null else 0
	var dur := float(Balance.syn["frenzy_dur"])
	var bar := ceili(float(tv) / maxf(0.1, dur) * (SLOT - 4.0) / HudKit.PX) if n > 0 and tv != null else 0
	if n == _slot_stacks[i] and bar == _slot_time[i]:
		return false
	_slot_stacks[i] = n
	_slot_time[i] = bar
	return true


## Assinatura da composição: golpes (id, nível, evolução), melhorias (id, pilha) e o modo da mira.
func _signature(p: Node, bag: Node) -> int:
	var sig := 17
	if bag:
		var moves: Array = bag.get("moves")
		for item in moves:
			var move: Dictionary = item
			sig = sig * 31 + str(move.get("id", "")).hash()
			sig = sig * 31 + int(move.get("lvl", 1)) * 2 + (1 if bool(move.get("evolved", false)) else 0)
			sig = sig * 31 + int(move.get("tier", 0))
		var held: Array = bag.get("buffs")
		for item in held:
			var buff: Dictionary = item
			sig = sig * 31 + str(buff.get("id", "")).hash()
			sig = sig * 31 + int(buff.get("lvl", 1)) * 8 + int(buff.get("stacks", 0))
			sig = sig * 31 + int(buff.get("tier", 0))
	var order: Array = p.get("stat_order")
	var stacks: Dictionary = p.get("stat_stacks")
	for id in order:
		sig = sig * 31 + str(id).hash() + int(stacks.get(id, 0))
	sig = sig * 31 + int(p.get("max_dmg")) * 100 + int(p.get("max_buf")) * 10 + int(p.get("max_stat")) + int(view_size().x) * 1000
	sig = sig * 31 + (1 if bool(p.get("aim_mouse")) else 2)
	return sig


func _rebuild(p: Node, bag: Node) -> void:
	_group_x.clear()
	_group_w.clear()
	_group_title.clear()
	_slot_x.clear()
	_slot_kind.clear()
	_slot_id.clear()
	_slot_icon.clear()
	_slot_tint.clear()
	_slot_lvl.clear()
	_slot_max.clear()
	_slot_label.clear()
	_slot_evolved.clear()
	_slot_cd.clear()
	_slot_cd_secs.clear()
	_slot_flash.clear()
	_slot_stacks.clear()
	_slot_stack_max.clear()
	_slot_time.clear()
	_slot_dur.clear()
	_slot_secs.clear()
	_slot_tier.clear()
	_slot_rare.clear()
	var moves: Array = bag.get("moves") if bag else []
	var held: Array = bag.get("buffs") if bag else []
	var x := BORDER + PAD
	for spec: Dictionary in GROUPS:
		var id := str(spec["id"])
		var count := int(spec["slots"])
		if count == -1:
			count = int(p.get("max_dmg"))
		elif count == -2:
			count = int(p.get("max_buf"))
		elif count == -3:
			count = int(p.get("max_stat"))
		if bool(spec.get("optional", false)) and not _has_kind(moves, "buff"):
			continue
		if not _group_x.is_empty():
			x += SEP
		_group_x.append(x)
		_group_title.append(str(spec["title"]).to_upper())
		var first := _slot_kind.size()
		for n in count:
			_add_slot(x + float(n) * (SLOT + SLOT_GAP))
		_fill_group(id, first, count, held if id == "buffs" else moves, p)
		var w := float(count) * SLOT + float(count - 1) * SLOT_GAP
		_group_w.append(w)
		x += w
	_width = x + PAD + BORDER
	# Cabe na janela: com muitas vagas a dock inteira encolhe (degraus de 5% para o desenho de pixels não borrar à toa).
	_k = 1.0
	var avail := view_size().x - SIDE_PAD * 2.0
	if _width > avail and avail > 0.0:
		_k = clampf(floorf(avail / _width * 20.0) / 20.0, MIN_SCALE, 1.0)
	offset_left = -roundf(_width * _k * 0.5)
	offset_right = offset_left + roundf(_width * _k)
	offset_top = -BOTTOM - roundf(HEIGHT * _k)
	queue_redraw()


func _add_slot(x: float) -> void:
	_slot_x.append(x)
	_slot_kind.append("")
	_slot_id.append("")
	_slot_icon.append(null)
	_slot_tint.append(Color.WHITE)
	_slot_lvl.append(0)
	_slot_max.append(0)
	_slot_label.append("")
	_slot_evolved.append(0)
	_slot_cd.append(0)
	_slot_cd_secs.append(0.0)
	_slot_flash.append(0.0)
	_slot_stacks.append(0)
	_slot_stack_max.append(0)
	_slot_time.append(0)
	_slot_dur.append(1.0)
	_slot_secs.append(0)
	_slot_tier.append(0)
	_slot_rare.append(Color.WHITE)


func _fill_group(id: String, first: int, count: int, moves: Array, p: Node) -> void:
	var i := first
	match id:
		"attacks", "buffs":
			for item in moves:
				var move: Dictionary = item
				if i >= first + count:
					continue
				var type_id := str(move.get("type", "normal"))
				_slot_kind[i] = "buff" if id == "buffs" else "move"
				_slot_stack_max[i] = int(move.get("stacks", 0))
				_slot_dur[i] = float(move.get("dur", 7.0))
				_slot_id[i] = str(move.get("id", ""))
				_slot_icon[i] = UiIcons.emblem(type_id, str(move.get("kind", "")))
				_slot_tint[i] = UiIcons.type_color(type_id)
				_slot_lvl[i] = int(move.get("lvl", 1))
				_slot_max[i] = int(move.get("max_lvl", 1))
				_slot_label[i] = "%d/%d" % [_slot_lvl[i], _slot_max[i]]
				_slot_evolved[i] = 1 if bool(move.get("evolved", false)) else 0
				_slot_tier[i] = clampi(int(move.get("tier", 0)), 0, CardRarity.MAX_TIER)
				_slot_rare[i] = CardRarity.info(_slot_tier[i])["color"]
				var orbit := str(move.get("kind", "")) == "orbit"
				_slot_cd_secs[i] = 0.0 if orbit else float(move.get("cd", 0.6)) * float(p.get("cd_mul"))
				i += 1
		"stats":
			var order: Array = p.get("stat_order")
			var stacks: Dictionary = p.get("stat_stacks")
			for sid in order:
				if i >= first + count:
					break
				var n := int(stacks.get(sid, 0))
				var cap := int((_stat_info.get(str(sid), {}) as Dictionary).get("max", 0))
				_slot_kind[i] = "stat"
				_slot_id[i] = str(sid)
				_slot_icon[i] = UiIcons.stat_icon(str(UiIcons.STAT_ICON.get(str(sid), "heart")))
				_slot_lvl[i] = n
				_slot_max[i] = cap
				_slot_label[i] = ("%d/%d" % [n, cap]) if cap > 0 else "×%d" % n
				_slot_stack_max[i] = int(Balance.syn["frenzy_max"]) if str(sid) == FRENZY else 0
				i += 1
		"aim":
			_slot_kind[i] = "aim"
			_slot_id[i] = "mouse" if bool(p.get("aim_mouse")) else "auto"
			_slot_label[i] = "MOUSE" if bool(p.get("aim_mouse")) else "AUTO"


func _has_kind(moves: Array, kind: String) -> bool:
	for item in moves:
		if str((item as Dictionary).get("kind", "")) == kind:
			return true
	return false


func _draw() -> void:
	if _width <= 0.0:
		return
	HudKit.paint(_paint)


## Uma passada (HudKit.pass_id). Na das formas, as vagas vão em três camadas (fundos, ícones, por cima) para
## os retângulos não se intercalarem com as texturas dos ícones (cada troca é uma chamada de desenho).
func _paint() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(_k, _k))
	# Plaquinhas com o nome dos grupos, presas em cima da barra (atrás dela).
	for g in _group_x.size():
		var tw := HudKit.text_width(UiStyle.bold, _group_title[g], 8) + 14.0
		var tab := Rect2(roundf(_group_x[g] + (_group_w[g] - tw) * 0.5), -12.0, tw, 18.0)
		if HudKit.shapes():
			draw_rect(tab, HudKit.INK)
			draw_rect(tab.grow(-HudKit.PX), HudKit.WOOD_LO)
			draw_rect(Rect2(tab.position + Vector2(HudKit.PX, HudKit.PX), Vector2(tw - HudKit.PX * 2.0, HudKit.PX)), HudKit.GRAIN)
		HudKit.text(self, UiStyle.bold, Vector2(tab.position.x + 7.0, -2.0), _group_title[g], 8, UiStyle.MUTED, 0, 0)
	HudKit.plate(self, Rect2(0, 0, _width, HEIGHT))
	if HudKit.shapes():
		# Divisórias de madeira entre os grupos.
		for g in range(1, _group_x.size()):
			var sx := _group_x[g] - SEP * 0.5 - HudKit.PX
			draw_rect(Rect2(sx - HudKit.PX, BORDER, HudKit.PX * 4.0, HEIGHT - BORDER * 2.0), HudKit.INK)
			draw_rect(Rect2(sx, BORDER, HudKit.PX * 2.0, HEIGHT - BORDER * 2.0), HudKit.WOOD)
		for layer in 3:
			_slots_layer(layer)
	else:
		_slots_layer(3)


## Camada 0: fundos; 1: ícones; 2: o que vai por cima (recarga, níveis, bordas); 3: textos.
func _slots_layer(layer: int) -> void:
	var y := BORDER + PAD
	for i in _slot_kind.size():
		var r := Rect2(_slot_x[i], y, SLOT, SLOT)
		match _slot_kind[i]:
			"move":
				_paint_move(i, r, layer)
			"buff":
				_paint_buff(i, r, layer)
			"stat":
				_paint_stat(i, r, layer)
			"aim":
				_paint_aim(i, r, layer)
			_:
				if layer == 0:
					_paint_empty(r)


func _paint_empty(r: Rect2) -> void:
	HudKit.well(self, r, Color(HudKit.WELL, 0.75))
	var c := r.get_center()
	draw_rect(Rect2(c.x - HudKit.PX * 3.0, c.y - HudKit.PX * 0.5, HudKit.PX * 6.0, HudKit.PX), Color(UiStyle.EDGE, 0.8))
	draw_rect(Rect2(c.x - HudKit.PX * 0.5, c.y - HudKit.PX * 3.0, HudKit.PX, HudKit.PX * 6.0), Color(UiStyle.EDGE, 0.8))


func _paint_move(i: int, r: Rect2, layer: int) -> void:
	var tint := _slot_tint[i]
	var ready := _slot_cd[i] <= 0
	var lvl := _slot_lvl[i]
	var top := _slot_max[i]
	var pips := top > 0 and top <= 6
	match layer:
		0:
			HudKit.well(self, r, tint.darkened(0.78), UiStyle.GOLD if _slot_evolved[i] == 1 else HudKit.INK)
		1:
			HudKit.icon(self, _slot_icon[i], Vector2(r.position.x + 10.0, r.position.y + 5.0), 32.0)
		2:
			# Persiana de recarga (de cima para baixo, encolhe até sumir).
			if not ready:
				var h := float(_slot_cd[i]) * HudKit.PX
				draw_rect(Rect2(r.position + Vector2(HudKit.PX, HudKit.PX), Vector2(r.size.x - HudKit.PX * 2.0, h)), Color(0.0, 0.0, 0.0, 0.58))
				draw_rect(Rect2(r.position.x + HudKit.PX, r.position.y + HudKit.PX + h, r.size.x - HudKit.PX * 2.0, HudKit.PX), Color(tint.lightened(0.4), 0.8))
			# Nível em pontos (até 6; acima disso, "n/m" na camada de texto).
			if pips:
				var pw := 6.0
				var total := float(top) * (pw + HudKit.PX) - HudKit.PX
				var px0 := roundf(r.position.x + (r.size.x - total) * 0.5)
				var py := r.end.y - 9.0
				draw_rect(Rect2(px0 - HudKit.PX, py - HudKit.PX, total + HudKit.PX * 2.0, 4.0 + HudKit.PX * 2.0), HudKit.INK)
				for n in top:
					draw_rect(Rect2(px0 + float(n) * (pw + HudKit.PX), py, pw, 4.0), UiStyle.GOLD if n < lvl else Color("3a3328"))
			# Borda: dourada se evoluiu, acesa no tipo quando pronto, lampejo quando o golpe sai.
			if _slot_evolved[i] == 1:
				draw_rect(r.grow(-HudKit.PX * 0.5), UiStyle.GOLD, false, HudKit.PX)
				_star(Vector2(r.end.x - HudKit.PX * 4.0, r.position.y + HudKit.PX))
			elif ready:
				draw_rect(r.grow(-HudKit.PX * 1.5), Color(tint.lightened(0.35), 0.9), false, HudKit.PX)
			if _slot_flash[i] > 0.0:
				draw_rect(r.grow(HudKit.PX * 0.5), Color(1, 1, 1, _slot_flash[i] / FIRE_FLASH), false, HudKit.PX)
			if _slot_tier[i] > 0:
				_gem(r.position + Vector2(HudKit.PX, HudKit.PX), _slot_rare[i])
		3:
			if not pips:
				HudKit.text(self, UiStyle.bold, Vector2(r.get_center().x, r.end.y - 4.0), _slot_label[i], 8, UiStyle.GOLD, 1, 0)


## Potenciador: emblema (apagado sem acúmulo), pontos de nível dourados no pé (como os golpes), coluna de acúmulos ativos
## na margem esquerda, barra do tempo que falta em cima e os segundos no canto.
func _paint_buff(i: int, r: Rect2, layer: int) -> void:
	var tint := _slot_tint[i]
	var on := _slot_stacks[i] > 0
	match layer:
		0:
			HudKit.well(self, r, tint.darkened(0.78) if on else Color(HudKit.WELL, 0.75))
		1:
			HudKit.icon(self, _slot_icon[i], Vector2(r.position.x + 10.0, r.position.y + 5.0), 32.0, Color(1, 1, 1, 1.0 if on else 0.4))
		2:
			# Nível do potenciador em pontos dourados no pé, como nos golpes (acima de 6, "n/m" na camada de texto).
			var lvl_top := _slot_max[i]
			if lvl_top > 0 and lvl_top <= 6:
				var pw := 6.0
				var total := float(lvl_top) * (pw + HudKit.PX) - HudKit.PX
				var px0 := roundf(r.position.x + (r.size.x - total) * 0.5)
				var py := r.end.y - 9.0
				draw_rect(Rect2(px0 - HudKit.PX, py - HudKit.PX, total + HudKit.PX * 2.0, 4.0 + HudKit.PX * 2.0), HudKit.INK)
				for n in lvl_top:
					draw_rect(Rect2(px0 + float(n) * (pw + HudKit.PX), py, pw, 4.0), UiStyle.GOLD if n < _slot_lvl[i] else Color("3a3328"))
			# Acúmulos ativos: coluna de pontos na margem esquerda, de baixo para cima, na cor do tipo.
			var top := _slot_stack_max[i]
			if top > 0:
				var step := 5.0 if top <= 6 else 4.0
				var py0 := r.position.y + 6.0
				draw_rect(Rect2(r.position.x + 2.0, py0 - HudKit.PX, 4.0 + HudKit.PX, float(top) * step - 1.0 + HudKit.PX * 2.0), HudKit.INK)
				for n in top:
					var lit := (top - 1 - n) < _slot_stacks[i]
					draw_rect(Rect2(r.position.x + 3.0, py0 + float(n) * step, 3.0, step - 2.0), tint.lightened(0.3) if lit else Color("3a3328"))
			if on:
				var w := float(_slot_time[i]) * HudKit.PX
				draw_rect(Rect2(r.position.x + HudKit.PX, r.position.y + HudKit.PX, minf(w, r.size.x - HudKit.PX * 2.0), HudKit.PX), Color(tint.lightened(0.4), 0.9))
				draw_rect(r.grow(-HudKit.PX * 1.5), Color(tint.lightened(0.35), 0.7), false, HudKit.PX)
			if _slot_tier[i] > 0:
				_gem(r.position + Vector2(HudKit.PX, HudKit.PX * 2.0), _slot_rare[i])
		3:
			if on:
				HudKit.text(self, UiStyle.bold, Vector2(r.end.x - 4.0, r.position.y + 12.0), "%ds" % _slot_secs[i], 8, UiStyle.TEXT, 2, 0)
			if _slot_max[i] > 6:
				HudKit.text(self, UiStyle.bold, Vector2(r.get_center().x, r.end.y - 4.0), _slot_label[i], 8, UiStyle.GOLD, 1, 0)


func _paint_stat(i: int, r: Rect2, layer: int) -> void:
	var rage := _slot_id[i] == FRENZY and _slot_stacks[i] > 0
	match layer:
		0:
			HudKit.well(self, r, FRENZY_TINT.darkened(0.78) if rage else Color("15211b"))
		1:
			HudKit.icon(self, _slot_icon[i], Vector2(r.position.x + 14.0, r.position.y + 6.0), 24.0)
		2:
			if rage:
				# Frenesi aceso: barra do tempo em cima, um ponto por acúmulo à direita do ícone e a borda roxa.
				var w := float(_slot_time[i]) * HudKit.PX
				draw_rect(Rect2(r.position.x + HudKit.PX, r.position.y + HudKit.PX, minf(w, r.size.x - HudKit.PX * 2.0), HudKit.PX), Color(FRENZY_TINT.lightened(0.4), 0.9))
				var top := _slot_stack_max[i]
				var px := r.end.x - 8.0
				var py0 := r.position.y + 6.0
				draw_rect(Rect2(px - HudKit.PX, py0 - HudKit.PX, 4.0 + HudKit.PX * 2.0, float(top) * 5.0 - 1.0 + HudKit.PX * 2.0), HudKit.INK)
				for n in top:
					var lit := (top - 1 - n) < _slot_stacks[i]
					draw_rect(Rect2(px, py0 + float(n) * 5.0, 4.0, 4.0), FRENZY_TINT.lightened(0.3) if lit else Color("3a3328"))
				draw_rect(r.grow(-HudKit.PX * 1.5), Color(FRENZY_TINT.lightened(0.35), 0.8), false, HudKit.PX)
		3:
			HudKit.text(self, UiStyle.bold, Vector2(r.get_center().x, r.end.y - 7.0), _slot_label[i], 10, UiStyle.TEXT, 1, 0)


func _paint_aim(i: int, r: Rect2, layer: int) -> void:
	if layer == 0 or layer == 3:
		HudKit.keycap(self, Vector2(r.position.x + 16.0, r.position.y + 6.0), "Q", 10)
	if layer == 3:
		HudKit.text(self, UiStyle.bold, Vector2(r.get_center().x, r.end.y - 9.0), _slot_label[i], 8, UiStyle.TEXT, 1, 0)


## Gema da raridade no canto do golpe (Incomum a Lendário, na cor dela): losango de 5 × 5 px de arte com contorno.
func _gem(at: Vector2, col: Color) -> void:
	var p := HudKit.PX
	draw_rect(Rect2(at + Vector2(p, 0), Vector2(p * 3.0, p * 5.0)), HudKit.INK)
	draw_rect(Rect2(at + Vector2(0, p), Vector2(p * 5.0, p * 3.0)), HudKit.INK)
	draw_rect(Rect2(at + Vector2(p * 2.0, p), Vector2(p, p * 3.0)), col)
	draw_rect(Rect2(at + Vector2(p, p * 2.0), Vector2(p * 3.0, p)), col)
	draw_rect(Rect2(at + Vector2(p * 2.0, p), Vector2(p, p)), col.lightened(0.6))


## Estrelinha de 3 × 3 px de arte (golpe evoluído).
func _star(at: Vector2) -> void:
	var p := HudKit.PX
	draw_rect(Rect2(at + Vector2(p, 0), Vector2(p, p * 3.0)), HudKit.INK)
	draw_rect(Rect2(at + Vector2(0, p), Vector2(p * 3.0, p)), HudKit.INK)
	draw_rect(Rect2(at + Vector2(p, p), Vector2(p, p)), Color.WHITE)
