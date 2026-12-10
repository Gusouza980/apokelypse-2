extends Node

## Modo e espécie escolhidos no título. A run lê os multiplicadores daqui.
## O progresso daqui vai para o disco pelo SaveGame, que ouve `changed` (plano persistencia, T2).

## `reason`: "grant", "partner", "ticket", "iv" ou "pulls" (com `amount` = quantas tiradas).
signal changed(reason: String, amount: int)

var mode: String = "easy"
## Local do mapa regional de onde a run saiu (Regions; plano kanto, K1) e a ameaça dele (× vida e dano da horda,
## RunCast). "" e 1 = run avulsa (testes e ferramentas). "Jogar de novo" mantém os dois.
var site: String = ""
var threat: float = 1.0
var dex: int = 4
var owned: Array[int] = [4]
var tickets: int = 0
var tickets_ten: int = 0
## IV de cada Pokémon que o jogador tem (id -> PackedInt32Array, ordem de Ivs.KEYS). Sem entrada = neutro.
var ivs: Dictionary = {}
## Formas que o jogador já viu na Pokédex sem possuí-las (capturadas na run ou evoluídas de um companheiro).
var seen: Array[int] = []


func owns(id: int) -> bool:
	return owned.has(id)


## A Pokédex mostra a forma colorida: o jogador a tem ou já a viu.
func knows(id: int) -> bool:
	return owned.has(id) or seen.has(id)


## Registra `id` como vista (companheiro capturado ou evoluído na run). Devolve se era novidade.
func note_seen(id: int) -> bool:
	if knows(id):
		return false
	seen.append(id)
	changed.emit("seen", 1)
	return true


func add_ticket(ten: bool = false) -> void:
	if ten:
		tickets_ten += 1
	else:
		tickets += 1
	changed.emit("ticket", 1)


## O gacha já descontou os tickets: só avisa quantas tiradas foram (stats.pulls do web).
func note_pulls(count: int) -> void:
	changed.emit("pulls", count)


func iv_of(id: int) -> PackedInt32Array:
	return ivs.get(id, Ivs.neutral())


## Troca o IV do Pokémon (o jogador escolheu ficar com a cópia nova do gacha).
func set_iv(id: int, iv: PackedInt32Array) -> void:
	ivs[id] = iv
	changed.emit("iv", 1)


## Ganha o Pokémon `id` (o gacha passa o IV sorteado; sem IV vale neutro).
func grant(id: int, iv := PackedInt32Array()) -> bool:
	if owns(id):
		return false
	owned.append(id)
	if not iv.is_empty():
		ivs[id] = iv
	changed.emit("grant", 1)
	return true


func choose_partner(id: int) -> bool:
	if not owns(id):
		return false
	dex = id
	changed.emit("partner", 1)
	return true


func spd_mul() -> float:
	return 1.20 if mode == "easy" else 1.0


func atk_mul() -> float:
	return 1.15 if mode == "easy" else 1.0


func xp_mul() -> float:
	return 1.25 if mode == "easy" else 1.0


func enemy_spd_mul() -> float:
	return Balance.easy_speed_mul if mode == "easy" else 1.0


func boss_hp_mul() -> float:
	if mode == "easy":
		return 0.75
	if mode == "hard":
		return 1.45
	return 1.0


func boss_dmg_mul() -> float:
	if mode == "easy":
		return 0.80
	if mode == "hard":
		return 1.15
	return 1.0


func boss_spd_mul() -> float:
	if mode == "easy":
		return 0.88
	if mode == "hard":
		return 1.08
	return 1.0


func boss_cd_mul() -> float:
	if mode == "easy":
		return 1.20
	if mode == "hard":
		return 0.88
	return 1.0


## Vida do Mewtwo: 35 × 900 (o web) × dificuldade × ameaça do local (plano kanto, fatia K7: a Caverna Cerúlea, 1,35; 1 sem
## local). A ameaça também multiplica o toque e o tiro dele (RunDirector._threat).
func finale_hp() -> int:
	return int(35.0 * 900.0 * boss_hp_mul() * threat)
