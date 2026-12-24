class_name Sfx
extends RefCounted

## Efeitos de som do jogo (plano 2026-12-08-som, "sons de combate"; js/core/audio.js `sfx`). Ponto de disparo barato,
## estático, chamado em uma linha pelos sistemas: `Sfx.at(Sfx.HIT, pos)`, `Sfx.ui(Sfx.CONFIRM)`, `Sfx.shot(move, pos)`.
## O disparo só CONTA (pend[id] += 1) e anota o id numa lista de sujos: nada de nó, sinal, string ou alocação no laço
## quente. Quem toca é o AudioDirector, uma vez por quadro (`flush`): MIN_GAP por efeito (como o web), teto de vozes,
## roubo da voz mais antiga de prioridade menor, orçamento de disparos por quadro e agregação (10 mortes no mesmo quadro =
## 1–2 sons mais fortes, não 10). `at` só conta o que a câmera vê (`view`, atualizado pelo diretor; G.Camera.sees no web).
## Desligado (`on` = false) em headless e nos checks: as chamadas voltam na primeira linha.

enum { HIT, HURT, FAINT, BOSS_DOWN, BREAK, XP, COIN, HEAL, LEVELUP, EVOLVE, CHEST, SHINY, SHINY_GET, BALL, SHAKE, BOSS,
	LEGEND, RIFT, SURGE, QUAKE, LAND, PAUSE, BUY, SELECT, CONFIRM, CLICK, BACK, ERROR, HOVER, GAMEOVER, TEMPLE_BELL,
	TEMPLE_CREAK, WIND_GUST, FLOOD, COUNT }

## Arquivo (assets/audio/sfx/<nome>_<v>.wav) de cada efeito, na ordem do enum.
const NAMES: Array[String] = ["hit", "hurt", "faint", "boss_down", "break", "xp", "coin", "heal", "levelup", "evolve",
	"chest", "shiny", "shiny_get", "ball", "shake", "boss", "legend", "rift", "surge", "quake", "land", "pause", "buy",
	"select", "confirm", "click", "back", "error", "hover", "gameover", "temple_bell", "temple_creak", "wind_gust", "flood_roar"]
## Formas de som do golpe (7) e tipos (18): o golpe lançado vira o id SHOT_BASE + forma × 18 + tipo.
const KINDS: Array[String] = ["projectile", "melee", "beam", "nova", "aura", "buff", "orbit"]
const TYPES: Array[String] = ["normal", "fire", "water", "grass", "electric", "ice", "fighting", "poison", "ground",
	"flying", "psychic", "bug", "rock", "ghost", "dragon", "dark", "steel", "fairy"]
## kind do golpe → forma de som. As 12 primeiras são a tabela SND do web (player.js:379); o resto são kinds que o web
## mandava para o som padrão (projétil) e aqui ganham a forma mais parecida (desvio documentado no plano).
const SND := {
	"boomerang": "projectile", "chain": "beam", "mine": "nova", "meteor": "nova", "turret": "buff", "dash": "melee",
	"cone": "projectile", "pulse": "nova", "sweep": "beam", "gust": "projectile", "sting": "melee",
	"projectile": "projectile", "melee": "melee", "beam": "beam", "nova": "nova", "aura": "aura", "buff": "buff",
	"orbit": "orbit", "homing": "projectile", "bounce": "projectile", "jet": "beam", "charge": "melee", "spin": "melee",
	"shove": "melee", "stun": "nova", "quake": "nova", "vortex": "aura",
}
## Sem som (como o web: `if (m.kind !== 'trail')`).
const SILENT_KINDS: Array[String] = ["trail"]
const SHOT_BASE := 48 ## acima de COUNT, com folga para efeitos novos
const TOTAL := SHOT_BASE + 7 * 18
const VIEW_MARGIN := 48.0 ## px de mundo além da tela que ainda soam

static var on := false
static var view := Rect2(-1e9, -1e9, 2e9, 2e9)
static var pend := PackedInt32Array()
static var dirty := PackedInt32Array()
static var dirty_n := 0
## Contagem (estresse --sfx=1 e checks): disparos aceitos na fila e descartados por estarem fora da tela.
static var queued := 0
static var culled := 0
## Contagem por efeito para os checks de UI (plano 2026-12-10-correcoes-pos-release, item 7): com `record` ligado, `ui` conta
## mesmo com o som desligado (headless). Desligado no jogo: custa só o teste do bool.
static var record := false
static var counts := PackedInt32Array()
## Quadro do último `ui`: o som automático dos botões (AudioDirector) só toca se a tela não tocou o dela naquele quadro.
static var ui_frame := -1


static func reset() -> void:
	pend.resize(TOTAL)
	pend.fill(0)
	dirty.resize(TOTAL)
	dirty_n = 0
	queued = 0
	culled = 0


## Efeito com posição no mundo: só conta se a câmera vê.
static func at(id: int, p: Vector2) -> void:
	if not on:
		return
	if not view.has_point(p):
		culled += 1
		return
	_push(id)


## Efeito sem posição (UI, jogador, fanfarras).
static func ui(id: int) -> void:
	ui_frame = Engine.get_process_frames()
	if record:
		if counts.size() != TOTAL:
			counts.resize(TOTAL)
		counts[id] += 1
	if on:
		_push(id)


## Golpe lançado (jogador e aliados): forma × tipo do golpe. Uma chamada por lançamento, não por projétil.
static func shot(move: Dictionary, p: Vector2) -> void:
	if not on or not view.has_point(p):
		return
	var id := shot_id(str(move.get("kind", "")), str(move.get("type", "")))
	if id >= 0:
		_push(id)


## Id do som de um golpe (−1 = sem som: trail ou forma desconhecida).
static func shot_id(kind: String, type: String) -> int:
	if SILENT_KINDS.has(kind) or not SND.has(kind):
		return -1
	var k := KINDS.find(str(SND[kind]))
	var t := maxi(TYPES.find(type), 0)
	return SHOT_BASE + k * TYPES.size() + t


static func _push(id: int) -> void:
	if pend.size() != TOTAL:
		reset()
	queued += 1
	if pend[id] == 0:
		dirty[dirty_n] = id
		dirty_n += 1
	pend[id] += 1
