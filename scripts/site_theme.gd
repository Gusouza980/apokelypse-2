class_name SiteTheme
extends RefCounted

## Tema do local do mapa regional (plano docs/plans/2026-12-09-kanto.md, fatia K2): duração e final da run, viés de
## tipos do elenco, árvores, mato, paleta do chão, ar (neblina, esporos, fachos), ambiente de som e evento próprio.
## Lê data/site_themes.json UMA vez e monta um SiteTheme tipado por local (o `default` mesclado com o bloco do local).
## Quem usa: RunLoader/RunCast (elenco), ClearingMap/WorldGen/SceneryDeco (mapa), Atmosphere (ar), AudioDirector (som),
## RunDirector (duração, final, evento), HudClock (placar) e o mapa regional (texto). Nada aqui roda por quadro.

const PATH := "res://data/site_themes.json"
const FINALE_MEWTWO := "mewtwo"
## Final de ginásio (fatia K3): a luta do líder (data/gyms.json, Gyms), depois da horda do local.
const FINALE_GYM := "gym"
const FINALE_LEAGUE := "league"
## Final com lendário em arena própria (data/legend_finales.json; plano 2026-12-22-kanto-mapas-secretos, 5.6).
const FINALE_LEGEND := "legend"

var site := ""
## Run: duração em s (a do local quando ele tem final próprio; senão default_s) e o final ("mewtwo" ou id de `finales`).
var run_s := 900.0
var finale := FINALE_MEWTWO
## × no goteio, nas marés e no teto de vivos da horda (Zona Safari: 0,75).
var horde_k := 1.0
## Arena do Mewtwo (fatia K7): "lab" = Laboratório da Ilha Nova de sempre; "cave" = o santuário de cristal da Caverna Cerúlea
## (o mesmo roteiro de lab_arena.gd com outro visual).
var mewtwo_arena := "lab"
## Elenco.
var cast_types: Array[String] = []
var cast_quota := 0.0
var cast_min := 3
var cast_weight: Dictionary = {} ## tipo -> peso extra na sacola (lido só no sorteio do elenco)
## Fator nos inícios dos tramos de enemies.json (fatia K7): < 1 = espécies de BST maior chegam antes (elenco de alto nível).
var cast_tier_k := 1.0
## Destaques do elenco: dex -> peso extra; entram sempre no tramo em que cabem (RunCast._seat_stars).
var cast_stars: Dictionary[int, float] = {}
## Gerações do sorteio (`cast.gens`): Johto mistura as duas. Vazio: a de data/waves.json.
var cast_gens := PackedInt32Array()
## Árvores (WorldGen) e conjunto assado.
var tree_lone := 0.006
var tree_grove_hash := 0.07
var tree_grove_fbm := 0.6
var tree_set := ""
## Mato (SceneryDeco).
var deco_grass_fbm := 0.66
var deco_grass_hash := 0.75
var deco_mushroom := 0.05
var deco_fern := 0.3
var deco_loose_tuft := 0.1
var deco_glow := 0.0
var deco_web := 0.0
var deco_log := 0.0
var deco_bush := 0.0
## Pedra (Ginásio de Pewter, fatia K3): pedras soltas e matacões no chão aberto (0 fora dos locais de pedra).
var deco_stones := 0.0
var deco_boulder := 0.0
## Matinho que sai das frestas do piso de pedra (chance por tile) e flores soltas no chão aberto (0 = nenhuma).
var deco_crack_tuft := 0.0
var deco_flowers := 1.0
## Juncos na beira da água (1 = como sempre, 0 = nenhum).
var deco_reeds := 1.0
## Ginásio aquático (Cerulean, fatia K5): palmeirinha no vaso, boia e poça rasa no chão aberto (chance por tile; 0 fora dele).
var deco_palm := 0.0
var deco_buoy := 0.0
var deco_puddle := 0.0
## Pedrinhas soltas do chão de sempre (1 = como sempre, 0 = nenhuma; o piso de cerâmica não tem).
var deco_pebbles := 1.0
## Ginásio elétrico (Vermilion, fatia K5b): gerador, poste com transformador (×3 junto do muro), rolo de cabo e placa de
## perigo no chão aberto (chance por tile; 0 fora dele).
var deco_generator := 0.0
var deco_pole := 0.0
var deco_cable := 0.0
var deco_sign := 0.0
## Jardim de Celadon (fatia K5c): lanterna de pedra, azaleia podada e touceira de bambu no chão aberto e íris na beira do
## lago (chance por tile; 0 fora dele).
var deco_lantern := 0.0
var deco_azalea := 0.0
var deco_bamboo := 0.0
var deco_iris := 0.0
## Fuchsia (fatia K5d): barril de veneno, almofada de musgo roxo (deixa lento; era a poça de lodo), estandarte ninja e arbusto seco espinhoso no chão aberto
## (chance por tile; 0 fora dele).
var deco_barrel := 0.0
var deco_moss := 0.0
## Limiar do ruído dos canteiros de musgo (SceneryDeco._moss; 0 = só almofadas avulsas).
var deco_moss_bed := 0.0
var deco_banner := 0.0
var deco_thorn := 0.0
## Saffron (fatia K5e): poste de ferro, hidrante e banco na calçada e cone de trânsito no asfalto (chance por tile; 0 fora
## dela).
var deco_lamppost := 0.0
var deco_hydrant := 0.0
var deco_bench := 0.0
var deco_cone := 0.0
## Cinnabar (fatia K5f): fumarola nas rachas do derrame de lava, rocha de magma com as rachas acesas, toco carbonizado e
## entulho da mansão (tijolos chamuscados) no chão aberto (chance por tile; 0 fora dela).
var deco_fumarole := 0.0
var deco_magma_rock := 0.0
var deco_char_stump := 0.0
var deco_rubble := 0.0
## Viridian (fatia K5g): monte de terra escavada com a pá, pilha de canos de aço, cavalete de obra com a lâmpada de aviso e
## caixote da Equipe Rocket no canteiro (chance por tile; 0 fora dele).
var deco_spoil := 0.0
var deco_pipes := 0.0
var deco_barrier := 0.0
var deco_rcrate := 0.0
## Monte Lua (fatia K6): cristal que brilha, cogumelos azuis luminosos, estalagmite e pedra da lua (chance por tile; 0 fora
## dele). Os três que brilham também são luzes da escuridão (SceneryDeco.LIGHT_CELLS).
var deco_crystal := 0.0
var deco_glowcap := 0.0
var deco_stalag := 0.0
var deco_moonrock := 0.0
## Esconderijo Rocket (fatia K6): painel com telas, giroflex de alerta, rack de servidores e cano com válvula.
var deco_console := 0.0
var deco_beacon := 0.0
var deco_rack := 0.0
var deco_valve := 0.0
## Torre Pokémon (fatia K6): lápide, velas acesas, incensário e coroa de flores.
var deco_grave := 0.0
var deco_candles := 0.0
var deco_incense := 0.0
var deco_wreath := 0.0
## Caverna Cerúlea (fatia K7): agulha de cristal ciano, pedra que flutua (balança no shader), nascente que brilha e monólito
## com a runa psíquica.
var deco_spire := 0.0
var deco_floatstone := 0.0
var deco_spring := 0.0
var deco_monolith := 0.0
## Chão (terrain.gdshader).
var ground_style := 0
var ground_moss := PackedColorArray()
var ground_litter := PackedColorArray()
var ground_dapple := 0.0
var ground_shade := 1.0
var wall_moss := 0.5
## Profundidade do HD-2D (plano 2026-12-29-hd2d-nivel-2-floresta): sombras longas e muros altos. Só o estilo de chão 1 sabe desenhar.
var hd2d_depth := false
var water_tint := Color.WHITE
var deco_tint := Color.WHITE
## Ar (Atmosphere).
var fog := 0.0
var fog_color := Color.WHITE
var fog_clear := 260.0
var shafts := 0.16
var spores := 0
var spore_color := Color.WHITE
var pollen := 90
## Escuridão da caverna (fatia K6, Monte Lua): força (0 = sem a camada), cor e raio da luz do jogador (px de mundo).
var dark := 0.0
var dark_color := Color.BLACK
var light_r := 230.0
## Luzes de alerta do Esconderijo Rocket (0 = sem), névoa de cemitério da Torre (0 = sem), a cor dela e os fogos-fátuos.
var alarm := 0.0
var mist := 0.0
var mist_color := Color.WHITE
var wisps := 0
## Fantasmas da horda que só aparecem perto (Torre; px de mundo, 0 = desligado): inteiros até phantom_near, nada além de
## phantom_far.
var phantom_near := 0.0
var phantom_far := 0.0
## Ar da Caverna Cerúlea (fatia K7; shaders/cerulean_air.gdshader): força (0 = sem a camada), cor da aura psíquica (cresce com
## o relógio da run até o final), cor da luz dos rios nas paredes e no chão, e as partículas psíquicas (GPU) que sobem.
var psy := 0.0
var psy_color := Color.WHITE
var psy_glint := Color.WHITE
var motes := 0
## Meowth ladrão e emboscadas da Equipe Rocket (blocos `thief` e `ambush`; {} = desligados). Lidos uma vez pelos nós deles.
var thief_cfg: Dictionary = {}
var ambush_cfg: Dictionary = {}
## Som: camada de ambiente -> ganho (0..1).
var sound_layers: Dictionary = {}
## Evento próprio ("" = nenhum) e os números dele (bloco `events`); final próprio (bloco `finales`, vazio no Mewtwo).
var event_id := ""
var event_cfg: Dictionary = {}
var finale_cfg: Dictionary = {}

static var _raw: Dictionary = {}
static var _cache: Dictionary = {}


static func _ensure() -> void:
	if not _raw.is_empty():
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not (parsed is Dictionary):
		push_error("site_themes.json ilegível")
		_raw = {"default": {}, "sites": {}, "events": {}, "finales": {}}
		return
	_raw = parsed


## Tema do local (o padrão para "" ou um local sem entrada). Montado uma vez por local.
static func of(site_id: String) -> SiteTheme:
	_ensure()
	if _cache.has(site_id):
		return _cache[site_id]
	var sites: Dictionary = _raw.get("sites", {})
	var t := SiteTheme.new()
	t._fill(site_id, _raw.get("default", {}), sites.get(site_id, {}))
	_cache[site_id] = t
	return t


static func chamber(cfg: Dictionary) -> SiteTheme:
	_ensure()
	var t := SiteTheme.new()
	t._fill("elite_four", _raw["default"], cfg)
	return t


## Tema da run atual (RunConfig.site). O autoload é buscado na árvore (não pelo nome): as ferramentas `--script`
## compilam este arquivo antes de os autoloads existirem.
static func current() -> SiteTheme:
	var tree := Engine.get_main_loop() as SceneTree
	var cfg := tree.root.get_node_or_null("RunConfig") if tree != null else null
	return of(str(cfg.get("site")) if cfg != null else "")


## O local tem o final dele pronto (não a prévia de 15:00 + Mewtwo do K1): um final próprio, ou o Mewtwo como final da região
## (Caverna Cerúlea, fatia K7). Vale a duração do local e o mapa regional não mostra aviso.
func final_ready() -> bool:
	if own_finale():
		return true
	var where := Regions.site(site) if site != "" else null
	return finale == FINALE_MEWTWO and where != null and where.kind == Regions.KIND_FINAL


## O local tem final próprio (não é o Mewtwo de 15:00). O ginásio só tem quando a luta do líder existe nos dados.
func own_finale() -> bool:
	if finale == FINALE_LEAGUE:
		Gyms.ensure()
		return not Gyms.league.is_empty() and Gyms.league[0].site == site
	if finale == FINALE_GYM or finale == FINALE_LEGEND:
		return arena_finale()
	return finale != FINALE_MEWTWO and not finale_cfg.is_empty()


## A run termina na luta do líder do ginásio.
func gym_finale() -> bool:
	return finale == FINALE_GYM and Gyms.has_fight(site)


## A run termina numa luta em arena da GymBattle: a do líder ou a do lendário.
func arena_finale() -> bool:
	return gym_finale() or (finale == FINALE_LEGEND and Gyms.legend_of(site) != null)


## Nome do final para o painel e o placar ("Mewtwo" no padrão; o líder no ginásio).
func finale_name() -> String:
	if finale == FINALE_LEAGUE:
		return Gyms.league[-1].leader
	if arena_finale():
		return Gyms.fight_of(site).leader
	return str(finale_cfg.get("name", "Mewtwo")) if own_finale() else "Mewtwo"


func finale_clock() -> String:
	if finale == FINALE_LEAGUE:
		return finale_name().to_upper()
	if arena_finale():
		return Gyms.fight_of(site).leader.to_upper()
	return str(finale_cfg.get("clock", "MEWTWO")) if own_finale() else "MEWTWO"


func event_name() -> String:
	return str(event_cfg.get("name", ""))


## Números do enxame (bloco com `swarm` e `sting`): o do evento próprio (Colmeia) ou, sem ele, o do final: o `base` dele
## (bloco de `events`) ou o próprio bloco do final quando ele traz o séquito completo (finais da fatia K6). {} se o local
## não tem enxame (o elenco então não ganha a espécie extra).
func hive_cfg() -> Dictionary:
	if event_cfg.has("swarm"):
		return event_cfg
	if not own_finale() or finale == FINALE_GYM:
		return {}
	var base := str(finale_cfg.get("base", ""))
	if base != "":
		return (_raw.get("events", {}) as Dictionary).get(base, {})
	return finale_cfg if finale_cfg.has("swarm") and (finale_cfg["swarm"] as Dictionary).has("dex") else {}


## Peso extra da espécie de tipos `types` na sacola (o maior entre os tipos dela; 1 sem viés).
func weight_of(types: Array) -> float:
	var w := 1.0
	for ty: Variant in types:
		w = maxf(w, float(cast_weight.get(str(ty), 1.0)))
	return w


func star_weight(dex: int) -> float:
	return cast_stars.get(dex, 1.0)


## A espécie de tipos `types` entra no tema do elenco?
func matches(types: Array) -> bool:
	for ty: Variant in types:
		if cast_types.has(str(ty)):
			return true
	return false


func _fill(site_id: String, base: Dictionary, over: Dictionary) -> void:
	site = site_id
	var run := _block(base, over, "run")
	horde_k = float(run.get("horde_k", 1.0))
	finale = str(run.get("finale", FINALE_MEWTWO))
	finale_cfg = (_raw.get("finales", {}) as Dictionary).get(finale, {})
	run_s = float(run.get("default_s", 900))
	mewtwo_arena = str(run.get("arena", "lab"))
	var where := Regions.site(site_id) if site_id != "" else null
	if final_ready() and where != null and where.duration_s > 0:
		run_s = float(where.duration_s)
	var cast := _block(base, over, "cast")
	for ty: Variant in cast.get("types", []):
		cast_types.append(str(ty))
	cast_quota = float(cast.get("quota", 0.0))
	cast_gens = PackedInt32Array(cast.get("gens", []))
	cast_min = int(cast.get("min", 3))
	cast_weight = cast.get("weight", {})
	cast_tier_k = float(cast.get("tier_k", 1.0))
	for star: String in cast.get("stars", {}):
		cast_stars[int(star)] = float(cast["stars"][star])
	var trees := _block(base, over, "trees")
	tree_lone = float(trees["lone"])
	tree_grove_hash = float(trees["grove_hash"])
	tree_grove_fbm = float(trees["grove_fbm"])
	tree_set = str(trees.get("set", ""))
	var deco := _block(base, over, "deco")
	deco_grass_fbm = float(deco["grass_fbm"])
	deco_grass_hash = float(deco["grass_hash"])
	deco_mushroom = float(deco["mushroom"])
	deco_fern = float(deco["fern"])
	deco_loose_tuft = float(deco["loose_tuft"])
	deco_glow = float(deco["glow"])
	deco_web = float(deco["web"])
	deco_log = float(deco["log"])
	deco_bush = float(deco["bush"])
	deco_stones = float(deco.get("stones", 0.0))
	deco_boulder = float(deco.get("boulder", 0.0))
	deco_crack_tuft = float(deco.get("crack_tuft", 0.0))
	deco_flowers = float(deco.get("flowers", 1.0))
	deco_reeds = float(deco.get("reeds", 1.0))
	deco_palm = float(deco.get("palm", 0.0))
	deco_buoy = float(deco.get("buoy", 0.0))
	deco_puddle = float(deco.get("puddle", 0.0))
	deco_pebbles = float(deco.get("pebbles", 1.0))
	deco_generator = float(deco.get("generator", 0.0))
	deco_pole = float(deco.get("pole", 0.0))
	deco_cable = float(deco.get("cable", 0.0))
	deco_sign = float(deco.get("sign", 0.0))
	deco_lantern = float(deco.get("lantern", 0.0))
	deco_azalea = float(deco.get("azalea", 0.0))
	deco_bamboo = float(deco.get("bamboo", 0.0))
	deco_iris = float(deco.get("iris", 0.0))
	deco_barrel = float(deco.get("barrel", 0.0))
	deco_moss = float(deco.get("moss", 0.0))
	deco_moss_bed = float(deco.get("moss_bed", 0.0))
	deco_banner = float(deco.get("banner", 0.0))
	deco_thorn = float(deco.get("thorn", 0.0))
	deco_lamppost = float(deco.get("lamppost", 0.0))
	deco_hydrant = float(deco.get("hydrant", 0.0))
	deco_bench = float(deco.get("bench", 0.0))
	deco_cone = float(deco.get("cone", 0.0))
	deco_fumarole = float(deco.get("fumarole", 0.0))
	deco_magma_rock = float(deco.get("magma_rock", 0.0))
	deco_char_stump = float(deco.get("char_stump", 0.0))
	deco_rubble = float(deco.get("rubble", 0.0))
	deco_spoil = float(deco.get("spoil", 0.0))
	deco_pipes = float(deco.get("pipes", 0.0))
	deco_barrier = float(deco.get("barrier", 0.0))
	deco_rcrate = float(deco.get("rcrate", 0.0))
	deco_crystal = float(deco.get("crystal", 0.0))
	deco_glowcap = float(deco.get("glowcap", 0.0))
	deco_stalag = float(deco.get("stalag", 0.0))
	deco_moonrock = float(deco.get("moonrock", 0.0))
	deco_console = float(deco.get("console", 0.0))
	deco_beacon = float(deco.get("beacon", 0.0))
	deco_rack = float(deco.get("rack", 0.0))
	deco_valve = float(deco.get("valve", 0.0))
	deco_grave = float(deco.get("grave", 0.0))
	deco_candles = float(deco.get("candles", 0.0))
	deco_incense = float(deco.get("incense", 0.0))
	deco_wreath = float(deco.get("wreath", 0.0))
	deco_spire = float(deco.get("spire", 0.0))
	deco_floatstone = float(deco.get("floatstone", 0.0))
	deco_spring = float(deco.get("spring", 0.0))
	deco_monolith = float(deco.get("monolith", 0.0))
	var ground := _block(base, over, "terrain")
	ground_style = int(ground["style"])
	for c: Variant in ground["moss"]:
		ground_moss.append(Color(str(c)))
	for c: Variant in ground["litter"]:
		ground_litter.append(Color(str(c)))
	ground_dapple = float(ground["dapple"])
	ground_shade = float(ground["shade"])
	wall_moss = float(ground["wall_moss"])
	hd2d_depth = bool(ground.get("hd2d_depth", false))
	water_tint = Color(str(ground["water_tint"]))
	deco_tint = Color(str(ground["deco_tint"]))
	var air := _block(base, over, "air")
	fog = float(air["fog"])
	fog_color = Color(str(air["fog_color"]))
	fog_clear = float(air["fog_clear"])
	shafts = float(air["shafts"])
	spores = int(air["spores"])
	spore_color = Color(str(air["spore_color"]))
	pollen = int(air["pollen"])
	dark = float(air.get("dark", 0.0))
	dark_color = Color(str(air.get("dark_color", "#000000")))
	light_r = float(air.get("light_r", 230.0))
	alarm = float(air.get("alarm", 0.0))
	mist = float(air.get("mist", 0.0))
	mist_color = Color(str(air.get("mist_color", "#ffffff")))
	wisps = int(air.get("wisps", 0))
	phantom_near = float(air.get("phantom_near", 0.0))
	phantom_far = float(air.get("phantom_far", 0.0))
	psy = float(air.get("psy", 0.0))
	psy_color = Color(str(air.get("psy_color", "#b48cff")))
	psy_glint = Color(str(air.get("psy_glint", "#7ff3ff")))
	motes = int(air.get("motes", 0))
	var th := _block(base, over, "thief")
	thief_cfg = th if bool(th.get("on", false)) else {}
	var am := _block(base, over, "ambush")
	ambush_cfg = am if bool(am.get("on", false)) else {}
	sound_layers = _block(base, over, "sound").get("layers", {})
	event_id = str(_block(base, over, "event").get("id", ""))
	event_cfg = (_raw.get("events", {}) as Dictionary).get(event_id, {}) if event_id != "" else {}


## Bloco `key` do padrão com as chaves do local por cima (um nível).
static func _block(base: Dictionary, over: Dictionary, key: String) -> Dictionary:
	var out: Dictionary = (base.get(key, {}) as Dictionary).duplicate()
	var mine: Variant = over.get(key)
	if mine is Dictionary:
		for k: Variant in (mine as Dictionary).keys():
			out[k] = (mine as Dictionary)[k]
	return out
