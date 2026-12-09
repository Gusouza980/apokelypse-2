extends Node

## Autoload `Rng`: aleatoriedade de gameplay com seed (CLAUDE.md, seção 3).
## Um stream por sistema, todos derivados da seed da run. Assim, sortear loot não muda a
## sequência do spawn, e a mesma seed com os mesmos inputs reproduz a run.
## Os streams são objetos fixos: begin_run() só ressemeia, então quem guardar a referência
## (ex.: `var _rng := Rng.spawn` no _ready) continua válido entre runs.

## Seed fixa para testes e para a cena de estresse. 0 = sortear uma seed nova por run.
var fixed_seed := 0
var run_seed := 0

var spawn := RandomNumberGenerator.new()
var horde := RandomNumberGenerator.new()
var loot := RandomNumberGenerator.new()
## Sorteio das cartas de nível (level_offer.gd).
var offer := RandomNumberGenerator.new()
## Tiragem do gacha no acampamento (gacha_roll.gd).
var gacha := RandomNumberGenerator.new()
## Tremor de mira e rajadas dos golpes do jogador (shot_system.gd).
var combat := RandomNumberGenerator.new()
## Fenda: chance de abrir, lugar e lendário (rift_system.gd; plano golpes-psiquico-veneno, T0).
var rift := RandomNumberGenerator.new()
## Companheiros: atordoamento, captura e sorteio de vínculo e traits (ally_roll.gd; plano companheiros-captura).
var ally := RandomNumberGenerator.new()
## Brilhante selvagem: a chance de cada inimigo que nasce (shiny_wild.gd; plano shinies, S3).
var shiny := RandomNumberGenerator.new()
## Itens ativos que caem de legendário e chefe (active_items.gd; plano 2026-12-08-itens): stream próprio, não muda o loot.
var items := RandomNumberGenerator.new()
## Megapedras que caem dos abates (mega_run.gd; plano 2026-12-08-megaevolucao): stream próprio, não muda o loot.
var mega := RandomNumberGenerator.new()
## Sorteio do clima (weather_run.gd; plano 2026-12-08-clima): stream próprio, não muda o loot.
var weather := RandomNumberGenerator.new()
## Elites: calendário, espécie, afixos, ponto de chegada e espólio (elite_run.gd; plano 2026-12-08-elites): stream próprio.
var elite := RandomNumberGenerator.new()
## Raridade das cartas de nível (card_rarity.gd; plano raridade-das-cartas): stream próprio, não muda quais cartas saem.
var rarity := RandomNumberGenerator.new()
## Captura de lendários: chance, balanços da falha e IV (legend_capture.gd; plano 2026-12-09-captura-de-lendarios).
var legend := RandomNumberGenerator.new()
## Vitaminas ao pular a carta de nível (vitamins.gd; plano 2026-12-09-naturezas-e-vitaminas): stream próprio, não muda as cartas.
var vitamin := RandomNumberGenerator.new()
## Traits (Emblemas) do gacha (traits.gd; plano 2026-12-09-traits): stream próprio, não muda as espécies, bolas nem IVs.
var traits := RandomNumberGenerator.new()
## Traits das capturas de companheiro e de lendário (traits.gd roll_capture; plano 2026-12-09-traits-captura): stream
## próprio, não muda o gacha (Rng.traits) nem a captura (Rng.ally, Rng.legend).
var trait_catch := RandomNumberGenerator.new()


func _ready() -> void:
	begin_run()


## Chamado no início de cada run (RunDirector._ready).
func begin_run(seed_value: int = 0) -> void:
	if seed_value == 0:
		seed_value = fixed_seed
	if seed_value == 0:
		var fresh := RandomNumberGenerator.new()
		fresh.randomize()
		seed_value = int(fresh.randi()) + 1
	run_seed = seed_value
	_reseed(spawn, "spawn")
	_reseed(horde, "horde")
	_reseed(loot, "loot")
	_reseed(offer, "offer")
	_reseed(gacha, "gacha")
	_reseed(combat, "combat")
	_reseed(rift, "rift")
	_reseed(ally, "ally")
	_reseed(shiny, "shiny")
	_reseed(rarity, "rarity")
	_reseed(items, "items")
	_reseed(mega, "mega")
	_reseed(weather, "weather")
	_reseed(elite, "elite")
	_reseed(legend, "legend")
	_reseed(vitamin, "vitamin")
	_reseed(traits, "traits")
	_reseed(trait_catch, "trait_catch")


func _reseed(rng: RandomNumberGenerator, stream_name: String) -> void:
	# hash() de String é estável entre execuções; o xor separa os streams da mesma run.
	# Atribuir `seed` já reinicia o estado interno do gerador.
	rng.seed = run_seed ^ stream_name.hash()
