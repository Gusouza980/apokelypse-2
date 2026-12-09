class_name Specials
extends RefCounted

## Números dos altares, fontes e armadilhas do mapa (data/world_specials.json, js/world/world.js e
## js/systems/interact.js). Carrega uma vez, na primeira consulta, e guarda tudo em campos tipados.

const PATH := "res://data/world_specials.json"
const ALTAR := 0
const SPRING := 1
const TRAP := 2

static var _loaded := false
static var trap_hi := 0.0032
static var min_dist_tiles := 12
static var altar_r := 9.0
static var altar_reach_min := 30.0
static var altar_reach_pad := 14.0
static var power_time := 25.0
static var power_id: Array[String] = []
static var power_name: Array[String] = []
static var power_desc: Array[String] = []
static var power_color: Array[Color] = []
## Multiplicadores por poder (1 = não mexe): dano, velocidade, alcance do ímã, recarga.
static var power_atk := PackedFloat32Array()
static var power_spd := PackedFloat32Array()
static var power_magnet := PackedFloat32Array()
static var power_cd := PackedFloat32Array()
static var spring_r := 22.0
static var spring_reach := 26.0
static var spring_heal := 0.14
static var spring_drain := 0.09
static var spring_recharge := 45.0
static var spring_dry := 0.02
static var spring_show_full := 0.15
static var trap_r := 9.0
static var trap_player_reach := 13.0
static var trap_enemy_reach := 3.0
static var trap_radius := 74.0
static var trap_player_frac := 0.7
static var trap_lift := 8.0
static var trap_color: Array[Color] = []
static var trap_poison := PackedInt32Array()
static var trap_dmg_base := PackedFloat32Array()
static var trap_dmg_level := PackedFloat32Array()
static var trap_slow := PackedFloat32Array()
static var trap_slow_time := PackedFloat32Array()
static var trap_knock := PackedFloat32Array()
## Fração da vida máxima que a armadilha tira do jogador (0 na pegajosa, que o deixa lento).
static var trap_hurt_frac := PackedFloat32Array()
static var trap_player_slow := 0.5
static var trap_player_slow_time := 3.5
static var chest_reach_min := 46.0
static var chest_reach_pad := 24.0


static func ensure() -> void:
	if _loaded:
		return
	_loaded = true
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not parsed is Dictionary:
		push_error("Specials: %s inválido" % PATH)
		return
	var d: Dictionary = parsed
	trap_hi = float(d["trap_hi"])
	min_dist_tiles = int(d["min_dist_tiles"])
	var altar: Dictionary = d["altar"]
	altar_r = float(altar["r"])
	altar_reach_min = float(altar["reach_min"])
	altar_reach_pad = float(altar["reach_pad"])
	power_time = float(altar["power_time"])
	for p: Dictionary in d["powers"]:
		power_id.append(str(p["id"]))
		power_name.append(str(p["name"]))
		power_desc.append(str(p["desc"]))
		power_color.append(Color(str(p["color"])))
		power_atk.append(float(p.get("atk", 1.0)))
		power_spd.append(float(p.get("spd", 1.0)))
		power_magnet.append(float(p.get("magnet", 1.0)))
		power_cd.append(float(p.get("cd", 1.0)))
	var spring: Dictionary = d["spring"]
	spring_r = float(spring["r"])
	spring_reach = float(spring["reach"])
	spring_heal = float(spring["heal"])
	spring_drain = float(spring["drain"])
	spring_recharge = float(spring["recharge_time"])
	spring_dry = float(spring["dry"])
	spring_show_full = float(spring["show_full"])
	var trap: Dictionary = d["trap"]
	trap_r = float(trap["r"])
	trap_player_reach = float(trap["player_reach"])
	trap_enemy_reach = float(trap["enemy_reach"])
	trap_radius = float(trap["radius"])
	trap_player_frac = float(trap["player_frac"])
	trap_lift = float(trap["lift"])
	for k: Dictionary in trap["kinds"]:
		trap_color.append(Color(str(k["color"])))
		trap_poison.append(int(k.get("poison", 0)))
		trap_dmg_base.append(float(k["dmg_base"]))
		trap_dmg_level.append(float(k["dmg_per_level"]))
		trap_slow.append(float(k.get("slow", 1.0)))
		trap_slow_time.append(float(k.get("slow_time", 0.0)))
		trap_knock.append(float(k.get("knock", 0.0)))
		trap_hurt_frac.append(float(k.get("player_frac", 0.0)))
		if k.has("player_slow"):
			trap_player_slow = float(k["player_slow"])
			trap_player_slow_time = float(k["player_slow_time"])
	var chest: Dictionary = d["chest"]
	chest_reach_min = float(chest["reach_min"])
	chest_reach_pad = float(chest["reach_pad"])
