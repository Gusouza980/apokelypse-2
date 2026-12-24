# Plano: seis Pokémon do SpriteCollab

- Pedido (dono): "Trazer os seis", depois da comparação do SpriteCollab de 2026-12-12 com o de 2026-12-23.
- Resultado: Jellicent (593), Carkol (838), Sirfetch'd (865), Copperajah (879), Toedscool (948) e Pecharunt (1025) jogáveis; o jogo vai de 969 para 975 espécies.
- Fora de escopo: Gigantamax; animações extras de Druddigon e Meowscarada (o jogo não as usa); arena ou captura do Pecharunt.

## Fonte dos números

`tools/import_collab.py mons`, com as fórmulas do web (`tools/fetch_pokedex.py`, `fetch_evo.py`, `hover_flags.py`) sobre a PokeAPI. Conferidas
contra 83, 91, 837, 878 e 1024: atributos e habilidade iguais aos do jogo.

- **Desvio do web:** ele exige também a folha Attack, que só o Carkol tem. Nos outros, Shoot (e Charge, menos no Pecharunt) usa a folha Idle.
- **Evolução:** Rolycoly → Carkol, Farfetch'd → Sirfetch'd e Cufant → Copperajah, no nível 20. O multiplicador por linha do
  web (`playMul`) não foi portado, então as formas iniciais não mudam de força.
- **Obtenção:** Jellicent e Toedscool entram no gacha das gerações 5 e 9 (o elo anterior ou seguinte não tem sprite). Pecharunt é lendário e fica como
  os outros sem fonte de captura.
- **Brilhante:** todos menos Carkol (não há folha) e Pecharunt (a do repositório é cópia da normal; o importador recusa).
- **Servidor:** `rules.js` muda (gacha, nomes, linhas, MTs). A função `economy` precisa ser publicada antes da release, com o OK do dono.

## Aceite

- [x] `check_new_mons`: folhas, atributos, habilidade, evolução e gacha.
- [x] Os seis andando e a evolução Rolycoly → Carkol vistos em partida (`tools/capture_new_mons.gd`, `docs/seis-pokemon-spritecollab.png`).
- [x] `node supabase/tests/economy.mjs`: `ECONOMY_OK`.
- [x] Suíte inteira: 352 checks; 2 falharam por contagem fixa (87 lendários, último nº 1024), foram atualizados e passaram ao rodar de novo.
- [ ] Função `economy` publicada.

- 2026-12-24: v0.1.24 publicada; função `economy` publicada logo antes de a release ficar pública, e conferida igual ao projeto.
