class_name HazardCasts
extends RefCounted

## Ataques compostos em LegendHazards, comuns aos lendários (LegendBrain) e à Liga (GymMon com `kit`). Plano
## docs/plans/2026-12-12-elite-quatro-ataques.md, fatia E0, §3.4. Tudo estático: o dono guarda um `CastCtx`
## pré-alocado (perigos, RNG, centro e raio da arena, cor, corpo, jogador, movimento) e uma `Timeline` tipada para os
## passos com tempo. Os casts extraídos do LegendBrain mantêm a MESMA ordem de chamadas ao RNG e as mesmas contas, para
## as lutas dos lendários não mudarem (conferido por seed fixa antes e depois da extração).
## Nada aqui aloca por perigo: só laços curtos que chamam add_* do pool fixo.

## Operações da linha do tempo. As genéricas (STRIKE, MARK, MARK_STORM) rodam em `do_event`; as demais são do dono.
enum { OP_NONE, OP_STRIKE, OP_MARK, OP_MARK_STORM, OP_DASH, OP_TWINS, OP_SUB, OP_OWN }


## Linha do tempo pré-alocada: tempo, operação, 2 inteiros e 3 reais por passo. Os tempos ficam em 64 bits para
## comparar com o relógio do dono exatamente como o `Array[Dictionary]` antigo.
class Timeline:
	const CAP := 64
	var at := PackedFloat64Array()
	var op := PackedInt32Array()
	var i0 := PackedInt32Array()
	var i1 := PackedInt32Array()
	var a := PackedFloat64Array()
	var b := PackedFloat64Array()
	var c := PackedFloat64Array()
	var src := PackedInt32Array() ## quem gravou (o dono põe em `src_now` antes do cast; o GymMon guarda o golpe)
	var src_now := -1
	var n := 0 ## passos gravados (inclusive os já feitos)
	var left := 0 ## passos ainda por fazer

	func _init() -> void:
		at.resize(CAP)
		op.resize(CAP)
		i0.resize(CAP)
		i1.resize(CAP)
		a.resize(CAP)
		b.resize(CAP)
		c.resize(CAP)
		src.resize(CAP)

	func clear() -> void:
		n = 0
		left = 0

	func empty() -> bool:
		return left == 0

	## Grava um passo. Sem espaço, compacta os já feitos (mantendo a ordem) antes de desistir.
	func add(t: float, o: int, x0 := 0, x1 := 0, fa := 0.0, fb := 0.0, fc := 0.0) -> void:
		if n >= CAP:
			_compact()
			if n >= CAP:
				push_warning("HazardCasts.Timeline cheia")
				return
		at[n] = t
		op[n] = o
		i0[n] = x0
		i1[n] = x1
		a[n] = fa
		b[n] = fb
		c[n] = fc
		src[n] = src_now
		n += 1
		left += 1

	## Marca o passo `k` como feito.
	func done(k: int) -> void:
		op[k] = OP_NONE
		left -= 1
		if left == 0:
			n = 0

	func _compact() -> void:
		var w := 0
		for r in n:
			if op[r] == OP_NONE:
				continue
			at[w] = at[r]
			op[w] = op[r]
			i0[w] = i0[r]
			i1[w] = i1[r]
			a[w] = a[r]
			b[w] = b[r]
			c[w] = c[r]
			src[w] = src[r]
			w += 1
		n = w


## Contexto de lançamento, pré-alocado pelo dono e atualizado antes de cada cast.
class CastCtx:
	var hazards: LegendHazards
	var rng: RandomNumberGenerator
	var center := Vector2.ZERO
	var arena_r := 352.0
	var tint := Color.WHITE
	var body: Node2D
	var player: Node2D
	var motion := Vector2.ZERO ## velocidade estimada do jogador (antecipação)
	var lead := 0.0 ## s de antecipação
	var tk := 1.0 ## aviso base do ataque em curso (os passos com tempo usam)
	var safe := 0 ## setor seguro do último `sectors_close`
	var mark_offset := 0.0 ## distância dos flancos da marca de tempestade
	var t0 := 0.0 ## relógio do dono no lançamento: os passos dos casts somam isto (marcas dentro de um combo, fatia E2)
	var tl := Timeline.new()


static func _skin(c: CastCtx, i: int, sk: int) -> void:
	if i >= 0:
		c.hazards.skin[i] = sk


## O corpo fica parado (`hold_t`) por pelo menos `secs`.
static func hold(c: CastCtx, secs: float) -> void:
	c.body.set("hold_t", maxf(float(c.body.get("hold_t")), secs))


# --- Extraídos do LegendBrain ---

## Cone que trava a mira `lock` s antes do golpe e depois gira `spin` rad/s (sentido sorteado). Nevasca do Articuno.
static func rot_cone(c: CastCtx, o: Vector2, d: Vector2, half: float, length: float, spin: float, lock: float, wait: float,
		act: float, dmg: float, sk: int) -> int:
	var swing := spin * (1.0 if c.rng.randf() < 0.5 else -1.0)
	var i := c.hazards.add_cone(o, d, half, length, 0.0, wait, act, dmg, c.tint, LegendHazards.F_AIM)
	if i >= 0:
		c.hazards.skin[i] = sk
		c.hazards.spin[i] = swing
		c.hazards.ring0[i] = lock
	return i


## `waves` ondas radiais de `per` bolas; a abertura entre as bolas gira `turn` rad por onda. Estilhaços do Articuno.
static func radial_waves(c: CastCtx, o: Vector2, waves: int, per: int, turn: float, speed: float, r: float, beat: float,
		wait: float, life: float, dmg: float, sk: int, fl := LegendHazards.F_BLOCK) -> void:
	var off := c.rng.randf() * TAU
	for w in waves:
		for n in per:
			var ang := off + float(w) * turn + TAU * float(n) / float(per)
			_skin(c, c.hazards.add_bolt(o, Vector2.from_angle(ang) * speed, r, beat * float(w), wait, life, dmg, c.tint, fl), sk)


## `count` zonas que nascem a `ring_r` do centro e andam de lado (`turn` rad da direção do centro) puxando com `pull`.
static func drift_zones(c: CastCtx, count: int, ring_r: float, r: float, speed: float, turn: float, pull: float, wait: float,
		life: float, dmg: float, sk: int) -> void:
	var base := c.rng.randf() * TAU
	for n in count:
		var ang := base + TAU * float(n) / float(count)
		var at := c.center + Vector2.from_angle(ang) * ring_r
		var i := c.hazards.add_circle(at, r, 0.0, wait, life, dmg, c.tint, LegendHazards.F_ZONE | LegendHazards.F_PULL)
		if i >= 0:
			c.hazards.skin[i] = sk
			c.hazards.vel[i] = (c.center - at).normalized().rotated(turn) * speed
			c.hazards.thick[i] = pull


## Quatro setores de 90° em volta do centro; um é seguro (`c.safe`). Com `close`, o anel fecha em seguida com a abertura
## no setor seguro. `sectors` false: só o anel (Olhar Malicioso).
static func sectors_close(c: CastCtx, wait: float, dmg: float, close: bool, sk_sector: int, sk_ring: int, sectors := true) -> void:
	c.safe = c.rng.randi() % 4
	if sectors:
		for s in 4:
			if s == c.safe:
				continue
			var mid := -PI + (PI / 2.0) * (float(s) + 0.5)
			_skin(c, c.hazards.add_cone(c.center, Vector2.from_angle(mid), PI / 4.0 + 0.02, c.arena_r + 30.0, 0.0, wait, 0.4, dmg, c.tint), sk_sector)
	if close:
		var gap_mid := -PI + (PI / 2.0) * (float(c.safe) + 0.5)
		_skin(c, c.hazards.add_ring(c.center, c.arena_r + 20.0, 36.0, 26.0, gap_mid, 0.38, wait + 0.5, wait, 1.7, dmg * 0.9, c.tint), sk_ring)


## `count` raios no jogador, um a cada `every` s (evento STRIKE: círculo `r` com aviso tk × 0,85). Trovão do Zapdos.
static func strikes(c: CastCtx, count: int, every: float, r: float, wait: float, dmg: float, sk: int) -> void:
	hold(c, every * float(count) + wait)
	for n in count:
		c.tl.add(c.t0 + every * float(n), OP_STRIKE, sk, 0, dmg, r)


## Salvas intercaladas de bolas mirando `base` (rad). Bola Sombria do Mewtwo.
static func volley(c: CastCtx, o: Vector2, base: float, volleys: int, count: int, step: float, speed: float, r: float,
		reach: float, beat: float, wait: float, dmg: float, sk: int) -> void:
	for j in volleys:
		var n := count - j % 2
		for i in n:
			var ray := Vector2.from_angle(base + step * (i - (n - 1) * 0.5))
			var z := c.hazards.add_bolt(o + ray * 34.0, ray * speed, r, j * beat, wait, reach / speed, dmg, c.tint)
			_skin(c, z, sk)
	hold(c, wait + (volleys - 1) * beat)


## `count` marcas no jogador, uma a cada `beat` s; as ímpares antecipam o movimento (× `anticip`). Psíquico do Mewtwo.
static func marks(c: CastCtx, count: int, beat: float, r: float, anticip: float, wait: float, dmg: float, storm: bool, sk: int) -> void:
	hold(c, (count - 1) * beat + wait)
	for n in count:
		c.tl.add(c.t0 + beat * n, OP_MARK_STORM if storm else OP_MARK, n, sk, dmg, r, anticip)


## `count` linhas: a primeira sai do corpo, as outras dos flancos do jogador, uma a cada `beat` s. Clones do Mewtwo.
## `from_body` false (Desfile Fantasma da Agatha): a primeira também sai de um clone a `offset` do jogador.
static func edge_lines(c: CastCtx, p: Vector2, count: int, offset: float, reach: float, width: float, beat: float, wait: float,
		dmg: float, sk: int, from_body := true) -> void:
	var axis := (p - c.body.global_position).angle()
	var sign_y := 1 if c.rng.randi() % 2 else -1
	for n in count:
		var d := Vector2.from_angle(axis + sign_y * n * PI / float(count))
		var at := c.body.global_position if n == 0 and from_body else p - d * offset
		_skin(c, c.hazards.add_line(at, d, reach, width, n * beat, wait, 0.24, dmg, c.tint), sk)
	hold(c, wait + (count - 1) * beat)


## `count` fendas saindo de `from`, uma a cada `beat` s. Fissura do Moltres (só as linhas).
static func fissures(c: CastCtx, from: Vector2, count: int, reach: float, width: float, beat: float, wait: float, act: float,
		dmg: float, sk: int) -> void:
	var off := c.rng.randf() * TAU
	for n in count:
		_skin(c, c.hazards.add_line(from, Vector2.from_angle(off + TAU * float(n) / float(count)), reach, width, beat * float(n), wait, act, dmg, c.tint), sk)


## Passo genérico `k` da linha do tempo, com a operação `op` (lida antes de `Timeline.done`). false: a operação é do
## dono. Os argumentos são lidos antes de qualquer `add`, que pode reaproveitar a posição `k`.
static func do_event(c: CastCtx, k: int, op: int) -> bool:
	var tl := c.tl
	match op:
		OP_STRIKE:
			var at := c.player.global_position
			var sk := tl.i0[k]
			_skin(c, c.hazards.add_circle(at, tl.b[k], 0.0, c.tk * 0.85, 0.3, tl.a[k], c.tint), sk)
			return true
		OP_MARK, OP_MARK_STORM:
			# A previsão trava assim que a marca aparece. Mudar de direção é uma defesa.
			var storm := op == OP_MARK_STORM
			var n := tl.i0[k]
			var sk := tl.i1[k]
			var dmg := tl.a[k]
			var radius := tl.b[k]
			var at := c.player.global_position
			if n % 2 == 1:
				at += c.motion * c.lead * tl.c[k]
			_skin(c, c.hazards.add_circle(at, radius, 0.0, c.tk, 0.22, dmg, c.tint), sk)
			if storm and n % 3 == 0:
				var side := c.motion.normalized().orthogonal() if c.motion.length_squared() > 1.0 else Vector2.RIGHT
				_skin(c, c.hazards.add_circle(at + side * c.mark_offset * -1, radius, 0.0, c.tk, 0.22, dmg, c.tint), sk)
				_skin(c, c.hazards.add_circle(at + side * c.mark_offset * 1, radius, 0.0, c.tk, 0.22, dmg, c.tint), sk)
			return true
	return false


# --- Novos (Liga), só com as primitivas existentes ---

## Feixe que trava a mira `lock` s antes e, no golpe, varre `spin` rad/s (sinal de `spin` = sentido).
static func beam_sweep(c: CastCtx, from: Vector2, d: Vector2, reach: float, width: float, spin: float, lock: float, wait: float,
		act: float, dmg: float, sk: int) -> int:
	var i := c.hazards.add_line(from, d, reach, width, 0.0, wait, act, dmg, c.tint, LegendHazards.F_AIM)
	if i >= 0:
		c.hazards.skin[i] = sk
		c.hazards.ring0[i] = lock
		c.hazards.spin[i] = spin
	return i


## Parede perpendicular a `d` (2 × raio da arena) que nasce atrás do centro e anda `speed` px/s; o vão de `gap` px fica a
## pelo menos `gap_min` px do ponto do jogador projetado na parede. São duas linhas (antes e depois do vão). `side`: de que
## lado do jogador fica o vão (+1/−1; 0 = sorteado); se não couber, vai para o outro. `push` > 0: a onda arrasta o
## jogador no sentido em que anda (F_PULL numa linha empurra ao longo de `vel`). Devolve o lado usado.
static func wave_wall(c: CastCtx, d: Vector2, width: float, speed: float, gap: float, gap_min: float, delay: float, wait: float,
		dmg: float, sk: int, side := 0, push := 0.0) -> int:
	var fwd := d.normalized()
	var ortho := fwd.orthogonal()
	var big := c.arena_r
	var sp := (c.player.global_position - c.center).dot(ortho)
	var half := gap * 0.5
	var lo := -big + half
	var hi := big - half
	var want := gap_min + half
	var sgn := side if side != 0 else (1 if c.rng.randf() < 0.5 else -1)
	var g := sp + want * float(sgn)
	if g < lo or g > hi:
		sgn = -sgn # o outro lado
		g = sp + want * float(sgn)
	g = clampf(g, lo, hi)
	var back := c.center - fwd * big
	var life := 2.0 * big / maxf(speed, 1.0)
	var a0 := -big
	var a1 := g - half
	var b0 := g + half
	var b1 := big
	for seg in 2:
		var s0 := a0 if seg == 0 else b0
		var s1 := a1 if seg == 0 else b1
		if s1 - s0 < 1.0:
			continue
		var i := c.hazards.add_line(back + ortho * s0, ortho, s1 - s0, width, delay, wait, life, dmg, c.tint)
		if i >= 0:
			c.hazards.skin[i] = sk
			c.hazards.vel[i] = fwd * speed
			if push > 0.0:
				c.hazards.flags[i] |= LegendHazards.F_PULL
				c.hazards.thick[i] = push
	return sgn


## Onda Mental (Mewtwo; Psíquico do Slowbro): `count` anéis de `from` até `reach` px a `speed` px/s, com a abertura
## (`gap_half` rad) a `offset` rad do eixo do jogador, num lado sorteado; com 2, o segundo sai `interval` s depois com a
## abertura do outro lado. Mesma ordem de chamadas ao RNG do LegendBrain antigo.
static func mind_wave(c: CastCtx, o: Vector2, reach: float, width: float, gap_half: float, offset: float, speed: float,
		interval: float, count: int, wait: float, dmg: float, sk: int) -> void:
	var axis := (c.player.global_position - o).angle()
	var off := offset * (-1 if c.rng.randi() % 2 else 1)
	var life := reach / speed
	for n in count:
		var delay := interval * n if count > 1 else 0.0
		var gap := axis + off * (1 - 2 * n)
		_skin(c, c.hazards.add_ring(o, 20, reach, width, gap, gap_half, delay, wait, life, dmg, c.tint), sk)
	hold(c, wait + life)


## Cela: anel de raio constante `reach` com abertura, zona que fere por tique durante `act`.
static func cage(c: CastCtx, at: Vector2, reach: float, thick: float, gap_mid: float, gap_half: float, wait: float, act: float,
		dmg: float, sk: int) -> int:
	var i := c.hazards.add_ring(at, reach, reach, thick, gap_mid, gap_half, 0.0, wait, act, dmg, c.tint, LegendHazards.F_ZONE)
	_skin(c, i, sk)
	return i


## Anel que vai de `r0` a `r1` em `act` s com a abertura girando `gap_spin` rad/s (zona por tique).
static func coil(c: CastCtx, at: Vector2, r0: float, r1: float, thick: float, gap_mid: float, gap_half: float, gap_spin: float,
		wait: float, act: float, dmg: float, sk: int) -> int:
	var i := c.hazards.add_ring(at, r0, r1, thick, gap_mid, gap_half, 0.0, wait, act, dmg, c.tint, LegendHazards.F_ZONE)
	if i >= 0:
		c.hazards.skin[i] = sk
		c.hazards.spin[i] = gap_spin
	return i


## Duas linhas de `reach` px cruzadas em `p`, a ±45° do ângulo `ang`.
static func cross(c: CastCtx, p: Vector2, ang: float, reach: float, width: float, wait: float, act: float, dmg: float, sk: int) -> void:
	for s in 2:
		var d := Vector2.from_angle(ang + (PI * 0.25 if s == 0 else -PI * 0.25))
		_skin(c, c.hazards.add_line(p - d * reach * 0.5, d, reach, width, 0.0, wait, act, dmg, c.tint), sk)


## Arena que encolhe (Olhar Malicioso da Agatha): uma faixa de anel em volta do centro, da borda (`c.arena_r` + 30) até
## o raio `r_in`, fecha em `close` s depois do aviso e fica `hold` s parada; fere por tique (zona) quem fica fora de
## `r_in`. São dois anéis sem abertura (meio-ângulo da abertura −1: nenhum rumo cai nela): o que fecha e, emendado nele,
## o que fica. Devolve o índice do que fica.
static func shrink(c: CastCtx, r_in: float, close: float, hold_s: float, wait: float, dmg: float, sk: int) -> int:
	var outer := c.arena_r + 30.0
	var band := maxf(outer - r_in, 8.0)
	var i := c.hazards.add_ring(c.center, outer + band * 0.5, r_in + band * 0.5, band, 0.0, -1.0, 0.0, wait, close, dmg, c.tint, LegendHazards.F_ZONE)
	_skin(c, i, sk)
	var j := c.hazards.add_ring(c.center, r_in + band * 0.5, r_in + band * 0.5, band, 0.0, -1.0, wait + close, 0.0, hold_s, dmg, c.tint, LegendHazards.F_ZONE)
	_skin(c, j, sk)
	return j


## Explosão com elemento (0 fogo, 1 gelo, 2 trovão): círculo `r` em `p`. O efeito do elemento (poça, lentidão, raios
## extras) fica com quem chama (GymMon), que conhece o golpe. Devolve o índice do círculo.
static func elemental(c: CastCtx, p: Vector2, r: float, wait: float, act: float, dmg: float, sk: int) -> int:
	var i := c.hazards.add_circle(p, r, 0.0, wait, act, dmg, c.tint)
	_skin(c, i, sk)
	return i


## `count` bolas em volta de `o` (raio `orbit`) que saem para fora a `speed` px/s girando `spin` rad/s (espiral).
static func orbit_launch(c: CastCtx, o: Vector2, count: int, orbit: float, speed: float, spin: float, r: float, wait: float,
		life: float, dmg: float, sk: int) -> void:
	var off := c.rng.randf() * TAU
	for n in count:
		var ray := Vector2.from_angle(off + TAU * float(n) / float(count))
		var i := c.hazards.add_bolt(o + ray * orbit, ray * speed, r, 0.0, wait, life, dmg, c.tint)
		if i >= 0:
			c.hazards.skin[i] = sk
			c.hazards.spin[i] = spin


## `count` bolas que nascem na borda da arena e vão para o jogador, uma a cada `stagger` s.
static func edge_converge(c: CastCtx, count: int, stagger: float, speed: float, r: float, wait: float, dmg: float, sk: int) -> void:
	var p := c.player.global_position
	var edge := c.arena_r
	for n in count:
		var at := c.center + Vector2.from_angle(c.rng.randf() * TAU) * edge
		var to := p - at
		var life := to.length() / maxf(speed, 1.0) * 1.25
		_skin(c, c.hazards.add_bolt(at, to.normalized() * speed, r, stagger * float(n), wait, life, dmg, c.tint), sk)


## Linha de borda a borda da arena (corda do círculo de raio `c.arena_r`) que passa por `q` no rumo `d` (Velocidade
## Extrema do Dragonite: cada travessia do corpo). Devolve o índice da linha (−1 sem espaço).
static func chord(c: CastCtx, q: Vector2, d: Vector2, width: float, delay: float, wait: float, act: float, dmg: float,
		sk: int) -> int:
	var w := q - c.center
	var b := w.dot(d)
	var root := sqrt(maxf(0.0, b * b - w.length_squared() + c.arena_r * c.arena_r))
	var back := b + root # de `q` até a borda, para trás
	var fwd := root - b # e para a frente
	var i := c.hazards.add_line(q - d * back, d, maxf(back + fwd, 1.0), width, delay, wait, act, dmg, c.tint)
	_skin(c, i, sk)
	return i
