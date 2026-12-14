class_name Difficulty
extends RefCounted

## Um bloco de data/difficulty.json (plano docs/plans/2026-12-10-dificuldades.md), convertido uma vez para campos
## tipados. A run lê o bloco do modo atual pelo RunConfig (`RunConfig.diff`).

const DATA_PATH := "res://data/difficulty.json"
const MODES: Array[String] = ["easy", "normal", "hard"]
const GROUPS: Array[String] = ["Você", "Selvagens", "Chefes e líderes"] ## grupos das linhas de summary()

var mode := ""
var player_spd := 1.0
var player_atk := 1.0
var player_xp := 1.0
var wild_hp := 1.0
var wild_dmg := 1.0
var wild_spd := 1.0
var spawn := 1.0
var alive_cap := 96
var ramp_hp := 1.0
var ramp_dmg := 1.0
var ramp_secs := 0.0
var fan_one := false
var support_mul := 1.0
var support_extra := 0
var boss_hp := 1.0
var boss_dmg := 1.0
var boss_spd := 1.0
var boss_cd := 1.0
var boss_true_frac := 0.3 ## parte do dano de chefe que é real (ignora a defesa)
var boss_milestones := true ## os chefes de marco levam os multiplicadores de chefe
var coins := 1.0
var tickets := 1.0
var run_tickets := 1
var win_ticket10 := 0
var site_gift := true

static var _all: Dictionary = {}


## Bloco do modo; um modo desconhecido cai no Fácil (o padrão do RunConfig).
static func of(m: String) -> Difficulty:
	if _all.is_empty():
		_load()
	return _all.get(m, _all["easy"]) as Difficulty


static func _load() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	var modes: Dictionary = d["modes"]
	for m: String in MODES:
		var src: Dictionary = modes[m]
		var p: Dictionary = src["player"]
		var w: Dictionary = src["wild"]
		var ramp: Dictionary = w["ramp"]
		var b: Dictionary = src["boss"]
		var r: Dictionary = src["reward"]
		var x := Difficulty.new()
		x.mode = m
		x.player_spd = float(p["spd"])
		x.player_atk = float(p["atk"])
		x.player_xp = float(p["xp"])
		x.wild_hp = float(w["hp"])
		x.wild_dmg = float(w["dmg"])
		x.wild_spd = float(w["spd"])
		x.spawn = float(w["spawn"])
		x.alive_cap = int(w["alive_cap"])
		x.ramp_hp = float(ramp["hp_start"])
		x.ramp_dmg = float(ramp["dmg_start"])
		x.ramp_secs = float(ramp["secs"])
		x.fan_one = bool(w["fan_one"])
		x.support_mul = float(w["support_mul"])
		x.support_extra = int(w["support_extra"])
		x.boss_hp = float(b["hp"])
		x.boss_dmg = float(b["dmg"])
		x.boss_spd = float(b["spd"])
		x.boss_cd = float(b["cd"])
		x.boss_true_frac = float(b["true_frac"])
		x.boss_milestones = bool(b["milestones"])
		x.coins = float(r["coins"])
		x.tickets = float(r["tickets"])
		x.run_tickets = int(r["run_tickets"])
		x.win_ticket10 = int(r["win_ticket10"])
		x.site_gift = bool(r["site_gift"])
		_all[m] = x


## Linhas do resumo do painel do mapa regional, geradas dos números: [texto, tom, grupo, curto] com tom 1 = bom para o
## jogador, -1 = ruim, 0 = neutro; `grupo` (GROUPS) e `curto` (o texto sem o sujeito) servem ao painel, que junta as
## linhas por grupo. Comparadas com o Normal (a referência), menos os prêmios, que saem em valor absoluto.
func summary() -> Array:
	var out: Array = []
	_pct(out, player_spd, "velocidade", " sua", 0, 1)
	_pct(out, player_atk, "dano", " seu", 0, 1)
	_pct(out, player_xp, "experiência", "", 0, 1)
	var ref := Difficulty.of("normal")
	_pct(out, wild_hp / ref.wild_hp, "vida", " dos selvagens", 1, -1)
	_pct(out, wild_dmg / ref.wild_dmg, "dano", " dos selvagens", 1, -1)
	_pct(out, wild_spd / ref.wild_spd, "velocidade", " dos selvagens", 1, -1)
	_pct(out, spawn / ref.spawn, "surgindo", " selvagens", 1, -1, true)
	out.append_array(rules())
	_pct(out, boss_hp / ref.boss_hp, "vida", " de chefes e líderes", 2, -1)
	_pct(out, boss_dmg / ref.boss_dmg, "dano", " de chefes e líderes", 2, -1)
	_pct(out, boss_spd / ref.boss_spd, "velocidade", " de chefes", 2, -1)
	_pct(out, ref.boss_cd / boss_cd, "ritmo de ataque", " de chefes", 2, -1)
	return out


## Regras da horda que não são um ±% (teto de vivos, rampa, leque de tiros, apoios), no formato das linhas de summary().
func rules() -> Array:
	var out: Array = []
	var ref := Difficulty.of("normal")
	if alive_cap != ref.alive_cap:
		out.append(["Até %d selvagens na tela (Normal: %d)" % [alive_cap, ref.alive_cap], -1 if alive_cap > ref.alive_cap else 1,
			GROUPS[1], "até %d na tela (Normal: %d)" % [alive_cap, ref.alive_cap]])
	if ramp_secs > 0.0:
		var mins := int(ramp_secs / 60.0)
		out.append(["Selvagens começam fracos e chegam à força normal em %d min" % mins, 1, GROUPS[1],
			"começam fracos (força normal em %d min)" % mins])
	if fan_one:
		out.append(["Selvagens atiram 1 projétil por vez", 1, GROUPS[1], "1 projétil por vez"])
	if support_mul != 1.0:
		var t := "%+d%% curandeiros, escudos e invocadores" % roundi((support_mul - 1.0) * 100.0)
		out.append([t, 1 if support_mul < 1.0 else -1, GROUPS[1], t])
	if support_extra > 0:
		out.append(["Mais curandeiros, escudos e invocadores", -1, GROUPS[1], "mais curandeiros, escudos e invocadores"])
	return out


## Quadro do painel do mapa regional: uma linha por grupo de GROUPS, com as células [vida, dano, velocidade, outro]
## ("outro": XP, quantos surgem, ritmo de ataque). Cada célula é [texto, tom]; "—" = igual ao Normal ou não se aplica.
func table() -> Array:
	var ref := Difficulty.of("normal")
	return [
		[_cell(1.0, 1), _cell(player_atk, 1), _cell(player_spd, 1), _cell(player_xp, 1, " XP")],
		[_cell(wild_hp / ref.wild_hp, -1), _cell(wild_dmg / ref.wild_dmg, -1), _cell(wild_spd / ref.wild_spd, -1),
			_cell(spawn / ref.spawn, -1, " surgindo")],
		[_cell(boss_hp / ref.boss_hp, -1), _cell(boss_dmg / ref.boss_dmg, -1), _cell(boss_spd / ref.boss_spd, -1),
			_cell(ref.boss_cd / boss_cd, -1, " ritmo")],
	]


## Prêmios: [texto, tom] (mesmo formato de summary). `with_gift`: inclui a linha do prêmio da 1ª vitória do local
## (o painel do mapa a mostra à parte, com o prêmio do local escolhido).
func rewards(with_gift := true) -> Array:
	var out: Array = []
	out.append(["Moedas: ×%s" % _num(coins), 0 if coins == 1.0 else (1 if coins > 1.0 else -1)])
	out.append(["Tickets por abate: ×%s" % _num(tickets), 0 if tickets == 1.0 else (1 if tickets > 1.0 else -1)])
	out.append(["Tickets por sobreviver: %d" % run_tickets, 0 if run_tickets == 1 else (1 if run_tickets > 1 else -1)])
	if win_ticket10 > 0:
		out.append(["+%d ticket ×10 por vitória" % win_ticket10, 1])
	if with_gift:
		out.append(["Prêmio da 1ª vitória do local: " + ("sim" if site_gift else "não"), 0 if site_gift else -1])
	return out


## "+25% vida dos selvagens" (curto "+25% vida", grupo Selvagens) quando `mul` não é 1. `subject` vem depois do texto (ou
## antes, com `subject_first`). `good_up`: 1 se subir é bom para o jogador, -1 se é ruim.
static func _pct(out: Array, mul: float, what: String, subject: String, group: int, good_up: int, subject_first := false) -> void:
	var p := roundi((mul - 1.0) * 100.0)
	if p == 0:
		return
	var short := "%+d%% %s" % [p, what]
	var full := ("%+d%%%s %s" % [p, subject, what]) if subject_first else short + subject
	out.append([full, good_up if p > 0 else -good_up, GROUPS[group], short])


## Célula de table(): "+25%" com o tom (`good_up`: 1 se subir é bom para o jogador), ou "—" quando `mul` é 1.
static func _cell(mul: float, good_up: int, suffix := "") -> Array:
	var p := roundi((mul - 1.0) * 100.0)
	if p == 0:
		return ["—", 0]
	return ["%+d%%%s" % [p, suffix], good_up if p > 0 else -good_up]


static func _num(v: float) -> String:
	var s := "%.2f" % v
	s = s.rstrip("0").rstrip(".")
	return s.replace(".", ",")
