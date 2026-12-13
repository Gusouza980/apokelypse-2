# Plano: skins e shinies do web no Godot

- Data: 2026-12-12
- Estado: **em andamento** (fatia 1 feita aqui; fatias 2 e 3 pendentes)
- Pedido original (dono): "Precisamos trazer do web as skins de halloween que foram implementadas no jogo, as skins de natal, o tóxico aurora do koffing e o aurora boreal do charmander. Tiveram shinies que foram reformulados, como o do abra. Precisamos de tudo isso presente aqui no Godot, pois iremos construir uma feature para trazer tudo o que o jogador tem no web, para a versão do godot (pokemons liberados, skins liberadas, traits, shinies, etc)."
- Referência: `origin/main` do repositório web (`/home/gustavo/Work/personal/apokelypse`). O checkout local estava 23 commits atrás; a comparação é com `origin/main` (commit `44e667a1`).

## 1. Resultado visível ao jogador

- Fatia 1 (sem tela nova): as folhas e os dados de todas as skins e shinies do web ficam no port. Nada muda na tela ainda.
- Fatia 2: a skin escolhida aparece no Pokémon do jogador e do parceiro, e o ataque do elemento troca de cor como no web.
- Fatia 3: o jogador só vê as skins que tem, com a mesma regra do web (`owned`, `skinPick`, linha evolutiva).

## 2. Fora de escopo

- Importar o save do web (a feature que o dono vai construir depois). Este plano só garante que os **ids** e a **forma dos dados** batem com o save do web: `save.skins[dex][id] = {at}`, `save.skinPick[dex] = id`, `save.shiny[dex] = {at, from}`, `save.partnerShiny`.
- Eventos e lojas que dão as skins (Loja do Delibird, Loja Mimikyu, evento semanal). O Godot ainda não tem esses sistemas; a fonte de desbloqueio fica no campo `how` do dado, para quando existirem.
- Gigamax do Delibird (`225/gmax`): é chefe de evento, não skin do jogador. Fica para decisão do dono.
- Kyurem Branco e Negro (`646/white`, `646/black`): são formas de chefe regional, não do jogador. Fica para decisão.
- Pastas `mega/` de 12 e 213 existentes só no web: não estão em `js/data/mega-sprites.js`, então o jogo não as usa.
- Folhas `Attack`, `Hurt` e `Faint` das skins: o Godot não usa essas animações (nenhum `"Attack"` nos scripts; `pmd_sprite.gd` cai para `Idle`). Copiamos só `Idle`, `Walk`, `Shoot` e `Charge`, como as folhas normais do port.

## 3. Contexto do web (com arquivos e números)

Inventário em `origin/main`:

| Item | Web (arquivo) | Pokémon | Pastas no web | Godot hoje |
| --- | --- | --- | --- | --- |
| Halloween | `js/data/skins.js` (`halloween`) | 1–9, 25, 26, 81, 82, 92–94, 150, 172, 249, 384, 462, 487 | `assets/pokemon/<dex>/halloween/` (+ `s/`), 22 espécies | não existe |
| Halloween shiny | pastas `halloween/s/` | as mesmas 22 | 22 | não existe |
| Pão de Mel (Natal) | `skins.js` (`pao-de-mel`) | 172, 25, 26 | `<dex>/pao-de-mel/` (+ `s/`) | não existe |
| Boneco de Neve (Natal) | `skins.js` (`boneco-de-neve`) | 446, 143 | `<dex>/boneco-de-neve/` (+ `s/`) | não existe |
| Suéter Natalino (Natal) | `skins.js` (`sueter-natalino`) | 10, 11, 12 | `<dex>/sueter-natalino/` (+ `s/`) | não existe |
| Copo de Neve (Natal) | `skins.js` (`floco-de-neve`) | 251 | `251/floco-de-neve/` (+ `s/`) | não existe |
| Tóxico Aurora (shiny) | `skins.js` (`toxico-aurora`, `shiny: true`) | 109, 110 | `<dex>/toxico-aurora/s/` (só brilhante) | não existe |
| Aurora Boreal (shiny, Charmander) | `skins.js` (`gelo-aurora`, `shiny: true`, `mega: [6]`) | 4, 5, 6 + Mega Charizard Y | `<dex>/gelo-aurora/s/` e `6/gelo-aurora/mega/s/` | não existe |
| Abra, Kadabra, Alakazam (shiny reformulado) | commit `daa79116` | 63, 64, 65 | `<dex>/s/` (4 folhas mudaram) | versão antiga |

Diferenças de conteúdo, comparando **todos** os PNGs comuns entre o `origin/main` e o Godot (md5): só **12 arquivos** diferentes, todos em `63/s`, `64/s` e `65/s`. O resto dos sprites e brilhantes do port é idêntico ao web.

Geometria: as folhas de skin têm as mesmas dimensões das folhas base do Godot, em `Idle`, `Walk`, `Shoot` e `Charge`, exceto a **Giratina Halloween (487)**, que usa geometria própria em `js/data/skin-sprites.js` (`s: 2, sh: 1, hv: 0, vs: 0.5` e os quadros em `a`).

Os dados de skin e de cor de ataque: `skins.js` define `colors[dex][tipo]` como 5 paradas de cor (ou um hex, que vira 5 paradas por `ramp`). O desbloqueio por evento está em `js/data/event-week.js` (`koffing-cresselia` → Tóxico Aurora; `charmander-suicune` → Aurora Boreal).

## 4. Passos (cada um é jogável ou verificável)

| # | Passo | Entrega | Como confirmar |
| --- | --- | --- | --- |
| F1 | Folhas e dados | Copiar as pastas da tabela (só `Idle`, `Walk`, `Shoot`, `Charge`, e `s/`) para `assets/pokemon/`; trocar as 12 folhas do Abra; gerar `data/skins.json` a partir de `skins.js` e `skin-sprites.js` (uma conversão, feita por script em `tools/`) | md5 de cada arquivo igual ao `origin/main`; JSON lê e tem as 7 skins/variantes com os ids do web; Godot importa sem erro |
| F2 | Carregar e aplicar | `scripts/skins.gd` lê `data/skins.json` uma vez e expõe as mesmas consultas do web (`of`, `owns`, `selected`, `forRun`, `attackTint`); o `PmdSprite` do jogador e do parceiro usa a skin escolhida; cor do ataque por elemento | check novo que carrega cada skin e confere o caminho da folha; medir o laço da horda antes/depois (CLAUDE 1.6) |
| F3 | Pokédex e escolha | Ficha mostra skins que tem e as trancadas (sem desenhar a folha, como no web); escolha no menu | check de `owned`/`skinPick` com save de teste; visual por subagente Opus 5.5 (regra da memória) |

## 5. Critérios de aceite (fatia 1)

- [x] Lista de skins e shinies do web conferida contra `origin/main` (não contra o checkout local antigo).
- [x] Todos os arquivos copiados têm conteúdo igual ao do `origin/main` (260 PNGs, `cmp`, 0 diferenças).
- [x] `data/skins.json` tem as 7 entradas (halloween, pao-de-mel, boneco-de-neve, sueter-natalino, floco-de-neve, toxico-aurora, gelo-aurora) com os mesmos `id`, `dex`, `shiny`, `mega` e `how` do web.
- [x] O projeto importa no Godot 4.7.2 (`godot --headless --import`, exit 0). Há dois ERROs, ambos em `default_bus_layout.tres` (UID `boq16uaukb2iq` não reconhecido) e no salvamento desse mesmo recurso; o arquivo não foi tocado nesta fatia, então é anterior a ela e não foi investigado.
- [ ] Nada além dos dados e das folhas foi tocado (sem código novo nesta fatia).

## 6. Desempenho

- As folhas de skin não entram no atlas da horda. Carregam sob demanda, como as folhas brilhantes (plano `2026-12-08-shinies.md`, seção 5).
- Tamanho: as pastas somam cerca de 6 MB (7 animações cada no web; no port ficam as 4 usadas).
