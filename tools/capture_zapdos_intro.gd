extends "res://tools/capture_mew_intro.gd"

## Quadros da entrada do Zapdos e da luta na Usina da Ilha do Trovão (roteiro "A Carga do Raio",
## docs/plans/2026-12-11-correcoes-2.md, item 4). Mesma ferramenta do Mew, com o lendário 145, os
## instantes do roteiro do Zapdos (zapdos_cue.gd) e o prefixo ZAPDOSINTRO. Precisa de janela.
## Uso:
##   godot --fixed-fps 60 --path . -s res://tools/capture_zapdos_intro.gd -- --out=/pasta [--dex=4]
##         [--at=1.2,3.2,...] [--fight=3] [--bench=1]

## Silêncio, primeiro raio, carga nos anéis, emblema, arcos, blackout, fio de luz, o raio com a
## silhueta, penas, cores, asas, mergulho, rente ao parceiro, rebote, subida e o final.
const ZAPDOS_AT: Array[float] = [0.95, 2.2, 3.2, 3.9, 4.8, 6.5, 7.5, 8.6, 9.4, 9.95, 10.4, 10.7, 11.1, 11.35, 12.5, 13.0, 13.55, 14.2, 14.9]


func _initialize() -> void:
	_tag = "zapdos"
	_legend = 145
	_label = "ZAPDOSINTRO"
	var custom_at := false
	var custom_legend := false
	for arg in OS.get_cmdline_user_args():
		custom_at = custom_at or arg.begins_with("--at=")
		custom_legend = custom_legend or arg.begins_with("--legend=")
		if arg.begins_with("--tag="):
			_tag = arg.substr(6)
	super._initialize()
	if not custom_at:
		_at = ZAPDOS_AT.duplicate()
	if not custom_legend:
		_legend = 145
