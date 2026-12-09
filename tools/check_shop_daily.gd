extends SceneTree

## MTs do dia da Loja Kecleon (plano 2026-12-09-loja-kecleon): a rotação é determinística e igual à do web.
## Uso: godot --headless --path . --script res://tools/check_shop_daily.gd
## Confere: as 8 MTs de 4 dias batem com as do web (calculadas com o shop.js original no node: semente "kecleon:" + dia,
## FNV-1a e o mesmo embaralhamento); repetir dá a mesma lista; dias diferentes dão listas diferentes; as 8 são distintas e
## existem em moves.json; 57 MTs vendáveis ('agility' não existe nos dois jogos); o dia vem de Brasília (UTC−3);
## `day_override` fixa o dia; sem nenhuma MT para o parceiro, a última vira uma que ele aprende (e é sempre a mesma).

## Listas do web (node, js/data/shop.js dailyTms com js/data/tms.js; ver plano, Registro).
const WEB := {
	"20261209": "nasty-plot,seed-bomb,psycho-cut,spikes,dragon-claw,ice-beam,substitute,mud-shot",
	"20261210": "vacuum-wave,aura-sphere,flame-charge,electro-ball,leaf-storm,gyro-ball,bulldoze,spikes",
	"20260101": "disarming-voice,metal-claw,acid-spray,rock-slide,flame-charge,rock-tomb,hail,energy-ball",
	"20271231": "play-rough,disarming-voice,dragon-claw,toxic-spikes,flash-cannon,spikes,giga-drain,thunderbolt",
}

var _fails: Array[String] = []


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fails.append(msg)
		push_error(msg)


func _initialize() -> void:
	var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
	_check(KecleonShop.sellable().size() == 57 and not KecleonShop.sellable().has("agility"), "57 MTs vendáveis (%d)" % KecleonShop.sellable().size())
	var empty := {}
	for day: String in WEB.keys():
		var list := KecleonShop.daily_tms(empty, day, -1)
		_check(",".join(list) == str(WEB[day]), "dia %s: %s (web %s)" % [day, ",".join(list), WEB[day]])
		_check(list == KecleonShop.daily_tms(empty, day, -1), "dia %s não se repete" % day)
		var seen := {}
		for id in list:
			seen[id] = true
			_check(book.has(id), "%s não existe em moves.json" % id)
		_check(list.size() == 8 and seen.size() == 8, "dia %s: 8 distintas (%d)" % [day, seen.size()])
	_check(KecleonShop.daily_tms(empty, "20261209", -1) != KecleonShop.daily_tms(empty, "20261210", -1), "dias seguidos iguais")
	# Brasília: 02:00 UTC de 10/12 ainda é 09/12 lá; 03:00 UTC já é 10/12.
	var t := int(Time.get_unix_time_from_datetime_string("2026-12-10T02:00:00"))
	_check(KecleonShop.day_of_unix(t) == "20261209", "02:00 UTC = dia anterior em Brasília (%s)" % KecleonShop.day_of_unix(t))
	_check(KecleonShop.day_of_unix(t + 3600) == "20261210", "03:00 UTC = dia novo (%s)" % KecleonShop.day_of_unix(t + 3600))
	KecleonShop.day_override = "20261210"
	_check(KecleonShop.today() == "20261210" and ",".join(KecleonShop.daily_tms(empty)) == str(WEB["20261210"]), "day_override")
	KecleonShop.day_override = ""
	_check(KecleonShop.today().length() == 8, "today: %s" % KecleonShop.today())
	_check(KecleonShop.seconds_to_rotation() > 0 and KecleonShop.seconds_to_rotation() <= 86400, "segundos até a troca")
	# Troca da última pelo parceiro: procura um dia em que nenhuma das 8 serve ao Pikachu (25).
	var partner := 25
	var mine := KecleonShop.learnable(empty, partner)
	_check(not mine.is_empty(), "Pikachu aprende alguma MT")
	var found := ""
	for d in range(1, 29):
		var day := "202602%02d" % d
		var base := KecleonShop.daily_tms(empty, day, -1)
		var fits := false
		for id in base:
			if mine.has(id):
				fits = true
		if not fits:
			found = day
			var with := KecleonShop.daily_tms(empty, day, partner)
			_check(with.slice(0, 7) == base.slice(0, 7), "%s: só a última muda" % day)
			_check(mine.has(with[7]), "%s: a última (%s) é do Pikachu" % [day, with[7]])
			_check(with == KecleonShop.daily_tms(empty, day, partner), "%s: troca determinística" % day)
			break
	_check(found != "", "nenhum dia de fevereiro sem MT do Pikachu (teste sem caso)")
	# O parceiro vem do save quando não é dado.
	if found != "":
		_check(KecleonShop.daily_tms({"partner": partner}, found) == KecleonShop.daily_tms(empty, found, partner), "parceiro do save")
	if _fails.is_empty():
		print("check_shop_daily: OK (dia de troca testado: %s)" % found)
		quit(0)
	else:
		print("check_shop_daily: FALHOU %d" % _fails.size())
		quit(1)
