extends Node

## Modo e espécie escolhidos no título. A run lê os multiplicadores daqui.
## O progresso daqui vai para o disco pelo SaveGame, que ouve `changed` (plano persistencia, T2).

## `reason`: "grant", "partner", "ticket", "iv" ou "pulls" (com `amount` = quantas tiradas).
signal changed(reason: String, amount: int)

## Dificuldade ("easy", "normal", "hard"). Trocar o modo troca o bloco de data/difficulty.json em `diff`.
var mode: String = "easy":
	set(v):
		mode = v
		diff = Difficulty.of(v)
## Tudo que a dificuldade muda (plano docs/plans/2026-12-10-dificuldades.md). As funções abaixo leem daqui.
var diff: Difficulty = Difficulty.of("easy")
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


## Só a forma inicial da linha pode ser parceiro (web menu.js/db.js); a evoluída fica como registro na Pokédex.
func choose_partner(id: int) -> bool:
	if not owns(id) or ShinyCollection.root_of(id) != id:
		return false
	dex = id
	changed.emit("partner", 1)
	return true


func spd_mul() -> float:
	return diff.player_spd


func atk_mul() -> float:
	return diff.player_atk


func xp_mul() -> float:
	return diff.player_xp


func enemy_spd_mul() -> float:
	return diff.wild_spd


func boss_hp_mul() -> float:
	return diff.boss_hp


func boss_dmg_mul() -> float:
	return diff.boss_dmg


func boss_spd_mul() -> float:
	return diff.boss_spd


func boss_cd_mul() -> float:
	return diff.boss_cd


## Vida do Mewtwo: 35 × 900 (o web) × dificuldade × ameaça do local (plano kanto, fatia K7: a Caverna Cerúlea, 1,35; 1 sem
## local). A ameaça também multiplica o toque e o tiro dele (RunDirector._threat).
func finale_hp() -> int:
	return int(35.0 * 900.0 * boss_hp_mul() * threat)
