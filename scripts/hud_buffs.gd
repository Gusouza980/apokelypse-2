extends HudPiece

## Painel de buffs ativos (plano 2026-12-11-correcoes-2, item 3). Coluna de fichas no canto de cima à direita, abaixo do
## clima e do aviso de medalha (hud_weather.gd 150 + 44; hud_medal.gd 202 + 50), encostada na direita: é a faixa livre da
## tela (à esquerda ficam o cartão do parceiro, o radar e os companheiros; embaixo e no meio, a dock).
## Uma ficha por efeito benéfico temporário ou condicional no jogador, na ordem fixa de CATS (os potenciadores na ordem em
## que foram lançados na run): ícone 12 × 12 em 24 px, nome e acúmulos (×n) na linha de cima, efeito curto e segundos
## na de baixo, e o fio do tempo que esvazia. Condicionais (Chama, Metrônomo, Sino de Fuga) não têm tempo nem fio.
## Mais de MAX_CHIPS: as primeiras MAX_CHIPS − 1 e uma ficha "+n". Sem buff, a peça some.
##
## Custo: por quadro, lê ~20 números do jogador (sem alocar) e monta uma assinatura inteira da composição (categoria,
## chave e acúmulos de cada ficha). Os textos só são refeitos quando a assinatura muda; os segundos, quando o segundo
## muda; o fio anda em degraus de 2 px. Só redesenha quando algo disso muda (ou no piscar dos últimos BLINK s).

const RIGHT := 10.0
const TOP := 258.0
const W := 196.0
const H := 34.0
const GAP := 4.0
const MORE_H := 20.0 ## ficha "+n"
const MAX_CHIPS := 6
const MAX_ENTRIES := 40
const ICON := 24.0
const TEXT_X := 34.0
const NAME_FONT := 8
const FX_FONT := 10
const BLINK := 3.0
const BAR_STEPS := 40 ## degraus do fio (cada um ≤ 2 px na ficha de 196)
const POLL := 0.25

## Categorias, na ordem da tela. `icon`: "stat:nome" (UiIcons.stat_icon), "type:id" (UiIcons.type_tag), "active:id"
## (ícone do item ativo), "held:id" (objeto equipável), "weather" (o do clima), "power" (ALTAR_ICON pelo poder),
## "buff" (o tipo do potenciador). `tint`: cor da ficha ("type:id", "#hex", ou vazio = a da fonte).
enum { C_ALTAR, C_SITE, C_BUFF, C_ALLY_BUFF, C_XSPEED, C_SHIELD, C_LURE, C_FRENZY, C_NITRO, C_GRIT, C_LEAF, C_SAND,
	C_WEATHER, C_BLAZE, C_METRO, C_ESCAPE, C_EXTREME, C_SPIN }
const CATS: Array[Dictionary] = [
	{"name": "", "icon": "power", "tint": ""}, # C_ALTAR: nome e cor do poder (data/world_specials.json)
	{"name": "", "icon": "", "tint": "#ff8ad8"}, # C_SITE: nome da bênção (SiteBoon.label); ícone do tipo favorecido
	{"name": "", "icon": "buff", "tint": ""}, # C_BUFF: nome do golpe (data/moves.json)
	{"name": "", "icon": "buff", "tint": ""}, # C_ALLY_BUFF: potenciador de companheiro que alcança o jogador
	{"name": "", "icon": "active:xspeed", "tint": ""},
	{"name": "", "icon": "active:shield", "tint": ""},
	{"name": "", "icon": "active:lure", "tint": ""},
	{"name": "Frenesi", "icon": "stat:frenzy", "tint": "type:dragon"},
	{"name": "Nitro", "icon": "stat:impulse", "tint": "type:fire"},
	{"name": "Revancha", "icon": "stat:grit", "tint": "type:normal", "fx": "GOLPES REFORÇADOS"},
	{"name": "Escudo de folhas", "icon": "stat:shield", "tint": "type:grass"},
	{"name": "Tempestade de areia", "icon": "type:ground", "tint": "type:ground"},
	{"name": "", "icon": "weather", "tint": ""}, # C_WEATHER: clima que favorece o tipo do jogador
	{"name": "Chama", "icon": "stat:blaze", "tint": "type:fire"},
	{"name": "", "icon": "held:metronome", "tint": ""},
	{"name": "", "icon": "held:escapebell", "tint": ""},
	{"name": "Ataque Rápido", "icon": "stat:dash", "tint": "type:normal"},
	{"name": "Giro Rápido", "icon": "stat:boot", "tint": "type:normal"},
]
const ALTAR_ICON := {"dmg": "fist", "spd": "boot", "mag": "magnet", "cd": "clock"}
## Rótulos curtos dos canais dos potenciadores (Buffs.ATK … Buffs.REGEN).
const CHANNEL_LABEL: Array[String] = ["ATQ", "ATQ FÍS", "ATQ ESP", "VEL", "DEF", "REGEN"]

var redraws := 0 ## quantas vezes a peça pediu redesenho (checks: zero com nada mudando)

var _held: Node
var _actives: ActiveBag
var _poll := 0.0
var _species := -1
var _ty_a := -1
var _ty_b := -1
var _type_a := ""
var _type_b := ""
var _sand_full := 0.0
var _spin_full := 0.0
var _sig := 0
var _clock := 0.0
var _s_w := 0.0 ## largura do "s" dos segundos

# Entradas desta leitura (arrays paralelos de capacidade fixa).
var _e_cat := PackedInt32Array()
var _e_key := PackedInt32Array()
var _e_n := PackedInt32Array()
var _e_left := PackedFloat32Array() ## -1 = condicional (sem tempo)
var _e_dur := PackedFloat32Array()
var _e_src: Array[Buffs] = []
var _e_si := PackedInt32Array()
var _e_part := PackedInt32Array() ## qual efeito do potenciador esta ficha mostra (um por canal, tipo ou defesa)
var _count := 0

# Fichas à mostra (montadas quando a assinatura muda).
var _shown := 0
var _more := 0 ## quantas ficaram de fora (ficha "+n")
var _more_label := ""
var _s_name := PackedStringArray()
var _s_fx := PackedStringArray()
var _s_stacks := PackedStringArray()
var _s_icon: Array[Texture2D] = []
var _s_tint := PackedColorArray()
var _s_secs := PackedInt32Array()
var _s_label := PackedStringArray()
var _s_bar := PackedInt32Array()
var _s_dim := PackedByteArray()


func _ready() -> void:
	anchor_left = 1.0
	anchor_right = 1.0
	offset_left = -RIGHT - W
	offset_right = -RIGHT
	offset_top = TOP
	offset_bottom = TOP
	_e_cat.resize(MAX_ENTRIES)
	_e_key.resize(MAX_ENTRIES)
	_e_n.resize(MAX_ENTRIES)
	_e_left.resize(MAX_ENTRIES)
	_e_dur.resize(MAX_ENTRIES)
	_e_src.resize(MAX_ENTRIES)
	_e_si.resize(MAX_ENTRIES)
	_e_part.resize(MAX_ENTRIES)
	_s_name.resize(MAX_CHIPS)
	_s_fx.resize(MAX_CHIPS)
	_s_stacks.resize(MAX_CHIPS)
	_s_icon.resize(MAX_CHIPS)
	_s_tint.resize(MAX_CHIPS)
	_s_secs.resize(MAX_CHIPS)
	_s_label.resize(MAX_CHIPS)
	_s_bar.resize(MAX_CHIPS)
	_s_dim.resize(MAX_CHIPS)
	_s_w = HudKit.text_width(UiStyle.bold, "s", FX_FONT)
	visible = false


# ---------------------------------------------------------------- leitura (para checks)

## Fichas à mostra: `NOME|EFEITO|×n|12s` na ordem da tela (a ficha "+n" entra como "+n").
func chip_texts() -> Array[String]:
	var out: Array[String] = []
	for i in _shown:
		out.append("%s|%s|%s|%s" % [_s_name[i], _s_fx[i], _s_stacks[i], (_s_label[i] + "s") if _s_label[i] != "" else ""])
	if _more > 0:
		out.append(_more_label)
	return out


## Segundos que faltam em cada ficha à mostra (-1 = condicional).
func chip_secs() -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in _shown:
		out.append(_s_secs[i])
	return out


# ---------------------------------------------------------------- tique

func tick(delta: float) -> void:
	var p: Node = hud.player
	if p == null:
		if visible:
			visible = false
		return
	if _held == null or not is_instance_valid(_held) or _actives == null or not is_instance_valid(_actives):
		_poll -= delta
		if _poll <= 0.0:
			_poll = POLL
			_held = p.get_node_or_null("HeldBag")
			_actives = p.get_node_or_null("ActiveBag") as ActiveBag
	var sp := int(p.get(&"species"))
	if sp != _species:
		_species = sp
		_read_types(p)
	_count = _collect(p)
	var sig := _signature()
	var dirty := false
	if sig != _sig:
		_sig = sig
		_rebuild()
		dirty = true
	if _shown == 0 and _more == 0:
		return
	_clock += delta
	for i in _shown:
		var left := _e_left[i]
		var secs := -1
		var bar := BAR_STEPS
		var dim := 0
		if left >= 0.0:
			secs = ceili(left)
			bar = int(floorf(clampf(left / maxf(0.1, _e_dur[i]), 0.0, 1.0) * float(BAR_STEPS)))
			dim = 1 if left < BLINK and fmod(_clock * 3.0, 1.0) < 0.4 else 0
		if secs != _s_secs[i]:
			_s_secs[i] = secs
			_s_label[i] = str(secs) if secs >= 0 else ""
			dirty = true
		if bar != _s_bar[i] or dim != _s_dim[i]:
			_s_bar[i] = bar
			_s_dim[i] = dim
			dirty = true
	if dirty:
		redraws += 1
		queue_redraw()


## Tipos da espécie (índices de Journal.types e ids), lidos quando a espécie muda.
func _read_types(p: Node) -> void:
	var mon: Dictionary = p.call(&"_mon", _species) if p.has_method(&"_mon") else {}
	var ty: Array = mon.get("types", [])
	_type_a = str(ty[0]) if ty.size() > 0 else ""
	_type_b = str(ty[1]) if ty.size() > 1 else ""
	_ty_a = Journal.types.find(_type_a) if _type_a != "" else -1
	_ty_b = Journal.types.find(_type_b) if _type_b != "" else -1


func _add(cat: int, key: int, n: int, left: float, dur: float, src: Buffs = null, si := 0, part := 0) -> void:
	if _count >= MAX_ENTRIES:
		return
	_e_cat[_count] = cat
	_e_key[_count] = key
	_e_n[_count] = n
	_e_left[_count] = left
	_e_dur[_count] = dur
	_e_src[_count] = src
	_e_si[_count] = si
	_e_part[_count] = part
	_count += 1


## Lê tudo o que está ativo agora, na ordem de CATS. Sem alocar.
func _collect(p: Node) -> int:
	_count = 0
	var power := int(p.get(&"power"))
	if power >= 0 and power < Specials.power_name.size():
		_add(C_ALTAR, power, 0, float(p.get(&"power_t")), Specials.power_time)
	if SiteBoon.on():
		# Uma ficha por bônus da bênção (Dança da Lua: o tipo favorecido e os outros).
		var site_parts := 2 if SiteBoon.type_id != "" and SiteBoon.mul("") > 1.0 else 1
		for part in site_parts:
			_add(C_SITE, SiteBoon.label.hash() * 4 + part, 0, SiteBoon.left, maxf(SiteBoon.total, 0.1), null, 0, part)
	var buffs: Buffs = p.get(&"buffs")
	if buffs != null:
		for i in buffs.source_count():
			if buffs.source_stacks(i) > 0:
				# Uma ficha por efeito do potenciador (Dança da Lua: um por atributo).
				for part in _buff_part_count(buffs, i):
					_add(C_BUFF, buffs.source_id(i).hash() * 8 + part, buffs.source_stacks(i), buffs.source_time(i), buffs.source_dur(i), buffs, i, part)
		for k in buffs.link_count():
			var other := buffs.linked(k)
			if other == null:
				continue
			for i in other.source_count():
				if other.source_stacks(i) > 0:
					for part in _buff_part_count(other, i):
						_add(C_ALLY_BUFF, (other.source_id(i).hash() * 8 + k) * 8 + part, other.source_stacks(i), other.source_time(i), other.source_dur(i), other, i, part)
	var xs := float(p.get(&"xspeed_t"))
	if xs > 0.0:
		_add(C_XSPEED, 0, 0, xs, _active_dur("xspeed"))
	var sh := float(p.get(&"shield_t"))
	if sh > 0.0:
		_add(C_SHIELD, 0, 0, sh, _active_dur("shield"))
	if _actives != null and _actives.lure_t > 0.0:
		_add(C_LURE, 0, 0, _actives.lure_t, _active_dur("lure"))
	var fn := int(p.get(&"frenzy_n"))
	if fn > 0:
		_add(C_FRENZY, 0, fn, float(p.get(&"frenzy_t")), float(Balance.syn["frenzy_dur"]))
	var nn := int(p.get(&"nitro_n"))
	if nn > 0:
		_add(C_NITRO, 0, nn, float(p.get(&"nitro_t")), float(Balance.evo["nitro_dur"]))
	var grit := int(p.get(&"grit"))
	if grit > 0:
		_add(C_GRIT, 0, grit, float(p.get(&"grit_t")), float(p.call(&"grit_time")))
	var leaf := int(p.get(&"leaf_shield"))
	if leaf > 0:
		_add(C_LEAF, 0, leaf, float(p.get(&"leaf_shield_t")), float(Balance.evo["shield_dur"]))
	if Weather.sand_boost_t > 0.0 and Weather.sand_speed_of(_ty_a, _ty_b) > 1.0:
		_sand_full = maxf(_sand_full, Weather.sand_boost_t)
		_add(C_SAND, 0, 0, Weather.sand_boost_t, _sand_full)
	else:
		_sand_full = 0.0
	if Weather.is_active() and _weather_best() > 1.0:
		_add(C_WEATHER, Weather.kind.hash(), 0, Weather.left(), maxf(Weather.dur, 0.1))
	if float(p.call(&"blaze_mul")) > 1.0:
		_add(C_BLAZE, 0, 0, -1.0, 1.0)
	if _held != null:
		var metro := float(_held.get(&"metro_bonus"))
		if bool(_held.get(&"h_metro")) and metro > 0.0:
			_add(C_METRO, roundi(metro * 100.0), 0, -1.0, 1.0)
		if bool(_held.get(&"escape_on")):
			_add(C_ESCAPE, 0, 0, -1.0, 1.0)
	var ex := float(p.get(&"extreme_t"))
	if ex > 0.0:
		_add(C_EXTREME, 0, 0, ex, float(Balance.evo["extreme_dur"]))
	var spin := float(p.get(&"spin_t"))
	if spin > 0.0:
		_spin_full = maxf(_spin_full, spin) # a corrida do Giro Rápido tem duração fixa (SPIN_RUN): a maior vista
		_add(C_SPIN, 0, 0, spin, _spin_full)
	else:
		_spin_full = 0.0
	return _count


func _active_dur(id: String) -> float:
	var item := ActiveItems.index_of(id)
	return ActiveItems.durs[item] if item >= 0 else 1.0


## Maior multiplicador de dano do clima de agora para os tipos do jogador (1 = nenhum).
func _weather_best() -> float:
	var best := 1.0
	if _ty_a >= 0 and _ty_a < Weather.mult_idx.size():
		best = maxf(best, Weather.mult_idx[_ty_a])
	if _ty_b >= 0 and _ty_b < Weather.mult_idx.size():
		best = maxf(best, Weather.mult_idx[_ty_b])
	return best


func _signature() -> int:
	var sig := 17 + _count
	for i in _count:
		sig = sig * 31 + _e_cat[i]
		sig = sig * 31 + _e_key[i]
		sig = sig * 31 + _e_n[i]
	return sig * 31 + Weather.kind.hash()


# ---------------------------------------------------------------- montagem (só quando a composição muda)

func _rebuild() -> void:
	_more = 0
	_shown = _count
	if _count > MAX_CHIPS:
		_shown = MAX_CHIPS - 1
		_more = _count - _shown
		_more_label = "+%d" % _more
	for i in _shown:
		_fill(i)
		_s_secs[i] = -2 # força o rótulo dos segundos
		_s_bar[i] = -1
	visible = _shown > 0 or _more > 0
	var h := float(_shown) * (H + GAP) + (MORE_H if _more > 0 else 0.0)
	offset_bottom = TOP + h


func _fill(i: int) -> void:
	var cat := _e_cat[i]
	var spec: Dictionary = CATS[cat]
	var name := str(spec["name"])
	var fx := str(spec.get("fx", ""))
	var tint := _tint(str(spec["tint"]))
	var icon: Texture2D = null
	var icon_id := str(spec["icon"])
	var stacks := ""
	match cat:
		C_ALTAR:
			var pw := _e_key[i]
			name = Specials.power_name[pw]
			fx = Specials.power_desc[pw]
			tint = Specials.power_color[pw]
			icon = UiIcons.stat_icon(str(ALTAR_ICON.get(Specials.power_id[pw], "fist")))
		C_SITE:
			name = SiteBoon.label
			var ty := SiteBoon.type_id
			var all_pct := roundi((SiteBoon.mul("") - 1.0) * 100.0)
			if ty != "" and _e_part[i] == 0:
				icon = UiIcons.type_tag(ty)
				tint = UiIcons.type_color(ty)
				fx = "%s +%d%%" % [MoveText.type_name(ty), roundi((SiteBoon.mul(ty) - 1.0) * 100.0)]
			elif ty != "":
				icon = UiIcons.stat_icon("fist")
				fx = "OUTROS +%d%%" % all_pct
			else:
				icon = UiIcons.stat_icon("fist")
				fx = "DANO +%d%%" % all_pct
		C_BUFF, C_ALLY_BUFF:
			var src := _e_src[i]
			var si := _e_si[i]
			var ty := String(src.source_type(si))
			name = src.source_name(si)
			if cat == C_ALLY_BUFF:
				name += " (aliado)"
			icon = UiIcons.type_tag(ty)
			tint = UiIcons.type_color(ty)
			fx = _buff_fx(src, si, _e_part[i])
			if src.source_cap(si) > 1:
				stacks = "×%d" % src.source_stacks(si)
		C_XSPEED:
			icon = _active_icon("xspeed")
			tint = ActiveItems.color_of(ActiveItems.index_of("xspeed"))
			name = ActiveItems.names[ActiveItems.index_of("xspeed")]
			fx = "RECARGA -%d%%" % roundi((1.0 - ActiveItems.xspeed_mul) * 100.0)
		C_SHIELD:
			icon = _active_icon("shield")
			tint = ActiveItems.color_of(ActiveItems.index_of("shield"))
			name = ActiveItems.names[ActiveItems.index_of("shield")]
			fx = "INVULNERÁVEL"
		C_LURE:
			icon = _active_icon("lure")
			tint = ActiveItems.color_of(ActiveItems.index_of("lure"))
			name = ActiveItems.names[ActiveItems.index_of("lure")]
			fx = _fit_parts(PackedStringArray(["ATORDOA ×%d" % roundi(ActiveItems.lure_stun_mul), "CAPTURA +%d%%" % roundi(ActiveItems.lure_capture * 100.0)]))
		C_FRENZY:
			var n := _e_n[i]
			stacks = "×%d" % n
			fx = _fit_parts(PackedStringArray([
				"%s +%d%%" % [MoveText.type_name("dragon"), roundi(float(Balance.syn["frenzy_dmg"]) * float(n) * 100.0)],
				"VEL +%d%%" % roundi(float(Balance.syn["frenzy_spd"]) * float(n) * 100.0)]))
		C_NITRO:
			stacks = "×%d" % _e_n[i]
			fx = "VEL +%d%%" % roundi(float(Balance.evo["nitro_spd"]) * float(_e_n[i]) * 100.0)
		C_GRIT:
			stacks = "×%d" % _e_n[i]
		C_LEAF:
			stacks = "×%d" % _e_n[i]
			fx = "DANO -%d POR GOLPE" % roundi(float(Balance.evo["shield_cut"]) * float(_e_n[i]))
		C_SAND:
			fx = "VEL +%d%%" % roundi(Weather.f("sand_speed") * 100.0)
		C_WEATHER:
			var info: Dictionary = Weather.kinds.get(Weather.kind, {})
			name = str(info.get("name", ""))
			tint = Color(str(info.get("color", "#ffffff")))
			icon = UiIcons.stat_icon("wx_" + Weather.kind)
			var a := Weather.mult_idx[_ty_a] if _ty_a >= 0 and _ty_a < Weather.mult_idx.size() else 1.0
			var b := Weather.mult_idx[_ty_b] if _ty_b >= 0 and _ty_b < Weather.mult_idx.size() else 1.0
			var ty := _type_a if a >= b else _type_b
			fx = "%s +%d%%" % [MoveText.type_name(ty), roundi((maxf(a, b) - 1.0) * 100.0)]
		C_BLAZE:
			fx = _fit_parts(PackedStringArray(["%s +%d%%" % [MoveText.type_name("fire"), roundi((float(hud.player.call(&"blaze_mul")) - 1.0) * 100.0)], "VIDA BAIXA"]))
		C_METRO:
			var it := HeldItems.index_of("metronome")
			name = HeldItems.names[it]
			tint = HeldItems.color_of(it)
			icon = UiIcons.held_icon(it)
			fx = "DANO +%d%%" % _e_key[i]
		C_ESCAPE:
			var it := HeldItems.index_of("escapebell")
			name = HeldItems.names[it]
			tint = HeldItems.color_of(it)
			icon = UiIcons.held_icon(it)
			var spd := float(_held.call(&"param", "escape", "spd", 1.0)) if _held != null else 1.0
			fx = _fit_parts(PackedStringArray(["VEL +%d%%" % roundi((spd - 1.0) * 100.0), "VIDA BAIXA"]))
		C_EXTREME:
			fx = "VEL +%d%%" % roundi(float(Balance.evo["extreme_spd"]) * 100.0)
		C_SPIN:
			fx = "CORRIDA +%d%%" % roundi(float(hud.player.get(&"spin_boost")) * 100.0)
	if icon == null:
		icon = _icon_of(icon_id)
	_s_name[i] = _fit_name(name.to_upper(), W - TEXT_X - 6.0 - (HudKit.text_width(UiStyle.bold, stacks, NAME_FONT) + 4.0 if stacks != "" else 0.0))
	_s_fx[i] = fx.to_upper()
	_s_stacks[i] = stacks
	_s_icon[i] = icon
	_s_tint[i] = tint


func _active_icon(id: String) -> Texture2D:
	var item := ActiveItems.index_of(id)
	return UiIcons.stat_icon(ActiveItems.icons[item]) if item >= 0 else UiIcons.stat_icon("heart")


func _icon_of(icon_id: String) -> Texture2D:
	if icon_id.begins_with("stat:"):
		return UiIcons.stat_icon(icon_id.substr(5))
	if icon_id.begins_with("type:"):
		return UiIcons.type_tag(icon_id.substr(5))
	if icon_id.begins_with("active:"):
		return _active_icon(icon_id.substr(7))
	if icon_id.begins_with("held:"):
		return UiIcons.held_icon(HeldItems.index_of(icon_id.substr(5)))
	return UiIcons.stat_icon("heart")


func _tint(spec: String) -> Color:
	if spec.begins_with("type:"):
		return UiIcons.type_color(spec.substr(5))
	if spec.begins_with("#"):
		return Color(spec)
	return UiStyle.GOLD


## Quantos efeitos o potenciador tem (canais com quantia, bônus por tipo e defesa por tipo; no mínimo 1). Sem alocar.
func _buff_part_count(src: Buffs, si: int) -> int:
	var n := 0
	for c in Buffs.CHANNELS:
		if src.source_amount(si, c) > 0.0:
			n += 1
	n += src.source_type_boost(si).size() + src.source_def_type(si).size()
	return maxi(n, 1)


## O efeito número `part` do potenciador: os canais com quantia (n × quantia), depois o bônus por tipo e a defesa por tipo.
func _buff_fx(src: Buffs, si: int, part: int) -> String:
	var n := float(src.source_stacks(si))
	var parts := PackedStringArray()
	for c in Buffs.CHANNELS:
		var v := src.source_amount(si, c) * n
		if v <= 0.0:
			continue
		if c == Buffs.REGEN:
			parts.append("%s +%s/s" % [CHANNEL_LABEL[c], _one_decimal(v)])
		else:
			parts.append("%s +%d%%" % [CHANNEL_LABEL[c], roundi(v * 100.0)])
	var boost := src.source_type_boost(si)
	for t: Variant in boost:
		parts.append("%s +%d%%" % [MoveText.type_name(str(t)), roundi(float(boost[t]) * n * 100.0)])
	var guard := src.source_def_type(si)
	for t: Variant in guard:
		parts.append("DEF %s +%d%%" % [MoveText.type_name(str(t)), roundi(float(guard[t]) * n * 100.0)])
	if parts.is_empty() or part >= parts.size():
		return "ATIVO"
	return parts[part]


static func _one_decimal(v: float) -> String:
	return ("%.1f" % v).replace(".", ",")


## Junta as partes do efeito (separadas por espaço duplo) enquanto couberem ao lado dos segundos.
func _fit_parts(parts: PackedStringArray) -> String:
	var room := W - TEXT_X - 6.0 - HudKit.text_width(UiStyle.bold, "00s", FX_FONT) - 6.0
	var out := parts[0].to_upper()
	for k in range(1, parts.size()):
		var next := out + "  " + parts[k].to_upper()
		if HudKit.text_width(UiStyle.bold, next, FX_FONT) > room:
			break
		out = next
	return out


static func _fit_name(s: String, room: float) -> String:
	if HudKit.text_width(UiStyle.bold, s, NAME_FONT) <= room:
		return s
	var cut := s
	while cut.length() > 1 and HudKit.text_width(UiStyle.bold, cut + ".", NAME_FONT) > room:
		cut = cut.substr(0, cut.length() - 1).strip_edges()
	return cut + "."


# ---------------------------------------------------------------- desenho

func _draw() -> void:
	if _shown == 0 and _more == 0:
		return
	HudKit.paint(_paint)


func _paint() -> void:
	var PX := HudKit.PX
	var y := 0.0
	for i in _shown:
		var c := _s_tint[i]
		var r := Rect2(0.0, y, W, H)
		var dim := _s_dim[i] == 1
		if HudKit.shapes():
			draw_rect(Rect2(r.position + Vector2(PX, PX), r.size), HudKit.SHADOW)
			draw_rect(r, HudKit.INK)
			draw_rect(r.grow(-PX), c.darkened(0.66))
			draw_rect(Rect2(r.position.x + PX, r.position.y + PX, W - PX * 2.0, PX), c.darkened(0.25))
			# Poço do ícone.
			var well := Rect2(r.position.x + PX * 2.0, r.position.y + PX * 2.0, ICON + PX * 2.0, ICON + PX * 2.0)
			draw_rect(well, c.darkened(0.8))
			HudKit.icon(self, _s_icon[i], well.position + Vector2(PX, PX), ICON, Color(1, 1, 1, 0.5) if dim else Color.WHITE)
			# Fio do tempo que falta (condicional: sem fio).
			if _s_secs[i] >= 0:
				var fio := Rect2(r.position.x + TEXT_X, r.end.y - PX * 3.0, W - TEXT_X - PX * 3.0, PX)
				draw_rect(fio, Color(0, 0, 0, 0.45))
				var fill := floorf(fio.size.x * float(_s_bar[i]) / float(BAR_STEPS) / PX) * PX
				draw_rect(Rect2(fio.position, Vector2(fill, PX)), c.lightened(0.3))
		var name_ink := c.lightened(0.55)
		var fx_ink := UiStyle.TEXT
		if dim:
			name_ink = name_ink.darkened(0.45)
			fx_ink = fx_ink.darkened(0.45)
		HudKit.text(self, UiStyle.bold, Vector2(TEXT_X, y + 12.0), _s_name[i], NAME_FONT, name_ink, 0, 4)
		if _s_stacks[i] != "":
			HudKit.text(self, UiStyle.bold, Vector2(W - 6.0, y + 12.0), _s_stacks[i], NAME_FONT, UiStyle.GOLD, 2, 4)
		HudKit.text(self, UiStyle.bold, Vector2(TEXT_X, y + 25.0), _s_fx[i], FX_FONT, fx_ink, 0, 4)
		if _s_label[i] != "":
			# `12` e o "s" à parte, mais apagado (na fonte de pixel "25s" se lê "255", como na cápsula do altar).
			var t_ink := c.lightened(0.5) if not dim else c.darkened(0.2)
			HudKit.text(self, UiStyle.bold, Vector2(W - 6.0, y + 25.0), "s", FX_FONT, t_ink.darkened(0.35), 2, 4)
			HudKit.text(self, UiStyle.bold, Vector2(W - 6.0 - _s_w - PX, y + 25.0), _s_label[i], FX_FONT, t_ink, 2, 4)
		y += H + GAP
	if _more > 0:
		var tw := HudKit.text_width(UiStyle.bold, _more_label, FX_FONT) + PX * 8.0
		var r := Rect2(W - tw, y, tw, MORE_H)
		if HudKit.shapes():
			draw_rect(Rect2(r.position + Vector2(PX, PX), r.size), HudKit.SHADOW)
			draw_rect(r, HudKit.INK)
			draw_rect(r.grow(-PX), HudKit.PANEL)
			draw_rect(Rect2(r.position.x + PX, r.position.y + PX, tw - PX * 2.0, PX), HudKit.PANEL_HI)
		HudKit.text(self, UiStyle.bold, Vector2(r.get_center().x, y + 14.0), _more_label, FX_FONT, UiStyle.GOLD, 1, 4)
