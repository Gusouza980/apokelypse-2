class_name LegendHazards
extends Node2D

## Perigos dos ataques dos lendários (plano docs/plans/2026-12-10-ataques-dos-lendarios.md, fatia L0). Cada ataque do
## LegendBrain solta alguns perigos (linha, círculo, cone, anel com abertura, bola). Todos seguem o mesmo ciclo:
##   t < 0: ainda invisível (atraso para ondas) · 0 ≤ t < tele: AVISO, não fere · tele ≤ t < tele+act: fere · depois some
##   (ou, com `echo`, fica mais um pouco só como desenho).
## Não é "massa" (CLAUDE.md 1.1: no máximo algumas dezenas por vez): arrays paralelos tipados, pool fixo de CAP, um
## _physics_process e um _draw. O desenho final é do passo visual (shaders/legend_hazard); aqui fica o básico legível.
## Bloqueadores (postes, pilares, cristais, hastes) vêm da arena; um perigo com F_BLOCK pára neles e os desgasta.

signal blocker_broken(index: int)

enum { LINE, CIRCLE, CONE, RING, BOLT }
const F_BLOCK := 1 ## a linha ou a bola pára nos bloqueadores
const F_ZONE := 2 ## fere de novo a cada ZONE_TICK enquanto o jogador está dentro
const F_PULL := 4 ## puxa o jogador para o centro enquanto ativo
const F_AIM := 8 ## durante o aviso, a direção segue o jogador (cone/linha)
const F_HOME := 16 ## a bola faz curva atrás do jogador (HOME_TURN rad/s); o círculo segue o jogador a |vel| px/s
const F_TRAIL := 32 ## a bola deixa poças de fogo pelo caminho (TRAIL_EVERY s)
## Engano (regra da Agatha, plano 2026-12-12-elite-quatro-ataques §3.5, fatia E3). F_SHADOW: o perigo verdadeiro de um
## golpe com cópias (o desenho põe a sombra elíptica no chão). F_FAKE: cópia-isca, que anda, mira e some como a
## verdadeira, mas NUNCA fere (sem dano, efeito, puxão, rastro nem desgaste de bloqueador); o desenho a faz tremular em
## pontilhado, sem sombra. O que se vê é o que fere: só o que não tem F_FAKE fere.
const F_SHADOW := 64
const F_FAKE := 128
## Empurrão: F_PULL com `thick` negativo empurra para fora do centro com a mesma força. Numa LINE que anda (`vel`), o
## F_PULL arrasta o jogador no sentido de `vel` a `thick` px/s (parede de onda do Surfar).

## Visual de cada ataque (o passo visual desenha cada um do seu jeito). 0 = básico. SK_GYM0 + índice do tipo em
## Journal.types (18 tipos): golpes dos Pokémon dos líderes (GymMon._mark), família de shader shaders/gym_hazard.
enum { SK_BASIC, SK_BLIZZARD, SK_SHARD, SK_TWISTER, SK_SPIKE, SK_POLAR, SK_FREEZE,
	SK_SHOCK, SK_DRILL, SK_THUNDER, SK_ORB, SK_ARC, SK_VOLT,
	SK_FLARE, SK_FIRE_TWISTER, SK_FISSURE, SK_TRACK, SK_FEATHER, SK_EMBER_TRAIL, SK_BLAZE, SK_EMBER, SK_PUDDLE,
	SK_FAN, SK_TWIN, SK_CRYSTAL_SHOT, SK_DECOY, SK_PSY_RING, SK_RUPTURE, SK_PSY_DASH,
	SK_SHADOW_BALL, SK_PSYCHIC, SK_BARRIER, SK_MIND_WAVE, SK_CONFUSE, SK_SIEGE, SK_CLONE, SK_PULSE, SK_SHATTER, SK_STORM,
	SK_GYM0 }
const GYM_TYPES := 18 ## skins SK_GYM0 .. SK_GYM0 + GYM_TYPES - 1
## Faixas das skins da Liga (plano 2026-12-12-elite-quatro-ataques §6): SK_E4_0 + E4_PER_STAGE × estágio + n, família
## shaders/elite_hazard (um .gdshaderinc por integrante; Lorelei desde o E1v, Bruno desde o E2v). 32 por integrante (o E0
## reservou 16; a Lorelei precisou de 17 e o Bruno de 27: golpes, passos de combo, 3 elementos e a poça de fogo).
const SK_E4_0 := SK_GYM0 + GYM_TYPES
const E4_PER_STAGE := 32

const CAP := 160
const PLAYER_R := 12.0
const ZONE_TICK := 0.5
const AIM_TURN := 2.4 ## rad/s de quanto a mira acompanha o jogador
const PULL_REACH := 1.9 ## alcance do puxão em múltiplos do raio
const BLOCK_HP := 2.0 ## golpes que um bloqueador aguenta antes de quebrar
const HOME_TURN := 1.1
const TRAIL_EVERY := 0.25
const TRAIL_LIFE := 2.5
const TRAIL_R := 20.0
const FAR := 4000.0
## Efeito de acerto (`onhit`, plano 2026-12-12-elite-quatro-ataques §3.4); `onhit_s` dá a duração ou a distância.
## SLOW: lentidão (`slow_t`) · CONFUSE: controle invertido · FROST: soma 1 em `frost_hits` (o GymMon dono lê) ·
## DROWSY: lentidão de `onhit_s` s depois de DROWSY_DELAY s (`drowsy_s`, o dono aplica) · GRAB: puxão instantâneo de
## `onhit_s` px na direção de `grab_to`.
enum { ON_NONE, ON_SLOW, ON_CONFUSE, ON_FROST, ON_DROWSY, ON_GRAB }

var count := 0
var kind := PackedInt32Array()
var flags := PackedInt32Array()
var pos := PackedVector2Array()
var vel := PackedVector2Array()
var dir := PackedVector2Array()
var rad := PackedFloat32Array() ## raio, largura (linha) ou meio-ângulo (cone)
var reach := PackedFloat32Array() ## comprimento (linha, cone) ou raio final (anel)
var thick := PackedFloat32Array() ## espessura do anel; força do puxão (círculo)
var t := PackedFloat32Array()
var tele := PackedFloat32Array()
var act := PackedFloat32Array()
var dmg := PackedFloat32Array()
var spin := PackedFloat32Array() ## rad/s (cone e linha giram)
var gap_a := PackedFloat32Array() ## abertura do anel: ângulo central; na linha e no cone com F_AIM, o desvio (rad) da mira
var gap_h := PackedFloat32Array() ## e meio-ângulo
var ring0 := PackedFloat32Array() ## raio inicial do anel; na linha e no cone, s antes do golpe em que a mira trava
var cut := PackedFloat32Array() ## comprimento útil da linha depois dos bloqueadores
var cut_by := PackedInt32Array()
var hit := PackedByteArray()
var tick := PackedFloat32Array()
var tint := PackedColorArray()
var skin := PackedInt32Array()
var onhit := PackedInt32Array()
var onhit_s := PackedFloat32Array()
## Parte real do dano de cada perigo (dano fixo = 1,0). 64 bits: o padrão `_true_frac` chega ao `hurt` sem arredondar.
var true_k := PackedFloat64Array()
var tag := PackedInt32Array() ## marca do dono para achar o perigo depois de um swap-remove (0 = nenhuma)
var cat := Stats.SPECIAL
var type_a := -1
var src := "Lendário" ## nome de quem causa o dano (o Pokémon do líder, no ginásio)

## Bloqueadores: x, y, raio. Raio 0 = quebrado.
var blockers := PackedVector3Array()
var blocker_hp := PackedFloat32Array()
var blocker_temp := PackedByteArray() ## 1 = criado pelo chefe durante a luta (o passo visual desenha)
## Perigos que feriram o jogador (checks) e contagem de golpes absorvidos.
var hits_taken := 0
var absorbed := 0
var spawned := 0
## Sinais de acerto para o dono (sem sinal Godot no laço): acertos de Frio e lentidão atrasada pendente.
var frost_hits := 0
var drowsy_s := 0.0
## Marca (`tag`) do último perigo marcado que feriu o jogador (0 = nenhum). O GymMon lê para saber se o pouso acertou
## (Queda do Chute Alto, fatia E2).
var hit_tag := 0
## Para onde o `ON_GRAB` puxa (o corpo do dono). null: sem puxão.
var grab_to: Node2D
## Perigos da Liga (GymMon com arena): as skins reaproveitadas de lendário saem tingidas pela cor do integrante (`tint`).
var league := false
## Integrante da Liga (0 Lorelei … 3 Lance): o shader da família elite (LegendHazardArt.set_elite_stage).
var elite_stage := 0
## Famílias de shader que o dono vai usar além da própria (LegendHazardArt._warm_up aquece junto na entrada).
var warm_families := PackedInt32Array()

## Eco (s): depois de `act`, o perigo com skin da Liga fica mais `echo` s só como desenho (poeira, cratera, o punho que
## recolhe; plano 2026-12-12 §17): não fere, não anda, não gira. 0 (padrão): some no fim do golpe, como sempre. Zonas e
## bolas também ecoam (a mina estilhaça); o dono (GymMon) decide por integrante.
var echo := 0.0

var _player: Node2D
var world_r := 0.0
var center := Vector2.ZERO


## Parte real do dano dos golpes (Balance.boss_true_frac): só líderes e lendários usam este sistema.
var _true_frac := 0.0


func _ready() -> void:
	add_to_group("legend_hazards")
	# Sem o nome do autoload: checks carregam este script antes dos autoloads existirem.
	var bal := get_node_or_null("/root/Balance")
	_true_frac = float(bal.get("boss_true_frac")) if bal != null else 0.0
	z_index = 3
	kind.resize(CAP)
	flags.resize(CAP)
	pos.resize(CAP)
	vel.resize(CAP)
	dir.resize(CAP)
	rad.resize(CAP)
	reach.resize(CAP)
	thick.resize(CAP)
	t.resize(CAP)
	tele.resize(CAP)
	act.resize(CAP)
	dmg.resize(CAP)
	spin.resize(CAP)
	gap_a.resize(CAP)
	gap_h.resize(CAP)
	ring0.resize(CAP)
	cut.resize(CAP)
	cut_by.resize(CAP)
	hit.resize(CAP)
	tick.resize(CAP)
	tint.resize(CAP)
	skin.resize(CAP)
	onhit.resize(CAP)
	onhit_s.resize(CAP)
	true_k.resize(CAP)
	tag.resize(CAP)


## A arena: centro e raio do piso (o perigo que sai dela é cortado) e os bloqueadores.
func set_arena(center_at: Vector2, radius: float, blocks: PackedVector3Array, hp := BLOCK_HP) -> void:
	center = center_at
	world_r = radius
	blockers = blocks
	blocker_hp.resize(blocks.size())
	blocker_hp.fill(hp)
	blocker_temp.resize(blocks.size())
	blocker_temp.fill(0)


## Bloqueador criado pelo chefe (cristal da Ruptura). Devolve o índice.
func add_blocker(at: Vector2, radius: float, hp: float) -> int:
	blockers.append(Vector3(at.x, at.y, radius))
	blocker_hp.append(hp)
	blocker_temp.append(1)
	return blockers.size() - 1


## Apaga os bloqueadores criados pelo chefe (fim do ataque).
func drop_temp_blockers() -> void:
	for b in blockers.size():
		if blocker_temp[b] != 0 and blockers[b].z > 0.0:
			blockers[b] = Vector3(blockers[b].x, blockers[b].y, 0.0)
			blocker_broken.emit(b)


func clear() -> void:
	count = 0
	queue_redraw()


func _new(k: int, at: Vector2, delay: float, wait: float, length: float, damage: float, color: Color, fl: int) -> int:
	if count >= CAP:
		return -1
	var i := count
	count += 1
	spawned += 1
	kind[i] = k
	flags[i] = fl
	pos[i] = at
	vel[i] = Vector2.ZERO
	dir[i] = Vector2.RIGHT
	rad[i] = 0.0
	reach[i] = 0.0
	thick[i] = 0.0
	t[i] = -delay
	tele[i] = wait
	act[i] = length
	dmg[i] = damage
	spin[i] = 0.0
	gap_a[i] = 0.0
	gap_h[i] = 0.0
	ring0[i] = 0.0
	cut[i] = FAR
	cut_by[i] = -1
	hit[i] = 0
	tick[i] = 0.0
	tint[i] = color
	skin[i] = SK_BASIC
	onhit[i] = ON_NONE
	onhit_s[i] = 0.0
	true_k[i] = _true_frac
	tag[i] = 0
	return i


## Faixa reta de `width` px e `length` px a partir de `at` na direção `d`.
func add_line(at: Vector2, d: Vector2, length: float, width: float, delay: float, wait: float, strike: float,
		damage: float, color: Color, fl := 0) -> int:
	var i := _new(LINE, at, delay, wait, strike, damage, color, fl)
	if i >= 0:
		dir[i] = d.normalized()
		reach[i] = length
		rad[i] = width
	return i


func add_circle(at: Vector2, radius: float, delay: float, wait: float, strike: float, damage: float, color: Color,
		fl := 0) -> int:
	var i := _new(CIRCLE, at, delay, wait, strike, damage, color, fl)
	if i >= 0:
		rad[i] = radius
	return i


## Cone de `half` rad de meio-ângulo e `length` px de alcance.
func add_cone(at: Vector2, d: Vector2, half: float, length: float, delay: float, wait: float, strike: float,
		damage: float, color: Color, fl := 0) -> int:
	var i := _new(CONE, at, delay, wait, strike, damage, color, fl)
	if i >= 0:
		dir[i] = d.normalized()
		rad[i] = half
		reach[i] = length
	return i


## Onda em anel: o raio vai de `r0` a `r1` durante o golpe; a abertura (`gapcenter`, `gap_half`) é segura.
func add_ring(at: Vector2, r0: float, r1: float, thickness: float, gapcenter: float, gap_half: float, delay: float,
		wait: float, strike: float, damage: float, color: Color, fl := 0) -> int:
	var i := _new(RING, at, delay, wait, strike, damage, color, fl)
	if i >= 0:
		ring0[i] = r0
		reach[i] = r1
		thick[i] = thickness
		gap_a[i] = gapcenter
		gap_h[i] = gap_half
	return i


## Bola que aparece parada (aviso) e depois voa a `v` por `life` s.
func add_bolt(at: Vector2, v: Vector2, radius: float, delay: float, wait: float, life: float, damage: float,
		color: Color, fl := 0) -> int:
	var i := _new(BOLT, at, delay, wait, life, damage, color, fl)
	if i >= 0:
		vel[i] = v
		rad[i] = radius
	return i


## Torna o perigo `i` uma cópia-isca (F_FAKE): sem dano nem efeito, tinta com alfa × `alpha` (Rule.fake_alpha).
func make_fake(i: int, alpha: float) -> void:
	if i < 0:
		return
	flags[i] = (flags[i] | F_FAKE) & ~(F_SHADOW | F_PULL | F_TRAIL | F_BLOCK)
	dmg[i] = 0.0
	onhit[i] = ON_NONE
	tag[i] = 0
	tint[i] = Color(tint[i], tint[i].a * alpha)


## Cópia-isca do perigo `i` (mesma forma, mesmo tempo e mesma skin), para o dono mudar a posição ou a direção.
func copy_fake(i: int, alpha: float) -> int:
	var z := _new(kind[i], pos[i], -t[i], tele[i], act[i], 0.0, tint[i], flags[i])
	if z < 0:
		return -1
	vel[z] = vel[i]
	dir[z] = dir[i]
	rad[z] = rad[i]
	reach[z] = reach[i]
	thick[z] = thick[i]
	spin[z] = spin[i]
	gap_a[z] = gap_a[i]
	gap_h[z] = gap_h[i]
	ring0[z] = ring0[i]
	skin[z] = skin[i]
	make_fake(z, alpha)
	return z


func active(i: int) -> bool:
	return t[i] >= tele[i] and t[i] < tele[i] + act[i]


## Quantos perigos existem agora (visíveis ou à espera).
func busy() -> int:
	return count


## Verdadeiro se a linha reta de `a` a `b` encosta num bloqueador inteiro (checks e cobertura).
func blocked(a: Vector2, b: Vector2) -> bool:
	return _first_block(a, (b - a).normalized(), a.distance_to(b)).x >= 0.0


## Primeiro bloqueador na linha: x = índice (−1 = nenhum), y = distância até a borda dele.
func _first_block(from: Vector2, d: Vector2, length: float) -> Vector2:
	var best := Vector2(-1.0, length)
	for b in blockers.size():
		var c := blockers[b]
		if c.z <= 0.0:
			continue
		var to := Vector2(c.x, c.y) - from
		var along := to.dot(d)
		if along < 0.0 or along > length + c.z:
			continue
		var off2 := to.length_squared() - along * along
		if off2 > c.z * c.z:
			continue
		var enter := along - sqrt(c.z * c.z - off2)
		if enter < best.y:
			best = Vector2(float(b), maxf(enter, 0.0))
	return best


func _physics_process(delta: float) -> void:
	if count == 0:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	var p := _player.global_position if _player != null else Vector2(FAR, FAR)
	var i := count - 1
	while i >= 0:
		var end := tele[i] + act[i]
		if echo > 0.0 and t[i] >= end and skin[i] >= SK_E4_0:
			t[i] += delta # eco: só o desenho continua
			if t[i] >= end + echo:
				_remove(i)
		else:
			_step(i, delta, p)
			if t[i] >= end:
				_finish(i)
				if echo <= 0.0 or skin[i] < SK_E4_0:
					_remove(i)
		i -= 1
	queue_redraw()


func _step(i: int, delta: float, p: Vector2) -> void:
	t[i] += delta
	if t[i] < 0.0:
		return
	var k: int = kind[i]
	var fl: int = flags[i]
	var warn := t[i] < tele[i]
	if warn and (fl & F_AIM) != 0 and (k == CONE or k == LINE) and t[i] < tele[i] - ring0[i]:
		var want := (p - pos[i]).angle() + gap_a[i] # desvio da mira (0 fora da Liga: só o anel usa gap_a)
		var cur := dir[i].angle()
		dir[i] = Vector2.from_angle(cur + clampf(angle_difference(cur, want), -AIM_TURN * delta, AIM_TURN * delta))
	elif spin[i] != 0.0 and (k == CONE or k == LINE) and not (warn and (fl & F_AIM) != 0):
		dir[i] = dir[i].rotated(spin[i] * delta)
	elif k == RING and spin[i] != 0.0 and not warn:
		gap_a[i] = wrapf(gap_a[i] + spin[i] * delta, -PI, PI) # a abertura do anel gira (`coil`)
	if not warn:
		if k == CIRCLE and (fl & F_HOME) != 0:
			# Zona que persegue (Furacão do Gyarados): segue o jogador a |vel| px/s depois do aviso.
			var chase := p - pos[i]
			if chase.length_squared() > 4.0:
				vel[i] = chase.normalized() * vel[i].length()
		pos[i] += vel[i] * delta
	if k == LINE:
		if (fl & F_BLOCK) != 0:
			var fb := _first_block(pos[i], dir[i], reach[i])
			cut[i] = fb.y
			cut_by[i] = int(fb.x)
		else:
			cut[i] = reach[i]
			cut_by[i] = -1
	elif k == BOLT and not warn:
		if (fl & F_HOME) != 0:
			var want_v := p - pos[i]
			var cur_a := vel[i].angle()
			vel[i] = Vector2.from_angle(cur_a + clampf(angle_difference(cur_a, want_v.angle()), -HOME_TURN * delta, HOME_TURN * delta)) * vel[i].length()
		elif spin[i] != 0.0:
			vel[i] = vel[i].rotated(spin[i] * delta)
		if (fl & F_TRAIL) != 0:
			tick[i] -= delta
			if tick[i] <= 0.0:
				tick[i] = TRAIL_EVERY
				var z := add_circle(pos[i], TRAIL_R, 0.0, 0.05, TRAIL_LIFE, dmg[i] * 0.5, tint[i], F_ZONE)
				if z >= 0:
					skin[z] = SK_EMBER_TRAIL
		var here := pos[i]
		if (fl & F_BLOCK) != 0 and _inside_block(here, rad[i]) >= 0:
			_absorb(_inside_block(here, rad[i]))
			t[i] = tele[i] + act[i]
			return
		if world_r > 0.0 and here.distance_squared_to(center) > world_r * world_r:
			t[i] = tele[i] + act[i]
			return
	if warn or _player == null or (fl & F_FAKE) != 0:
		return # a isca nunca fere
	var inside := _overlaps(i, p)
	if not inside:
		return
	if (fl & F_PULL) != 0:
		if k == LINE:
			if vel[i] != Vector2.ZERO:
				_player.global_position += vel[i].normalized() * thick[i] * delta # a onda arrasta no sentido em que anda
		else:
			var to := pos[i] - p
			if to.length_squared() > 1.0:
				_player.global_position += to.normalized() * thick[i] * delta
	if (fl & F_ZONE) != 0:
		tick[i] -= delta
		if tick[i] > 0.0:
			return
		tick[i] = ZONE_TICK
	elif hit[i] != 0:
		return
	hit[i] = 1
	if tag[i] != 0:
		hit_tag = tag[i]
	if dmg[i] > 0.0 and _player.has_method("hurt"):
		hits_taken += 1
		_player.call("hurt", dmg[i], src, cat, type_a, -1, true_k[i]) # golpes de líder e lendário: parte é dano real
	if onhit[i] != ON_NONE:
		_on_hit(i, p)
	if k == BOLT:
		t[i] = tele[i] + act[i]


## Efeito do acerto do perigo `i` no jogador (em `p`). Só estados que já existem no jogador (P3 do plano).
func _on_hit(i: int, p: Vector2) -> void:
	var s := onhit_s[i]
	match onhit[i]:
		ON_SLOW:
			_player.set("slow_t", maxf(float(_player.get("slow_t")), s))
		ON_CONFUSE:
			if _player.has_method("confuse"):
				_player.call("confuse", s)
		ON_FROST:
			frost_hits += 1
		ON_DROWSY:
			drowsy_s = maxf(drowsy_s, s)
		ON_GRAB:
			if grab_to != null and is_instance_valid(grab_to):
				var to := grab_to.global_position - p
				var dist := to.length()
				if dist > 1.0:
					_player.global_position = p + to / dist * minf(s, dist)


func _inside_block(at: Vector2, r: float) -> int:
	for b in blockers.size():
		var c := blockers[b]
		if c.z > 0.0:
			var lim := c.z + r
			if (Vector2(c.x, c.y) - at).length_squared() < lim * lim:
				return b
	return -1


func _absorb(b: int) -> void:
	if b < 0 or b >= blockers.size():
		return
	absorbed += 1
	blocker_hp[b] -= 1.0
	if blocker_hp[b] <= 0.0:
		var c := blockers[b]
		blockers[b] = Vector3(c.x, c.y, 0.0)
		blocker_broken.emit(b)


## Fim de um perigo: a linha que parou num bloqueador o desgasta uma vez.
func _finish(i: int) -> void:
	if kind[i] == LINE and cut_by[i] >= 0 and (flags[i] & F_BLOCK) != 0:
		_absorb(cut_by[i])
	elif kind[i] == RING and (flags[i] & F_BLOCK) != 0:
		for b in blockers.size():
			var c := blockers[b]
			if c.z > 0.0 and Vector2(c.x, c.y).distance_to(pos[i]) < reach[i]:
				_absorb(b)


func _overlaps(i: int, p: Vector2) -> bool:
	var at := pos[i]
	match kind[i]:
		LINE:
			var d := dir[i]
			var along := clampf((p - at).dot(d), 0.0, cut[i])
			var near := at + d * along
			var lim := rad[i] * 0.5 + PLAYER_R
			return near.distance_squared_to(p) < lim * lim
		CIRCLE, BOLT:
			var lim := rad[i] + PLAYER_R
			return at.distance_squared_to(p) < lim * lim
		CONE:
			var to := p - at
			var far := reach[i] + PLAYER_R
			if to.length_squared() > far * far:
				return false
			return absf(angle_difference(dir[i].angle(), to.angle())) < rad[i] + PLAYER_R / maxf(to.length(), PLAYER_R)
		RING:
			var u := clampf((t[i] - tele[i]) / maxf(act[i], 0.001), 0.0, 1.0)
			var r := lerpf(ring0[i], reach[i], u)
			var to := p - at
			var dist := to.length()
			if absf(dist - r) > thick[i] * 0.5 + PLAYER_R * 0.6:
				return false
			if absf(angle_difference(gap_a[i], to.angle())) <= gap_h[i]:
				return false
			if (flags[i] & F_BLOCK) != 0 and _first_block(at, to / maxf(dist, 0.001), dist).x >= 0.0:
				return false # o pilar entre o centro e o jogador o protege
			return true
	return false


func _remove(i: int) -> void:
	var last := count - 1
	if i != last:
		kind[i] = kind[last]
		flags[i] = flags[last]
		pos[i] = pos[last]
		vel[i] = vel[last]
		dir[i] = dir[last]
		rad[i] = rad[last]
		reach[i] = reach[last]
		thick[i] = thick[last]
		t[i] = t[last]
		tele[i] = tele[last]
		act[i] = act[last]
		dmg[i] = dmg[last]
		spin[i] = spin[last]
		gap_a[i] = gap_a[last]
		gap_h[i] = gap_h[last]
		ring0[i] = ring0[last]
		cut[i] = cut[last]
		cut_by[i] = cut_by[last]
		hit[i] = hit[last]
		tick[i] = tick[last]
		tint[i] = tint[last]
		skin[i] = skin[last]
		onhit[i] = onhit[last]
		onhit_s[i] = onhit_s[last]
		true_k[i] = true_k[last]
		tag[i] = tag[last]
	count = last


# --- Desenho (pixel art em shader: scripts/legend_hazard_art.gd e shaders/legend_hazard.gdshader) ---

## Um quad por perigo visível, todos no mesmo material; o shader refaz a forma de _overlaps em pixels de arte.
var art: LegendHazardArt


## Desenha uma vez ao entrar na árvore (sem perigos) para o shader compilar antes do primeiro ataque: a 1ª compilação
## custava ~0,27 s de quadro no meio do aviso.
func _enter_tree() -> void:
	queue_redraw()


func _draw() -> void:
	if art == null:
		art = LegendHazardArt.new()
		art.set_elite_stage(elite_stage)
		material = art.material
	art.draw(self)
