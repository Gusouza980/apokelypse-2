class_name MoveText
extends RefCounted

## Nomes em português para a UI dos golpes (plano hud-subida-de-nivel). Mesmas chaves das tabelas do
## web: js/core/util.js TYPE_NAME, js/data/moves.js KIND_NAME e COUNT_LABEL, js/systems/stats.js NAME.

const TYPE_NAME := {
	"normal": "Normal", "fire": "Fogo", "water": "Água", "grass": "Planta", "electric": "Elétrico",
	"ice": "Gelo", "fighting": "Lutador", "poison": "Veneno", "ground": "Terra", "flying": "Voador",
	"psychic": "Psíquico", "bug": "Inseto", "rock": "Pedra", "ghost": "Fantasma", "dragon": "Dragão",
	"dark": "Sombrio", "steel": "Aço", "fairy": "Fada",
}
const KIND_NAME := {
	"projectile": "Projétil", "melee": "Corpo a corpo", "beam": "Raio", "orbit": "Orbes",
	"nova": "Rajada radial", "aura": "Aura", "buff": "Potencializador", "boomerang": "Bumerangue",
	"chain": "Corrente", "mine": "Minas", "meteor": "Meteoros", "turret": "Torreta", "dash": "Investida",
	"trail": "Rastro", "cone": "Leque", "jet": "Jato", "homing": "Teleguiado", "bounce": "Ricochete",
	"sweep": "Laser giratório", "charge": "Carga", "spin": "Giro", "quake": "Terremoto",
	"vortex": "Redemoinho", "shove": "Empurrão", "stun": "Atordoar", "pulse": "Onda", "gust": "Vento",
	"sting": "Ferrão duplo",
}
const COUNT_LABEL := {
	"projectile": "Projéteis", "nova": "Projéteis", "cone": "Disparos", "homing": "Projéteis",
	"bounce": "Projéteis", "boomerang": "Bumerangues", "orbit": "Orbes", "mine": "Minas",
	"meteor": "Meteoros", "turret": "Ao mesmo tempo", "chain": "Saltos", "spin": "Voltas", "quake": "Ondas",
}
const CAT_NAME := {"physical": "Físico", "special": "Especial"}


static func type_name(type_id: String) -> String:
	return str(TYPE_NAME.get(type_id, type_id))


static func kind_name(kind: String) -> String:
	return str(KIND_NAME.get(kind, kind))
