# Regiões: estrutura geral (mapa-múndi, locais, ginásios, insígnias, dificuldade)

Plano-mãe. Ele define a estrutura que toda região usa. Cada região (Kanto primeiro) terá o seu plano completo, depois
deste. Nada aqui é código ainda.

## Pedido original (dono, 2026-12-09)

No web, as regiões só trocam os chefes e os Pokémon que aparecem: não trazem desafio novo nem sensação de progressão.
Aqui, as regiões devem dar progressão, aumento de desafio e recompensa:

1. Seleção de mapa num **mapa-múndi** do mundo Pokémon. Cada mapa com eventos, dificuldade progressiva, recompensas e
   mecânicas que libera (ex.: vencer Kanto libera a captura de lendários). A progressão deve ser constante, sem travar o
   jogador a ponto de ele não conseguir ficar forte o bastante.
2. **Batalhas de ginásio** que dão a insígnia, sem repetir o formato da Invasão do web (mal aceita). Pensar nos benefícios
   das insígnias.
3. **Mecânicas de cenário e eventos próprios** de cada região (ex.: Hoenn com clima de água e fogo, pela briga
   Groudon × Kyogre).
4. **Progressão de dificuldade por região**: a próxima é sempre mais difícil (spawns simultâneos, elites, atributos).

Regiões saem **uma a uma**, cada uma com plano completo. Início: só Kanto.

## Decisões do dono (2026-12-09)

- Estrutura de **locais livres** por região, dentro de um mapa regional; o mapa-múndi escolhe a região. Aprovada.
- Ginásio **como final** do local de ginásio (não portal no meio da run). Aprovado.
- Bônus de insígnia: tipo + conjunto (ver abaixo). Aprovado.
- Tempos: sugestão inicial, a calibrar jogando (ver Locais).
- Kanto no lançamento: 8 ginásios + 3 ou 4 locais especiais + Mewtwo. Aprovado como meta.
- Antes de começar, o estado do repositório foi commitado (`0751cf2b`) para poder voltar atrás.

Ajustes pedidos depois (2026-12-09):

- **Bônus de insígnia ignoram o teto de bônus** (o ×1,40 da maestria e tetos parecidos): valem por cima. Por isso os
  valores devem ser modestos e calibrados com cuidado (ver Insígnias).
- **Bônus de conjunto**: nada de veto ou troca; efeitos mais impactantes (propostas abaixo, a lapidar depois).
- **Derrota em ginásio não dá nenhuma recompensa** e não gera bônus por tentativa.
- **Mega fica trancada até Kalos.**
- **Cada local de Kanto tem arte própria desde o início.**

## Resultado visível ao jogador

- Do acampamento, o jogador abre o **mapa-múndi**, escolhe uma região aberta e vê o **mapa regional** com os locais.
- Cada local é uma run com tema, evento e recompensa próprios. Os locais de ginásio terminam na luta contra o líder.
- Vencer o ginásio dá a **insígnia**: bônus de tipo permanente e bônus de conjunto pela quantidade.
- A região seguinte abre ao vencer o chefe final da anterior e é mais difícil. Cada vitória libera uma mecânica nova.

## Fora de escopo

- Qualquer região além de Kanto (cada uma terá plano próprio).
- Invasão e Sentença de Arceus (recusadas), eventos globais do web (`events.js` fica como está; só se aproveita o conjunto).
- Cooperativo, ranking online, contas (CLAUDE.md 2.4).
- Mapa-múndi com arte final: no primeiro passo basta uma versão funcional.

## Contexto do jogo web (leitura feita antes deste plano)

- `js/data/regions.js`: `LIST` com gen, nome e chefe (Kanto=Mewtwo 150, Johto=Lugia 249, Hoenn=Rayquaza 384,
  Sinnoh=Arceus 493, Teselia=Kyurem 646; Kalos em diante fechadas). Abre uma região ao vencer a anterior
  (`save.regionUnlock` ≥ gen). A região só muda o elenco (`gen`) e o chefe.
- `js/data/tiers.js`: Fácil (spdMul 1,20, atkMul 1,15, xpMul 1,25, tickets 0,70), Normal (1) e Difícil (tickets 1,60), todos
  com `finaleAt` 15 min e depois o chefe; abrem em sequência (`save.diff`). Endless tem afixos (`HEAT`: Manada +15% de
  spawns, Prisa +10% de velocidade, Proyectiles +12%, Zonas +10%, Vitalidad +12% de vida, Furia +10% de dano, Apoyo, Juicio)
  por nível.
- `js/systems/events.js`: eventos a cada 240–300 s (horda de tipo, hora dourada, Pokémon perdido, Silêncio, Maldição,
  Desgaste, Pacto) e o Meowth ladrão (1–2 por run).
- `js/data/invasion.js` / `js/systems/invasion.js`: treinadores de Kanto (Brock, Misty, Surge, Erika, Koga, Sabrina,
  Blaine, Giovanni, Cazabichos) como dados da Invasão. Pelo que li, ela dá ao jogador um elenco e um kit próprios; é isso que
  o ginásio novo **não** deve fazer.
- `js/data/perm-items.js`: amuleto shiny por região completa (`regionProgress`): ligação natural com a conclusão da região.
- Port hoje: só Kanto (`data/enemies.json`, `region_gen: 1`, tiers por tempo); `data/balance.json` guarda a curva de
  horda; dificuldades Fácil/Normal/Difícil existem na escolha de run (`title_screen.gd`, `run_director.gd`).

## Estrutura

### Camadas

1. **Mundo** → mapa-múndi: lista de regiões, abertas ou bloqueadas.
2. **Região** → mapa regional: locais e como se ligam.
3. **Local** → uma run (12 min comum; ginásio 8 min de horda + luta do líder, ~10–12 min no total; chefe final 15 min).
4. **Dificuldade** (Fácil/Normal/Difícil) escolhida por local, como hoje; a região soma um multiplicador de base.

### Tipos de local

- **Comum/especial**: tema próprio (cenário, evento, regra) e recompensa única; termina no chefe/evento do local.
- **Ginásio**: horda normal do tema, depois o líder com 3–4 Pokémon como chefes em ondas, numa arena com a mecânica do
  tipo, anunciada antes de entrar. Usa a build do jogador (nada de elenco ou kit próprio).
- **Final da região** (Kanto: Caverna Cerúlea, Mewtwo): abre com um número de insígnias.

Ordem **livre**, com ordem recomendada indicada. Nenhum bloqueio além de "vencer o final para abrir a próxima região".

### Progressão sem travar

- **Termômetro de poder** no mapa: poder recomendado de cada local vs. poder estimado do jogador, só informativo.
- O Fácil existe sempre; o primeiro local de cada região dá recompensa generosa.
- Derrota em ginásio **não dá recompensa** nem bônus por tentativa (decisão do dono). A rede de proteção é o Fácil, o
  termômetro de poder e o fato de a ordem ser livre: o jogador volta depois, mais forte, de outro local.
- A região é calibrada para o poder esperado de quem chega com as insígnias da anterior (maestria, traits e natureza
  comuns da fase), sem exigir sorte no gacha.

### Insígnias

1. **Chave**: a contagem abre locais (Caverna Cerúlea) e regiões.
2. **Bônus de tipo (uma por insígnia)**: reforça golpes do tipo do ginásio (ex.: Pedra de Brock: +X% de dano em golpes de
   Pedra). **Ignora o teto de bônus** (decisão do dono): é um multiplicador separado, aplicado depois do teto da maestria
   (×1,40) e das traits. Risco: com 8 insígnias, quem foca um só tipo acumula só uma delas (a do tipo dele); o teto
   efetivo sobe pouco por jogador. Sugestão inicial +8% por insígnia (a calibrar); conferir o ataque máximo empilhado
   (hoje ×3,87 a ×4,26) antes e depois.
3. **Bônus de conjunto (por quantidade)**: efeitos que valem para qualquer build e são impactantes, sem veto ou troca.
   Propostas para lapidar (marcos de 4 e 8; um marco a mais, em 2 ou 6, se ajudar o ritmo):
   - **4 insígnias, "Segundo Fôlego"**: uma vez por run, ao morrer, revive com 50% da vida e uma onda afasta os inimigos.
   - **8 insígnias, "Campeão"**: uma vaga de golpe extra na run, ou a primeira escolha de cada nível sai uma raridade acima.
   - **Fechado na fatia K4 de Kanto**: os dois primeiros como estão (Campeão = +1 vaga de **ataque**, dentro do teto de
     ataques), por região (`badge_sets` em `data/regions.json`, contando as insígnias da própria região), só para o
     jogador. Os números ficam a calibrar.
   - Outras ideias: ímã de XP maior e permanente; cura de 10% da vida ao subir de nível; o primeiro elite de cada run
     sempre derruba um baú; +1 carta de nível para escolher.

### Mecânicas liberadas por região (proposta)

| Região | Libera |
| --- | --- |
| Kanto | Captura de lendários |
| Johto | Ciclo dia/noite na run (Fantasma e Sombrio à noite) |
| Hoenn | Clima como mecânica ativa; ataques em dupla |
| Sinnoh | Fendas de espaço-tempo |
| Unova | Estações do ano |
| Kalos | Mega (**trancada até Kalos**, decisão do dono: hoje já existe no port e deverá ficar bloqueada até a região) |
| Alola, Galar, Paldea | Golpes Z, Dynamax, Terastalização |

(Só Kanto entra neste ciclo; o resto é rascunho para os planos futuros.)

### Dificuldade por região

Botões, todos como número em `data/regions.json` (nada em script):

- Multiplicadores de vida, dano e velocidade base dos inimigos.
- Limite de spawns simultâneos e frequência de elites.
- Faixa inicial da tabela de inimigos (`data/enemies.json` tiers): região mais avançada já nasce numa faixa maior.
- Afixos do Endless (`HEAT`) como linha de base: a região N começa com o nível N−1 de Manada, Vitalidad, Furia etc.
- Continuidade: o Fácil de uma região fica perto do Difícil da anterior.

Calibragem: fórmula + perfil de bot "build esperada por número de insígnias". O bot não mede buffs, então esse perfil é
estimativa; confirmar jogando.

### Identidade por região (rascunho para os planos futuros)

- **Kanto**: Facção Rocket como inimigo recorrente (grunts em emboscada, o Meowth ladrão). Locais: Floresta de Viridian
  (enxames de Inseto, mato denso), Monte Lua (escuridão), Torre Pokémon (neblina, Fantasmas), Usina (campos elétricos,
  Zapdos), Ilhas Espuma (correnteza, Articuno), Cinnabar (vulcão), Zona Safári (captura), Cassino de Celadon (moedas).
- **Johto**: Bestas Lendárias que vagam pelo mapa e precisam ser perseguidas; Poço de Alph; Torre Sino.
- **Hoenn**: Seca ou Chuva no início da run; evento de escolha de lado (Magma/Aqua) muda clima e bônus; Rayquaza encerra.

## Passos (fatias)

Cada fatia só começa depois da anterior cumprir os critérios.

1. **Plano de Kanto**: locais, ginásios, líderes, mecânicas, números (documento, sem código). Pré-requisito das demais.
2. **Dados e estado**: `data/regions.json` (regiões, locais, requisitos), save (`regionUnlock`, locais vencidos, insígnias,
   tentativas), sem UI.
3. **Mapa-múndi e mapa regional**: telas funcionais, seleção de local e dificuldade, termômetro de poder.
4. **Escala de dificuldade por região** (botões acima), com a cena de estresse e `--fixed-fps 60` medindo o custo.
5. **Locais**: um a um, começando pelos dois mais simples; cada um com tema, evento, recompensa e **arte própria de
   cenário desde o início** (não reaproveitar o mapa com outra paleta). Custo maior: tratar como trabalho visual de
   subagente Opus 5.5 (esforço médio) e medir o estresse a cada local.
6. **Ginásio**: moldura da luta (ondas de chefes, arena com mecânica de tipo, anúncio, insígnia), 1 ginásio completo,
   depois os outros 7.
7. **Insígnias**: bônus de tipo, bônus de conjunto, painel no acampamento/Pokédex.
8. **Final de Kanto**: Caverna Cerúlea e Mewtwo ligados ao número de insígnias; libera a captura de lendários.

## Critérios de aceite (da estrutura)

- O jogador alcança o mapa-múndi, escolhe Kanto e vê os locais; a ordem é livre.
- Vencer um local e um ginásio grava o progresso e a insígnia; o save antigo continua abrindo.
- A região seguinte só abre ao vencer o final; o Fácil está sempre disponível.
- Os números de dificuldade e insígnias vêm de `data/*.json`.
- Estresse medido antes e depois de cada passo que mexe em massa ou VFX (CLAUDE.md 1.6).

## Perguntas em aberto

1. Porcentagem do bônus de tipo da insígnia (sugestão +8%, fora do teto): valor final após medir o ataque empilhado.
2. Efeitos exatos do bônus de conjunto nos marcos de 4 e 8 (e se há um marco a mais).
3. Como trancar a Mega até Kalos sem quebrar saves que já a usam (o port já tem pulseira e pedras).
4. Quantos locais de arte própria cabem no primeiro lançamento de Kanto e em que ordem (cada um é custo visual alto).
