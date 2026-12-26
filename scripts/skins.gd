class_name Skins
extends RefCounted

## Skins do Pokémon do jogador (plano 2026-12-12-skins-e-shinies-do-web, F2; web: js/data/skins.js e js/core/sprites.js).
## data/skins.json (gerado por tools/import_skins.js) vira estruturas tipadas UMA vez (`ensure`). As regras são as do web:
## - a skin se guarda por forma (`save.skins[dex][id] = {at}`) e, ao ganhar, vale para toda a linha que também a tem;
## - a escolhida fica em `save.skinPick[dex]` e só vale se o jogador a tem (`selected`);
## - na run, a skin que o jogador leva segue na evolução quando a próxima forma também a tem (`for_run`);
## - skin `shiny` (variante do brilhante) só existe e só vale com o Pokémon brilhante;
## - a cor do ataque de um tipo pode mudar com a skin (`attack_tint`, 5 paradas: contorno, escuro, médio, claro, brilho).
## Folhas em assets/pokemon/<dex>/<id>/ (a brilhante em <id>/s/; a variante brilhante só tem s/) e, na forma mega de uma
## variante brilhante com `mega`, em <id>/mega/s/. Carregam sob demanda (load na troca de folha), fora do atlas da horda.

const PATH := "res://data/skins.json"
const PORT_PATH := "res://data/skins_port.json" ## visuais exclusivos do port (mapas secretos), fora do que o importador regenera
const ROOT := "res://assets/pokemon/%d/%s/%s.png"
const SHINY_ROOT := "res://assets/pokemon/%d/%s/s/%s.png"
const MEGA_SHINY_ROOT := "res://assets/pokemon/%d/%s/mega/s/%s.png"

## Como se ganha cada skin, para a ficha trancada. O web não traz esse texto: `how` só diz a via ({via, id}) e as skins de
## evento sazonal vêm sem `how` (Loja Mimikyu no Halloween, Loja do Delibird no Natal, js/ui/menu.js). Nenhuma dessas fontes
## existe ainda no Godot; hoje elas chegam pela importação da partida do web.
const HOW_BY_SKIN := {
	"halloween": "Loja Mimikyu, no evento de Halloween do web.",
	"pao-de-mel": "Loja do Delibird, no evento de Natal do web.",
	"boneco-de-neve": "Loja do Delibird, no evento de Natal do web.",
	"sueter-natalino": "Loja do Delibird, no evento de Natal do web.",
	"floco-de-neve": "Loja do Delibird, no evento de Natal do web.",
}
## Nome em português das skins que o web nomeia em espanhol (o id é o mesmo do web).
const NAME_PT := {
	"boneco-de-neve": "Boneco de Neve",
	"sueter-natalino": "Suéter Natalino",
	"floco-de-neve": "Floco de Neve",
}
const HOW_BY_EVENT := {
	"koffing-cresselia": "Vença a Cresselia no evento semanal do web.",
	"charmander-suicune": "Vença o Suicune no evento semanal do web.",
}


class SkinDef:
	var id := ""
	var name := ""
	var shiny := false ## variante do brilhante: só vale com o Pokémon brilhante
	var dex := PackedInt32Array()
	var mega := PackedInt32Array() ## formas mega com folha própria desta skin (só variantes brilhantes, como no web)
	var how := {} ## {via, id} do web; vazio = sem fonte declarada
	var colors := {} ## dex (int) -> {tipo: PackedColorArray de 5 cores}


static var _list: Array[SkinDef] = []
static var _by_id: Dictionary = {} ## id -> SkinDef
static var _by_dex: Dictionary = {} ## dex -> Array[SkinDef]
static var _meta: Dictionary = {} ## dex -> geometria própria da skin (skin-sprites.js: Giratina Halloween)
static var _loaded := false


static func ensure() -> void:
	if _loaded:
		return
	_loaded = true
	_read(PATH)
	_read(PORT_PATH)


static func _read(path: String) -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		push_error("Skins: %s inválido" % path)
		return
	for row: Variant in (parsed as Dictionary).get("skins", []):
		if not (row is Dictionary):
			continue
		var d: Dictionary = row
		var sk := SkinDef.new()
		sk.id = str(d.get("id", ""))
		sk.name = str(d.get("name", sk.id))
		sk.shiny = bool(d.get("shiny", false))
		for n: Variant in d.get("dex", []):
			sk.dex.append(int(n))
		for n: Variant in d.get("mega", []):
			sk.mega.append(int(n))
		if d.get("how") is Dictionary:
			sk.how = d["how"]
		var colors: Variant = d.get("colors", {})
		if colors is Dictionary:
			for key: Variant in (colors as Dictionary).keys():
				var per_type := {}
				var row_t: Variant = (colors as Dictionary)[key]
				if not (row_t is Dictionary):
					continue
				for typ: Variant in (row_t as Dictionary).keys():
					var pal := _palette((row_t as Dictionary)[typ])
					if pal.size() == 5:
						per_type[str(typ)] = pal
				sk.colors[int(str(key))] = per_type
		_list.append(sk)
		_by_id[sk.id] = sk
		for n in sk.dex:
			if not _by_dex.has(n):
				_by_dex[n] = [] as Array[SkinDef]
			(_by_dex[n] as Array[SkinDef]).append(sk)
	var meta: Variant = (parsed as Dictionary).get("sprite_meta", {})
	if meta is Dictionary:
		for key: Variant in (meta as Dictionary).keys():
			_meta[int(str(key))] = (meta as Dictionary)[key]


## 5 hex -> 5 cores; um hex só vira 5 paradas (skins.js ramp).
static func _palette(raw: Variant) -> PackedColorArray:
	var out := PackedColorArray()
	if raw is Array and (raw as Array).size() >= 5:
		for k in 5:
			out.append(Color(str((raw as Array)[k])))
		return out
	if raw is String:
		return ramp(str(raw))
	return out


## skins.js ramp: contorno, escuro, o próprio hex, claro e brilho.
static func ramp(hex: String) -> PackedColorArray:
	var h := hex.trim_prefix("#")
	if h.length() != 6 or not h.is_valid_hex_number():
		return PackedColorArray()
	var base := Color("#" + h)
	var r := base.r8
	var g := base.g8
	var b := base.b8
	var out := PackedColorArray()
	for k: Vector2 in [Vector2(0.16, 0.0), Vector2(0.42, 0.0)]:
		out.append(Color8(_mix8(r, k), _mix8(g, k), _mix8(b, k)))
	out.append(base)
	for k: Vector2 in [Vector2(1.2, 28.0), Vector2(1.05, 96.0)]:
		out.append(Color8(_mix8(r, k), _mix8(g, k), _mix8(b, k)))
	return out


static func _mix8(x: int, k: Vector2) -> int:
	return clampi(roundi(float(x) * k.x + k.y), 0, 255)


# ---------------------------------------------------------------- dados

static func all() -> Array[SkinDef]:
	ensure()
	return _list


static func known(id: String) -> bool:
	ensure()
	return _by_id.has(id)


static func by_id(id: String) -> SkinDef:
	ensure()
	return _by_id.get(id) as SkinDef


## Variante do brilhante (só vale com o Pokémon brilhante).
static func shiny_only(id: String) -> bool:
	var sk := by_id(id)
	return sk != null and sk.shiny


## A skin tem folha própria da forma mega `dex` (campo `mega`).
static func has_mega(id: String, dex: int) -> bool:
	var sk := by_id(id)
	return sk != null and sk.mega.has(dex)


## Skins da forma `dex`. `shiny` -1 = todas; 0 esconde as variantes do brilhante (o Pokémon não está brilhante); 1 = todas.
static func of(dex: int, shiny := -1) -> Array[SkinDef]:
	ensure()
	var out: Array[SkinDef] = []
	if not _by_dex.has(dex):
		return out
	for sk: SkinDef in _by_dex[dex]:
		if shiny == 0 and sk.shiny:
			continue
		out.append(sk)
	return out


## A forma `dex` tem a skin `id`?
static func dex_has(dex: int, id: String) -> bool:
	for sk in of(dex):
		if sk.id == id:
			return true
	return false


## Quantas skins existem (todas as formas).
static func count() -> int:
	ensure()
	return _list.size()


# ---------------------------------------------------------------- save

static func _bag(save: Dictionary, dex: int) -> Dictionary:
	var skins: Variant = save.get("skins")
	if not (skins is Dictionary):
		return {}
	var bag: Variant = (skins as Dictionary).get(str(dex))
	return bag if bag is Dictionary else {}


static func owns(save: Dictionary, dex: int, id: String) -> bool:
	return id != "" and _bag(save, dex).has(id)


## Quantas skins da forma `dex` o jogador tem.
static func owned_count(save: Dictionary, dex: int) -> int:
	var n := 0
	for sk in of(dex):
		if owns(save, dex, sk.id):
			n += 1
	return n


## Id escolhida para `dex`, só se o jogador de fato a tem; senão "".
static func selected(save: Dictionary, dex: int) -> String:
	var pick: Variant = save.get("skinPick")
	if not (pick is Dictionary):
		return ""
	var id := str((pick as Dictionary).get(str(dex), ""))
	return id if owns(save, dex, id) else ""


## SkinDef na run (skins.js forRun): a que vem da forma anterior segue se esta forma a tem e o jogador também; senão a escolhida.
static func for_run(save: Dictionary, dex: int, carry: String) -> String:
	if carry != "" and owns(save, dex, carry) and dex_has(dex, carry):
		return carry
	return selected(save, dex)


## Há skin desta forma que o jogador ainda não tem.
static func locked(save: Dictionary, dex: int) -> bool:
	for sk in of(dex):
		if not owns(save, dex, sk.id):
			return true
	return false


## Escolhe a skin `id` para `dex` ("" = nenhuma). Só grava se o jogador a tem. Não grava o arquivo.
static func select(save: Dictionary, dex: int, id: String) -> bool:
	if not (save.get("skinPick") is Dictionary):
		save["skinPick"] = {}
	var pick: Dictionary = save["skinPick"]
	if id == "":
		pick.erase(str(dex))
		return true
	if not owns(save, dex, id):
		return false
	pick[str(dex)] = id
	return true


## Formas da linha de `anchor` que têm a skin `id` (skins.js lineOf).
static func line_of(anchor: int, id: String) -> Array[int]:
	var out: Array[int] = []
	var fam := ShinyCollection.family(anchor)
	if not fam.has(anchor):
		fam.append(anchor)
	for d in fam:
		if dex_has(d, id):
			out.append(d)
	return out


## Dá a skin a todas as formas da linha que a têm (skins.js grantLine). Quem a tinha escolhida em alguma forma passa a tê-la
## escolhida nas formas novas que não têm escolha. Devolve true se entrou alguma forma nova. `at` < 0: a data mais antiga
## já guardada na linha, ou agora.
static func grant_line(save: Dictionary, anchor: int, id: String, at := -1) -> bool:
	if not dex_has(anchor, id):
		return false
	if not (save.get("skins") is Dictionary):
		save["skins"] = {}
	var skins: Dictionary = save["skins"]
	var targets := line_of(anchor, id)
	if targets.is_empty():
		return false
	var ts := at
	if ts < 0:
		for d in targets:
			var ent: Variant = _bag(save, d).get(id)
			if ent is Dictionary and (ent as Dictionary).has("at"):
				var t := int((ent as Dictionary)["at"])
				if ts < 0 or t < ts:
					ts = t
	if ts < 0:
		ts = int(Time.get_unix_time_from_system() * 1000.0)
	var picked := false
	var pick: Variant = save.get("skinPick")
	if pick is Dictionary:
		for d in targets:
			if str((pick as Dictionary).get(str(d), "")) == id:
				picked = true
	var any_new := false
	for d in targets:
		var key := str(d)
		if not (skins.get(key) is Dictionary):
			skins[key] = {}
		var bag: Dictionary = skins[key]
		if bag.has(id):
			continue
		bag[id] = {"at": ts}
		any_new = true
		if picked:
			if not (save.get("skinPick") is Dictionary):
				save["skinPick"] = {}
			if not (save["skinPick"] as Dictionary).has(key):
				save["skinPick"][key] = id
	return any_new


## Completa as formas que faltam da linha para quem já tinha a skin em parte dela (skins.js backfillSave).
static func backfill(save: Dictionary) -> bool:
	if not (save.get("skins") is Dictionary):
		return false
	var done := {}
	var changed := false
	for key: Variant in (save["skins"] as Dictionary).keys():
		if not str(key).is_valid_int():
			continue
		var dex := int(str(key))
		var bag: Variant = (save["skins"] as Dictionary)[key]
		if not (bag is Dictionary):
			continue
		for id: Variant in (bag as Dictionary).keys():
			if not dex_has(dex, str(id)):
				continue
			var mark := "%d:%s" % [ShinyCollection.root_of(dex), str(id)]
			if done.has(mark):
				continue
			done[mark] = true
			if grant_line(save, dex, str(id), -1):
				changed = true
	return changed


## Limpa o que não existe (skins.js sanitize): forma desconhecida, skin que a forma não tem, entrada sem data; e a escolha
## de skin que o jogador não tem.
static func sanitize(save: Dictionary) -> void:
	ensure()
	if not (save.get("skins") is Dictionary):
		save["skins"] = {}
	if not (save.get("skinPick") is Dictionary):
		save["skinPick"] = {}
	var skins: Dictionary = save["skins"]
	for key: Variant in skins.keys():
		var ok_key := str(key).is_valid_int() and _by_dex.has(int(str(key))) and not Stats.mon_of(int(str(key))).is_empty()
		var bag: Variant = skins[key]
		if not ok_key or not (bag is Dictionary):
			skins.erase(key)
			continue
		var dex := int(str(key))
		for id: Variant in (bag as Dictionary).keys():
			var e: Variant = (bag as Dictionary)[id]
			if not dex_has(dex, str(id)) or not (e is Dictionary):
				(bag as Dictionary).erase(id)
				continue
			var at := int((e as Dictionary).get("at", 0)) if ((e as Dictionary).get("at") is int or (e as Dictionary).get("at") is float) else 0
			(bag as Dictionary)[id] = {"at": at if at > 0 else int(Time.get_unix_time_from_system() * 1000.0)}
		if (bag as Dictionary).is_empty():
			skins.erase(key)
	var pick: Dictionary = save["skinPick"]
	for key: Variant in pick.keys():
		var id: Variant = pick[key]
		if not (id is String) or not owns(save, int(str(key)) if str(key).is_valid_int() else -1, str(id)):
			pick.erase(key)


# ---------------------------------------------------------------- desenho

## A skin `id` vale com esta versão? A variante do brilhante some na versão normal (sprites.js Animator).
static func effective(id: String, shiny: bool) -> String:
	if id == "" or not known(id):
		return ""
	if shiny_only(id) and not shiny:
		return ""
	return id


## Caminho da folha `anim` da forma `dex` com a skin `id` ("" = sem skin). Sem a skin nesta forma, a folha comum
## (PokemonSprites/MegaSprites). Mega: só a variante brilhante com `mega` tem folha própria, e só na versão brilhante.
static func sheet_path(dex: int, id: String, anim: String, shiny: bool, mega := false) -> String:
	var sk := effective(id, shiny)
	if mega:
		if sk != "" and shiny and shiny_only(sk) and has_mega(sk, dex):
			return MEGA_SHINY_ROOT % [dex, sk, anim]
		return MegaSprites.sheet_path(dex, anim, shiny)
	if sk == "" or not dex_has(dex, sk):
		return PokemonSprites.sheet_path(dex, anim, shiny)
	if shiny or shiny_only(sk):
		return SHINY_ROOT % [dex, sk, anim]
	return ROOT % [dex, sk, anim]


## Geometria própria da skin nesta forma (formato do sprites_meta.json: anim -> {w, h, n, r, ax, ay, d}); vazio = a da forma.
static func book(dex: int, id: String) -> Dictionary:
	ensure()
	if id == "" or not dex_has(dex, id) or not _meta.has(dex):
		return {}
	return ((_meta[dex] as Dictionary).get("a", {}) as Dictionary)


## Escala visual extra da folha da skin (skin-sprites.js `vs`; a Giratina Halloween é desenhada maior e encolhe à metade).
static func visual_scale(dex: int, id: String) -> float:
	ensure()
	if id == "" or not dex_has(dex, id) or not _meta.has(dex):
		return 1.0
	return float((_meta[dex] as Dictionary).get("vs", 1.0))


## Paleta do tipo `type` com a skin `id` na forma `dex` (skins.js attackTint): 5 cores, ou vazio se a skin não muda esse tipo.
static func attack_tint(dex: int, id: String, type: String) -> PackedColorArray:
	if id == "" or type == "":
		return PackedColorArray()
	var sk := by_id(id)
	if sk == null or not sk.dex.has(dex):
		return PackedColorArray()
	var row: Dictionary = sk.colors.get(dex, {})
	return row.get(type, PackedColorArray())


## Tipos que a skin pinta nesta forma (no máximo dois hoje: a Giratina Halloween pinta Fantasma e Dragão).
static func tinted_types(dex: int, id: String) -> PackedStringArray:
	var out := PackedStringArray()
	var sk := by_id(id)
	if sk == null or not sk.dex.has(dex):
		return out
	for typ: Variant in (sk.colors.get(dex, {}) as Dictionary).keys():
		out.append(str(typ))
	out.sort()
	return out


## Nome da skin para a tela.
static func display_name(id: String) -> String:
	var sk := by_id(id)
	if sk == null:
		return id
	return str(NAME_PT.get(id, sk.name))


## Texto de como se ganha a skin (ficha trancada).
static func how_text(id: String) -> String:
	var sk := by_id(id)
	if sk == null:
		return ""
	if str(sk.how.get("via", "")) == "site":
		var site := Regions.site(str(sk.how.get("id", "")))
		return "Vença %s no %s." % [site.name if site != null else "?", "Difícil" if str(sk.how.get("mode", "")) == "hard" else "Normal ou no Difícil"]
	if str(sk.how.get("via", "")) == "secret":
		if str(sk.how.get("mode", "")) == "hard":
			return "Prêmio de um lugar secreto de Kanto, vencido no Difícil."
		return "Prêmio de um lugar secreto de Kanto." # sem o nome: o mapa ainda pode estar como "???"
	if not sk.how.is_empty():
		var ev := str(sk.how.get("id", ""))
		if HOW_BY_EVENT.has(ev):
			return HOW_BY_EVENT[ev]
	return str(HOW_BY_SKIN.get(id, "Ainda sem fonte no Godot; chega pela importação do web."))
