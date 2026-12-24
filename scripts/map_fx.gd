class_name MapFx
extends RefCounted

## Mecânicas do chão dos mapas das fases (plano docs/plans/2026-12-11-mapas-interativos.md): o que o líquido do mapa e
## certas peças da decoração fazem com quem pisa nelas (água que deixa lento, pântano que envenena, musgo que atrasa, lava que queima...).
## Lê data/map_mechanics.json UMA vez por local (configure) e converte tudo em arrays tipados por código de efeito
## (índice do tipo em `kinds`); listas de imunidade viram máscaras de bits de tipo (bit = índice em Journal.types).
##
## Grade do chão: um int por tile da janela do ClearingMap (mesmo endereçamento toroidal: tile mod 128 × 80), com o código
## do efeito nos bits 16..23 e, nos bits 0..15, a máscara das 4 × 4 células de 8 px do tile que a pegada cobre. O
## ClearingMap carimba a grade junto com o terreno e a decoração de cada pedaço (stamp_*), então a consulta por inimigo é
## uma leitura de array (code_at), sem nó, sem Area2D e sem laço pelas poças. A pegada de uma peça só passa para o tile
## vizinho dentro do mesmo pedaço: assim, ao refazer uma vaga, nada de outra vaga fica para trás (perde-se no máximo uma
## lasca de 8 px na borda do pedaço).
## Estado estático, como o WorldGen: quem consulta (MapMechanics, checks) lê direto, sem alocar.

const PATH := "res://data/map_mechanics.json"
const Gen := preload("res://scripts/world_gen.gd")
const DECO := preload("res://scripts/scenery_deco.gd")
## Janela do ClearingMap (WIN_CW × WIN_CH pedaços de 16 × 16 tiles); tools/check_map_fx_water.gd confere que batem.
const WIN_CW := 8
const WIN_CH := 5
const WIN_TW := WIN_CW * 16
const WIN_TH := WIN_CH * 16
const SLOTS := WIN_CW * WIN_CH
const SUB := 8 ## lado da célula da máscara, px de mundo
const FULL := 0xFFFF
const NONE := 0 ## código 0 = chão comum
const _NO_CHUNK := 0x7FFFFFFF

## Medição (stress_horde --map_fx=0): sem mecânicas do chão; a água só freia quem anda sozinho, como antes da fatia.
static var force_off := false
## Disco do ClearingMap (fenda, arena do Mewtwo; xy centro, z raio, ≤ 0 sem disco): o chão de baixo não vale dentro dele.
static var veil := Vector3(0.0, 0.0, -1.0)
## Ligado quando o local tem algum efeito de chão (a run avulsa tem a água).
static var active := false
static var site := ""
static var text := ""
## Checagem da horda: cada inimigo é visto a cada `foe_check` tiques de física (escalonado por índice).
static var foe_check := 8
## A horda tem algo além da lentidão do líquido (que fica no WildEnemy.free_step)? Senão o laço dela nem roda.
static var foe_any := false
## Os selvagens sentem o chão do mapa? (map_mechanics.json `wild_feel_ground`.) Decisão do dono (2026-12-11): não, para a
## horda não ficar fraca; só as armadilhas (trap.gd) os afetam. Desligado, a horda e os selvagens em nó ignoram poças,
## água, lava, correnteza etc.
static var wild_feel := false
## Código do líquido do mapa (0 = o líquido não faz nada) e de cada célula da decoração (0 = nenhum).
static var liquid_code := NONE
static var cell_code := PackedByteArray()
## Código por tile inteiro (bloco `tiles` do local; Ilhas Espuma, SeafoamLayout.ground): gelo, gelo fino, correntezas e buraco.
const TILE_NAMES: Array[String] = ["", "ice", "thin", "east", "south", "deep", "hole"]
static var tile_code := PackedByteArray()
## Gelo: s para inverter a direção (0 = não escorrega) e quem tem firmeza.
static var slip_s := PackedFloat32Array([0.0])
static var slip_imm := PackedInt32Array([0])

## Por código (o índice 0 é o chão comum, tudo neutro).
static var names: Array[String] = [""]
static var slow_k := PackedFloat32Array([1.0])
static var slow_foe := PackedFloat32Array([1.0])
static var slow_hold := PackedFloat32Array([0.0])
static var slow_imm := PackedInt32Array([0])
static var swim_k := PackedFloat32Array([1.0])
static var swim_types := PackedInt32Array([0])
static var psn_pct := PackedFloat32Array([0.0])
static var psn_flat := PackedFloat32Array([0.0])
static var psn_every := PackedFloat32Array([0.0])
static var psn_secs := PackedFloat32Array([0.0])
static var psn_foe_n := PackedInt32Array([0])
static var psn_foe_max := PackedInt32Array([0])
static var psn_imm := PackedInt32Array([0])
static var burn_pct := PackedFloat32Array([0.0])
static var burn_flat := PackedFloat32Array([0.0])
static var burn_every := PackedFloat32Array([0.0])
static var burn_foe_flat := PackedFloat32Array([0.0])
static var burn_foe_pct := PackedFloat32Array([0.0])
static var burn_imm := PackedInt32Array([0])
static var conf_foe_n := PackedInt32Array([0])
static var conf_foe_max := PackedInt32Array([0])
static var conf_imm := PackedInt32Array([0])
static var root_foe_n := PackedInt32Array([0])
static var root_foe_max := PackedInt32Array([0])
static var root_imm := PackedInt32Array([0])
static var heal_pct := PackedFloat32Array([0.0])
static var push := PackedVector2Array([Vector2.ZERO])
## Partículas no pé (LOOK_*), do campo `look`.
const LOOK_NONE := 0
const LOOK_WATER := 1
const LOOK_POISON := 2
const LOOK_FIRE := 3
const LOOK_SPARK := 4
const LOOK_HEAL := 5
const LOOK_DUST := 6
const LOOK_SPORE := 7 ## musgo roxo de Fuchsia: esporos que sobem do pé
const LOOKS: Array[String] = ["none", "water", "poison", "fire", "spark", "heal", "dust", "spore"]
static var look := PackedByteArray([0])
## Efeito que só o jogador sente (sem nada para a horda, fora a lentidão do líquido).
static var foe_has := PackedByteArray([0])

## Grade da janela e o pedaço que cada vaga guarda (igual ao ClearingMap; só ele escreve).
static var grid := PackedInt32Array()
static var slot_cx := PackedInt32Array()
static var slot_cy := PackedInt32Array()

static var _raw: Dictionary = {}
## Quem está no ar e ignora o chão (map_mechanics.json `airborne`): nomes de tipo e dex com a habilidade (abilities.json).
static var _air_types: Array = []
static var _air_dex := PackedByteArray()
static var _types: Array = []


static func _static_init() -> void:
	grid.resize(WIN_TW * WIN_TH)
	slot_cx.resize(SLOTS)
	slot_cy.resize(SLOTS)
	slot_cx.fill(_NO_CHUNK)
	slot_cy.fill(_NO_CHUNK)


static func _ensure() -> void:
	if not _raw.is_empty():
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not (parsed is Dictionary):
		push_error("map_mechanics.json ilegível")
		_raw = {"kinds": {}, "sites": {}}
		return
	_raw = parsed
	var air: Dictionary = _raw.get("airborne", {})
	_air_types = air.get("types", [])
	var abil_names: Array = air.get("abilities", [])
	_air_dex.resize(1100)
	_air_dex.fill(0)
	var ab: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/abilities.json"))
	if ab is Dictionary:
		var by_dex: Dictionary = (ab as Dictionary).get("by_dex", {})
		for k: String in by_dex:
			if abil_names.has(str(by_dex[k])) and int(k) < _air_dex.size():
				_air_dex[int(k)] = 1


## Está no ar e ignora o chão do mapa? Tipo de `airborne.types` (Voador) ou habilidade de `airborne.abilities` (Levitação).
## Chamado uma vez por espécie (horda) ou por troca de forma (jogador), nunca no laço.
static func is_airborne(dex: int, type_names: Array) -> bool:
	_ensure()
	for t: Variant in type_names:
		if _air_types.has(str(t)):
			return true
	return dex >= 0 and dex < _air_dex.size() and _air_dex[dex] != 0


## Bloco do local (o "" quando o local não tem um).
static func site_cfg(site_id: String) -> Dictionary:
	_ensure()
	var sites: Dictionary = _raw.get("sites", {})
	return sites.get(site_id, sites.get("", {}))


## Linha do painel do local (mapa regional).
static func site_text(site_id: String) -> String:
	return str(site_cfg(site_id).get("text", ""))


## Monta os arrays do local e zera a grade (começo da run, quando o ClearingMap nasce). Chamado de novo a cada run.
static func configure(site_id: String) -> void:
	_ensure()
	site = site_id
	_types = _journal_types()
	foe_check = maxi(1, int(_raw.get("foe_check_ticks", 8)))
	var cfg := site_cfg(site_id) if not force_off else {}
	text = str(cfg.get("text", ""))
	_reset_tables()
	var kinds: Dictionary = _raw.get("kinds", {})
	var by_kind: Dictionary = {}
	var liq := str(cfg.get("liquid", ""))
	liquid_code = _add_kind(liq, kinds, by_kind, true) if liq != "" else NONE
	cell_code.resize(DECO.CELLS)
	cell_code.fill(NONE)
	var cells := _deco_cells()
	var props: Dictionary = cfg.get("props", {})
	for cell_name: Variant in props.keys():
		var cell := int(cells.get(str(cell_name), -1))
		if cell < 0:
			push_error("map_mechanics.json: célula de decoração desconhecida %s" % cell_name)
			continue
		cell_code[cell] = _add_kind(str(props[cell_name]), kinds, by_kind)
	tile_code.resize(TILE_NAMES.size())
	tile_code.fill(NONE)
	var tiles: Dictionary = cfg.get("tiles", {})
	for tile_name: String in tiles:
		tile_code[TILE_NAMES.find(tile_name)] = _add_kind(str(tiles[tile_name]), kinds, by_kind)
	wild_feel = bool(_raw.get("wild_feel_ground", false))
	foe_any = false
	for c in range(1, names.size()):
		if foe_has[c] == 1 and wild_feel:
			foe_any = true
	active = names.size() > 1
	# A lentidão e a correnteza do líquido para quem anda sozinho (horda e selvagens em nó) ficam no free_step.
	# load (não preload): o WildEnemy usa autoloads, e as ferramentas `--script` compilam este arquivo antes deles existirem.
	var w: GDScript = load("res://scripts/wild_enemy.gd")
	var wild_liq := liquid_code != NONE and wild_feel
	w.liquid_slow = slow_foe[liquid_code] if wild_liq else (w.WATER_SLOW if force_off else 1.0)
	w.liquid_slow_imm = slow_imm[liquid_code] if wild_liq else 0
	w.liquid_swim = swim_k[liquid_code] if wild_liq else 1.0
	w.liquid_swim_types = swim_types[liquid_code] if wild_liq else 0
	w.liquid_push = push[liquid_code] if wild_liq else Vector2.ZERO
	w.liquid_wall = bool(cfg.get("wall_foes", false))
	veil = Vector3(0.0, 0.0, -1.0)
	clear()


## Volta ao mapa de sempre (checks): sem local, água que deixa lento.
static func reset() -> void:
	configure("")


## Esvazia a grade e as vagas (janela nova).
static func clear() -> void:
	grid.resize(WIN_TW * WIN_TH)
	slot_cx.resize(SLOTS)
	slot_cy.resize(SLOTS)
	grid.fill(0)
	slot_cx.fill(_NO_CHUNK)
	slot_cy.fill(_NO_CHUNK)


## Máscara de bits dos tipos (nomes de Journal.types).
static func type_mask(type_names: Array) -> int:
	var m := 0
	for t: Variant in type_names:
		var k := _types.find(str(t))
		if k >= 0 and k < 31:
			m |= 1 << k
	return m


## Máscara de bits de um par de índices de tipo (Journal.dex_types; -1 = nenhum).
static func pair_mask(a: int, b: int) -> int:
	return (1 << a if a >= 0 and a < 31 else 0) | (1 << b if b >= 0 and b < 31 else 0)


# ---------------------------------------------------------------- grade (só o ClearingMap escreve)

## A vaga `s` passa a guardar o pedaço (cx, cy): os 16 × 16 tiles dela voltam a chão comum.
static func clear_slot(s: int, cx: int, cy: int) -> void:
	slot_cx[s] = cx
	slot_cy[s] = cy
	var my0 := posmod(cy * 16, WIN_TH)
	var mx0 := (cx * 16) & (WIN_TW - 1)
	for j in 16:
		var row := (my0 + j) * WIN_TW + mx0
		for i in 16:
			grid[row + i] = 0


## Tile de líquido (o tile inteiro).
static func stamp_liquid(tx: int, ty: int) -> void:
	if liquid_code == NONE:
		return
	grid[posmod(ty, WIN_TH) * WIN_TW + (tx & (WIN_TW - 1))] = (liquid_code << 16) | FULL


## Tile inteiro com o efeito `ix` de TILE_NAMES.
static func stamp_tile(tx: int, ty: int, ix: int) -> void:
	if tile_code[ix] != NONE:
		grid[posmod(ty, WIN_TH) * WIN_TW + (tx & (WIN_TW - 1))] = (int(tile_code[ix]) << 16) | FULL


## Peça da decoração com o pé em (x, y) (px de mundo; SceneryDeco._add) no tile (tx, ty): assa a pegada dela.
static func stamp_prop(tx: int, ty: int, cell: int, x: float, y: float) -> void:
	var code := int(cell_code[cell])
	if code == NONE:
		return
	var f: Vector4 = _foot[code]
	# Quad da peça: de (x − 16, y − 32) a (x + 16, y); 1 px de arte = 2 px de mundo. Meia célula de folga no raio, para
	# a pegada fina (poça rasa) ainda marcar as células que toca.
	var c := Vector2(x - 16.0 + f.x * 2.0, y - 32.0 + f.y * 2.0)
	var rx := f.z * 2.0 + SUB * 0.5
	var ry := f.w * 2.0 + SUB * 0.5
	var cx := tx >> 4
	var cy := ty >> 4
	var x0 := int(floor((c.x - rx) / SUB))
	var x1 := int(floor((c.x + rx) / SUB))
	var y0 := int(floor((c.y - ry) / SUB))
	var y1 := int(floor((c.y + ry) / SUB))
	for gy in range(y0, y1 + 1):
		for gx in range(x0, x1 + 1):
			var d := Vector2((float(gx) + 0.5) * SUB - c.x, (float(gy) + 0.5) * SUB - c.y)
			if (d.x * d.x) / (rx * rx) + (d.y * d.y) / (ry * ry) > 1.0:
				continue
			var ttx := gx >> 2
			var tty := gy >> 2
			if (ttx >> 4) != cx or (tty >> 4) != cy:
				continue # só dentro do pedaço (ver o topo)
			var k := posmod(tty, WIN_TH) * WIN_TW + (ttx & (WIN_TW - 1))
			var v := grid[k]
			var have := v >> 16
			if have != NONE and have != code:
				continue # o líquido e a primeira peça ficam
			grid[k] = (code << 16) | (v & FULL) | (1 << (((gy & 3) << 2) | (gx & 3)))


## Código do efeito do chão no ponto (0 = chão comum ou fora da janela).
static func code_at(p: Vector2) -> int:
	var tx := int(floor(p.x / 32.0))
	var ty := int(floor(p.y / 32.0))
	var s := ((tx >> 4) & (WIN_CW - 1)) + posmod(ty >> 4, WIN_CH) * WIN_CW
	if slot_cx[s] != (tx >> 4) or slot_cy[s] != (ty >> 4):
		return NONE
	var v := grid[posmod(ty, WIN_TH) * WIN_TW + (tx & (WIN_TW - 1))]
	if v == 0:
		return NONE
	var sub := (((int(floor(p.y)) - ty * 32) >> 3) << 2) | ((int(floor(p.x)) - tx * 32) >> 3)
	return (v >> 16) if (v & (1 << sub)) != 0 else NONE


## Primeiro ponto da janela (centro de célula de 8 px) com o código `code`, perto de `near` (checks e capturas).
static func find_code(code: int, near: Vector2) -> Vector2:
	var best := Vector2.INF
	var best_d := INF
	for s in SLOTS:
		if slot_cx[s] == _NO_CHUNK:
			continue
		for j in 16:
			for i in 16:
				var tx := slot_cx[s] * 16 + i
				var ty := slot_cy[s] * 16 + j
				var v := grid[posmod(ty, WIN_TH) * WIN_TW + (tx & (WIN_TW - 1))]
				if (v >> 16) != code:
					continue
				for b in 16:
					if (v & (1 << b)) == 0:
						continue
					var p := Vector2(tx * 32 + (b & 3) * SUB + SUB * 0.5, ty * 32 + (b >> 2) * SUB + SUB * 0.5)
					var d := p.distance_squared_to(near)
					if d < best_d:
						best_d = d
						best = p
	return best


## Código de um tipo de `kinds` pelo nome (checks; 0 se o local não usa).
static func code_of(kind: String) -> int:
	return _kind_names.find(kind)


# ---------------------------------------------------------------- montagem

static var _foot := PackedVector4Array([Vector4.ZERO])
static var _kind_names: Array[String] = [""]


static func _reset_tables() -> void:
	names = [""]
	_kind_names = [""]
	slow_k = PackedFloat32Array([1.0])
	slow_foe = PackedFloat32Array([1.0])
	slow_hold = PackedFloat32Array([0.0])
	slow_imm = PackedInt32Array([0])
	swim_k = PackedFloat32Array([1.0])
	swim_types = PackedInt32Array([0])
	psn_pct = PackedFloat32Array([0.0])
	psn_flat = PackedFloat32Array([0.0])
	psn_every = PackedFloat32Array([0.0])
	psn_secs = PackedFloat32Array([0.0])
	psn_foe_n = PackedInt32Array([0])
	psn_foe_max = PackedInt32Array([0])
	psn_imm = PackedInt32Array([0])
	burn_pct = PackedFloat32Array([0.0])
	burn_flat = PackedFloat32Array([0.0])
	burn_every = PackedFloat32Array([0.0])
	burn_foe_flat = PackedFloat32Array([0.0])
	burn_foe_pct = PackedFloat32Array([0.0])
	burn_imm = PackedInt32Array([0])
	conf_foe_n = PackedInt32Array([0])
	conf_foe_max = PackedInt32Array([0])
	conf_imm = PackedInt32Array([0])
	root_foe_n = PackedInt32Array([0])
	root_foe_max = PackedInt32Array([0])
	root_imm = PackedInt32Array([0])
	heal_pct = PackedFloat32Array([0.0])
	push = PackedVector2Array([Vector2.ZERO])
	slip_s = PackedFloat32Array([0.0])
	slip_imm = PackedInt32Array([0])
	foe_has = PackedByteArray([0])
	look = PackedByteArray([0])
	_foot = PackedVector4Array([Vector4.ZERO])


## Acrescenta o tipo `id` (uma vez por local) e devolve o código dele.
## `liquid`: é o líquido do mapa (a lentidão dele fica no free_step, não no laço da horda). Uma peça que usa o mesmo tipo do
## líquido herda o código dele (e, com ele, a lentidão só no tile de líquido): dê às peças tipos próprios.
static func _add_kind(id: String, kinds: Dictionary, by_kind: Dictionary, liquid := false) -> int:
	if by_kind.has(id):
		return int(by_kind[id])
	if not kinds.has(id):
		push_error("map_mechanics.json: tipo de chão desconhecido %s" % id)
		return NONE
	var k: Dictionary = kinds[id]
	var code := names.size()
	by_kind[id] = code
	_kind_names.append(id)
	names.append(str(k.get("name", "")))
	look.append(maxi(0, LOOKS.find(str(k.get("look", "none")))))
	var sl: Dictionary = k.get("slow", {})
	slow_k.append(float(sl.get("k", 1.0)))
	slow_foe.append(float(sl.get("foe_k", 1.0)))
	slow_hold.append(float(sl.get("hold", 0.0)))
	slow_imm.append(type_mask(sl.get("immune", [])))
	var sw: Dictionary = k.get("swim", {})
	swim_k.append(float(sw.get("k", 1.0)))
	swim_types.append(type_mask(sw.get("types", [])))
	var ps: Dictionary = k.get("poison", {})
	psn_pct.append(float(ps.get("pct", 0.0)))
	psn_flat.append(float(ps.get("flat", 0.0)))
	psn_every.append(float(ps.get("every", 0.5)))
	psn_secs.append(float(ps.get("secs", 0.0)))
	psn_foe_n.append(int(ps.get("foe_n", 0)))
	psn_foe_max.append(int(ps.get("foe_max", 0)))
	psn_imm.append(type_mask(ps.get("immune", [])))
	var bu: Dictionary = k.get("burn", {})
	burn_pct.append(float(bu.get("pct", 0.0)))
	burn_flat.append(float(bu.get("flat", 0.0)))
	burn_every.append(float(bu.get("every", 0.5)))
	burn_foe_flat.append(float(bu.get("foe_flat", 0.0)))
	burn_foe_pct.append(float(bu.get("foe_pct", 0.0)))
	burn_imm.append(type_mask(bu.get("immune", [])))
	var co: Dictionary = k.get("confuse", {})
	conf_foe_n.append(int(co.get("foe_n", 0)))
	conf_foe_max.append(int(co.get("foe_max", 0)))
	conf_imm.append(type_mask(co.get("immune", [])))
	var ro: Dictionary = k.get("root", {})
	root_foe_n.append(int(ro.get("foe_n", 0)))
	root_foe_max.append(int(ro.get("foe_max", 0)))
	root_imm.append(type_mask(ro.get("immune", [])))
	heal_pct.append(float((k.get("heal", {}) as Dictionary).get("pct", 0.0)))
	var pu: Array = k.get("push", [0, 0])
	push.append(Vector2(float(pu[0]), float(pu[1])))
	var ic: Dictionary = k.get("slip", {})
	slip_s.append(float(ic.get("turn_s", 0.0)))
	slip_imm.append(type_mask(ic.get("immune", [])))
	var ft: Array = k.get("foot", [8, 12, 6, 3])
	_foot.append(Vector4(float(ft[0]), float(ft[1]), float(ft[2]), float(ft[3])))
	# A horda só precisa do laço dela se o efeito tem algo além da lentidão do líquido (essa fica no free_step).
	var foe := psn_foe_n[code] > 0 or burn_foe_flat[code] > 0.0 or burn_foe_pct[code] > 0.0 or conf_foe_n[code] > 0 or root_foe_n[code] > 0
	if not liquid and slow_foe[code] < 1.0:
		foe = true
	foe_has.append(1 if foe else 0)
	return code


static func _deco_cells() -> Dictionary:
	var out: Dictionary = {}
	var scr: Script = DECO
	var m: Dictionary = scr.get_script_constant_map()
	for key: Variant in m.keys():
		if m[key] is int:
			out[str(key)] = m[key]
	return out


static func _journal_types() -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	var j := tree.root.get_node_or_null("Journal") if tree != null else null
	return (j.get("types") as Array) if j != null else []
