extends SceneTree

## Som ao vivo (plano 2026-12-08-som): o AudioDirector só roda com janela, então este teste abre uma (pequena) e usa o
## driver de áudio mudo, para não tocar nada nos alto-falantes.
## Uso: godot --path . --audio-driver Dummy --resolution 640x360 --script res://tools/probe_audio_live.gd
## Confere: acampamento toca música e floresta; a run troca para a música da run (crossfade), a chuva liga as camadas, um
## relâmpago (pulso novo no WeatherFx) vira trovão, o grito do elite (sinal do EliteRun) toca e a pausa abaixa a música.

var _t := 0.0
var _step := 0
var _fail := ""
var _dir: Node
var _started := false


func _process(delta: float) -> bool:
	if not _started:
		_started = true
		root.get_node("SaveGame").call("use_memory_defaults")
		_dir = root.get_node("AudioDirector")
		change_scene_to_file("res://scenes/title.tscn")
		return false
	_t += delta
	match _step:
		-1:
			pass
		0:
			if _t > 4.0:
				_check(str(_dir.get("mode")) == "camp", "modo %s no acampamento" % str(_dir.get("mode")))
				_check(_playing("camp_music") and _playing("camp_fire") and _playing("camp_crickets"), "acampamento mudo")
				change_scene_to_file("res://scenes/slice_clearing.tscn")
				_next()
		1:
			if _t > 5.0:
				_check(str(_dir.get("mode")) == "run", "modo %s na run" % str(_dir.get("mode")))
				_check(_playing("run_music") and not _playing("camp_music") and not _playing("camp_fire"), "crossfade não aconteceu: run %s, acampamento %s, fogueira %s" % [_playing("run_music"), _playing("camp_music"), _playing("camp_fire")])
				Weather.start("rain", 60.0, true)
				_next()
		2:
			if _t > 4.0:
				_check(_playing("rain_light"), "chuva muda")
				var fx := current_scene.get_node_or_null("HUD/WeatherFx")
				_check(fx != null, "sem WeatherFx")
				if fx:
					var log: PackedFloat32Array = fx.get("pulse_log")
					log.append(9999.0)
					fx.set("pulse_log", log)
				_next()
		3:
			if _t > 3.0:
				_check(int(_dir.get("thunders")) >= 1, "relâmpago sem trovão")
				var er := current_scene.get_tree().get_first_node_in_group("elite_run")
				_check(er != null, "sem EliteRun")
				_check(er != null and er.is_connected("scream_started", Callable(_dir, "scream")), "grito do EliteRun não ligado ao AudioDirector")
				_dir.call("scream")
				_check(int(_dir.get("screams")) == 1 and _playing_prefix("cry") and _playing_prefix("waves"), "grito não tocou")
				current_scene.get_node("RunDirector").call("set_paused", true)
				_next()
		4:
			if _t > 2.5:
				var p := _dir.get_node("run_music") as AudioStreamPlayer
				_check(p.playing and p.volume_db < -8.0, "pausa não abaixou a música (%.1f dB)" % p.volume_db)
				var bank := _dir.get_node_or_null("Sfx")
				_check(bank != null and int(bank.get("plays")) > 0 and Sfx.queued > 0, "efeitos de jogo não tocaram (fila %d)" % Sfx.queued)
				print("sfx: fila %d, fora da tela %d, tocados %d, cortados por intervalo %d" % [Sfx.queued, Sfx.culled, int(bank.get("plays")), int(bank.get("dropped_gap"))])
				Weather.reset()
				if _fail != "":
					push_error(_fail)
					quit(1)
				else:
					print("AUDIO_LIVE_OK")
					quit()
				return true
	return false


func _next() -> void:
	_step += 1
	_t = 0.0


func _playing(node_name: String) -> bool:
	var p := _dir.get_node_or_null(node_name) as AudioStreamPlayer
	return p != null and p.playing


func _playing_prefix(prefix: String) -> bool:
	for p in _dir.get_children():
		if str(p.name).begins_with(prefix) and (p as AudioStreamPlayer).playing:
			return true
	return false


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
