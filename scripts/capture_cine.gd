extends CanvasLayer

## Cena da Pokébola em pixel art (plano companheiros-captura, T3; roteiro do web: js/systems/run-allies.js drawCine).
## Contrato: `play(info)` com {dex, name, success, shakes, bond, legendary, speed, meta, types, at} e o sinal
## `finished(success)` quando o jogador confirma a tela de resultado (Enter, Espaço, C ou clique no botão).
## O resultado já vem decidido (AllyCapture); aqui só se encena. Tempos e cores em data/allies.json "cine".
##
## Roteiro: arremesso em arco (bola girando), o Pokémon vira luz branca e vermelha e é sugado, a bola cai e quica
## (poeira), balança até 3 vezes com a luz piscando e então o resultado. Suspense (desvio intencional do web):
## sucesso e falha em 3 balanços são idênticos até o instante do resultado, com a pausa do coração (luz pulsando
## tum-tum, vinheta fechando, zoom lento e um silêncio no fim); falhas em 1 ou 2 balanços têm o "quase" (a bola trava,
## brilha e abre). Sucesso: clique, brilho na cor do vínculo, estrelas (raios dourados se lendário). Falha: a bola
## racha, clarão vermelho, o Pokémon volta e foge.
##
## Tudo é desenhado por código em grade de px de arte: o palco (`_stage`) tem escala de `art_px` px de tela por px de
## arte, a bola é assada em texturas NEAREST no início (32 ângulos, 4 aberturas, 2 metades) e as partículas vivem num
## pool de arrays tipados (sem alocar por quadro). A árvore está pausada durante a cena: PROCESS_MODE_ALWAYS.
##
## Lendário (plano 2026-12-09-captura-de-lendarios; LegendCapture): `info.kind = "legend"`, sem vínculo; `ball` "master"
## pinta a bola de roxo com as bolinhas rosa; `chance` (0–1) aparece na placa de cima; `owned` diz se a espécie é
## repetida. Sucesso sempre dourado (raios lendários); falha: "Você venceu, mas X escapou…".
## Sons (web run-allies.js/rift.js): queda da bola, cada balanço, clique (+ fanfarra lendária) e a bola rachando.

signal finished(success: bool)

## Pool de partículas (estrelas, poeira, faíscas): capacidade fixa e swap-remove.
const MAXP := 220
## Anéis que se expandem (clarões): capacidade fixa.
const MAXR := 8
## Bola: lado das texturas assadas e raio, em px de arte.
const BALL_TEX := 18
const BALL_R := 6.0
const ANGLES := 32
const OPEN_STEPS := 4
## Abertura máxima da tampa (rad) e ponto da dobradiça (px de arte, do centro).
const OPEN_MAX := 1.2
const HINGE := Vector2(-5.5, 0.0)
## Quiques da queda (frações do trecho, como no web cineBall) e as alturas em px de arte.
const DROP_FALL := 0.5
const DROP_B1 := 0.78
const BOUNCE1 := 14.0
const BOUNCE2 := 5.0
## Arremesso: de onde a bola sai (px de arte, relativo aos pés) e a altura do arco.
const THROW_FROM := Vector2(-170.0, 50.0)
const THROW_ARC := 70.0
## Balanços: ângulo do primeiro (rad), quanto cresce a cada um e a parte do balanço em que a bola se mexe.
const WOBBLE_AMP := 0.34
const WOBBLE_GROW := 0.07
const WOBBLE_PART := 0.6
## Fuga: velocidade (px de arte/s) e intervalo das nuvens de poeira (s).
const FLEE_SPEED := 190.0
const FLEE_PUFF := 0.15

## Rachadura da falha (px de arte do centro da bola), na ordem em que aparece.
const CRACK: Array[Vector2] = [Vector2(0, -1), Vector2(-1, -2), Vector2(-1, -3), Vector2(0, -4), Vector2(0, -5),
		Vector2(1, 0), Vector2(1, 1), Vector2(0, 2), Vector2(0, 3), Vector2(1, 4), Vector2(-2, -3), Vector2(-3, -4),
		Vector2(2, 2), Vector2(3, 2)]

enum { P_SQUARE, P_STAR, P_MOTE }

# Paleta da bola e dos efeitos (pixel art, contorno de tinta como os HUDs).
const INK := Color("1c1622")
const RED := Color("e0423c")
const RED_LO := Color("9c2430")
const RED_HI := Color("ff8a6e")
## Master Ball (as cores da bola Master do gacha_machine.gd): roxa com as duas bolinhas rosa.
const MASTER := Color("a45fe0")
const MASTER_LO := Color("6a2fa8")
const MASTER_HI := Color("d6a8ff")
const MASTER_MARK := Color("ff8fd0")
const WHITE := Color("eef0f4")
const WHITE_LO := Color("a9aec0")
const WHITE_HI := Color("ffffff")
const LIGHT_RED := Color("ff3b3b")
const DUST := Color("cfc3a2")
const DUST_LO := Color("8f866e")
const STAR := Color("ffe27a")
const NIGHT := Color(0.02, 0.03, 0.05)

static var _tint_shader: Shader
## Texturas assadas por bola ("poke", "master"): [ângulos, aberturas, tampa, base]. Assadas uma vez por processo.
static var _ball_sets: Dictionary = {}
var _ball_frames: Array[ImageTexture] = []
var _open_frames: Array[ImageTexture] = []
var _ball_top: ImageTexture
var _ball_bottom: ImageTexture
var _master := false
var _kind := "ally"
var _chance_text := ""

var _info: Dictionary = {}
var _playing := false
var _done := false
var _success := false
var _shakes := 3
var _speed := 1.0
var _legendary := false
var _accent := Color.WHITE
var _suck_col := Color.RED
var _fail_col := Color.RED
var _legend_col := Color.GOLD

# Tempos (s de cena).
var _t_throw := 0.7
var _t_suck := 1.55
var _t_drop := 2.45
var _t_sh0 := 2.75
var _t_shake := 1.05
var _t_pad := 0.15
var _t_confirm := 0.22
var _t_final := 1.9
var _t_silence := 0.4
var _t_almost := 1.25
var _t_heart := 0.82
var _t_panel := 1.25
var _t_crack := 0.24
var _t_flee := 1.05
var _art_px := 6.0
var _dim := 0.9
var _shakes_end := 0.0
var _tr := 0.0

var _t := 0.0
## Tempo de tela (velocidade 1) para o que não acelera (zoom de entrada, piscadas da interface).
var _clock := 0.0
var _shake_amt := 0.0
var _rng := RandomNumberGenerator.new()

# Pokémon.
var _spr: PmdSprite
var _holder: Node2D
var _mat: ShaderMaterial
var _head := 24.0
var _hover := Vector2(0.0, -34.0)
var _mon_on := true
var _dizzy := true

# Bola (estado do quadro, em px de arte do palco).
var _ball_pos := Vector2.ZERO
var _ball_rot := 0.0
var _ball_open := 0.0
var _ball_sq := Vector2.ONE
var _ball_on := true
var _light := 0.0
var _light_col := Color.WHITE
var _glow := 0.0
var _glow_col := Color.WHITE
var _crack := 0.0
var _split := -1.0
var _vignette := 0.0
var _zoom := 1.0
var _flash := 0.0
var _flash_col := Color.WHITE
var _beam := 0.0
var _beam_col := Color.WHITE
var _pips := 0
var _beat := 0.0

# Nós de desenho.
var _stage: Node2D
var _back: Node2D
var _front: Node2D
var _over: Node2D
var _panel: Node2D
var _top: Node2D
var _dim_node: Node2D

# Partículas (struct-of-arrays).
var _pn := 0
var _pp := PackedVector2Array()
var _pv := PackedVector2Array()
var _pl := PackedFloat32Array()
var _pm := PackedFloat32Array()
var _ps := PackedFloat32Array()
var _pg := PackedFloat32Array()
var _pc := PackedColorArray()
var _pk := PackedInt32Array()
# Anéis.
var _rn := 0
var _rp := PackedVector2Array()
var _ra := PackedFloat32Array()
var _rr := PackedFloat32Array()
var _rd := PackedFloat32Array()
var _rc := PackedColorArray()

# Textos da tela de resultado (montados uma vez em play).
var _name_text := ""
var _msg_text := ""
var _bond_text := ""
var _legend_text := ""
## Trait de espécie que a captura deu (plano 2026-12-09-traits-captura; AllyMeta.emblem): duas linhas na cor da raridade,
## como no gacha ("TRAIT RARA · NOVA!  EMBLEMA DE FOGO" e o efeito); vazias sem trait.
var _emblem_text := ""
var _emblem_desc := ""
var _emblem_col := Color.WHITE
var _btn_text := ""
var _btn_rect := Rect2()
var _hover_btn := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 50
	_bake_ball()
	_pp.resize(MAXP)
	_pv.resize(MAXP)
	_pl.resize(MAXP)
	_pm.resize(MAXP)
	_ps.resize(MAXP)
	_pg.resize(MAXP)
	_pc.resize(MAXP)
	_pk.resize(MAXP)
	_rp.resize(MAXR)
	_ra.resize(MAXR)
	_rr.resize(MAXR)
	_rd.resize(MAXR)
	_rc.resize(MAXR)
	_over = Node2D.new()
	_over.name = "Over"
	_stage = Node2D.new()
	_stage.name = "Stage"
	_back = Node2D.new()
	_back.name = "Back"
	_front = Node2D.new()
	_front.name = "Front"
	_holder = Node2D.new()
	_holder.name = "Mon"
	_panel = Node2D.new()
	_panel.name = "Resultado"
	# Ordem: escurecer o jogo, palco (luz do chão, Pokémon, bola e efeitos), vinheta/clarões e a tela de resultado.
	var dim := Node2D.new()
	dim.name = "Dim"
	add_child(dim)
	dim.draw.connect(_draw_dim.bind(dim))
	add_child(_stage)
	_stage.add_child(_back)
	_stage.add_child(_holder)
	_stage.add_child(_front)
	add_child(_over)
	add_child(_panel)
	_back.draw.connect(_draw_back)
	_front.draw.connect(_draw_front)
	_over.draw.connect(_draw_over)
	_panel.draw.connect(_draw_panel)
	_panel.visible = false
	for n: Node2D in [_back, _front, _holder]:
		n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_dim_node = dim
	_top = Node2D.new()
	_top.name = "Topo"
	add_child(_top)
	_top.draw.connect(_draw_top)


func play(info: Dictionary) -> void:
	_info = info
	var c: Dictionary = AllyRoll.data()["cine"]
	_t_throw = float(c["throw"])
	_t_suck = float(c["suck"])
	_t_drop = float(c["drop"])
	_t_sh0 = float(c["shake_start"])
	_t_shake = float(c["shake"])
	_t_pad = float(c["result_pad"])
	_t_confirm = float(c["confirm_after"])
	_t_final = float(c["final_pause"])
	_t_silence = float(c["silence"])
	_t_almost = float(c["almost"])
	_t_heart = float(c["heart_period"])
	_t_panel = float(c["panel_delay"])
	_t_crack = float(c["crack"])
	_t_flee = float(c["flee_at"])
	_art_px = float(c["art_px"])
	_dim = float(c["dim"])
	_success = bool(info.get("success", false))
	_shakes = clampi(int(info.get("shakes", 3)), 1, 3)
	if _success:
		_shakes = 3
	_speed = maxf(1.0, float(info.get("speed", 1.0)))
	_legendary = _success and bool(info.get("legendary", false))
	var bond := int(info.get("bond", -1))
	var cols: Array = c["bond_colors"]
	_kind = str(info.get("kind", "ally"))
	_master = str(info.get("ball", "poke")) == "master"
	_bake_ball()
	_fail_col = Color(str(c["fail_color"]))
	_legend_col = Color(str(c["legend_color"]))
	_suck_col = MASTER_MARK if _master else Color(str(c["suck_color"]))
	_accent = Color(str(cols[clampi(bond, 0, cols.size() - 1)])) if _success else _fail_col
	if _kind == "legend":
		_accent = _legend_col if _success else _fail_col
		_chance_text = "MASTER BALL" if _master else "CHANCE %d%%" % int(roundf(float(info.get("chance", 0.0)) * 100.0))
	_shakes_end = _t_sh0 + float(_shakes) * _t_shake
	_tr = _shakes_end + (_t_final if _shakes >= 3 else _t_almost) + _t_pad
	var dex := int(info.get("dex", 1))
	_rng.seed = hash(dex) ^ 0x5eed
	_name_text = str(info.get("name", "?"))
	if _kind == "legend":
		if _success:
			_msg_text = "Você capturou %s!" % _name_text
			_bond_text = "Lendário da fenda"
			_legend_text = "Repetido: escolha o IV no fim da run" if bool(info.get("owned", false)) else "Novo na sua coleção!"
			_btn_text = "Vamos lá!"
		else:
			_msg_text = "Você venceu, mas %s escapou…" % _name_text
			_btn_text = "Que pena!"
	elif _success:
		_msg_text = "Você capturou %s!" % _name_text
		var names: Array = AllyRoll.data()["bond_rarity"]["names"]
		_bond_text = "Vínculo %s" % str(names[clampi(bond, 0, names.size() - 1)])
		# O selo já diz "Vínculo Lendário"; a linha extra só aparece quando o lendário vem de uma trait.
		_legend_text = "Traz uma trait lendária!" if _legendary and bond < 3 else ""
		_btn_text = "Vamos lá!"
	else:
		_msg_text = "%s escapou!" % _name_text
		_btn_text = "Que pena!"
	_set_emblem(info.get("meta") as AllyMeta if _success else null)
	_setup_mon(dex)
	_t = 0.0
	_clock = 0.0
	_playing = true
	_pose()
	_layout()


## Linhas da trait de espécie (como gacha_ui._show_trait): repetida sai apagada, "JÁ TINHA".
func _set_emblem(meta: AllyMeta) -> void:
	_emblem_text = ""
	_emblem_desc = ""
	if meta == null or meta.emblem == "":
		return
	var r := Traits.rarity_of(meta.emblem)
	_emblem_text = "TRAIT %s  ·  %s  %s" % [Traits.rarity_name(r).to_upper(), "NOVA!" if meta.emblem_new else "JÁ TINHA",
			Traits.name_of(meta.emblem).to_upper()]
	_emblem_desc = Traits.desc(meta.emblem)
	_emblem_col = Traits.rarity_color(r) if meta.emblem_new else Traits.rarity_color(r).darkened(0.35)


## Texto da trait na tela de resultado (checks e capturas).
func emblem_text() -> String:
	return _emblem_text


func _setup_mon(dex: int) -> void:
	_spr = PmdSprite.new()
	_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_holder.add_child(_spr)
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	var idle: Dictionary = PmdSprite.SHEETS["Idle"]
	if dex != 4 and meta is Dictionary and (meta as Dictionary).has(str(dex)):
		var book: Dictionary = (meta as Dictionary)[str(dex)]
		_spr.use_line(dex, book)
		if book.has("Idle"):
			idle = book["Idle"]
	_spr.facing = 0
	_head = float(idle.get("ay", 23.5))
	_hover = Vector2(0.0, -roundf(_head + 12.0))
	if _tint_shader == null:
		_tint_shader = Shader.new()
		_tint_shader.code = """shader_type canvas_item;
// Pinta o sprite com uma cor (luz da Pokébola, clarão do atordoado), mantendo o alfa. GL Compatibility.
uniform vec4 tint : source_color = vec4(1.0);
uniform float amount = 0.0;
void fragment() {
	vec4 c = COLOR;
	c.rgb = mix(c.rgb, tint.rgb, amount);
	COLOR = c;
}
"""
	_mat = ShaderMaterial.new()
	_mat.shader = _tint_shader
	_spr.material = _mat


func _input(event: InputEvent) -> void:
	if not _playing:
		return
	if event is InputEventMouseMotion:
		var over := _btn_rect.has_point((event as InputEventMouseMotion).position)
		if over != _hover_btn:
			_hover_btn = over
		return
	if not can_confirm():
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and (k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER or k.keycode == KEY_SPACE or k.keycode == KEY_C):
			get_viewport().set_input_as_handled()
			_confirm()
	elif event is InputEventMouseButton:
		var m := event as InputEventMouseButton
		if m.pressed and m.button_index == MOUSE_BUTTON_LEFT and _btn_rect.has_point(m.position):
			get_viewport().set_input_as_handled()
			_confirm()


## A tela de resultado já aceita a confirmação.
func can_confirm() -> bool:
	return _playing and not _done and _t >= _tr + _t_panel + _t_confirm


func _confirm() -> void:
	if _done:
		return
	_done = true
	_playing = false
	finished.emit(_success)


func _process(delta: float) -> void:
	if not _playing:
		return
	var prev := _t
	var step := delta * (_speed if _t < _tr else 1.0)
	_t += step
	if prev < _tr and _t > _tr:
		_t = _tr + (_t - _tr) / _speed
	_clock += delta
	_events(prev, _t)
	_pose()
	_step_parts(_t - prev)
	_shake_amt = maxf(0.0, _shake_amt - (_t - prev) * 3.5)
	_spr.advance(_t - prev)
	_layout()
	_dim_node.queue_redraw()
	_back.queue_redraw()
	_front.queue_redraw()
	_over.queue_redraw()
	_top.modulate = Color(1, 1, 1, clampf(_clock / 0.3, 0.0, 1.0) * (1.0 - _panel_in()))
	_top.visible = _top.modulate.a > 0.01
	if _top.visible:
		_top.queue_redraw()
	if _panel.visible:
		_panel.queue_redraw()


# ---------------------------------------------------------------- linha do tempo

func _cross(a: float, b: float, at: float) -> bool:
	return a < at and b >= at


func _rest() -> Vector2:
	return Vector2(0.0, -BALL_R)


func _events(a: float, b: float) -> void:
	if _cross(a, b, _t_throw):
		_dizzy = false
		_burst(_hover, 14, 70.0, WHITE_HI, 0.45, 0.0, P_SQUARE)
		_ring(_hover, 18.0, 0.35, WHITE_HI)
		_shake_amt = maxf(_shake_amt, 0.35)
	# Fagulhas de luz puxadas para a bola durante a sucção.
	if b > _t_throw and a < _t_suck - 0.2:
		var every := 0.018
		var k0 := floori((a - _t_throw) / every)
		var k1 := floori((b - _t_throw) / every)
		for _i in mini(k1 - k0, 6):
			var p := Vector2(_rng.randf_range(-16.0, 16.0), _rng.randf_range(-_head, 0.0))
			_spawn(p, Vector2.ZERO, 0.55, _rng.randf_range(1.0, 2.0), 0.0, WHITE_HI if _rng.randf() < 0.4 else _suck_col, P_MOTE)
	if _cross(a, b, _t_suck - 0.08):
		_ring(_hover, 14.0, 0.3, _suck_col)
		_burst(_hover, 10, 45.0, _suck_col, 0.35, 0.0, P_SQUARE)
	var span := _t_drop - _t_suck
	if _cross(a, b, _t_suck + span * DROP_FALL):
		Sfx.ui(Sfx.BALL)
		_dust(10, 1.0)
		_shake_amt = maxf(_shake_amt, 0.55)
	if _cross(a, b, _t_suck + span * DROP_B1):
		_dust(6, 0.6)
		_shake_amt = maxf(_shake_amt, 0.3)
	if _cross(a, b, _t_drop):
		_dust(4, 0.35)
		_shake_amt = maxf(_shake_amt, 0.15)
	for i in _shakes:
		var s0 := _t_sh0 + float(i) * _t_shake
		if _cross(a, b, s0 + _t_shake * WOBBLE_PART * 0.25):
			Sfx.ui(Sfx.SHAKE)
		if _cross(a, b, s0 + _t_shake * WOBBLE_PART * 0.25) or _cross(a, b, s0 + _t_shake * WOBBLE_PART * 0.75):
			_dust(3, 0.3)
			_shake_amt = maxf(_shake_amt, 0.18 + 0.05 * float(i))
	if _cross(a, b, _tr):
		if _success:
			_on_click()
		else:
			_shake_amt = maxf(_shake_amt, 0.3)
	if not _success:
		if _cross(a, b, _tr + _t_crack):
			_on_break()
		var fl := _tr + _t_flee
		if b > fl:
			var k0 := floori((a - fl) / FLEE_PUFF)
			var k1 := floori((b - fl) / FLEE_PUFF)
			if k1 > k0:
				var feet := Vector2(_flee_x(b) - 6.0, -1.0)
				for _j in 3:
					_spawn(feet, Vector2(_rng.randf_range(-60.0, -20.0), _rng.randf_range(-25.0, -5.0)), 0.4, _rng.randf_range(1.0, 3.0), 0.0, DUST, P_SQUARE)
	elif b > _tr and b < _tr + 3.0:
		# Brilhos cintilando em volta da bola capturada.
		var k0 := floori((a - _tr) / 0.06)
		var k1 := floori((b - _tr) / 0.06)
		if k1 > k0:
			var p := _ball_pos + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(10.0, 26.0)
			_spawn(p, Vector2(0.0, -8.0), 0.55, _rng.randf_range(1.0, 2.0), 0.0, _accent if _rng.randf() < 0.6 else WHITE_HI, P_STAR)


func _on_click() -> void:
	Sfx.ui(Sfx.CONFIRM)
	if _legendary:
		Sfx.ui(Sfx.LEGEND)
	_shake_amt = maxf(_shake_amt, 0.5)
	_ring(_rest(), 28.0, 0.5, WHITE_HI)
	_ring(_rest(), 42.0, 0.8, _accent)
	# Três estrelas grandes saltando da bola (o "clique" clássico).
	for i in 3:
		var ang := -PI * 0.5 + (float(i) - 1.0) * 0.62
		_spawn(_rest() + Vector2(0.0, -6.0), Vector2.from_angle(ang) * 78.0, 1.5, 3.0, 40.0, STAR if not _legendary else _legend_col, P_STAR)
	_burst(_rest(), 22, 90.0, _accent, 0.7, 20.0, P_STAR)
	_burst(_rest(), 14, 60.0, WHITE_HI, 0.45, 0.0, P_SQUARE)
	if _legendary:
		_burst(_rest(), 18, 120.0, _legend_col, 0.9, 10.0, P_STAR)


func _on_break() -> void:
	Sfx.ui(Sfx.ERROR)
	_shake_amt = maxf(_shake_amt, 0.9)
	_ring(_rest(), 34.0, 0.45, _fail_col)
	_ring(_rest(), 20.0, 0.3, WHITE_HI)
	_burst(_rest(), 26, 110.0, _fail_col, 0.6, 40.0, P_SQUARE)
	_burst(_rest(), 12, 70.0, WHITE_HI, 0.4, 0.0, P_SQUARE)
	_burst(_rest() + Vector2(0.0, 6.0), 8, 50.0, DUST, 0.5, 30.0, P_SQUARE)


func _flee_x(t: float) -> float:
	var r := t - _tr - _t_flee
	return 0.0 if r <= 0.0 else r * r * 60.0 + r * FLEE_SPEED


## Calcula a pose de tudo a partir de `_t` (sem estado: a mesma hora dá o mesmo quadro).
func _pose() -> void:
	var t := _t
	_ball_on = true
	_ball_open = 0.0
	_ball_rot = 0.0
	_ball_sq = Vector2.ONE
	_light = 0.0
	_light_col = LIGHT_RED
	_glow = 0.0
	_glow_col = _accent
	_crack = 0.0
	_split = -1.0
	_beam = 0.0
	_flash = 0.0
	_vignette = 0.0
	_beat = 0.0
	_mon_on = t < _t_suck
	var mon_pos := Vector2.ZERO
	var mon_scale := Vector2.ONE
	var tint_amt := 0.0
	var tint := WHITE_HI
	var zoom := 1.0
	if t < _t_throw:
		var u := t / _t_throw
		_ball_pos = Vector2(lerpf(THROW_FROM.x, _hover.x, u), lerpf(THROW_FROM.y, _hover.y, u) - sin(u * PI) * THROW_ARC)
		_ball_rot = u * TAU * 2.25
		# Atordoado: leve pulsar vermelho e tremor.
		tint = _fail_col
		tint_amt = 0.12 + 0.1 * sin(_clock * 9.0)
		mon_pos.x = roundf(sin(_clock * 40.0) * 0.6)
	elif t < _t_suck:
		var u := (t - _t_throw) / (_t_suck - _t_throw)
		var recoil := sin(clampf(u / 0.18, 0.0, 1.0) * PI) * 5.0
		_ball_pos = _hover + Vector2(-recoil * 0.4, -recoil)
		_ball_rot = (1.0 - clampf(u / 0.12, 0.0, 1.0)) * 0.8
		_ball_open = _ease_out(clampf(u / 0.16, 0.0, 1.0)) if u < 0.85 else 1.0 - _ease_out((u - 0.85) / 0.15)
		_beam = clampf((u - 0.1) / 0.1, 0.0, 1.0) * clampf((0.8 - u) / 0.1, 0.0, 1.0)
		_beam_col = WHITE_HI.lerp(_suck_col, clampf((u - 0.2) / 0.3, 0.0, 1.0))
		_glow = _ball_open * 0.8
		_glow_col = _beam_col
		tint_amt = clampf(u / 0.15, 0.0, 1.0)
		tint = WHITE_HI.lerp(_suck_col, clampf((u - 0.3) / 0.25, 0.0, 1.0))
		var f := 1.0 - _ease_out(clampf((u - 0.22) / 0.58, 0.0, 1.0))
		_mon_on = f > 0.02
		var stretch := 1.0 + (1.0 - f) * 0.9
		mon_scale = Vector2(f * (1.0 - (1.0 - f) * 0.4), f * stretch)
		mon_pos = Vector2(sin(u * 36.0) * 2.0 * (1.0 - u), lerpf(0.0, _hover.y + 6.0, 1.0 - f))
		zoom = 1.0 + 0.12 * _ease(u)
		if u < 0.12:
			_flash = (0.12 - u) / 0.12 * 0.55
			_flash_col = WHITE_HI
	elif t < _t_drop:
		var u := (t - _t_suck) / (_t_drop - _t_suck)
		var rest := _rest()
		var y := rest.y
		var land := -1.0
		if u < DROP_FALL:
			var v := u / DROP_FALL
			y = lerpf(_hover.y, rest.y, v * v)
		elif u < DROP_B1:
			var v := (u - DROP_FALL) / (DROP_B1 - DROP_FALL)
			y = rest.y - sin(v * PI) * BOUNCE1
			land = v
		else:
			var v := (u - DROP_B1) / (1.0 - DROP_B1)
			y = rest.y - sin(v * PI) * BOUNCE2
			land = v
		_ball_pos = Vector2(0.0, y)
		if land >= 0.0 and land < 0.18:
			var s := 1.0 - land / 0.18
			_ball_sq = Vector2(1.0 + 0.22 * s, 1.0 - 0.22 * s)
		_ball_rot = sin(u * PI * 3.0) * 0.25 * (1.0 - u)
		_light = 0.35
		zoom = 1.12
	else:
		_ball_pos = _rest()
		zoom = 1.12
		var k := (t - _t_sh0) / _t_shake
		var i := floori(k)
		var f := k - float(i)
		_pips = clampi(i + (1 if f >= WOBBLE_PART else 0), 0, _shakes) if t >= _t_sh0 else 0
		if t < _t_sh0:
			_light = 0.25
		elif i < _shakes:
			zoom += 0.035 * (float(i) + f)
			var amp := WOBBLE_AMP + WOBBLE_GROW * float(i)
			if f < WOBBLE_PART:
				var w := f / WOBBLE_PART
				_ball_rot = sin(w * TAU) * amp * (1.0 - w * 0.35)
				_light = 1.0 if fmod(f * 9.0, 1.0) < 0.6 else 0.45
				_glow = 0.35 * _light
				_glow_col = LIGHT_RED
			else:
				_light = 0.25
			_vignette = 0.12 * float(i)
		elif t < _tr:
			zoom += 0.035 * float(_shakes)
			var w := t - _shakes_end
			if _shakes >= 3:
				# A pausa do coração: tum-tum na luz, vinheta fechando, zoom lento; no fim, silêncio.
				var beat_len := _t_final - _t_silence
				var e := _ease(clampf(w / _t_final, 0.0, 1.0))
				zoom += 0.16 * e
				_vignette = 0.3 + 0.6 * e
				if w < beat_len:
					var p := fmod(w, _t_heart) / _t_heart
					_beat = maxf(_bump(p, 0.07, 0.07), 0.7 * _bump(p, 0.3, 0.07))
					_light = 0.2 + 0.8 * _beat
					_glow = 0.55 * _beat
					_glow_col = LIGHT_RED
					_ball_sq = Vector2(1.0 + 0.06 * _beat, 1.0 - 0.06 * _beat)
				else:
					_light = 0.0
			else:
				# O "quase": a bola trava e a luz cresce como se fosse fechar... e treme.
				var e := clampf(w / _t_almost, 0.0, 1.0)
				zoom += 0.08 * _ease(e)
				_vignette = 0.3 + 0.35 * e
				_light = 0.4 + 0.6 * e
				_light_col = LIGHT_RED.lerp(WHITE_HI, e * 0.6)
				_glow = 0.25 + 0.55 * e
				_glow_col = LIGHT_RED
				if e > 0.72:
					var tr := (e - 0.72) / 0.28
					_ball_pos.x += 1.0 if fmod(_clock * 30.0, 2.0) < 1.0 else -1.0
					_ball_rot = sin(_clock * 55.0) * 0.12 * tr
		else:
			var r := t - _tr
			zoom += 0.035 * float(_shakes) + (0.16 if _shakes >= 3 else 0.08)
			zoom = lerpf(zoom, 1.0, _ease(clampf(r / 1.2, 0.0, 1.0)))
			_vignette = 0.9 * (1.0 - clampf(r / 0.8, 0.0, 1.0))
			if _success:
				var hop := sin(clampf(r / 0.35, 0.0, 1.0) * PI) * 7.0
				_ball_pos.y -= roundf(hop)
				var sq := 0.25 * exp(-6.0 * r) * cos(18.0 * r)
				_ball_sq = Vector2(1.0 + sq, 1.0 - sq)
				_light = 1.0
				_light_col = _accent.lerp(WHITE_HI, 0.25)
				_glow = 0.6 + 0.12 * sin(r * 5.0)
				_glow_col = _accent
				_flash = clampf(0.45 - r * 1.6, 0.0, 0.45)
				_flash_col = WHITE_HI
			elif r < _t_crack:
				var c := r / _t_crack
				_crack = c
				_light = 1.0 if fmod(r * 24.0, 1.0) < 0.5 else 0.3
				_glow = 0.5
				_glow_col = _fail_col
				_ball_pos.x += 1.0 if fmod(_clock * 40.0, 2.0) < 1.0 else -1.0
				_ball_sq = Vector2(1.0 + 0.08 * c, 1.0 - 0.08 * c)
			else:
				var r2 := r - _t_crack
				_split = r2
				_crack = 1.0
				_flash = clampf(0.55 - r2 * 1.3, 0.0, 0.55)
				_flash_col = _fail_col
				_glow = clampf(0.8 - r2 * 1.2, 0.0, 0.8)
				_glow_col = _fail_col
				# O Pokémon volta, ainda vermelho, se assusta e foge.
				_mon_on = true
				var g := _ease_out(clampf(r2 / 0.3, 0.0, 1.0))
				mon_scale = Vector2(g, g)
				tint = _fail_col
				tint_amt = clampf(1.0 - r2 / 0.7, 0.0, 1.0)
				var hop := maxf(0.0, sin(clampf((r - 0.55) / 0.35, 0.0, 1.0) * PI)) * 12.0
				mon_pos = Vector2(_flee_x(t), -roundf(hop))
				if r >= _t_flee:
					_spr.facing = 2
					_spr.loop("Walk", 1.6)
					mon_pos.y -= roundf(absf(sin((r - _t_flee) * 14.0)) * 3.0)
	_zoom = zoom
	_holder.visible = _mon_on
	_holder.position = mon_pos.round()
	# O PmdSprite tem escala ART (2): meia escala aqui deixa 1 px de arte = 1 unidade do palco.
	_holder.scale = mon_scale / PmdSprite.ART
	_mat.set_shader_parameter("tint", tint)
	_mat.set_shader_parameter("amount", tint_amt)


func _layout() -> void:
	var view := get_viewport().get_visible_rect().size
	var k := minf(view.x / 1280.0, view.y / 720.0)
	var art := maxf(2.0, roundf(_art_px * k))
	var s := art * _zoom
	var panel_in := _panel_in()
	var anchor := Vector2(view.x * 0.5, view.y * (0.6 - 0.12 * panel_in))
	var focus := Vector2(0.0, lerpf(-_head * 0.45, -BALL_R, clampf((_t - _t_suck) / (_t_drop - _t_suck), 0.0, 1.0)))
	var shake := Vector2(sin(_clock * 91.0), cos(_clock * 77.0)) * _shake_amt * art * 1.5
	_stage.scale = Vector2(s, s)
	_stage.position = (anchor - focus * s + shake).round()
	_panel.visible = _t >= _tr + _t_panel


func _panel_in() -> float:
	return _ease_out(clampf((_t - _tr - _t_panel) / 0.3, 0.0, 1.0))


func _ease(u: float) -> float:
	return u * u * (3.0 - 2.0 * u)


func _ease_out(u: float) -> float:
	return 1.0 - (1.0 - u) * (1.0 - u)


func _bump(p: float, at: float, width: float) -> float:
	var d := absf(p - at) / width
	return 0.0 if d >= 1.0 else 1.0 - d * d


# ---------------------------------------------------------------- partículas

func _spawn(p: Vector2, v: Vector2, life: float, size: float, grav: float, col: Color, kind: int) -> void:
	if _pn >= MAXP:
		return
	_pp[_pn] = p
	_pv[_pn] = v
	_pl[_pn] = life
	_pm[_pn] = life
	_ps[_pn] = size
	_pg[_pn] = grav
	_pc[_pn] = col
	_pk[_pn] = kind
	_pn += 1


func _burst(at: Vector2, n: int, speed: float, col: Color, life: float, grav: float, kind: int) -> void:
	for _i in n:
		var v := Vector2.from_angle(_rng.randf() * TAU) * speed * _rng.randf_range(0.35, 1.0)
		_spawn(at, v, life * _rng.randf_range(0.6, 1.0), _rng.randf_range(1.0, 2.0), grav, col, kind)


func _dust(n: int, power: float) -> void:
	for i in n:
		var dir := -1.0 if i % 2 == 0 else 1.0
		var v := Vector2(dir * _rng.randf_range(25.0, 75.0) * power, -_rng.randf_range(5.0, 30.0) * power)
		_spawn(Vector2(dir * 5.0, -1.0), v, _rng.randf_range(0.35, 0.6), _rng.randf_range(1.0, 3.0), 60.0, DUST if i % 3 else DUST_LO, P_SQUARE)


func _ring(at: Vector2, radius: float, dur: float, col: Color) -> void:
	if _rn >= MAXR:
		return
	_rp[_rn] = at
	_ra[_rn] = 0.0
	_rr[_rn] = radius
	_rd[_rn] = dur
	_rc[_rn] = col
	_rn += 1


func _step_parts(dt: float) -> void:
	var i := 0
	while i < _pn:
		_pl[i] -= dt
		if _pl[i] <= 0.0:
			_pn -= 1
			_pp[i] = _pp[_pn]
			_pv[i] = _pv[_pn]
			_pl[i] = _pl[_pn]
			_pm[i] = _pm[_pn]
			_ps[i] = _ps[_pn]
			_pg[i] = _pg[_pn]
			_pc[i] = _pc[_pn]
			_pk[i] = _pk[_pn]
			continue
		var v := _pv[i]
		if _pk[i] == P_MOTE:
			# Puxada para a boca da bola, cada vez mais forte.
			var to := _hover - _pp[i]
			v = v * 0.9 + to * 9.0 * dt * 6.0
		else:
			v.y += _pg[i] * dt
			v *= 1.0 - minf(0.9, dt * 2.5)
		_pv[i] = v
		_pp[i] += v * dt
		i += 1
	var j := 0
	while j < _rn:
		_ra[j] += dt
		if _ra[j] >= _rd[j]:
			_rn -= 1
			_rp[j] = _rp[_rn]
			_ra[j] = _ra[_rn]
			_rr[j] = _rr[_rn]
			_rd[j] = _rd[_rn]
			_rc[j] = _rc[_rn]
			continue
		j += 1


# ---------------------------------------------------------------- desenho

func _draw_dim(ci: Node2D) -> void:
	var view := get_viewport().get_visible_rect().size
	var a := _dim * clampf(_clock / 0.3, 0.0, 1.0)
	ci.draw_rect(Rect2(Vector2.ZERO, view), Color(NIGHT, a))


func _draw_back() -> void:
	var ci := _back
	# Luz do chão: elipse em degraus (pixel), mais forte e na cor do resultado depois dele.
	var after := _t >= _tr
	var spot := _accent if after else Color("9fb59a")
	var spot_a := (0.14 if after else 0.07) + _glow * 0.05
	_ellipse(ci, Vector2(0.0, 0.0), 44.0, 11.0, Color(spot, spot_a * 0.5))
	_ellipse(ci, Vector2(0.0, 0.0), 30.0, 8.0, Color(spot, spot_a * 0.8))
	_ellipse(ci, Vector2(0.0, 0.0), 18.0, 5.0, Color(spot, spot_a))
	# Sombras: do Pokémon (enquanto existe no chão) e da bola (encolhe com a altura).
	if _holder.visible and (_t < _t_suck or _split >= 0.0):
		var sx := _holder.scale.x * PmdSprite.ART
		_ellipse(ci, Vector2(_holder.position.x, 1.0), roundf(13.0 * sx), 3.0, Color(0, 0, 0, 0.45 * sx))
	if _ball_on and _t >= _t_suck and _split < 0.0:
		var h := clampf((-_ball_pos.y - BALL_R) / 40.0, 0.0, 1.0)
		_ellipse(ci, Vector2(_ball_pos.x, 1.0), roundf(7.0 - 3.0 * h), 2.0, Color(0, 0, 0, 0.5 - 0.3 * h))
	# Brilho atrás da bola.
	if _glow > 0.01:
		_glow_disc(ci, _ball_pos, 15.0 + 5.0 * _beat, _glow_col, _glow)


func _draw_front() -> void:
	var ci := _front
	# Estrelinhas do atordoado girando sobre a cabeça até a bola chegar.
	if _dizzy and _t < _t_throw:
		for i in 3:
			var ang := _clock * 4.0 + TAU * float(i) / 3.0
			var p := Vector2(cos(ang) * 10.0, -_head - 3.0 + sin(ang) * 3.0).round()
			_star(ci, p, 1.0, STAR)
	# Feixe de luz da boca da bola até o Pokémon.
	if _beam > 0.01:
		var top := _hover.y + 2.0
		var rows := int(-top)
		for y in rows:
			var u := float(y) / float(maxi(1, rows))
			var hw := roundf(3.0 + u * 11.0 + sin(_clock * 30.0 + float(y) * 0.7) * 1.0)
			ci.draw_rect(Rect2(-hw, top + float(y), hw * 2.0, 1.0), Color(_beam_col, 0.22 * _beam))
			ci.draw_rect(Rect2(-roundf(hw * 0.45), top + float(y), roundf(hw * 0.45) * 2.0, 1.0), Color(WHITE_HI, 0.35 * _beam))
	# Raios dourados (lendário).
	if _legendary and _t >= _tr:
		var r := _t - _tr
		var a := clampf(r / 0.3, 0.0, 1.0) * 0.75
		for i in 12:
			var dir := Vector2.from_angle(r * 0.9 + TAU * float(i) / 12.0)
			var inner := 9.0 + float(i % 2) * 3.0
			var outer := 22.0 + float(i % 3) * 5.0 + sin(r * 4.0 + float(i)) * 2.0
			var s := inner
			while s < outer:
				var p := (_ball_pos + dir * s).round()
				ci.draw_rect(Rect2(p, Vector2.ONE), Color(_legend_col, a * (1.0 - (s - inner) / (outer - inner))))
				s += 1.5
	_draw_ball(ci)
	# Anéis.
	for j in _rn:
		var u := _ra[j] / _rd[j]
		_pix_ring(ci, _rp[j], _rr[j] * _ease_out(u), Color(_rc[j], 1.0 - u))
	# Partículas.
	for i in _pn:
		var fade := clampf(_pl[i] / _pm[i], 0.0, 1.0)
		var col := Color(_pc[i], _pc[i].a * minf(1.0, fade * 1.6))
		var p := _pp[i].round()
		var s := maxf(1.0, roundf(_ps[i] * (0.5 + 0.5 * fade)))
		if _pk[i] == P_STAR:
			_star(ci, p, s, col)
		else:
			ci.draw_rect(Rect2(p - Vector2(floorf(s * 0.5), floorf(s * 0.5)), Vector2(s, s)), col)


func _draw_ball(ci: Node2D) -> void:
	if not _ball_on:
		return
	var c := _ball_pos.round()
	if _split >= 0.0:
		# A bola partida: a tampa voa girando, a base escorrega; as duas somem.
		var r := _split
		var a := 1.0 - clampf((r - 0.9) / 0.6, 0.0, 1.0)
		if a <= 0.0:
			return
		var top := c + Vector2(-34.0 * r, -70.0 * r + 160.0 * r * r)
		top.y = minf(top.y, -2.0)
		var half := float(BALL_TEX) * 0.5
		ci.draw_set_transform(top.round(), -5.0 * minf(r, 0.6), Vector2.ONE)
		ci.draw_texture_rect(_ball_top, Rect2(-half, -half, BALL_TEX, BALL_TEX), false, Color(1, 1, 1, a))
		var bottom := c + Vector2(minf(r, 0.4) * 30.0, 0.0)
		ci.draw_set_transform(bottom.round(), minf(r, 0.4) * 0.8, Vector2.ONE)
		ci.draw_texture_rect(_ball_bottom, Rect2(-half, -half, BALL_TEX, BALL_TEX), false, Color(1, 1, 1, a))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var tex: ImageTexture
	var center := c
	if _ball_open > 0.05:
		tex = _open_frames[clampi(int(roundf(_ball_open * float(OPEN_STEPS))) - 1, 0, OPEN_STEPS - 1)]
	else:
		var idx := posmod(int(roundf(_ball_rot / TAU * float(ANGLES))), ANGLES)
		tex = _ball_frames[idx]
		# Balanço: gira em volta do ponto de apoio (base da bola), não do centro.
		if absf(_ball_rot) > 0.01 and _t >= _t_sh0:
			var base := c + Vector2(0.0, BALL_R)
			center = (base + Vector2(0.0, -BALL_R).rotated(_ball_rot)).round()
	var size := Vector2(BALL_TEX, BALL_TEX) * _ball_sq
	var foot := center + Vector2(0.0, BALL_R)
	var pos := Vector2(center.x - size.x * 0.5, foot.y - BALL_R * _ball_sq.y - size.y * 0.5)
	ci.draw_texture_rect(tex, Rect2(pos, size), false)
	var bc := Vector2(center.x, foot.y - BALL_R * _ball_sq.y)
	# Luz do botão (2 × 2 px) com halo em degraus.
	if _ball_open <= 0.05:
		var lc := _light_col if _light > 0.0 else WHITE
		if _light > 0.0:
			_glow_disc(ci, bc, 4.0 + 3.0 * _light, lc, 0.45 * _light)
			lc = WHITE.lerp(_light_col, _light)
		ci.draw_rect(Rect2((bc - Vector2.ONE).round(), Vector2(2.0, 2.0)), lc)
	if _crack > 0.0:
		var n := int(ceilf(_crack * float(CRACK.size())))
		for i in n:
			ci.draw_rect(Rect2(bc.round() + CRACK[i], Vector2.ONE), WHITE_HI)


func _draw_over() -> void:
	var ci := _over
	var view := get_viewport().get_visible_rect().size
	# Vinheta em degraus de px: faixas escuras que fecham das bordas.
	if _vignette > 0.01:
		var band := roundf(maxf(view.x, view.y) * 0.03 / HudKit.PX) * HudKit.PX
		for i in 7:
			var d := band * float(i + 1) * (0.5 + _vignette)
			var col := Color(0, 0, 0, 0.17 * _vignette)
			ci.draw_rect(Rect2(0.0, 0.0, view.x, d), col)
			ci.draw_rect(Rect2(0.0, view.y - d, view.x, d), col)
			ci.draw_rect(Rect2(0.0, d, d, view.y - d * 2.0), col)
			ci.draw_rect(Rect2(view.x - d, d, d, view.y - d * 2.0), col)
	if _flash > 0.01:
		ci.draw_rect(Rect2(Vector2.ZERO, view), Color(_flash_col, _flash))


## Placa do topo: o nome e as três bolinhas dos balanços (acendem a cada balanço vencido).
func _draw_top() -> void:
	var ci := _top
	var view := get_viewport().get_visible_rect().size
	var w := 260.0
	var extra := 18.0 if _chance_text != "" else 0.0
	var r := Rect2(roundf((view.x - w) * 0.5), 80.0, w, 64.0 + extra)
	var core := HudKit.plate(ci, r)
	var name_col := _legend_col if _kind == "legend" else UiStyle.TEXT
	HudKit.text(ci, UiStyle.bold, Vector2(core.get_center().x, core.position.y + 18.0), _name_text, 16, name_col, 1)
	if _chance_text != "":
		HudKit.text(ci, UiStyle.bold, Vector2(core.get_center().x, core.position.y + 34.0), _chance_text, 10,
				MASTER_MARK if _master else UiStyle.MUTED, 1, 3)
	var gap := 26.0
	var x0 := core.get_center().x - gap
	for i in 3:
		var p := Vector2(x0 + gap * float(i) - 10.0, core.position.y + 24.0 + extra)
		HudKit.icon(ci, _ball_frames[0], p, 24.0, Color.WHITE if i < _pips else Color(0.22, 0.24, 0.28, 1.0))


func _draw_panel() -> void:
	var ci := _panel
	var view := get_viewport().get_visible_rect().size
	var u := _panel_in()
	_panel.modulate = Color(1, 1, 1, u)
	var w := minf(560.0, view.x - 32.0)
	var h := 132.0 + (28.0 if _success else 0.0) + (20.0 if _legend_text != "" else 0.0) + (36.0 if _emblem_text != "" else 0.0)
	var y := roundf(view.y * 0.62 + (1.0 - u) * 40.0)
	var r := Rect2(roundf((view.x - w) * 0.5), y, w, h)
	var core := HudKit.plate(ci, r)
	var cx := core.get_center().x
	var ty := core.position.y + 30.0
	var name_col := (_legend_col if _legendary else UiStyle.GOLD) if _success else UiStyle.TEXT
	HudKit.text(ci, UiStyle.bold, Vector2(cx, ty), _name_text, 24, name_col, 1)
	ty += 28.0
	HudKit.text(ci, UiStyle.bold, Vector2(cx, ty), _msg_text, 16, UiStyle.GREEN if _success else UiStyle.RED, 1)
	ty += 12.0
	if _success:
		var cw := HudKit.text_width(UiStyle.bold, _bond_text, 12) + HudKit.PX * 6.0
		HudKit.chip(ci, Vector2(roundf(cx - cw * 0.5), ty), _bond_text, 12, _accent.darkened(0.45), Color.WHITE, 20.0)
		ty += 24.0
		if _legend_text != "":
			HudKit.text(ci, UiStyle.bold, Vector2(cx, ty + 12.0), _legend_text, 12, _legend_col, 1)
			ty += 20.0
		if _emblem_text != "":
			HudKit.text(ci, UiStyle.bold, Vector2(cx, ty + 12.0), _emblem_text, 12, _emblem_col, 1)
			HudKit.text(ci, UiStyle.regular, Vector2(cx, ty + 28.0), _emblem_desc, 11, _emblem_col, 1)
	# Botão com keycap.
	var bw := 220.0
	var bh := 36.0
	_btn_rect = Rect2(roundf(cx - bw * 0.5), roundf(core.end.y - bh - 10.0), bw, bh)
	var ready := can_confirm()
	var fill := Color("1e6b45") if _success else Color("6b2430")
	if _hover_btn and ready:
		fill = fill.lightened(0.18)
	if not ready:
		fill = fill.darkened(0.35)
	ci.draw_rect(_btn_rect, HudKit.INK)
	ci.draw_rect(_btn_rect.grow(-HudKit.PX), fill)
	ci.draw_rect(Rect2(_btn_rect.position + Vector2(HudKit.PX, HudKit.PX), Vector2(bw - HudKit.PX * 2.0, HudKit.PX)), fill.lightened(0.35))
	ci.draw_rect(Rect2(_btn_rect.position.x + HudKit.PX, _btn_rect.end.y - HudKit.PX * 2.0, bw - HudKit.PX * 2.0, HudKit.PX), fill.darkened(0.35))
	var kw := HudKit.keycap(ci, Vector2(_btn_rect.position.x + 10.0, _btn_rect.position.y + 8.0), "Enter", 8)
	var lx := _btn_rect.position.x + 10.0 + kw + (bw - 20.0 - kw) * 0.5
	HudKit.text(ci, UiStyle.bold, Vector2(lx, _btn_rect.position.y + 24.0), _btn_text, 16, UiStyle.TEXT if ready else UiStyle.MUTED, 1)


# ---------------------------------------------------------------- formas em px de arte

## Elipse cheia em linhas de 1 px de arte.
func _ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color) -> void:
	var rows := int(ry)
	for y in range(-rows, rows + 1):
		var v := float(y) / maxf(ry, 1.0)
		var hw := roundf(rx * sqrt(maxf(0.0, 1.0 - v * v)))
		if hw > 0.0:
			ci.draw_rect(Rect2(roundf(c.x) - hw, roundf(c.y) + float(y), hw * 2.0, 1.0), col)


## Halo em três degraus (disco de px), do mais largo e fraco ao mais forte.
func _glow_disc(ci: CanvasItem, c: Vector2, radius: float, col: Color, a: float) -> void:
	_ellipse(ci, c, radius, radius, Color(col, 0.18 * a))
	_ellipse(ci, c, radius * 0.7, radius * 0.7, Color(col, 0.26 * a))
	_ellipse(ci, c, radius * 0.42, radius * 0.42, Color(col, 0.4 * a))


## Anel de px de arte.
func _pix_ring(ci: CanvasItem, c: Vector2, radius: float, col: Color) -> void:
	if radius < 1.0 or col.a <= 0.01:
		return
	var n := clampi(int(radius * 5.0), 12, 96)
	for i in n:
		var p := (c + Vector2.from_angle(TAU * float(i) / float(n)) * radius).round()
		ci.draw_rect(Rect2(p, Vector2.ONE), col)


## Estrela de 4 pontas: cruz com o miolo claro.
func _star(ci: CanvasItem, p: Vector2, s: float, col: Color) -> void:
	var arm := s + 1.0
	ci.draw_rect(Rect2(p.x - arm, p.y, arm * 2.0 + 1.0, 1.0), col)
	ci.draw_rect(Rect2(p.x, p.y - arm, 1.0, arm * 2.0 + 1.0), col)
	if s >= 2.0:
		ci.draw_rect(Rect2(p.x - 1.0, p.y - 1.0, 3.0, 3.0), col)
		ci.draw_rect(Rect2(p, Vector2.ONE), Color(WHITE_HI, col.a))


# ---------------------------------------------------------------- bola assada (uma vez)

## Assa as texturas da bola: 32 ângulos fechada, 4 aberturas da tampa e as duas metades. A luz vem sempre do
## alto à esquerda (sombreado na tela, não na bola), então cada ângulo fica com cara de pixel art desenhada.
func _bake_ball() -> void:
	var key := "master" if _master else "poke"
	if not _ball_sets.has(key):
		var frames: Array[ImageTexture] = []
		var opens: Array[ImageTexture] = []
		for i in ANGLES:
			frames.append(_bake(TAU * float(i) / float(ANGLES), -1.0, 0))
		for i in OPEN_STEPS:
			opens.append(_bake(0.0, OPEN_MAX * float(i + 1) / float(OPEN_STEPS), 0))
		_ball_sets[key] = [frames, opens, _bake(0.0, -1.0, 1), _bake(0.0, -1.0, 2)]
	var set_: Array = _ball_sets[key]
	_ball_frames = set_[0]
	_open_frames = set_[1]
	_ball_top = set_[2]
	_ball_bottom = set_[3]


## `open` < 0: fechada; `part`: 0 inteira, 1 só a tampa, 2 só a base.
func _bake(angle: float, open: float, part: int) -> ImageTexture:
	var img := Image.create(BALL_TEX, BALL_TEX, false, Image.FORMAT_RGBA8)
	var half := float(BALL_TEX) * 0.5
	for y in BALL_TEX:
		for x in BALL_TEX:
			var p := Vector2(float(x) + 0.5 - half, float(y) + 0.5 - half)
			var col := Color(0, 0, 0, 0)
			if open >= 0.0:
				# Base parada; a tampa gira em volta da dobradiça.
				col = _shade(p, p, 2)
				if col.a <= 0.0:
					var q := (p - HINGE).rotated(open) + HINGE
					col = _shade(q, p, 1)
			else:
				col = _shade(p.rotated(-angle), p, part)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


## Cor de um px da bola: `q` no espaço da bola (tampa em q.y < 0), `p` na tela (sombreado).
func _shade(q: Vector2, p: Vector2, part: int) -> Color:
	var r := q.length()
	if r > BALL_R - 0.1:
		return Color(0, 0, 0, 0)
	var top := q.y < 0.0
	if part == 1 and not top:
		return Color(0, 0, 0, 0)
	if part == 2 and top:
		return Color(0, 0, 0, 0)
	if r > BALL_R - 1.0:
		return INK
	if r < 2.4:
		if r < 1.5:
			return WHITE if p.x + p.y > 0.6 else WHITE_HI
		return INK
	if absf(q.y) < 0.75:
		return INK
	var light := (-p.x * 0.55 - p.y * 0.85) / BALL_R
	var rim := r > BALL_R - 1.9 and p.x + p.y > 2.0
	if (p - Vector2(-2.0, -3.0)).length() < 1.0:
		return WHITE_HI
	if top:
		if _master:
			# As duas bolinhas rosa da Master Ball, uma de cada lado da tampa.
			if (q - Vector2(-3.0, -2.6)).length() < 1.15 or (q - Vector2(3.0, -2.6)).length() < 1.15:
				return MASTER_MARK
			if rim or light < -0.45:
				return MASTER_LO
			return MASTER_HI if light > 0.45 else MASTER
		if rim or light < -0.45:
			return RED_LO
		return RED_HI if light > 0.45 else RED
	if rim or light < -0.35:
		return WHITE_LO
	return WHITE_HI if light > 0.5 else WHITE
