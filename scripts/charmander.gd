extends CharacterBody2D

## Charmander da run Fácil. Começa só com Ascuas. Q troca a mira.

const SPEED := 126.0 ## Fácil: 105 × 1,20
var speed_base := SPEED
var species := 4
var evo_done: Dictionary = {}
const MAX_HP := 88.0
## Recargas de referência da pose de disparo (a animação "Shoot" cabe em 0,9 delas).
const EMBER_CD := 0.52
const JET_CD := 1.05
const BagScript := preload("res://scripts/move_bag.gd")
const ShinyFx := preload("res://scripts/shiny_fx.gd")
const LevelOffer := preload("res://scripts/level_offer.gd")
const StartPick := preload("res://scripts/start_pick.gd")

var aim := PI * 0.5
var aim_mouse := true
var bag: Node
## Potenciadores (plano potenciadores): fontes com acúmulos e validade; os equipados lançam pela recarga de cada um.
var buffs := Buffs.new()
var aura: BuffAura
## Traits dos companheiros no time (AllyBonus), somadas ao que as cartas e melhorias dão em rebuild_stats.
var bonus := AllyBonus.new()
## Golpes que a linha do parceiro aprendeu por MT (Loja Kecleon; plano 2026-12-09-loja-kecleon). Resolvidos uma vez no
## começo da run (_apply_species); entram no pool das cartas de nível (LevelOffer.learnable) e no Repertório.
var tm_moves: Array[String] = []
## Melhorias especiais de nível (LevelOffer.STATS com `tags`; números em balance.json syn). Refeitas por rebuild_stats.
var mine_size := 1.0
var mine_dmg := 1.0
var dash_up := false
var turret_add := 0
var multi_add := 0
## Melhorias da Infestação (acampamento): vagas a mais no grupo e nível do Elo.
var infest_add := 0
var infest_link := 0
var vortex_add := 0
var meteor_add := 0
var tox_add := 0
var blaze_add := 0
var mind_open := 0
var frenzy_on := false
var frenzy_n := 0
var frenzy_t := 0.0
var grit_plus := false
var aura_size := 1.0
var cover_n := 0.0 ## Cobertura: soma das raridades das empilhadas (cada uma vale ×1,12^T)
var shot_spd_mul := 1.0
## Lançador comum de golpes e potenciadores (move_caster.gd), o mesmo dos companheiros.
var caster: MoveCaster
var _cast_lock := 0.0
var hp := MAX_HP
var max_hp: float = MAX_HP
## Vida da espécie atual (pokedex.json; a evolução troca). rebuild_stats parte dela.
var base_hp: float = MAX_HP
## Melhorias permanentes da linha e do treinador (plano melhorias, T2), montadas no começo.
var perks: RefCounted
## Coleta de tickets: ímã normal × "Ímã de tickets" do treinador.
var ticket_magnet := 1.0
var stat_stacks: Dictionary = {}
## Raridade de cada empilhada de melhoria de atributo: id -> [tier, ...] (plano raridade-das-cartas, R3).
var stat_tiers: Dictionary = {}
var stat_order: Array[String] = []
## Vagas de golpe, de potenciador e de melhoria desta run (plano vagas-e-repertorio): base + melhorias do acampamento + vínculos, até o teto de balance.json `slots`. Refeitas por rebuild_stats; a bolsa as copia.
var max_dmg := 2
var max_buf := 2
var max_stat := 3
var atk_mul := 1.0
var spd_mul := 1.0
var cd_mul := 1.0
## Poder de altar (Specials.power_*; interact.js usePower): índice do poder e segundos que faltam. -1 = nenhum.
var power := -1
var power_t := 0.0
## Itens ativos (plano 2026-12-08-itens, A2): X Velocidade (recargas ×ActiveItems.xspeed_mul) e Escudo Brilhante (invulnerável), em segundos que faltam.
var xspeed_t := 0.0
var shield_t := 0.0
## Pegajoso de armadilha (interact.js trapEffect: slowT): segundos de lentidão que faltam.
var slow_t := 0.0
## Lentidão de chão com fator próprio (água rasa da arena de Água, fatia K5; `wade`): fator de velocidade e segundos que
## faltam. Separada do Pegajoso, que tem o fator fixo da armadilha.
var wade_k := 1.0
var wade_t := 0.0
## Chão do mapa do local (MapFx/MapMechanics, plano 2026-12-11-mapas-interativos): fator de velocidade (água, teia, terra
## fofa; > 1 = quem nada na piscina) e segundos que faltam; o último que o chão mandou vale.
var ground_k := 1.0
var ground_t := 0.0
## Envenenado pelo chão (lodo e pântano de Fuchsia): segundos que faltam, dano por tique, intervalo e até o próximo tique.
var map_psn_t := 0.0
var map_psn_dmg := 0.0
var map_psn_every := 0.5
var map_psn_tick := 0.0
## Atordoado (choque da arena Elétrica, fatia K5b; `daze`): segundos que faltam sem andar. Os golpes seguem saindo.
var daze_t := 0.0
## Confuso pelo pólen (arena de Planta, fatia K5c; `confuse`): segundos que faltam com o movimento invertido (as setas
## andam ao contrário, sem sorteio). A mira e os golpes seguem normais.
var conf_t := 0.0
var radius_mul := 1.0
var melee_reach_mul := 1.0
## Golpe crítico: melhoria de acampamento e traits de companheiro (as cartas e os golpes somam no próprio golpe).
var crit_chance := 0.0
## Pássaro Bravo: parado enquanto se prepara.
var brace_t := 0.0
var xp_mul := 1.0
var dmg_reduce := 0.0
## Fator do dano recebido por categoria [físico, especial], da Defesa e da Def. Esp. com IV (Stats.guards).
var guard := PackedFloat32Array([1.0, 1.0])
## Vitaminas desta run (plano 2026-12-09-naturezas-e-vitaminas): doses por vitamina, na ordem de data/vitamins.json, e
## quantas Bagas amargas. Vida e velocidade entram no rebuild_stats; ataques e defesas em _apply_side.
var vit_stacks := PackedInt32Array()
var bitter_n := 0
## Ataque, At. Especial, Defesa e Def. Especial da espécie (natureza, IV, brilhante e maestria), sem as vitaminas.
var _side_st := PackedFloat32Array([1.0, 1.0, 75.0, 75.0])
## IV e brilhante da cópia que o jogador trouxe, guardados ao começar: a evolução na run os mantém (player.js evolveTo:
## playStats(next, shinyWanted) com o IV da linha, ivs.js of → rootDex).
var _run_iv := PackedInt32Array()
var _run_shiny := false
## Skin da run (plano 2026-12-12-skins-e-shinies-do-web, F2; web pl.skin): a escolhida do parceiro ao começar; na evolução
## segue se a forma nova também a tem (Skins.for_run). "" = sem skin.
var run_skin := ""
var species_at_skin := -1 ## forma de quando a skin foi resolvida (a mesma forma não reavalia a skin)
## Cor dos ataques com a skin (Skins.attack_tint, web combat.js castLook): tipo -> 5 cores. Refeita ao começar, evoluir e
## megaevoluir; o MoveCaster e o ShotSystem só leem.
var skin_tints: Dictionary = {}
var regen := 0.0
var magnet := 78.0
var count_add := 0
var orbit_add := 0
var mono_fire := true
var pinch_type := ""
var down := false
## Saindo de uma fenda (vitória ou expulsão): não apanha até estar de volta ao mapa (rift_system.gd).
var rift_safe := false
## Flutua no sprite (data/hovers.json, hv do web): passa por cima de muro e árvore.
var hovers := false:
	set(value):
		hovers = value
		if body_sprite != null:
			body_sprite.set_hover_depth(value)
## Raio do corpo para a colisão com o mapa (o mesmo do CircleShape2D "Body").
const BODY_R := 12.0
var _map: Node
var dev_god := false
## Quadro de física do último golpe que feriu de fato (o Emblema do Espelho só devolve dano que entrou).
var hit_frame := -1
var _hurt_cd := 0.0
## Segundos que faltam para a regeneração voltar (Balance.regen_pause depois de cada dano levado).
var regen_block := 0.0
## Cavar: segundos que o Pokémon fica sob a terra (o desenho esconde o corpo).
var hide_t := 0.0
## Combate Corpo a Corpo: defesa que cai por um tempo (plano golpes-lutador, T3).
## Dragão (plano golpes-dragao, T2): cansaço do Enfado (−15% de velocidade) e Muda da Rajada de Escamas (+6% velocidade e +5%
## de dano recebido por acúmulo).
var tire_t := 0.0
var shed_n := 0
var shed_t := 0.0
var rush_t := 0.0
var rush_cut := 0.0
## Revancha (combat-normal.js): +1 por golpe levado, até 5; somem 4 s depois do último ganho.
## Só acumula com um golpe que a usa (grit/gritGain). Plano golpes-eletrico-normal, T1.
const GRIT_MAX := 5
const GRIT_DUR := 4.0
var grit := 0
var grit_t := 0.0
## Veia de raiva sobre a cabeça enquanto há Revancha (vfx-normal.js grit, renovada a cada 0,25 s).
const VEIN_EVERY := 0.25
const VEIN_HEAD := 32.0 ## altura do corpo acima dos pés (bodyH do web)
const Fx := preload("res://scripts/fire_fx.gd")
const Parts := preload("res://scripts/fx_particles.gd")
var _vein_t := 0.0
## Giro Rápido: corrida ×(1 + spin_boost) por 1,5 s.
const SPIN_RUN := 1.5
var spin_t := 0.0
var spin_boost := 0.0
## Ataque Rápido (priority): ao levar golpe, sai na hora se já recarregou 40%; alcance 320.
const PRIORITY_REACH := 320.0

@onready var body_sprite: PmdSprite = $Sprite
@onready var _shadow: Node2D = get_node_or_null("Shadow") as Node2D
var _dug := false ## o corpo está escondido pelo Cavar (só o desenho)


func _ready() -> void:
	add_to_group("player")
	body_sprite.use_relief(true, _shadow)
	if SiteTheme.current().site in [CeladonLayout.SITE, FuchsiaLayout.SITE, SafariLayout.SITE, SeafoamLayout.SITE, VictoryLayout.SITE, SproutLayout.SITE, VioletLayout.SITE, AlphLayout.SITE, GoldenrodLayout.SITE, AzaleaLayout.SITE, EcruteakLayout.SITE, CianwoodLayout.SITE, BurnedLayout.SITE, MahoganyLayout.SITE, OlivineLayout.SITE, RageLayout.SITE, WhirlLayout.SITE, BlackthornLayout.SITE, BellLayout.SITE, SilverLayout.SITE]:
		BodyHalo.attach(body_sprite)
	motion_mode = MOTION_MODE_FLOATING
	bag = BagScript.new()
	bag.name = "MoveBag"
	add_child(bag)
	var actives := ActiveBag.new()
	actives.name = "ActiveBag"
	add_child(actives)
	var mega_run := MegaRun.new()
	mega_run.name = "MegaRun"
	add_child(mega_run)
	var held := HeldBag.new()
	held.name = "HeldBag"
	add_child(held)
	aura = BuffAura.new()
	aura.name = "BuffAura"
	add_child(aura)
	caster = MoveCaster.new()
	caster.name = "MoveCaster"
	caster.host = self
	# Primeiros disparos do começo da run, como os lançadores próprios faziam (Brasa 0,15 s, Lança-chamas 0,55 s).
	caster.generic_cd["ember"] = 0.15
	caster.generic_cd["flamethrower"] = 0.55
	add_child(caster)
	_apply_species()


func _unhandled_input(event: InputEvent) -> void:
	var key_event: InputEventKey = event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	var key: Key = key_event.keycode
	if key == KEY_Q:
		aim_mouse = not aim_mouse


func _physics_process(delta: float) -> void:
	hide_t = maxf(0.0, hide_t - delta)
	rush_t = maxf(0.0, rush_t - delta)
	tire_t = maxf(0.0, tire_t - delta)
	slow_t = maxf(0.0, slow_t - delta)
	if wade_t > 0.0:
		wade_t -= delta
		if wade_t <= 0.0:
			wade_t = 0.0
			wade_k = 1.0
	if ground_t > 0.0:
		ground_t -= delta
		if ground_t <= 0.0:
			ground_t = 0.0
			ground_k = 1.0
	if map_psn_t > 0.0:
		map_psn_t -= delta
		map_psn_tick -= delta
		if map_psn_tick <= 0.0:
			map_psn_tick += map_psn_every
			hurt_area(map_psn_dmg, "Veneno")
		if map_psn_t <= 0.0:
			map_psn_t = 0.0
	daze_t = maxf(0.0, daze_t - delta)
	conf_t = maxf(0.0, conf_t - delta)
	shield_t = maxf(0.0, shield_t - delta)
	if xspeed_t > 0.0:
		xspeed_t -= delta
		if xspeed_t <= 0.0:
			xspeed_t = 0.0
			rebuild_stats()
	if power >= 0:
		power_t -= delta
		if power_t <= 0.0:
			power = -1
			power_t = 0.0
			rebuild_stats()
	if shed_t > 0.0:
		shed_t -= delta
		if shed_t <= 0.0:
			shed_t = 0.0
			shed_n = 0
	if _hurt_cd > 0.0:
		_hurt_cd -= delta
		if _hurt_cd <= 0.0:
			modulate = Color.WHITE
	if down:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	buffs.tick(delta)
	Combat.read_anchor(buffs, delta, global_position)
	var axis := _axis()
	if conf_t > 0.0:
		axis = -axis
	# Regeneração pausa Balance.regen_pause s depois de levar dano; roubo de vida e curas por golpe não (decisão do dono).
	if regen_block > 0.0:
		regen_block -= delta
	else:
		var regen_now := regen_total()
		if regen_now > 0.0:
			hp = minf(max_hp, hp + regen_now * delta)
	if frenzy_t > 0.0:
		frenzy_t -= delta
		if frenzy_t <= 0.0:
			frenzy_n = 0
	extreme_t = maxf(0.0, extreme_t - delta)
	if extreme_t > 0.0:
		_extreme_fx(delta, axis)
	_foe_age += delta
	if leaf_shield_t > 0.0:
		leaf_shield_t -= delta
		if leaf_shield_t <= 0.0:
			leaf_shield = 0
	if grit_t > 0.0:
		grit_t -= delta
		if grit_t <= 0.0:
			grit = 0
	if grit > 0:
		_vein_t -= delta
		if _vein_t <= 0.0:
			_vein_t = VEIN_EVERY
			Fx.spawn(get_tree(), Fx.N_VEIN, global_position + Vector2(9.0 + float(grit), -VEIN_HEAD - 2.0), Vector2(40, 40), 0.3, float(grit))
	else:
		_vein_t = 0.0
	if spin_t > 0.0:
		spin_t -= delta
	if nitro_t > 0.0:
		nitro_t = maxf(0.0, nitro_t - delta)
	velocity = axis * speed_now() * (1.0 + spin_boost if spin_t > 0.0 else 1.0)
	if slip_t > 0.0:
		slip_t -= delta
		velocity = _slide.move_toward(velocity, 2.0 * speed_now() * delta / slip_turn)
	if brace_t > 0.0:
		brace_t -= delta
		velocity = Vector2.ZERO
	if daze_t > 0.0:
		velocity = Vector2.ZERO
	var was := global_position
	move_and_slide()
	_collide_map()
	if slip_t > 0.0:
		_slide = (global_position - was) / delta # parede no caminho come a velocidade
	_update_aim()
	_cast_lock = maxf(0.0, _cast_lock - delta)
	caster.tick(delta)
	_animate(delta, axis.length_squared() > 0.01)


func hud_line() -> String:
	var life := "Caiu" if down else "Vida %d" % int(hp)
	var mira := "Q mira: mouse" if aim_mouse else "Q mira: inimigo"
	return "%s   ·   WASD anda   ·   %s   ·   sobe de nível para aprender golpes" % [life, mira]


## Ataque Rápido evoluído: tempo restante do passo mais rápido.
var extreme_t := 0.0
## Desquite: o último inimigo que encostou em você e há quanto tempo.
var _foe := Combat.NONE
var _foe_age := 0.0
## Escudo de folhas (Abrir Caminho evoluído): cada acúmulo tira um valor fixo do dano recebido.
var leaf_shield := 0
var leaf_shield_t := 0.0
## Nitro do Ataque de Chamas (AreaSystem): acúmulos atuais e o tempo que falta (cópia do relógio do AreaSystem, que é
## quem zera os acúmulos; só o painel de buffs da HUD lê).
var nitro_n := 0
var nitro_t := 0.0


## Velocidade de andar agora: base × melhorias × potenciador de velocidade (player.js spd).
func speed_now() -> float:
	var wx := 1.0
	if Weather.slow_snow or Weather.sand_boost_t > 0.0:
		var ty: Array = (_mon(species) as Dictionary).get("types", [])
		var ta := Journal.types.find(str(ty[0])) if ty.size() > 0 else -1
		var tb := Journal.types.find(str(ty[1])) if ty.size() > 1 else -1
		wx = Weather.speed_of(ta, tb) * Weather.sand_speed_of(ta, tb) # nevada (−10%) e Tempestade de Areia (+10%)
	return wx * (Specials.trap_player_slow if slow_t > 0.0 else 1.0) * wade_k * ground_k * AlphWords.heavy * (1.0 + float(Balance.evo["nitro_spd"]) * float(nitro_n)) * (1.0 + (float(Balance.evo["extreme_spd"]) if extreme_t > 0.0 else 0.0)) * speed_base * spd_mul * buffs.spd_factor * buffs.drag_factor * (1.0 + float(Balance.syn["frenzy_spd"]) * float(frenzy_n)) * (1.0 - float(Balance.dragon["tire_slow"]) if tire_t > 0.0 else 1.0) * (1.0 + float(Balance.dragon["shed_spd"]) * float(shed_n))


var _held_regen_pct := 0.0
## Megaevolução (mega_run.gd): × em vida, ataque e velocidade; tipos da forma mega (vazio = os da espécie).
## Rocha do Clima (W2): imune ao dano de areia e neve.
var weather_immune := false
var mega_mul := 1.0
var mega_types: Array = []


## Objetos equipáveis: somam por cima do que o rebuild_stats montou (items.js applyHeld).
func _apply_held() -> void:
	var h := get_node_or_null("HeldBag") as HeldBag
	if h == null:
		return
	_held_regen_pct = h.regen_pct
	atk_mul *= h.atk
	if mega_mul > 1.0 and h.has_hook("goldorb"):
		atk_mul *= h.param("goldorb", "mul", 1.0) # Orbe Dourado: só na forma mega
	cd_mul *= h.cd
	spd_mul *= h.spd * (h.param("escape", "spd", 1.0) if h.escape_on else 1.0)
	xp_mul *= h.xp
	magnet *= h.magnet
	radius_mul *= h.radius
	dmg_reduce = minf(0.70, dmg_reduce + h.reduce)
	crit_chance += h.crit
	count_add += h.count


## Poder de altar: multiplica o que o rebuild_stats acabou de montar (player.js addPower: on/off sobre os mesmos campos).
func _apply_power() -> void:
	if xspeed_t > 0.0:
		cd_mul *= ActiveItems.xspeed_mul
	if power < 0:
		return
	atk_mul *= Specials.power_atk[power]
	spd_mul *= Specials.power_spd[power]
	cd_mul *= Specials.power_cd[power]
	magnet *= Specials.power_magnet[power]


## Vantagens das portas da Estrada Vitória (VictoryClimb): fatores até o fim da run.
var gate_atk := 1.0
var gate_hp := 1.0
var gate_cd := 1.0
var gate_spd := 1.0


## `kind`: atk, hp, cd ou spd. A vida que o teto ganha entra na hora, como na trait de vida dos companheiros.
func add_gate_perk(kind: String, k: float) -> void:
	var name := "gate_" + kind
	set(name, float(get(name)) * k)
	var before := max_hp
	rebuild_stats()
	hp += maxf(0.0, max_hp - before)


## Dá o poder `id` (índice de Specials.power_*) por power_time s; um novo troca o que estava ativo.
func add_power(id: int) -> void:
	Specials.ensure()
	power = id
	power_t = Specials.power_time
	rebuild_stats()


## Água rasa (fatia K5): anda × `k` por `secs` s (o fator mais forte e o tempo maior valem).
func wade(k: float, secs: float) -> void:
	wade_k = minf(wade_k, k) if wade_t > 0.0 else k
	wade_t = maxf(wade_t, secs)


## Chão do mapa (MapMechanics): anda × `k` por `secs` s; o último pedido vale (só o chão chama).
func ground_speed(k: float, secs: float) -> void:
	ground_k = k
	ground_t = secs


## Gelo (MapMechanics, arena do Articuno): inverter a direção leva `turn_s` s. O chão renova a cada tique.
var slip_t := 0.0
var slip_turn := 0.35
var _slide := Vector2.ZERO ## velocidade que o corpo traz no gelo


func ground_slip(turn_s: float) -> void:
	if slip_t <= 0.0:
		_slide = velocity
	slip_turn = turn_s
	slip_t = 0.1


## Envenenado pelo chão (MapMechanics): fere `dmg` a cada `every` s por `secs` s (renova o tempo; o primeiro tique sai já ao
## envenenar). Usa o hurt_area (sem criar a proteção de quem apanhou).
func map_poison(dmg: float, every: float, secs: float) -> void:
	if map_psn_t <= 0.0:
		map_psn_tick = 0.0
	map_psn_dmg = dmg
	map_psn_every = maxf(0.05, every)
	map_psn_t = maxf(map_psn_t, secs)


## Tipos do Pokémon agora (os da forma mega, se houver).
func types_now() -> Array:
	return _mon(species).get("types", [])


## Atordoa por `secs` s (o mais longo vale): não anda; os golpes seguem saindo (arena Elétrica, fatia K5b).
func daze(secs: float) -> void:
	daze_t = maxf(daze_t, secs)


## Confunde por `secs` s (o mais longo vale): o movimento fica invertido (arena de Planta, fatia K5c).
func confuse(secs: float) -> void:
	conf_t = maxf(conf_t, secs)


## X Velocidade: recargas ×xspeed_mul por `secs` s (renova; não soma).
func add_xspeed(secs: float) -> void:
	ActiveItems.ensure()
	xspeed_t = secs
	rebuild_stats()


## Escudo Brilhante: invulnerável por `secs` s (renova).
func add_shield(secs: float) -> void:
	shield_t = secs


## Regeneração por segundo agora: a das melhorias mais a do potenciador (player.js regen).
func regen_total() -> float:
	return regen + buffs.regen_add + _held_regen_pct * max_hp


## Fator de ataque das melhorias e do potenciador de ataque (player.js atk).
func atk_total() -> float:
	return atk_mul * buffs.atk_factor


## Redução do dano recebido: a das melhorias mais a do potenciador de defesa, com o teto do web (player.js reduction).
func reduction_now() -> float:
	var cut := rush_cut if rush_t > 0.0 else 0.0
	return maxf(float(Balance.fight["rush_floor"]), minf(Balance.buff_reduction_cap, dmg_reduce + buffs.def_reduce) - cut)


## Custo de vida do potenciador (buffs.js cast): `hpCostPerLevel` × nível da run × a vida atual, nunca abaixo de 1,
## e quem paga vida com o Tambor ganha 1 de Revancha (combat-normal.js gritAdd).
func pay_buff_cost(move: Dictionary) -> void:
	var per_level := float(move.get("hpCostPerLevel", 0.0))
	if per_level <= 0.0 or hp <= 0.0:
		return
	var run := get_tree().get_first_node_in_group("run")
	var level := maxi(1, int(run.get("level")) if run else 1)
	var lose := hp * float(level) * per_level
	hp = maxf(1.0, hp - lose)
	DamageNumbers.emit(get_tree(), global_position + Vector2(0.0, -40.0), "-%d" % roundi(lose), 14, Color("ff9a3d"), true)
	grit = mini(grit + 1, grit_cap())
	grit_t = grit_time()


func rebuild_stats() -> void:
	# Melhorias primeiro (base da run, player.js:27-43); as cartas de nível empilham por cima.
	atk_mul = 1.0
	spd_mul = 1.0
	cd_mul = 1.0
	radius_mul = 1.0
	melee_reach_mul = 1.0
	xp_mul = 1.0
	dmg_reduce = 0.0
	regen = 0.0
	magnet = 78.0
	crit_chance = 0.0
	infest_add = 0
	infest_link = 0
	var bonus_hp := 0.0
	if perks:
		crit_chance = perks.crit
		infest_add = perks.infest_add
		infest_link = perks.infest_link
		atk_mul = perks.atk_mul
		spd_mul = perks.spd_mul
		cd_mul = perks.cd_mul
		radius_mul = perks.radius_mul
		melee_reach_mul = perks.melee_reach_mul
		xp_mul = perks.xp_mul
		dmg_reduce = perks.dmg_reduce
		regen = perks.regen
		magnet = 78.0 * perks.magnet_mul
		ticket_magnet = perks.ticket_magnet
		bonus_hp = perks.hp
	count_add = 0
	orbit_add = 0
	mine_size = 1.0
	mine_dmg = 1.0
	dash_up = false
	turret_add = 0
	multi_add = perks.multi_add if perks else 0 # Multigolpe; a carta Rajada extra soma por cima
	vortex_add = 0
	meteor_add = 0
	tox_add = 0
	blaze_add = 0
	mind_open = 0
	frenzy_on = false
	grit_plus = false
	aura_size = 1.0
	cover_n = 0.0
	shot_spd_mul = 1.0
	max_hp = (base_hp + bonus_hp + 20.0 * stat_sum("hp") + bonus.hp + Vitamins.hp_bonus(vit_stacks) + Traits.hp) * mega_mul * gate_hp * Regions.set_hp
	hp = minf(hp, max_hp)
	for stat_id in stat_stacks.keys():
		var sid := str(stat_id)
		if sid == "hp":
			continue
		var times := int(stat_stacks[stat_id])
		for i in times:
			apply_stat_effect(sid, stat_mult(sid, i))
	atk_mul *= bonus.atk
	spd_mul *= bonus.spd
	cd_mul *= bonus.cd
	radius_mul *= bonus.area
	xp_mul *= bonus.xp
	dmg_reduce = minf(0.70, dmg_reduce + bonus.dr)
	count_add += bonus.shots + (perks.shots if perks else 0)
	orbit_add += bonus.orbit
	crit_chance += bonus.crit
	# Traits (Emblemas) equipadas na linha (plano 2026-12-09-traits; traits.js apply): resolvidas em Traits.begin_run.
	atk_mul *= Traits.atk
	spd_mul *= Traits.spd
	cd_mul *= Traits.cd
	radius_mul *= Traits.area
	xp_mul *= Traits.xp
	dmg_reduce = minf(0.70, dmg_reduce + Traits.dr)
	count_add += Traits.shots
	crit_chance += Traits.crit
	# Vitaminas (Carbos) e Baga amarga desta run, antes da mega.
	spd_mul *= Vitamins.spd_mul(vit_stacks)
	if bitter_n > 0:
		atk_mul *= pow(float(Vitamins.info("bitter").get("atk_mul", 1.0)), float(bitter_n))
	atk_mul *= mega_mul
	spd_mul *= mega_mul
	# Vantagens das portas da Estrada Vitória, até o fim da run.
	atk_mul *= gate_atk
	cd_mul *= gate_cd
	spd_mul *= gate_spd
	_apply_held()
	_apply_power()
	_rebuild_slots()


## Vagas = base + melhorias do acampamento (Espaços de ataque, potencializador e melhoria) + vínculos dos companheiros, até o teto (web player.js:85-87 e ally-traits.js).
## Ataques também somam o bônus de conjunto Campeão das insígnias (Regions.slot_dmg, plano kanto K4), dentro do mesmo teto.
func _rebuild_slots() -> void:
	var sl: Dictionary = Balance.slots
	max_dmg = mini(int(sl["dmg_cap"]), int(sl["dmg_base"]) + (perks.slots_dmg if perks else 0) + bonus.slot_dmg + Traits.slot_dmg + Regions.slot_dmg)
	max_buf = mini(int(sl["buf_cap"]), Balance.buff_max_slots + (perks.slots_buf if perks else 0) + bonus.slot_buf + Traits.slot_buf)
	max_stat = mini(int(sl["stat_cap"]), int(sl["stat_base"]) + (perks.slots_stat if perks else 0) + bonus.slot_stat + Traits.slot_stat)
	if bag:
		bag.set("max_dmg", max_dmg)
		bag.set("max_buf", max_buf)
		bag.set("max_stat", max_stat)


## Troca as traits dos companheiros em vigor (entra, sai ou troca um companheiro). Quem ganha vida ganha o mesmo tanto na
## hora (web: a trait de vida soma à vida atual ao entrar).
func set_bonus(next: AllyBonus) -> void:
	var gained := next.hp - bonus.hp
	bonus = next
	rebuild_stats()
	if gained > 0.0:
		hp = minf(max_hp, hp + gained)


## Revancha: teto e duração (Aguante: 7 e +2 s).
func grit_cap() -> int:
	return int(Balance.syn["grit_max"]) if grit_plus else GRIT_MAX


func grit_time() -> float:
	return float(Balance.syn["grit_dur"]) if grit_plus else GRIT_DUR


## Recarga e dano a mais pela forma do golpe (Embestida nas investidas; Campo minado no dano das minas) e a recarga
## da maestria do tipo do golpe (mastery.js moveCdMul).
func kind_cd_mul(move: Dictionary) -> float:
	var k := Mastery.cd_mul(str(move.get("type", "")))
	return k * float(Balance.syn["dash_cd"]) if dash_up and str(move.get("kind", "")) == "dash" else k


func kind_dmg_mul(move: Dictionary) -> float:
	var kind := str(move.get("kind", ""))
	if kind == "dash" and dash_up:
		return float(Balance.syn["dash_dmg"])
	return mine_dmg if kind == "mine" else 1.0


## Cobertura: +12% por melhoria nos golpes que não são do tipo principal da espécie (player.js atkFor).
func cover_mul(type_id: String) -> float:
	if cover_n <= 0 or type_id == "":
		return 1.0
	if _primary_dex != species:
		_primary_dex = species
		var types: Array = _mon(species).get("types", [])
		_primary_type = str(types[0]) if not types.is_empty() else ""
	return 1.0 if type_id == _primary_type else pow(float(Balance.syn["cover"]), cover_n)


var _primary_dex := -1
var _primary_type := ""


## Ataque Rápido evoluído: começa (ou renova) o passo mais rápido.
func extreme_boost() -> void:
	extreme_t = float(Balance.evo["extreme_dur"])


## Golpe Corporal evoluído gasta a Revancha inteira.
func spend_grit() -> void:
	grit = 0
	grit_t = 0.0


## Explosão: paga uma parte da vida atual (nunca abaixo de 1 e sem contar como golpe recebido) e ganha Revancha.
func pay_boom(cost: float, gain: int) -> void:
	if cost > 0.0 and hp > 0.0:
		hp = maxf(1.0, hp - maxf(1.0, hp * cost))
	if gain > 0:
		grit = mini(grit + gain, grit_cap())
		grit_t = grit_time()


func note_foe(ref: int) -> void:
	_foe = ref
	_foe_age = 0.0


func grudge_target() -> int:
	if _foe != Combat.NONE and _foe_age < float(Balance.evo["foe_memory"]) and Combat.is_alive(_foe):
		return _foe
	return Combat.nearest_ref(global_position, float(Balance.evo["foe_reach"]))


func add_leaf_shield(n: int) -> void:
	leaf_shield = mini(int(Balance.evo["shield_max"]), leaf_shield + n)
	leaf_shield_t = float(Balance.evo["shield_dur"])


## Frenesi (Dragão): chamado quando um golpe de Dragão acerta quem está quase morto.
func frenzy_hit() -> void:
	frenzy_n = mini(int(Balance.syn["frenzy_max"]), frenzy_n + 1)
	frenzy_t = float(Balance.syn["frenzy_dur"])


func blaze_mul() -> float:
	if pinch_type != "fire" or hp <= 0.0 or hp >= max_hp / 3.0:
		return 1.0
	return 1.35


## Muro e tronco travam quem anda; quem flutua passa por cima (web: World.collide no player.js).
func _collide_map() -> void:
	if hovers:
		return
	if _map == null or not is_instance_valid(_map):
		_map = get_tree().get_first_node_in_group("clearing_map")
		if _map == null or not _map.has_method("push_out"):
			_map = null
			return
	global_position = _map.call("push_out", global_position, BODY_R)


func _hovers(dex: int) -> bool:
	var parsed: Variant = _json("res://data/hovers.json")
	if parsed is Dictionary:
		return (parsed.get("dex", []) as Array).has(float(dex)) or (parsed.get("dex", []) as Array).has(dex)
	return false


func _apply_species() -> void:
	var dex := 4
	var mode_spd := 1.20
	var cfg := get_node_or_null("/root/RunConfig")
	if cfg:
		dex = int(cfg.dex)
		if cfg.has_method("spd_mul"):
			mode_spd = float(cfg.call("spd_mul"))
	var mon := _mon(dex)
	var types: Array = mon.get("types", ["fire"])
	species = dex
	hovers = _hovers(dex)
	tm_moves = KecleonShop.run_tms(dex)
	var iv: PackedInt32Array = cfg.call("iv_of", dex) if cfg else Ivs.neutral()
	# Brilhante (plano 2026-12-08-shinies, S5): folha brilhante e vida, ataque e velocidade ×1,15 se o jogador escolheu jogar com ele.
	var save := get_node_or_null("/root/SaveGame")
	var shiny := save != null and bool(save.call("partner_shiny"))
	# Melhorias e maestria (plano 2026-12-09-maestria) resolvidas uma vez: a maestria soma nos atributos de base e nos perks.
	var up := get_node_or_null("/root/Upgrades")
	if up:
		perks = up.call("begin_run", dex)
	Mastery.begin_run(dex, perks)
	# Bônus de tipo das insígnias (plano kanto, K3), resolvido uma vez; o combate só lê.
	Regions.begin_run(save.call("data") if save != null else {})
	# Traits equipadas na linha (game.js:197: antes da maestria no web; aqui só resolvem os números, que o rebuild_stats soma).
	Traits.begin_run(dex)
	_run_iv = iv
	_run_shiny = shiny
	body_sprite.shiny = shiny
	ShinyFx.dress_player(self, shiny)
	run_skin = str(save.call("partner_skin")) if save != null else ""
	_set_species_stats(dex, mode_spd)
	vit_stacks = Vitamins.empty()
	bitter_n = 0
	_apply_side()
	rebuild_stats()
	hp = max_hp
	mono_fire = types.size() == 1 and str(types[0]) == "fire"
	pinch_type = _pinch(dex)
	var book := _sheet(dex)
	if dex != 4 and book.has("Idle"):
		body_sprite.use_line(dex, book)
	apply_skin(dex)
	if bag:
		var base_move := _start_move(dex, types)
		var moves_book: Variant = _json("res://data/moves.json")
		var first_id := base_move
		if moves_book is Dictionary and perks:
			first_id = StartPick.first(dex, types, base_move, moves_book as Dictionary, perks.start_pick)
		bag.call("equip_initial", first_id)
		# Repertório (game.js:187-196): com a melhoria, um segundo ataque sorteado dos que o Pokémon aprende (não buff, não o inicial).
		if perks and perks.start_moves >= 2:
			_add_second_start(types, dex, base_move, first_id)


## Atributos de base da espécie `dex` com natureza (mons.js monFor: ±10%, antes do IV), o IV e o brilhante da run e a
## maestria (util.js playStats). Vale no começo e em cada evolução.
func _set_species_stats(dex: int, mode_spd: float) -> void:
	var iv := _run_iv if _run_iv.size() == Ivs.neutral().size() else Ivs.neutral()
	var shiny_mul := float(Balance.shiny["stat_mul"]) if _run_shiny else 1.0
	# Poder Lendário (Traits.scale_base; traits.js applyLegpow, plano 2026-12-09-traits-captura): +20% nos atributos da
	# espécie, antes da maestria como no web.
	var st := Mastery.add_base(Traits.scale_base(Stats.play_stats(Natures.apply(_mon(dex), Natures.of_dex(dex)), iv, shiny_mul)))
	base_hp = float(st["hp"])
	speed_base = float(st["spd"]) * mode_spd
	_side_st = PackedFloat32Array([float(st["pa"]), float(st["sa"]), float(st["df"]), float(st["sd"])])


## Skin da forma `dex` (começo da run, evolução e megaevolução): a folha do corpo e as cores dos ataques. Na evolução, a skin
## que vinha segue se a forma nova também a tem; senão vale a escolhida dessa forma (Skins.for_run). A variante do
## brilhante só vale com o brilhante. Mega: só a skin com folha mega própria continua pintando os ataques (web castLook).
func apply_skin(dex: int) -> void:
	var save := get_node_or_null("/root/SaveGame")
	if save != null and dex != species_at_skin:
		run_skin = Skins.effective(Skins.for_run(save.call("data"), dex, run_skin), _run_shiny)
	species_at_skin = dex
	body_sprite.skin = run_skin
	skin_tints.clear()
	var mega_form := body_sprite.mega
	if run_skin != "" and (not mega_form or Skins.has_mega(run_skin, body_sprite.dex)):
		for typ in Skins.tinted_types(dex, run_skin):
			skin_tints[typ] = Skins.attack_tint(dex, run_skin, typ)
	# Sem criar o sistema (no _ready o mundo ainda monta os filhos): se ele nascer depois, pega as cores daqui no _ready dele.
	var shots := ShotSystem.existing()
	if shots:
		shots.set_skin_tints(skin_tints)


## Depuração (dev_panel): veste a aparência de outra forma só até o fim da run. Não muda atributos, golpes nem o save.
func debug_wear(dex: int, skin: String, lit: bool) -> void:
	var book := _sheet(dex)
	if book.is_empty():
		return
	body_sprite.shiny = lit
	body_sprite.skin = ""
	body_sprite.use_line(dex, book)
	run_skin = skin
	species_at_skin = dex # apply_skin não consulta o save
	apply_skin(dex)


## Cor de um ataque de `type` lançado pelo jogador: a da skin, se ela pinta esse tipo; senão a do tipo.
func attack_color(type: String, base: Color) -> Color:
	var pal: Variant = skin_tints.get(type)
	return (pal as PackedColorArray)[2] if pal is PackedColorArray else base


## Evolução na run (player.js evolveTo): a forma `dex` com o mesmo IV, brilhante e natureza da linha, vitaminas e cartas
## mantidas e a mesma fração de vida.
func evolve_species(dex: int, mode_spd: float) -> void:
	var frac := hp / max_hp if max_hp > 0.0 else 1.0
	species = dex
	_set_species_stats(dex, mode_spd)
	_apply_side()
	rebuild_stats()
	hp = maxf(1.0, max_hp * frac)
	# A forma nova entra na Pokédex, como a do companheiro (RunAlly.evolve_to). Só "vista": o servidor não aceita
	# espécie nova em `owned` por evolução (plano 2026-12-14-evolucao-dex-e-login-salvo).
	var cfg := get_node_or_null("/root/RunConfig")
	if cfg:
		cfg.call("note_seen", dex)


## Ataques e defesas da espécie com as vitaminas (Proteína, Cálcio, Ferro, Zinco) para o combate. Só ao começar e ao
## tomar uma vitamina.
func _apply_side() -> void:
	Combat.set_species_attack(_side_st[0] * Vitamins.pa_mul(vit_stacks), _side_st[1] * Vitamins.sa_mul(vit_stacks))
	guard = Stats.guards(_side_st[2] + Vitamins.df_add(vit_stacks), _side_st[3] + Vitamins.sd_add(vit_stacks))


## Atributos da espécie que as vitaminas mexem, com elas: {pa, sa, df, sd} (pausa e tela de vitamina).
func side_stats() -> Dictionary:
	return {"pa": _side_st[0] * Vitamins.pa_mul(vit_stacks), "sa": _side_st[1] * Vitamins.sa_mul(vit_stacks),
		"df": _side_st[2] + Vitamins.df_add(vit_stacks), "sd": _side_st[3] + Vitamins.sd_add(vit_stacks)}


## Toma a vitamina `id` (vitamins.js apply) ou a Baga amarga. Falso no teto ou id desconhecido. Mais PS também cura o
## que soma (player.js addMaxHp); a Baga cura 25% e corta o dano até o fim da run.
func take_vitamin(id: String) -> bool:
	if vit_stacks.size() != Vitamins.empty().size():
		vit_stacks = Vitamins.empty()
	if id == "bitter":
		bitter_n += 1
		rebuild_stats()
		hp = minf(max_hp, hp + max_hp * float(Vitamins.info("bitter").get("heal", 0.0)))
		return true
	var i := Vitamins.index_of(id)
	if i < 0 or vit_stacks[i] >= Vitamins.cap:
		return false
	vit_stacks[i] += 1
	_apply_side()
	rebuild_stats()
	if i == Vitamins.HP:
		hp = minf(max_hp, hp + Vitamins.amount(i) * mega_mul)
	return true


## Repertório: sorteia o segundo ataque inicial entre os que o Pokémon aprende (Moves.poolFor), sem potenciador nem o que já tem.
func _add_second_start(types: Array, dex: int, base_move: String, first_id: String) -> void:
	var book: Variant = _json("res://data/moves.json")
	if not (book is Dictionary):
		return
	# Segundo golpe inicial (starters.js startMove2Of): o escolhido, se válido; senão sorteia.
	var chosen := StartPick.second(dex, types, base_move, book as Dictionary, perks.start2_pick, first_id)
	if chosen != "" and not bool(bag.call("has", chosen)) and str(((book as Dictionary)[chosen] as Dictionary).get("kind", "")) != "buff":
		bag.call("try_add", chosen)
		return
	var pool: Array[String] = []
	# game.js:194: Moves.poolFor(mon), que inclui os golpes de MT da linha.
	var candidates: Array[String] = LevelOffer.pool_for(types, book as Dictionary)
	for id in tm_moves:
		if not candidates.has(id):
			candidates.append(id)
	for id in candidates:
		if str(((book as Dictionary)[id] as Dictionary).get("kind", "")) != "buff" and not bool(bag.call("has", id)):
			pool.append(id)
	if not pool.is_empty():
		bag.call("try_add", pool[Rng.offer.randi() % pool.size()])


func _json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _mon(dex: int) -> Dictionary:
	var mon := Stats.mon_of(dex)
	if mon.is_empty():
		return {"dex": 4, "hp": 88, "spd": 105, "types": ["fire"]}
	if not mega_types.is_empty() and dex == species:
		mon = mon.duplicate()
		mon["types"] = mega_types
	return mon


func _sheet(dex: int) -> Dictionary:
	var parsed: Variant = _json("res://data/sprites_meta.json")
	if parsed is Dictionary and (parsed as Dictionary).has(str(dex)):
		return (parsed as Dictionary)[str(dex)]
	return {}


func _pinch(dex: int) -> String:
	var parsed: Variant = _json("res://data/abilities.json")
	if not (parsed is Dictionary):
		return "fire" if dex == 4 else ""
	var by: Dictionary = (parsed as Dictionary).get("by_dex", {})
	var pinch: Dictionary = (parsed as Dictionary).get("pinch", {})
	var ability := str(by.get(str(dex), ""))
	return str(pinch.get(ability, ""))


func _start_move(dex: int, types: Array) -> String:
	return StartPick.base_of(dex, types)


## Raridade (×) da empilhada `i` da melhoria `id`; 1,0 se não guardou tier (cartas de antes, debug).
func stat_mult(id: String, i: int) -> float:
	var tiers: Array = stat_tiers.get(id, [])
	return CardRarity.mult(int(tiers[i])) if i < tiers.size() else 1.0


## Soma dos multiplicadores das empilhadas de `id` (a vida soma 20 × cada um).
func stat_sum(id: String) -> float:
	var total := 0.0
	for i in int(stat_stacks.get(id, 0)):
		total += stat_mult(id, i)
	return total


## `tier_mult`: o multiplicador da raridade da empilhada (levelup.js `apply(pl, T)`); `shots` e `syn_*` não têm raridade.
func apply_stat_effect(id: String, tier_mult := 1.0) -> void:
	var n := int(stat_stacks.get(id, 0))
	match id:
		"atk":
			if n <= 40:
				atk_mul *= 1.0 + 0.10 * tier_mult
		"spd":
			if n <= 8:
				spd_mul *= 1.0 + 0.07 * tier_mult
		"cd":
			if n <= 10:
				cd_mul *= 1.0 - 0.08 * tier_mult
		"def":
			if n <= 12:
				dmg_reduce = minf(0.70, dmg_reduce + 0.06 * tier_mult)
		"rgn":
			regen += 0.9 * tier_mult
		"mag":
			if n <= 6:
				magnet *= 1.0 + 0.30 * tier_mult
		"xp":
			if n <= 8:
				xp_mul *= 1.0 + 0.12 * tier_mult
		"area":
			if n <= 8:
				radius_mul *= 1.0 + 0.12 * tier_mult
		"shots":
			if n <= 2:
				count_add += 1
		"syn_orbit":
			if n <= 2:
				orbit_add += 1
		"syn_mine":
			if n <= 2:
				mine_size *= 1.0 + (float(Balance.syn["mine_size"]) - 1.0) * tier_mult
				mine_dmg *= 1.0 + (float(Balance.syn["mine_dmg"]) - 1.0) * tier_mult
		"syn_dash":
			dash_up = true
		"syn_turret":
			if n <= 2:
				turret_add += 1
		"syn_multi":
			if n <= 2:
				multi_add += 1
		"syn_vortex":
			if n <= 2:
				vortex_add += 1
		"syn_meteor":
			if n <= 2:
				meteor_add += 1
		"syn_toxin":
			if n <= 2:
				tox_add += 1
		"syn_blaze":
			if n <= 2:
				blaze_add += 1
		"syn_mind":
			if n <= 2:
				mind_open += 1
		"syn_frenzy":
			frenzy_on = true
		"syn_grit":
			grit_plus = true
		"syn_aura":
			if n <= 2:
				aura_size *= 1.0 + (float(Balance.syn["aura_size"]) - 1.0) * tier_mult
		"pspd":
			if n <= 6:
				shot_spd_mul *= 1.0 + (float(Balance.syn["shot_speed"]) - 1.0) * tier_mult
		"syn_cover":
			if n <= 3:
				cover_n += tier_mult


func _move_cd(id: String, fallback: float) -> float:
	var cd := fallback
	if bag != null:
		var move: Variant = bag.call("get_move", id)
		if move is Dictionary and not (move as Dictionary).is_empty():
			cd = float((move as Dictionary).get("cd", fallback)) * Mastery.cd_mul(str((move as Dictionary).get("type", "")))
	return cd * cd_mul


func _knows(id: String) -> bool:
	return bag != null and bool(bag.call("has", id))


func cooldown_frac(id: String) -> float:
	if bag == null:
		return 0.0
	var move: Variant = bag.call("get_move", id)
	if not (move is Dictionary) or (move as Dictionary).is_empty():
		return 0.0
	if str((move as Dictionary).get("kind", "")) == "orbit":
		return 0.0
	var cd := float((move as Dictionary).get("cd", 0.6)) * cd_mul
	if cd <= 0.0:
		return 0.0
	var left := caster.cooldown_left(id)
	return clampf(left / cd, 0.0, 1.0)


## `cat`: o lado do golpe de quem bate (Stats.PHYSICAL ou Stats.SPECIAL); sem categoria, a defesa não entra.
## `type_a`/`type_b`: índices de tipo (Journal.types) de quem causou o dano, para a defesa por tipo dos potenciadores
## (Lama Esportiva); -1 quando o dano não tem tipo (chefe, perigos do chão).
## `true_frac`: parte do golpe que é dano real (chefes, líderes e lendários; Balance.boss_true_frac): ignora toda redução
## (geral, defesa, clima, tipo, Maestria, traits e escudo de folhas). Esquiva (Balão) e os salva-vidas (Faixa, Pluma) valem.
func hurt(amount: float, _nome: String = "", cat: int = Stats.NONE, type_a: int = -1, type_b: int = -1, true_frac: float = 0.0) -> void:
	if dev_god or rift_safe or down or _hurt_cd > 0.0 or shield_t > 0.0:
		return
	var true_part := amount * true_frac
	amount -= true_part
	var taken := amount * (1.0 - reduction_now()) * (guard[cat] if cat >= 0 else 1.0) * (1.0 + float(Balance.dragon["shed_def"]) * float(shed_n))
	if type_a >= 0 and Weather.kind != "":
		taken *= Weather.mult_of(type_a) # clima: o golpe inimigo do tipo certo bate mais (player.js:436)
	if type_a >= 0 and (not buffs.def_type.is_empty() or not bonus.type_def.is_empty()):
		taken *= 1.0 - _def_type_cut(type_a, type_b)
	# Maestria (mastery.js seAgainst): resistência contra o tipo do atacante, se ele é fraqueza de um tipo do jogador.
	if type_a >= 0 and type_a < Mastery.se_cut.size():
		taken *= 1.0 - Mastery.se_cut[type_a]
	# Trait "contra tipo" do parceiro (player.js:438 traitDefType): à parte, pela melhor das duas tipagens.
	if type_a >= 0 and Traits.has_type_def:
		taken *= 1.0 - Traits.def_cut(type_a, type_b)
	taken += true_part
	var held := get_node_or_null("HeldBag") as HeldBag
	if held != null and held.active:
		taken = held.incoming(taken)
		if taken < 0.0:
			if taken > -1.5:
				return # Balão de Ar: esquivou
			hp = minf(max_hp, -taken - 2.0) # Pluma Resistente: o golpe mortal vira cura
			Combat.note_hurt(1.0)
			_hurt_cd = 0.55
			return
	if leaf_shield > 0:
		_leaf_hit()
	taken = maxf(minf(true_part, taken), taken - float(leaf_shield) * float(Balance.evo["shield_cut"]))
	if taken < 1.0:
		taken = 1.0
	hp = maxf(0.0, hp - taken)
	regen_block = Balance.regen_pause
	hit_frame = Engine.get_physics_frames()
	Sfx.ui(Sfx.HURT)
	Combat.note_hurt(taken) # Retaliação (Sombrio) devolve parte disto
	_hurt_cd = 0.55
	modulate = Color(1.0, 0.45, 0.4)
	if held != null and held.active:
		held.after_hit(taken)
	_hurt_hook()
	if hp <= 0.0:
		_fall()


## Dano de chão por tique, sem a proteção do `hurt` (lava de Cinnabar, fatia K5f). Respeita o dev, a fenda, o escudo e a
## proteção de quem acabou de apanhar (`_hurt_cd`), mas não a cria: se criasse, cada tique daria 0,55 s sem apanhar e a lava
## virava escudo contra os tiros. Só a redução de dano geral vale (sem defesa por categoria, tipo, objetos nem escudo de
## folhas) e não dispara os ganchos de golpe levado (Revancha, Ataque Rápido, Retaliação). Quem usa mantém o valor pequeno.
func hurt_area(amount: float, _nome: String = "") -> void:
	if dev_god or rift_safe or down or _hurt_cd > 0.0 or shield_t > 0.0:
		return
	hp = maxf(0.0, hp - maxf(1.0, amount * (1.0 - reduction_now())))
	regen_block = Balance.regen_pause
	if hp <= 0.0:
		Sfx.ui(Sfx.HURT)
		_fall()


func _fall() -> void:
	down = true
	hp = 0.0
	var run := get_tree().get_first_node_in_group("run")
	if run and run.has_method("player_fell"):
		run.player_fell()


## Combate Corpo a Corpo: tira `cut` da redução de dano por `secs` s (a maior e a mais longa valem).
func rush(cut: float, secs: float) -> void:
	rush_cut = maxf(rush_cut if rush_t > 0.0 else 0.0, cut)
	rush_t = maxf(rush_t, secs)


## Enfado: cansaço de `secs` s (−15% de velocidade); o mais longo vale (player.js tireT).
func tire(secs: float) -> void:
	tire_t = maxf(tire_t, secs)


## Rajada de Escamas: +1 de Muda (até `shed_cap`, `shed_dur` s) (combat-dragon.js shedGain).
func shed_add() -> void:
	shed_n = mini(int(Balance.dragon["shed_cap"]), shed_n + 1)
	shed_t = float(Balance.dragon["shed_dur"])


## Alguns instantes sem apanhar (ex.: ao reaparecer no mapa depois da fenda).
func grace(seconds: float) -> void:
	_hurt_cd = maxf(_hurt_cd, seconds)


## Redução por tipo do atacante (potenciador `defType`): a melhor das duas tipagens, com o teto de balance.json.
func _def_type_cut(type_a: int, type_b: int) -> float:
	var names: Array = get_node("/root/Journal").get("types")
	var cut := 0.0
	for idx in [type_a, type_b]:
		if idx >= 0 and idx < names.size():
			cut = maxf(cut, float(buffs.def_type.get(str(names[idx]), 0.0)))
	cut = minf(Balance.buff_def_type_cap, cut)
	# Trait "contra tipo" do companheiro: vale à parte, também pela melhor das duas tipagens.
	var bond_cut := 0.0
	for idx in [type_a, type_b]:
		if idx >= 0 and idx < names.size():
			bond_cut = maxf(bond_cut, float(bonus.type_def.get(str(names[idx]), 0.0)))
	return 1.0 - (1.0 - cut) * (1.0 - minf(Balance.buff_def_type_cap, bond_cut))


## combat-normal.js hurtHook: Revancha +1 e o Ataque Rápido que sai na hora.
func _hurt_hook() -> void:
	if down or bag == null:
		return
	var owned: Variant = bag.get("moves")
	if not (owned is Array):
		return
	var uses_grit := false
	for item in owned:
		var move: Dictionary = item
		if float(move.get("grit", 0.0)) > 0.0 or float(move.get("gritGain", 0.0)) > 0.0:
			uses_grit = true
	if uses_grit:
		grit = mini(grit + 1, grit_cap())
		grit_t = grit_time()
	for item in owned:
		var move: Dictionary = item
		if float(move.get("priority", 0.0)) > 0.0 and str(move.get("kind", "")) == "dash":
			_priority_fire(move)
		elif float(move.get("counter", 0.0)) > 0.0:
			caster.counter_fire(move)


func _priority_fire(move: Dictionary) -> void:
	var id := str(move.get("id", ""))
	var total := float(move.get("cd", 0.6)) * cd_mul * kind_cd_mul(move)
	# Evoluído (`extreme`): sai a cada golpe recebido, com a recarga que for.
	if float(move.get("extreme", 0.0)) <= 0.0 and caster.cooldown_left(id) > total * (1.0 - float(move.get("priority", 0.4))):
		return
	var tg := Combat.nearest_ref(global_position, PRIORITY_REACH)
	if tg == Combat.NONE:
		return
	var aim0 := aim
	aim = (Combat.pos(tg) - global_position).angle()
	var from := global_position
	caster.fire_now(move, total)
	_priority_fx(from, aim)
	aim = aim0


# ---------------------------------------------------------------- corpo do golpe (T3b)

## Poses do corpo nos golpes (plano golpes-eletrico-normal, seção 8): só visual, o corpo de colisão
## não sai do lugar.
enum { POSE_NONE, POSE_LUNGE, POSE_HOP, POSE_RECOIL, POSE_SPIN }
var _pose := POSE_NONE
var _pose_t := 0.0
var _pose_dur := 0.0
var _pose_vec := Vector2.ZERO
var _pose_h := 0.0
## Cópias fantasmas do sprite (Ataque Rápido): poucas e só do jogador (CLAUDE.md 1.1).
const GHOSTS := 6
const GHOST_LIFE := 0.28
var _ghosts: Array[Sprite2D] = []
var _ghost_age := PackedFloat32Array()


## LUNGE: vai `vec` e volta; RECOIL: começa recuado em `vec` e volta; HOP: sobe `h` px e cai
## achatando; SPIN: gira a direção do sprite 3 voltas.
func pose(kind: int, vec: Vector2, dur: float, h: float = 0.0) -> void:
	_pose = kind
	_pose_t = 0.0
	_pose_dur = maxf(dur, 0.01)
	_pose_vec = vec
	_pose_h = h


func _tick_pose(delta: float) -> void:
	_tick_ghosts(delta)
	if _pose == POSE_NONE:
		return
	_pose_t += delta
	var u := minf(1.0, _pose_t / _pose_dur)
	var off := Vector2.ZERO
	var sq := Vector2.ONE
	match _pose:
		POSE_LUNGE:
			# Sai rápido (35% do tempo) e volta devagar.
			var k := ease(u / 0.35, 0.4) if u < 0.35 else 1.0 - ease((u - 0.35) / 0.65, 2.0)
			off = _pose_vec * k
			sq = Vector2(1.0 + 0.12 * k, 1.0 - 0.08 * k)
		POSE_RECOIL:
			var k := (1.0 - u) * (1.0 - u)
			off = _pose_vec * k
		POSE_HOP:
			if u < 0.8:
				var a := u / 0.8
				off.y = -_pose_h * sin(PI * a)
				sq = Vector2(1.0 - 0.1 * sin(PI * a), 1.0 + 0.12 * sin(PI * a))
			else:
				var b := (u - 0.8) / 0.2
				sq = Vector2(1.0 + 0.25 * (1.0 - b), 1.0 - 0.2 * (1.0 - b))
		POSE_SPIN:
			body_sprite.facing = PmdSprite.dir_from_angle(aim + u * TAU * 3.0)
	body_sprite.set_pose(off, sq)
	if u >= 1.0:
		_pose = POSE_NONE
		body_sprite.set_pose(Vector2.ZERO, Vector2.ONE)


## Rastro de cópias do quadro atual entre `from` e `to` (pés), azuladas e somadas à cena.
func afterimage(from: Vector2, to: Vector2, n: int) -> void:
	if _ghosts.is_empty():
		var world := get_tree().get_first_node_in_group("world")
		if world == null:
			return
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		for i in GHOSTS:
			var g := Sprite2D.new()
			g.material = mat
			g.visible = false
			g.z_index = 1
			world.add_child(g)
			_ghosts.append(g)
		_ghost_age.resize(GHOSTS)
	for i in mini(n, GHOSTS):
		var g := _ghosts[i]
		g.texture = body_sprite.texture
		g.region_enabled = true
		g.region_rect = body_sprite.region_rect
		g.centered = false
		g.scale = body_sprite.scale
		var at := from.lerp(to, float(i + 1) / float(n + 1))
		g.global_position = at + body_sprite.position
		g.modulate = Color(0.55, 0.75, 1.0, 0.7)
		g.visible = true
		_ghost_age[i] = -float(i) * 0.03


func _tick_ghosts(delta: float) -> void:
	for i in _ghosts.size():
		var g := _ghosts[i]
		if not g.visible:
			continue
		_ghost_age[i] += delta
		var k := 1.0 - _ghost_age[i] / GHOST_LIFE
		if k <= 0.0:
			g.visible = false
			continue
		g.modulate.a = 0.7 * (1.0 if k > 0.66 else (0.66 if k > 0.33 else 0.33))


## Ataque Rápido evoluído (visual): enquanto o passo rápido dura, linhas de velocidade atrás do corpo, um rastro de
## cópias e poeira dos pés, só andando.
const SPEED_EVERY := 0.05
const SPEED_GHOST_EVERY := 0.1
var _speed_t := 0.0
var _speed_n := 0


func _extreme_fx(delta: float, axis: Vector2) -> void:
	_speed_t -= delta
	if _speed_t > 0.0 or axis.length_squared() < 0.01:
		return
	_speed_t = SPEED_EVERY
	_speed_n += 1
	var dir := axis.normalized()
	var body := global_position - Vector2(0, 14)
	Fx.spawn(get_tree(), Fx.NE_SPEED, body - dir * 20.0, Vector2(66, 36), 0.24, 0.0, dir.angle())
	if _speed_n % 2 == 0:
		afterimage(global_position - dir * 26.0, global_position, 2)
	if _speed_n % 3 == 0:
		Parts.burst(get_tree(), Parts.DUST, global_position - dir * 6.0, 1, 40.0, dir.angle() + PI, 1.0, Color(0.77, 0.73, 0.66), 8.0, 0.35)


## Ataque Rápido ao apanhar (prioridade): setas disparando para o alvo e um clarão de onde sai.
func _priority_fx(from: Vector2, a: float) -> void:
	var dir := Vector2.from_angle(a)
	Fx.spawn(get_tree(), Fx.NE_PRIORITY, from + dir * 34.0 - Vector2(0, 14), Vector2(92, 40), 0.3, 0.0, a)
	Fx.spawn(get_tree(), Fx.L_FLASH, from - Vector2(0, 14), Vector2(60, 60), 0.16, Fx.LIGHT_WHITE)


## Giro Rápido: corre mais por 1,5 s (combat-normal.js rapidSpin).
func rapid_spin(boost: float) -> void:
	spin_t = SPIN_RUN
	spin_boost = boost


func _axis() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		v.y += 1.0
	if v.length_squared() > 1.0:
		v = v.normalized()
	return v


func _update_aim() -> void:
	if not aim_mouse:
		var nearest := Combat.nearest_ref(global_position)
		if nearest != Combat.NONE:
			var to_enemy := Combat.pos(nearest) - global_position
			if to_enemy.length_squared() > 4.0:
				aim = to_enemy.angle()
			return
	var delta := get_global_mouse_position() - global_position
	if delta.length_squared() > 4.0:
		aim = delta.angle()


func _try_cast(anim: String, cd: float) -> void:
	if _cast_lock > 0.0:
		return
	if body_sprite.is_busy() and body_sprite.progress() < 0.65:
		return
	_cast_lock = 0.2
	var length := body_sprite.anim_length(anim)
	body_sprite.play(anim, maxf(1.0, length / (cd * 0.9)))


## Tipo único da espécie atual ("" se tem dois), guardado por espécie (não relê o pokedex).
var _single_cache_dex := -1
var _single_cache := ""


func single_type() -> String:
	if _single_cache_dex == species:
		return _single_cache
	var mon := _mon(species)
	var types: Array = mon.get("types", [])
	_single_cache = str(types[0]) if types.size() == 1 else ""
	_single_cache_dex = species
	return _single_cache


func _move_dict(id: String) -> Dictionary:
	if bag == null:
		return {}
	var move: Variant = bag.call("get_move", id)
	if move is Dictionary:
		return move
	return {}


## Pose do corpo quando o MoveCaster lança: a Brasa e o Lança-chamas levam o "Shoot" (como os lançadores próprios de antes).
func cast_pose(move: Dictionary) -> void:
	var id := str(move.get("id", ""))
	if id == "flamethrower":
		_try_cast("Shoot", JET_CD)
	elif id == "ember":
		_try_cast("Shoot", EMBER_CD)
		# Faísca na boca, no sistema de partículas em lote.
		var mouth := global_position + Vector2(cos(aim) * 14.0, sin(aim) * 14.0 - 18.0)
		Parts.burst(get_tree(), Parts.EMBER, mouth, 1, 40.0, aim, 0.0, Color8(0xff, 0xf2, 0xa0), 2.0, 0.18)


func _animate(delta: float, moving: bool) -> void:
	# Cavar (plano golpes-terra, T5): sob a terra o corpo e a sombra somem; o AreaSystem desenha o montinho que corre.
	var under := hide_t > 0.0
	if under != _dug:
		_dug = under
		body_sprite.visible = not under
		if _shadow:
			_shadow.visible = not under
	body_sprite.facing = PmdSprite.dir_from_angle(aim)
	_tick_pose(delta)
	_leaf_look(delta)
	if not body_sprite.is_busy():
		body_sprite.loop("Walk" if moving else "Idle", SPEED / 110.0 if moving else 1.0)
	body_sprite.advance(delta)


# ---------------------------------------------------------------- escudo de folhas (visual das evoluções)

## Abrir Caminho evoluído: uma folha em órbita por acúmulo (máx. 6), metade atrás e metade na frente do sprite
## (dois quads com o mesmo shader). Somem no último meio segundo; ao absorver dano brilham e se afastam.
const LEAF_SHADER := preload("res://shaders/leaf_orbit.gdshader")
const LEAF_QUAD := Vector2(96, 72)
const LEAF_FADE := 0.5
const LEAF_GREEN := Color(0.36, 0.7, 0.28)
var _leaf_back: Sprite2D
var _leaf_front: Sprite2D
var _leaf_mat_back: ShaderMaterial
var _leaf_mat_front: ShaderMaterial
var _leaf_rot := 0.0
var _leaf_hit_k := 0.0
var _leaf_shown := 0


func _leaf_look(delta: float) -> void:
	if leaf_shield <= 0 and _leaf_shown <= 0:
		return
	if _leaf_back == null:
		_leaf_mat_back = _leaf_material(0.0)
		_leaf_mat_front = _leaf_material(1.0)
		_leaf_back = _leaf_quad(_leaf_mat_back, -1)
		_leaf_front = _leaf_quad(_leaf_mat_front, 1)
	if leaf_shield > _leaf_shown:
		# Folha nova: brota do corpo.
		Parts.burst(get_tree(), Parts.LEAF, global_position - Vector2(0, 18), leaf_shield - _leaf_shown, 50.0, -PI * 0.5, 2.4, LEAF_GREEN, 6.0, 0.6)
	_leaf_shown = leaf_shield
	var on := leaf_shield > 0
	_leaf_back.visible = on
	_leaf_front.visible = on
	if not on:
		return
	_leaf_rot += delta * (2.4 + 0.25 * float(leaf_shield))
	_leaf_hit_k = maxf(0.0, _leaf_hit_k - delta / 0.3)
	var fade := clampf(leaf_shield_t / LEAF_FADE, 0.0, 1.0)
	for mat in [_leaf_mat_back, _leaf_mat_front]:
		var m := mat as ShaderMaterial
		m.set_shader_parameter("count", leaf_shield)
		m.set_shader_parameter("rot", _leaf_rot)
		m.set_shader_parameter("fade", fade)
		m.set_shader_parameter("hit", _leaf_hit_k)


func _leaf_material(front: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = LEAF_SHADER
	m.set_shader_parameter("quad_px", LEAF_QUAD)
	m.set_shader_parameter("front", front)
	return m


func _leaf_quad(mat: ShaderMaterial, z: int) -> Sprite2D:
	var q := Sprite2D.new()
	q.texture = preload("res://scripts/fire_vfx.gd").white()
	q.scale = LEAF_QUAD / 64.0
	q.material = mat
	q.position = Vector2(0, -16)
	q.z_index = z
	add_child(q)
	return q


## Absorveu dano com o escudo ativo: as folhas brilham e uma se solta.
func _leaf_hit() -> void:
	_leaf_hit_k = 1.0
	Parts.burst(get_tree(), Parts.LEAF, global_position - Vector2(0, 18), 2, 90.0, -PI * 0.5, PI, LEAF_GREEN, 6.0, 0.8)
