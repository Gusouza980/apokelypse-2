extends "res://tools/capture_mew_intro.gd"

## Quadros da entrada do Moltres e da luta no Estádio das Cinzas
## (docs/plans/2026-12-04-moltres-ultima-volta-da-chama.md). Mesma ferramenta do Mew, com o lendário
## 146, os instantes do roteiro do Moltres (moltres_cue.gd) e o prefixo MOLTRESINTRO. Precisa de janela.
## Uso:
##   godot --fixed-fps 60 --path . -s res://tools/capture_moltres_intro.gd -- --out=/pasta [--dex=4]
##         [--at=0.3,0.75,...] [--fight=3] [--bench=1]

const MOLTRES_AT: Array[float] = [0.3, 0.75, 1.5, 2.3, 3.6, 4.8, 5.6, 6.1, 6.8, 7.5, 8.0, 8.5, 9.0, 9.8, 10.4, 10.7, 11.0, 11.6, 12.5, 12.9, 13.3, 13.8, 14.5, 14.9]


func _initialize() -> void:
	_tag = "moltres"
	_legend = 146
	_label = "MOLTRESINTRO"
	var custom_at := false
	var custom_legend := false
	for arg in OS.get_cmdline_user_args():
		custom_at = custom_at or arg.begins_with("--at=")
		custom_legend = custom_legend or arg.begins_with("--legend=")
		if arg.begins_with("--tag="):
			_tag = arg.substr(6)

	super._initialize()
	if not custom_at:
		_at = MOLTRES_AT.duplicate()
	if not custom_legend:
		_legend = 146
