# Plano: sprites novos do SpriteCollab (megas e shinies)

- Data: 2026-12-12
- Estado: **concluída (2026-12-12)**
- Pedido original (dono): "Pode atualizar, trazendo tudo do sprite collab e aplicando no jogo (criando megas pedras necessárias, etc)", depois de comparar o repositório PMDCollab/SpriteCollab com o jogo (Pokémon normais, shinies e megas; Gigantamax ficam fora).

## 1. Resultado visível ao jogador

- 12 espécies ganham megaevolução, com folha, megapedra e ícone: Skarmory, Sceptile, Darkrai, Excadrill, Scrafty, Eelektross, Dragalge, Hawlucha, Zygarde, Drampa, Zeraora e Tatsugiri (de 35 para 47 espécies).
- Elas entram nas mesmas regras das outras megas (pedra por raridade, vínculo, 100 abates, cinemática); nada de balanceamento novo.

## 2. Fora de escopo

- Gigantamax (pedido do dono).
- **Floette**: a mega existe no SpriteCollab, mas só a última forma da linha megaevolui (Florges) e o sprite seria o da Floette.
- **Zygarde Mega_Skytemple** e as variantes Altcolor/Z/Baby: o modelo de dados guarda uma mega por espécie. Zygarde usa a forma `Mega` (0005).
- **Shinies novos**: ver seção 4.
- Dedicar `hv` (flutuar) às novas: nem o Pokémon base de Skarmory, Darkrai ou Zygarde flutua no jogo hoje.

## 3. Como foi feito

- `tools/import_collab.py megas` baixa direto do SpriteCollab (`AnimData.xml` + folhas, mesma cadeia de reserva do web: Shoot → Attack/Strike/Idle, Charge → DeepBreath/Idle), grava `assets/pokemon/<dex>/mega/{Idle,Walk,Shoot,Charge}.png` com paleta exata, calcula o ponto de apoio pela sombra e atualiza `data/mega_sprites.json` e `data/mega.json`. O ícone da pedra vem do PokeAPI/sprites (`skarmorite`, `sceptilite`, `darkranite`, `excadrite`, `scraftinite`, `eelektrossite`, `dragalgite`, `hawluchanite`, `zygardite`, `drampanite`, `zeraorite`, `tatsugirinite`) para `assets/items/mega/`.
- Zygarde Mega tem quadros de 120×200 px: `vs` = 0,65 em `mega_sprites.json` (fica perto do Rayquaza Mega, 144×136).
- Tipos: nenhuma dessas megas muda de tipo no jogo oficial, então `types` em `mega.json` não ganhou linhas (Skarmory, Darkrai e Zygarde foram conferidos em jogo, não nos dados).
- Checks `check_mega_m1` e `check_mega_m2` passaram de 35 para 47.

## 4. Shinies: nenhum pôde entrar

O jogo exige que a folha brilhante tenha **o mesmo tamanho e quadros** da normal (`PokemonSprites`, regra de `copy_sprites.js`). Das 14 espécies sem shiny:

- 8 não têm shiny no SpriteCollab: Karrablast, Greedent, Rolycoly, Milcery, Glastrier, Oinkologne, Bombirdier, Koraidon.
- 6 têm, mas com geometria diferente da normal: Dewott, Archen, Incineroar (só a Charge difere), Minior, Marshadow; e Reshiram, cuja folha normal do jogo também já difere da do SpriteCollab.
- Para usá-los, o jogo precisaria de quadros próprios para a folha brilhante (como o `sa` do web), ou de usar a normal quando só uma animação difere. Não foi feito.
- As megas novas também não têm shiny no SpriteCollab (a pasta `0000/0001` não existe).

## 5. Critérios de aceite

- [x] Os scripts carregam e `run_checks.sh mega pokedex` passa (11 checks).
- [x] 47 espécies com folha que bate com os metadados (`check_mega_m2`).
- [ ] Ninguém jogou uma run com as megas novas, nem viu a cinemática com elas; só a folha foi vista em imagem parada.
