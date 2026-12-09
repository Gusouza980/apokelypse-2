extends Node2D

## Clone de fumaça da arena de Veneno (Ginásio de Fuchsia; plano docs/plans/2026-12-09-kanto.md, fatia K5d). Peça única
## (no máximo 4 por arena: nó permitido, CLAUDE.md 1.1), criada uma vez pela mecânica (scripts/arena_poison.gd), que a
## move, copia nela o quadro do Pokémon do líder e a liga/desliga. Enquanto ativa fica registrada no Combat como alvo comum
## (a mira automática e os golpes a acertam, como a um inimigo); qualquer golpe a desfaz (`hurt` avisa a mecânica). Sem
## barra de vida e sem toque: só os leques repetidos (GymMon.mimic) ferem.

var radius := 20.0
var hp := 1.0
var max_hp := 1.0
var speed := 0.0
var slow := 0.0
var slot := -1
var mech: Node
var sprite: Sprite2D


func _init() -> void:
	sprite = Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)


## Chamado pelo Combat em todo golpe que acerta o clone.
func hurt(_amount: float, _nome: String) -> void:
	if mech != null and visible and hp > 0.0:
		hp = 0.0
		mech.call("pop_clone", slot, true)
