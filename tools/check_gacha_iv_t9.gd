extends SceneTree

## Uso completo do gacha com IVs, só com entrada de verdade pelo `Input` (plano ivs-e-bolas-do-gacha, T9):
## ×1 com Enter (repetido), Enter adianta, o foco já está num botão do cartão, Esquerda/Direita trocam de
## botão, Enter escolhe e o IV vai para o RunConfig; o parceiro com esse IV entra na run com a vida certa
## (IV de vida aplicado em Stats.play_stats); depois um ×10 com X: setas e Enter comparam e conservam, e
## Continuar volta à máquina. (Com -s o SaveGame fica desligado.)
## Roda com --fixed-fps 60 (tools/run_checks.sh): as esperas em quadros precisam do mesmo tempo de jogo sempre.

var _scene: Node
var _ui: Control
var _step := 0
var _wait := 0
var _item: Dictionary = {}
var _tries := 0


func _initialize() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.tickets = 20
	cfg.tickets_ten = 0
	# Seed de todos os streams, não só do gacha: as traits (Rng.traits) podem dar vida ao parceiro, e a run
	# chama Rng.begin_run(), que ressemeia o gacha antes do ×10.
	var rng: Node = root.get_node("Rng")
	rng.fixed_seed = 17
	rng.begin_run()
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true


func _press(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 4:
		return false
	_wait = 0
	var cfg: Node = root.get_node("RunConfig")
	match _step:
		0:
			_scene.call("open_gacha")
			_ui = _scene.get("_gacha")
			# O jogador já tem todos do banner, cada um com IV 14: toda tiragem é repetida.
			cfg.owned = (load("res://scripts/gacha_roll.gd") as GDScript).call("banner", 1)
			for d in cfg.owned:
				cfg.ivs[d] = PackedInt32Array([14, 14, 14, 14, 14, 14])
			_step = 1
		1:
			_press(KEY_ENTER)
			_step = 2
		2:
			if not bool(_ui.get("_busy")) or int(cfg.tickets) != 19:
				return _fail("Enter não girou (tickets %d)" % int(cfg.tickets))
			_press(KEY_ENTER)
			_step = 3
		3:
			if not bool(_ui.get("_done")):
				return _fail("Enter não adiantou a cena")
			_item = _ui.get("_iv_item")
			var card: IvCard = _ui.get("_iv_card")
			if not card.decision_pending() or not (root.gui_get_focus_owner() is Button) or not card.is_ancestor_of(root.gui_get_focus_owner()):
				return _fail("o foco devia estar num botão do cartão")
			# Quer o novo, seja melhor ou não: se o foco está em MANTER O MEU, ← vai para FICAR COM O NOVO.
			if root.gui_get_focus_owner() == card.get("_keep_old"):
				_press(KEY_LEFT)
			_step = 4
		4:
			var card: IvCard = _ui.get("_iv_card")
			if root.gui_get_focus_owner() != card.get("_keep_new"):
				return _fail("← não levou o foco para FICAR COM O NOVO")
			_press(KEY_ENTER)
			_step = 5
		5:
			if Array(cfg.call("iv_of", int(_item["dex"]))) != Array(_item["iv"]):
				return _fail("Enter no botão não conservou o IV novo")
			if root.gui_get_focus_owner() != _ui.get("_one"):
				return _fail("depois de escolher, o foco devia voltar ao botão girar")
			# Enter de novo volta à máquina (não gasta ticket).
			_press(KEY_ENTER)
			_step = 6
		6:
			if bool(_ui.get("_busy")) or int(cfg.tickets) != 19:
				return _fail("Enter depois da escolha devia só voltar à máquina (tickets %d)" % int(cfg.tickets))
			# O parceiro com o IV conservado entra na run com a vida certa.
			cfg.choose_partner(int(_item["dex"]))
			var scene := (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
			root.add_child(scene)
			set_meta("run", scene)
			_step = 7
		7:
			var scene: Node = get_meta("run")
			var player := scene.get_node("Charmander")
			var want := Stats.play_stats(Stats.mon_of(int(_item["dex"])), _item["iv"] as PackedInt32Array)
			# O Emblema Vital que tiver saído na tirada vai para a linha do sorteado e soma na vida da run.
			var want_hp := float(want["hp"]) + Traits.hp
			if int(player.get("species")) != int(_item["dex"]) or not is_equal_approx(float(player.get("max_hp")), want_hp):
				return _fail("parceiro na run: vida %s, esperado %s" % [str(player.get("max_hp")), str(want_hp)])
			scene.queue_free()
			cfg.dex = 4
			_step = 8
		8:
			# ×10 pelo teclado (X): adianta com Enter; as casas viram botões.
			_press(KEY_X)
			_step = 9
		9:
			if not bool(_ui.get("_ten_mode")) or int(cfg.tickets) != 9:
				return _fail("X não girou o ×10 (tickets %d)" % int(cfg.tickets))
			_press(KEY_ENTER)
			_step = 10
		10:
			if not bool(_ui.get("_done")) or not (_ui.get("_cont") as Button).visible:
				return _fail("o ×10 não chegou aos resultados")
			var focus := root.gui_get_focus_owner()
			if focus == null:
				return _fail("sem foco nos resultados")
			# Se o foco caiu numa casa (há IV melhor), Enter abre o cartão e Enter conserva o melhor.
			if focus != _ui.get("_cont"):
				_press(KEY_ENTER)
				_step = 11
			else:
				_step = 13
		11:
			if not bool(_ui.get("_compare_open")):
				return _fail("Enter na casa não abriu o cartão")
			_press(KEY_ENTER)
			_step = 12
		12:
			# O cartão fecha sozinho depois de escolher (0,45 s); espera e confere.
			_tries += 1
			if bool(_ui.get("_compare_open")):
				if _tries > 40:
					return _fail("o cartão não fechou depois de escolher")
				return false
			_step = 13
		13:
			# Desce até o Continuar com ↓ e confirma com Enter. Se ainda há IV melhor pendente, o ACEITAR IVS
			# MELHORES fica à esquerda dele e o ↓ pode cair ali: → passa ao Continuar.
			if root.gui_get_focus_owner() == _ui.get("_cont"):
				_press(KEY_ENTER)
				_step = 14
			else:
				_tries += 1
				if _tries > 80:
					return _fail("↓ não chegou ao Continuar")
				_press(KEY_RIGHT if root.gui_get_focus_owner() == _ui.get("_accept") else KEY_DOWN)
		14:
			if bool(_ui.get("_busy")) or (_ui.get("_grid") as Control).visible:
				return _fail("Continuar não voltou à máquina")
			print("GACHA_IV_T9_OK")
			quit()
			return true
	return false
