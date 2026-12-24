# Mapas secretos de Kanto

**Situação:** S0 a S5 implementadas, com lógica e visual (seções 12 a 17). Sem commit nem publicação e sem relato de partida do
dono. A função `economy` precisa ser publicada antes da release. As decisões da seção 3 usam as recomendações da conversa
de 2026-12-22 e ainda podem mudar. Todo número marcado com **(p)** é proposta, a calibrar; os demais já existem no jogo e
trazem o arquivo de origem.

## 1. Pedido original

> Quero adicionar mais alguns mapas opcionais a região de kanto antes de irmos para a região de Johto. Faltam as Seafoam
> Islands, a Victory Road, a Power Plant e a Safari Zone. Contudo, queria que esses fossem mapas especiais que dependem de
> itens/objetivos cumpridos em outros mapas para poderem ser acessados. Algo do tipo que acontece no jogo Vampire Survivors,
> onde você consegue, por exemplo, encontrar um personagem novo escondido em um lugar de um determinado mapa.

## 2. Resultado visível ao jogador

- Quatro lugares já pintados no mapa de Kanto passam a ter um marcador "???".
- Vencer certos locais rende um **boato**: uma pista curta, que fica guardada no painel do "???".
- A pista leva de volta a um mapa conhecido, onde há um **item-chave** escondido. Achar o item vale na hora, mesmo que a
  run seja perdida depois.
- De volta ao acampamento, o mapa regional revela o lugar e a fase abre.
- Cada fase tem uma mecânica própria, um chefe e um visual exclusivo como prêmio.

### Definições do dono (2026-12-22, valem para todas as fatias)
> * Tudo o que for visual deve ser feito com o Opus 5.6
> * Muito importante manter o estilo pixel art do jogo em tudo
> * Os mapas devem ter bastante identidade e os objetos nele devem estar inseridos de forma bem natural, como fizemos nos mapas da elite 4, e não parecerem pngs colados no mapa
> * Os mapas deve ter mecânicas próprias que surpreendam e desafiam o jogador
> * Os lendários que serão bosses dos mapas não usarão a mesma arena e animação de entrada da fenda. Como serão bosses finais, seu mapa é maior, eles possuem um kit de ataques mais desafiador e terão muito mais HP do que sua versão de fenda. Aqui eu quero que a animação de entrada e o desenho da arena de cada um seja criado por um subagente com Fable 5.2

### Fora de escopo
- Johto, Lugia jogável como chefe e qualquer local de outra região.
- Mudar requisitos dos 14 locais atuais, golpes das aves ou regras das fendas.
- Craft, profissões e Torre de Batalha.
- Trazer mecânica do web: ele não tem esses locais. As quatro fases são autorais do port.

## 3. Decisões adotadas

| # | Decisão | Adotado | Motivo |
|---|---|---|---|
| D1 | Estrada Vitória obrigatória para a Elite 4? | Não, os quatro são opcionais | Não trava quem já chegou à Liga |
| D2 | As aves continuam nas fendas? | Sim | O mapa próprio traz a versão mais forte e o prêmio melhor |
| D3 | Prêmio | Visual exclusivo + MT ou moedas na 1ª vitória | Espírito do personagem secreto, sem obrigar a farmar poder |
| D4 | Pistas | Enigmáticas, e ficam diretas após 3 runs **(p)** no mapa certo sem achar | Ninguém fica preso |
| D5 | Achar sem ter o boato vale? | Sim, exceto os Dentes de Ouro (exigem Fuchsia vencido) | Descobrir por acaso ou por dica de amigo é parte da graça |
| D6 | Captura da ave no mapa próprio | Só com a captura de lendários liberada | Mantém a regra da Caverna Cerúlea (`Regions.legend_capture_open`) |
| D7 | Arena e entrada das aves | Novas, maiores que as da fenda; nada das cenas atuais é reaproveitado | Definição do dono |
| D8 | Quem faz o visual | Opus 5.6; a entrada e a arena de cada ave, Fable 5.2 | Definição do dono |

## 4. O que já existe e será reaproveitado

- **Eventos** (`data/site_themes.json`, `events`):
  - Assalto: 1º aos 170 s, depois a cada 170–220 s. `HeistEvent._on_finished(caught)` com `robbed` é a recuperação.
  - Colmeia: 1º aos 150 s; o Beedrill-rei tem de cair em 30 s.
  - Dança da Lua: 1º aos 140 s; exige 3 das 5 Clefairy ao fim de 25 s.
  - Marowak: 1º aos 150 s; sobreviver 30 s com menos de 3 toques (`peace_n`).
- **Mundo fixo:** `WorldGen.SEED = 1`. O terreno de um local é igual em toda run, então um segredo pode ter lugar fixo.
- **Motor de golpes da Liga:** kits por fase, combos, canal e janela de punição (`gyms.gd`, `gym_mon.gd`,
  `hazard_casts.gd`). É a base dos kits novos das aves. As arenas e entradas da fenda **não** são reaproveitadas.
- **Integração ao terreno:** relevo, máscara de profundidade e chão que reage à peça, como na Liga e em Cerúlea
  (`relief_field.gd`, `arena_league.gd`, `docs/plans/2026-12-12-profundidade.md`).
- **Efeitos de chão:** correnteza (`river`, `push` [46, 0] px/s), lentidão na água (×0,6) e outros em
  `data/map_mechanics.json`.
- **Captura na run:** `StunnedMon` e `AllyCapture` (atordoado por 55 s, tecla C).
- **Visuais alternativos:** `data/skins.json` e `scripts/skins.gd`, com posse por forma e por linha.
- **Mapa pintado:** `tools/paint_maps.py` já desenha a Usina, o lago do Safári, as Ilhas Espuma e o túnel da Estrada Vitória.

### Referência de velocidade
O jogador anda a 126 px/s (`charmander.gd`, `SPEED`). 3 600 px são cerca de 29 s em linha reta, sem desvios.

## 5. Sistema comum: boatos e itens-chave

### 5.1 Dados: `data/key_items.json` (novo)
Lido uma vez por `scripts/key_items.gd` (`class KeyItems`) para estruturas tipadas.

| Campo | Uso |
|---|---|
| `id`, `name`, `icon`, `text` | Identidade e ficha do item |
| `source` | Local onde é obtido; o servidor confere |
| `opens` | Local que ajuda a abrir |
| `needs_sites` | Locais vencidos exigidos para o item existir |
| `min_s` | Segundo mínimo da run em que pode ser obtido |
| `rumor_after` | Locais cuja vitória libera o boato |
| `rumor`, `rumor_clear` | Pista enigmática e pista direta |

| Item (`id`) | Origem | `min_s` **(p)** | Abre | Boato após |
|---|---|---|---|---|
| Cartão da Usina (`plant_card`) | Esconderijo Rocket | 160 | Usina | Ginásio de Vermilion |
| Dentes de Ouro (`gold_teeth`) | Floresta de Viridian | 20 | Zona Safari | Ginásio de Fuchsia |
| Carta das Marés (`tide_chart`) | Ginásio de Cerulean | 140 | Ilhas Espuma | Ginásio de Cinnabar |
| Selo da Colmeia (`seal_hive`) | Floresta de Viridian | 140 | Estrada Vitória | Ginásio de Viridian |
| Selo da Lua (`seal_moon`) | Monte Lua | 130 | Estrada Vitória | Ginásio de Viridian |
| Selo da Saudade (`seal_ghost`) | Torre Pokémon | 140 | Estrada Vitória | Ginásio de Viridian |

### 5.2 Textos dos boatos **(p)**

| Destino | Enigmático | Direto |
|---|---|---|
| Usina | "Um recruta vive perdendo as chaves do trabalho… quando perde o roubo." | "Recupere as moedas do Assalto no Esconderijo Rocket." |
| Safari | "O diretor não fala direito desde que passeou na mata, onde o sol se põe." | "Procure o brilho dourado a oeste, na Floresta de Viridian." |
| Espuma | "Em Cerulean, a água às vezes respira. Quem é rápido vai junto." | "Entre no redemoinho que abre nos lagos do Ginásio de Cerulean." |
| Vitória | "Três guardiões, três selos: a colmeia, a lua e a saudade." | Lista dos três eventos, com os selos obtidos marcados |

A contagem de runs sem achar (D4) vai em `stats` como `clue_<id>`, seção que o servidor já aceita do cliente. Só conta a run
no local de origem, com o boato liberado e que passou de `min_s`.

### 5.3 Save e regras
- `save.key_items = {id: {"at": ms}}`, criado em `SaveGame.new_save` e saneado na migração. Item desconhecido é preservado,
  como já ocorre com locais.
- `requires.keys` em `data/regions.json` (lista; ausente = nenhuma). `Regions.lock_reason` passa a conferir as chaves e a
  devolver o boato, ou "???" sem boato.
- Local com `requires.keys` ganha estado próprio no mapa: **desconhecido**, **com boato** e **revelado**. O estado sai do save.
- `Regions.debug_open()` continua abrindo tudo no F5 sem conta online.

### 5.4 Servidor (função `economy`)
Hoje `begin` só confere `requires.sites` e `requires.badges`, e qualquer seção desconhecida do save é recusada (`protected`).
1. `tools/export_economy.gd` exporta `key_items` (origem, `min_s`, `needs_sites`), além do `requires.keys` que já vai junto.
2. Evento novo `{"kind": "key", "id"}`, aceito só se: há run ativa desta sessão, `run.site` é a origem, o tempo real desde o
   início passa de `min_s` menos `network_grace` (20 s) e `needs_sites` foram vencidos. Repetido não dá erro nem muda a data.
3. `key_items` entra em `calculated`: o cliente não consegue escrevê-lo sem o evento.
4. `begin` confere `requires.keys`.
5. Testes em `supabase/tests/economy.mjs`: chave válida, local errado, cedo demais, sem run, repetida e fase trancada.

**Ordem de publicação:** a função vai ao ar **antes** da release. Um jogo antigo continua funcionando com a função nova; o
contrário trava a gravação da conta. Publicar exige o OK do dono.

### 5.5 Telas
- **Ao achar:** faixa com o ícone, o nome e "Algo mudou no mapa de Kanto"; som próprio; a run segue sem pausa.
- **Fim da run:** linha "Item-chave encontrado", inclusive na derrota.
- **Mapa regional:** marcador "???" apagado; na primeira abertura após o achado, a névoa abre em cerca de 1,2 s **(p)**.
- **Painel do local:** boato, itens que faltam e, na Estrada Vitória, os três selos.

Tudo o que é visual vai para subagente.

### 5.6 Final com lendário
Entra um tipo de final `legend` no tema, com montagem própria, separada de `rift_system.gd`. A fenda não muda.

| Ponto | Fenda | Final do mapa |
|---|---|---|
| Entrada | Portal e cena atual | Cena nova, que nasce do próprio mapa; pode ser pulada após 0,8 s, como as outras |
| Arena | Raio reservado de 352 px (11 tiles) | Nova, raio de 832 px (26 tiles) **(p)**; o ginásio tem 416 px |
| Ataques | Kit da fenda (`legend_attacks.json`) | Kit próprio, 3 fases, no motor da Liga |
| Vida | 14 000 aos 600 s (3 200 + 18 × segundos) | 90 000 a 140 000 **(p)** × `boss_hp_mul` |
| Limite | 150 s | Sem limite |
| Queda do jogador | Expulsa e revive com 30% | Derrota da run (Segundo Fôlego continua valendo) |
| Vitória | Volta ao mapa | Vence o local (grupo `finale`) |

- **Referência de vida:** o ás do Giovanni tem 52 500 e a equipe dele soma 164 000 (`data/gyms.json`). Alvo de duração:
  3 a 4 min no Normal **(p)**, a medir.
- **Queda:** `player_fell` ignora quedas com a fenda ocupada. O final não pode passar por esse desvio, senão a run fica presa.
- **Dano real e pausa da regeneração** dos chefes valem aqui (`balance.json`, bloco `boss`).
- **Câmera:** a arena é maior que a tela. Todo golpe grande precisa de aviso visível dentro do quadro, e um chefe fora dele
  ganha seta na borda.

### 5.7 Regras de arte e quem faz

| Trabalho | Responsável |
|---|---|
| Lógica, dados, colisão, checks e servidor | Sessão principal |
| Mapas, objetos, eventos, golpes, ícones, telas e recolorações | Subagente **Opus 5.6** |
| Roteiro da cena, animação de entrada e desenho da arena de cada ave | Subagente **Fable 5.2**, um por ave |

Regras para os dois, conferidas em captura na escala do jogo:
- **Pixel art de verdade:** 1 px de arte = 2 px de mundo, filtro nearest, contorno escuro, sombra em planos ou pontilhado.
  Sem gradiente liso, brilho borrado ou forma vetorial. Animação em passos.
- **Nada colado no mapa.** Cada objeto tem sombra de contato, base enterrada ou apoiada, e o chão muda em volta dele: junta
  quebrada, ferrugem que escorre, capim amassado, gelo trincado. A referência são as câmaras da Liga.
- **Profundidade:** passar por trás recorta só o que a silhueta cobre; a colisão é a base real, não o retângulo da imagem.
- **Distribuição com motivo:** conjuntos variados, com áreas de respiro. Nada de uma peça carimbada por célula.
- **Primeiro um trecho.** Antes de cobrir o mapa, o subagente entrega um recorte com chão, borda, objeto alto, personagem e
  ataque. O dono aprova o recorte, e só então o resto é feito.
- **Golpes com desenho reconhecível**, pelo método aprovado na Liga (aviso, golpe e eco). Geometria genérica não passa.

## 6. As quatro fases

Todas têm 600 s de horda, como os outros locais especiais. Posições em px do mapa regional (800 × 560), tiradas dos marcos
já pintados.

| Local (`id`) | Posição **(p)** | Ameaça **(p)** | Requer | Final (vida base **(p)**) |
|---|---|---|---|---|
| Usina (`power_plant`) | [698, 178] | 1,20 | Vermilion + `plant_card` | Zapdos (90 000) |
| Zona Safari (`safari_zone`) | [490, 420] | 1,20 | Fuchsia + `gold_teeth` | Raro gigante (60 000) |
| Ilhas Espuma (`seafoam_islands`) | [300, 524] | 1,28 | Cerulean + `tide_chart` | Articuno (110 000) |
| Estrada Vitória (`victory_road`) | [118, 168] | 1,38 | Ginásio de Viridian + 3 selos | Moltres (140 000) |

O Safari fica perto do marcador de Fuchsia ([436, 468]); a posição precisa ser conferida em captura.

### 6.1 Usina
**Obter:** recupere as moedas do Assalto. O recruta, que hoje foge antes, volta à borda da tela, tropeça e deixa cair o
cartão junto das moedas. O cartão é um objeto no chão que não some até o fim da run.

**Frase da fase:** os geradores zumbem no escuro; ligar um cria um porto seguro e tira energia do Zapdos, mas chama a horda.

| Trecho | Ambiente | Pressão | Decisão | Persiste |
|---|---|---|---|---|
| Chegada | Galpão às escuras, cabos no chão levando a 4 geradores | Magnemite e Voltorb | Seguir um cabo ou ficar | Direção dos geradores |
| Religar | Anel de 70 px enche em 8 s de presença; cai devagar ao sair **(p)** | Investida de Elétricos ao encher | Ficar no anel ou fugir e perder parte | Setor aceso |
| Gerador ligado | Arco elétrico atinge 3 inimigos a cada 2 s em 220 px **(p)** | Elenco pesa +8% para Elétrico por gerador **(p)** | Usar o setor como base ou ir ao próximo | Até o fim |
| Virada: apagão (400 s) | Tudo escurece por 20 s **(p)**; só os setores ligados seguem acesos | Voltorb disfarçados de Pokébola entre os itens; o falso pisca os olhos a cada 2 s **(p)** | Refugiar-se na luz ou arriscar os itens | Quem ligou pouco sofre mais |
| Confronto | As luzes ligadas piscam e a energia corre ao ninho | Zapdos com −6% de vida por gerador ligado **(p)** | Chegar com 0 a 4 | — |

- Geradores: 4 peças únicas em pontos fixos, a 900–1 400 px do início **(p)**.
- Elenco: Elétrico e Aço, com Normal de apoio.

**Zapdos, o coração da rede.** Regra: a eletricidade corre pelos cabos do chão, e o caminho dela aparece antes do choque.
- Fase 1: raios que pulam entre pilares; mergulho que deixa um cabo energizado.
- Fase 2: metade do piso carrega de cada vez; é preciso trocar de lado no ritmo.
- Fase 3: apaga a arena e voa no escuro; só os olhos e os cabos denunciam o ataque. Assinatura: descarga total, com
  abrigo atrás do pilar que ainda não foi queimado.
- Janela de punição: atraí-lo contra um pilar carregado o derruba.

### 6.2 Zona Safari
**Obter:** os Dentes de Ouro ficam num ponto fixo a oeste da Floresta, a cerca de 3 600 px do início **(p)**. A 500 px, um
brilho dourado aparece entre as folhas. Ficar 3 s sobre ele cava e revela o item. O tile exato é escolhido com
`WorldGen` e um check garante que é chão livre e alcançável.

**Frase da fase:** o capim mexe antes de um raro sair; aproximar-se rende captura, mas a pressa o espanta.

| Trecho | Ambiente | Pressão | Decisão | Persiste |
|---|---|---|---|---|
| Chegada | Savana com capim alto, lagos e cercas | Horda 25% menor **(p)** | Aprender a isca | 8 Safari Balls **(p)** |
| Aparição | Capim mexe por 2 s; raro surge e foge após 12 s **(p)** | Horda continua | **Isca:** ele para, mas atrai inimigos. **Pedra:** fica atordoado, mas pode fugir | Bola gasta |
| Troca de área | A cada 200 s outra área fica ativa **(p)** | Elenco e raros mudam | Atravessar ou insistir no raro atual | Capturas |
| Virada: estouro da manada (300 e 500 s) | O chão treme e a poeira sobe de um lado | Fila de Tauros cruza o mapa e atropela **todos** | Fugir, ou usar a isca para virar a manada contra a horda | Cercas derrubadas |
| Confronto | A cerca do recinto abre | Um raro gigante, entre os que você deixou fugir | Os que fugiram definem o chefe | — |

- O raro gigante também usa um kit no motor da Liga, um por espécie, com 4 golpes e 2 fases **(p)**.
- Raros propostos: Chansey, Kangaskhan, Scyther, Pinsir e Tauros. Sem fuga, o chefe é o Tauros.
- As capturas usam `AllyCapture`. O servidor aceita até 64 por run e uma a cada 5 s, então o ritmo proposto cabe.

### 6.3 Ilhas Espuma
**Obter:** no Ginásio de Cerulean, durante a horda, um redemoinho abre num lago próximo, a 500–900 px, por 25 s **(p)**. O 1º
sai aos 150 s e o 2º aos 300 s **(p)**, longe dos chefes de marco de 4:00 e 6:00. Encoste na margem marcada para ser puxado:
a tela escurece por 1,2 s e você volta com a carta. O redemoinho só abre se houver caminho até a margem.

**Frase da fase:** a corrente leva para onde aponta a espuma; empurrar uma pedra no canal muda o caminho para você e a horda.

| Trecho | Ambiente | Pressão | Decisão | Persiste |
|---|---|---|---|---|
| Chegada | Gruta azul, gelo no chão, canais de água | Seel e Shellder | Aprender a deslizar | — |
| Gelo | Mudar de direção demora 0,35 s **(p)** | Perseguidores em linha reta | Cruzar rápido ou contornar | — |
| Canais | 3 pedras empurráveis; cada uma represa um canal | Corrente cheia separa a horda | Abrir passagem ou manter a barreira | Pedras no lugar |
| Virada: o piso cede | Gelo pisado demais trinca em 3 estágios e abre | Cair leva à galeria de baixo, mais escura, com outra corrente; uma saída sobe de volta | Evitar os buracos ou descer pelo prêmio | Buracos e pedras que caíram |
| Confronto | Os canais congelam conforme as pedras | Articuno; cada canal represado tira 1 zona de gelo da arena **(p)** | Represar tudo ou usar a água | — |

- As pedras caem pelos buracos e represam os canais de baixo, como nos jogos originais.
- O gelo afeta só o jogador, seguindo a decisão de que os selvagens não sentem o chão (`wild_feel_ground: false`).
- Quem voa ou levita ignora gelo e corrente (`airborne`).
- A corrente nova empurra em 4 direções; hoje `push` tem um vetor fixo por tipo.

**Articuno, o inverno que se fecha.** Regra: o frio muda o terreno, e o jogador escolhe onde ele muda.
- Fase 1: rajadas que congelam a água por onde passam e criam piso novo.
- Fase 2: paredes de gelo que dividem a arena; os tiros do próprio Articuno as quebram.
- Fase 3: nevasca que esconde a borda; as pegadas mostram o caminho já seguro. Assinatura: zero absoluto, que só poupa quem
  estiver junto a uma fonte de água ainda aberta.
- Janela de punição: ele pousa para recongelar o que foi quebrado.

### 6.4 Estrada Vitória
**Obter:** vencer a Colmeia, a Dança da Lua e a Marowak, em qualquer ordem e em runs diferentes. Cada vitória dá seu selo uma
vez só.

**Frase da fase:** cada portão mostra o tipo que o guarda; escolher a porta é escolher a luta e a vantagem que vem depois.

| Trecho | Ambiente | Pressão | Decisão | Persiste |
|---|---|---|---|---|
| Salão 1 (0–200 s) | Rocha cinza, tochas | Pedra e Lutador | — | — |
| Portão 1 | Duas portas com o símbolo do guardião | Treinador de elite com 2 Pokémon | Qual porta | Vantagem da porta |
| Salão 2 (200–400 s) | Rocha quente, frestas de lava | Entram Fogo e Terra | — | — |
| Portão 2 | Outras duas portas | Treinador com 3 Pokémon | Qual porta | Segunda vantagem |
| Salão 3 (400–600 s) | Brasas e cinzas no ar | Horda mais densa | Guardar recursos | — |
| Virada: desabamento (380 s) | Teto racha, pedras caem e o salão se fecha por trás | Parede de poeira avança a 90 px/s **(p)** por 20 s | Correr pelo atalho estreito ou pelo caminho largo com inimigos | O salão anterior fica soterrado |
| Segredo | Uma parede trincada entre as duas portas | Uma terceira sala, sem guardião à vista | Notar e quebrar, ou seguir | Uma vantagem extra |
| Confronto | O teto abre para o ninho | Moltres | — | — |

- Vantagens propostas, até o fim da run: +10% de dano, +15% de vida máxima, −8% de recarga ou +10% de velocidade.
- Os guardiões usam o motor de kits (`gyms.gd`, `gym_mon.gd`) com golpes já existentes.
- A troca de salão segue `arena_league.gd`, que já muda ambiente e elenco no meio da run.

**Moltres, a última subida.** Regra: o fogo consome a arena, e as cinzas mostram onde é seguro pisar.
- Fase 1: trilhas de fogo que se apagam em cinza; pisar na cinza protege do próximo incêndio.
- Fase 2: colunas de lava sobem em sequência; o vento das asas empurra o jogador para elas.
- Fase 3: ele cai, vira brasa e renasce uma vez com 20% da vida **(p)**; causar dano à brasa reduz esse valor. Assinatura:
  o sol desce sobre a arena, com refúgio na sombra das colunas.
- Janela de punição: depois de cada voo rasante, as asas se apagam por um instante.

### 6.5 Entrada e arena das aves (Fable 5.2)
Uma tarefa por ave, depois que a lógica do chefe estiver pronta. O subagente recebe a frase da fase, a regra do chefe, a
colisão e as capturas do mapa já desenhado, e entrega nesta ordem:
1. **Roteiro** em `docs/plans/`: a cena em batidas, com tempo, câmera, som e o motivo do mapa que leva até a arena.
2. **Arena** de raio 832 px **(p)**, com marcos próprios, borda legível e peças que participam da luta.
3. **Animação de entrada**, que termina com a câmera e o controle devolvidos antes do primeiro perigo.
4. Capturas em sequência e comparação com a arena da fenda, provando que são lugares diferentes.

Os efeitos dos golpes ficam com o Opus 5.6, sobre a arena pronta.

## 7. Recompensas

Na 1ª vitória em dificuldade que entrega prêmio (`site_gift`, regra atual: o Fácil guarda para depois).

| Local | Visual exclusivo **(p)** | Também **(p)** |
|---|---|---|
| Usina | Linha do Magnemite "Cobre" | 1 200 moedas e MT Elétrica |
| Safari | Kangaskhan "Savana" | 1 200 moedas e 1 ticket ×10 |
| Espuma | Lapras "Aurora" | 1 400 moedas e MT de Gelo |
| Vitória | Linha do Machop "Campeão" | 2 000 moedas e 1 ticket ×10 |

- Os visuais são **recolorações por paleta** das folhas existentes, geradas por script: mesma geometria e nenhum desenho de
  terceiros novo. `data/skins.json` é gerado por `tools/import_skins.js`, então os exclusivos do port ficam em arquivo próprio
  e são somados na carga; do contrário, a próxima importação os apagaria.
- O jogador ganha o visual mesmo sem ter o Pokémon; ele fica esperando.
- As MTs precisam existir em `data/tms.json` e não repetir as que outros locais já dão.

**Penas:** Zapdos, Articuno e Moltres deixam uma pena cada (`feather_*`, também itens-chave, dadas na vitória). Com as três,
o mapa-múndi mostra um boato de Johto. Nesta entrega é só a pista, sem conteúdo atrás.

## 8. Fatias

Cada fatia só começa com a anterior aceita. O visual de cada fase vai para subagente depois da lógica.

| Fatia | Entrega jogável | Principais arquivos |
|---|---|---|
| **S0** Itens-chave | Achar o Cartão no Assalto e ver a Usina ser revelada, ainda "em obras" | `key_items.*`, `regions.gd`, `save_game.gd`, `heist_event.gd`, `region_map_ui.gd`, `economy` |
| **S1** Usina | Fase e kit do Zapdos jogáveis, com arte provisória; final `legend` | `site_themes.json`, `run_director.gd`, final novo, kit |
| **S1v** (Opus 5.6) | Recorte aprovado, depois o mapa, os geradores e o Cartão | tema, terreno, decoração |
| **S1f** (Fable 5.2) | Roteiro, arena e entrada do Zapdos | arena e cena novas |
| **S1g** (Opus 5.6) | Desenho dos golpes do Zapdos | atlas de motivos e shader do chefe |
| **S2 / S2v** Safari | Dentes de Ouro e fase de captura | `prop_stream.gd`, `ally_capture.gd` |
| **S3 / v / f / g** Espuma | Redemoinho, gelo, canais e Articuno | `map_mechanics.*`, `site_event.gd` |
| **S4 / v / f / g** Vitória | Selos, portões e Moltres | `hive_event.gd`, `moon_dance.gd`, `marowak_event.gd`, `gyms.gd` |
| **S5** Fechamento | Penas, visuais exclusivos, calibragem e medição | dados |

A Usina vem primeiro porque o Assalto já existe e ela é a mais simples de mecânica: prova os itens-chave, o final
`legend` e a divisão entre Opus e Fable antes das fases maiores. S0 não
vai para release sozinha.

## 9. Critérios de aceite

**Sistema (S0)**
- [ ] Sem o item, o local fica fechado no jogo e no servidor; com ele, abre nos dois.
- [ ] O item permanece após derrota, abandono da run e reabertura do jogo.
- [ ] Um save antigo abre sem erro e sem itens; os 14 locais atuais mantêm o mesmo estado.
- [ ] A pista direta aparece após 3 runs válidas sem achar.
- [ ] Os testes de `economy.mjs` da seção 5.4 passam.

**Cada fase**
- [ ] O item pode ser obtido numa run normal, sem painel de desenvolvimento.
- [ ] A mecânica central muda uma decisão do jogador e não só a paleta.
- [ ] A virada da fase surpreende na primeira vez, mas tem aviso e saída legíveis.
- [ ] Arena, entrada, kit e vida da ave são diferentes dos da fenda, e a luta dura o alvo da seção 5.6.
- [ ] Nenhum objeto parece colado: contato, sombra, chão e profundidade conferidos em captura, por trás e pela frente.
- [ ] O final vence o local, a queda encerra a run e nada da arena sobra depois.
- [ ] Capturas na escala do jogo: chegada, horda densa com HUD, aviso, efeito e chefe.
- [ ] Check próprio da fase, determinístico, e suíte inteira sem falhas.
- [ ] `stress_horde` com `--site` da fase, duas vezes, comparado a um local especial atual; meta de 60 FPS da seção 1.6 do `CLAUDE.md`.
- [ ] O dono jogou e aprovou antes da fatia seguinte.

## 10. Riscos

| Risco | Tratamento |
|---|---|
| Release antes da função `economy` trava contas | Publicação da função como primeiro passo da release, com OK do dono |
| `run_checks.sh` aprovava saída com `_ok` mesmo em erro comum | Corrigido em S0: exige saída 0, linha de sucesso do check e nenhuma marca de falha. A suíte de base (335) passou inteira com a regra nova |
| Item impossível por terreno ou calendário | Check de alcance no ponto fixo; o redemoinho tem 2 chances por run |
| Arena de 832 px com efeitos grandes pesar | Medir na arena vazia, depois com o pior golpe; saída cedo nos shaders |
| Trabalho por fase cresceu (3 arenas, 3 entradas e 3 kits novos) | Uma fase por vez, com aprovação do dono em cada etapa |
| Final `legend` herdar regras da fenda | Tabela da seção 5.6 vira teste, principalmente queda e tempo |
| Quatro fases com cara de reskin | Frase da fase e revisão pela skill `criar-mapa` antes do visual |
| Gelo e correnteza irritarem no controle | Testar com o dono em S3 antes do visual; números nos dados |

## 11. Em aberto

- ~~Quais Pokémon recebem os visuais exclusivos~~ e ~~captura garantida ou chance~~: seguidas as recomendações (seção 17); o dono aprovou seguir sem responder às duas.
- Se o Safari deve ter horda reduzida ou nenhuma horda perto dos raros.
- Ordem em relação a craft e profissões, que estava à frente na fila.

## 12. Registro da S0 (2026-12-22)

**Pronto (lógica, dados e servidor)**
- `data/key_items.json` e `scripts/key_items.gd`: por ora só o Cartão da Usina. Os outros entram com a fase de cada um, porque
  os locais que eles abrem ainda não existem em `data/regions.json`.
- `regions.gd`: `requires.keys`, `Regions.knowledge` (desconhecido, boato, revelado) e `rumors`. O local secreto não conta em
  "N locais vencidos" até ser revelado e não aparece em "Libera", para não entregar a surpresa.
- Campo novo `wip`: a Usina é revelada, mas fica "Em obras" no jogo, no debug e no servidor até a S1.
- Assalto: recuperadas as moedas, o recruta volta, tropeça e deixa o cartão no chão. Sem ponto livre para ele, o cartão cai
  onde o Meowth caiu.
- Servidor: evento `key`, seção `key_items` calculada e `requires.keys` no começo da run. **Não publicado.**
- `paint_maps.py` ignora locais secretos: o mapa pintado e as trilhas saíram idênticos (mesmo hash).

**Desvio:** a revelação é marcada em `stats["reveal_<local>"]`, porque o servidor já aceita essa seção do cliente.

**Visual (Opus 5.6)**
- Cartão deitado no piso, com sombra e poça de luz pontilhada, e uma seta acima da horda. Serve para os próximos itens.
- Folhas novas `Run` e `Trip` do recruta (`tools/gen_grunt_sprites.py`). O cartão voa da mão e só vale ao tocar o chão.
- Mapa: pino de pedra (desconhecido), balão de pergaminho (boato) e névoa que abre em 9 quadros. Painel com bilhetes presos.
- Capturas: `docs/map-mechanics/segredo-*.png`; ferramenta: `tools/capture_secret_s0.gd`.

**Ajustes depois das capturas:** pino da Usina em [698, 178], para não tapar o prédio; a ficha em obras não mostra duração nem
chão padrão; o "???" não marca mais "VENÇA ANTES" no local que exige.

**Fica para depois:** ícone do item na faixa do achado (`hud_banner.gd` só mostra texto) e queda do recruta de frente ou de costas.

**Verificação:** total=336 falhas=0 tempo=368s na suíte inteira; `economy.mjs` passa.

## 13. Registro da S1 (2026-12-22)
Lógica da Usina e do Zapdos, com arte provisória. Nada foi publicado; ninguém jogou.

**Como ficou**
- **Final `legend`:** `data/legend_finales.json` tem a ficha no formato de um líder, com uma "equipe" de um só. `Gyms.legend_of`
  carrega; `GymBattle`, `GymMon` e `GymArena` são os mesmos dos ginásios, com raio por luta (`tiles`: 26 = 832 px).
  As próximas aves entram só com dados e uma mecânica de arena.
- **Geradores e apagão:** `power_grid.gd` (evento da run toda), `plant_generator.gd` e `plant_ball.gd`. Tiles fixos, a cerca de
  1 110 px do início, conferidos por busca em largura no terreno.
- **Arena:** `arena_plant.gd`, com 10 pilares e 18 cabos. Os golpes da rede usam o cast novo `arena`: o kit dá aviso, dano e
  pausa; a mecânica dá a forma.
- **Kit (9 golpes):** fase 1 Curto-Circuito, Mergulho Trovão, Bico Broca, Raio; fase 2 Polaridade, Descarga; fase 3 Apagão
  (abre a fase), Trovão, Descarga Total (abaixo de 25% da vida).
- **Escuridão variável:** `Atmosphere.dark_goal` e `player_light`, usados pelo apagão e pela fase 3.

**Desvios**
- O choque do gerador é `22 × vida da horda`; com 34 matava quase tudo num golpe.
- A Descarga Total só sai na fúria (25%), não em toda a fase 3, para ser o desfecho.
- No máximo 5 pilares queimados ao mesmo tempo: sempre sobra abrigo.

**Verificação**
- Suíte inteira: total=337 falhas=0 tempo=366s.
- Com o mapa completo: 336 de 337. A falha era do próprio `check_elite_four_lorelei`: janela de 26 quadros para avisos que hoje têm
  24, e sorteio sem semente. Corrigido nos cinco checks da Elite 4; repetidos 4 vezes cada.
- `check_power_plant.gd`: run inteira com vitória, e derrota com `-- --fall`.
- Bot em Fácil (seeds 1–3): morre aos 202, 133 e 173 s na Usina; 279, 152 e 172 s na Torre; 205, 145 e 302 s em Vermilion.
  Ele não chega ao Zapdos, então a duração da luta (meta de 3 a 4 min) **não foi medida**.
- Estresse com 1 000 inimigos, na Intel (a NVIDIA segue sem carregar), duas vezes: Usina 10,61 e 10,38 ms; Vermilion 10,54 e
  10,52 ms. A luta em si não foi medida.
- Capturas provisórias: `docs/map-mechanics/usina-provisoria-mapa.png` e `usina-provisoria-luta.png`
  (`tools/capture_power_plant.gd`).

**Contrato para o visual**
- S1v troca `_draw` de `plant_generator.gd` e `plant_ball.gd` e o tema `power_plant`; estado e tempos ficam.
- S1f troca o cartão (`GymIntro`) pela entrada e o piso, os pilares e o entorno da arena. Posições dos pilares, cabos e
  raio são de jogo.
- S1g troca `_draw_floor` de `arena_plant.gd` e as skins dos demais golpes. A faixa que fere é a que se vê.

### Recorte visual (S1v, 2026-12-23)
Trecho em volta do gerador 0 (tile 19,29), aprovado pelo dono. Folha: `docs/map-mechanics/usina-recorte.png`
(capturas soltas em `usina-recorte-*.png`). Ordem: chegada, apagado, parede; atrás, à frente, enchendo; ligado, choque,
horda; apagão, olhos do Voltorb, pavio.

- **Piso (`ground_style` 14, `shaders/terrain_plant.gdshaderinc`):** chapas compridas de aço esverdeado em fiadas
  desencontradas, contrapiso onde a chapa saiu, ferrugem que escorre das juntas e óleo. Vale para o mapa inteiro.
- **Cabos:** `scripts/plant_layout.gd` traça a rota da chegada até os quatro geradores e a grava nos canais B e A da textura
  de tiles. Ligar o gerador solta pulsos pelo cabo dele. Cumpre a "direção dos geradores" da tabela 6.1.
- **Parede:** galpão de telha metálica com cano, exaustor e porta de serviço; laje técnica no alto.
- **Peças altas:** transformador, painel, turbina e carretel, no lote de decoração, com base sólida no bloco de concreto e a
  máscara de profundidade da Liga. A luz delas acende com o setor.
- **Gerador:** o enrolamento acende de baixo para cima e 24 lâmpadas no piso marcam o raio de 70 px.
- **Bolas:** sprite fechado igual nas duas; os olhos e o pavio denunciam o Voltorb.
- Atlas: `assets/maps/power_plant.png`, de `tools/paint_power_plant.gd`.

**Medição** (Intel, 1 000 inimigos, duas vezes, na mesma rodada): na chegada, Usina 10,91 e 10,90 ms, Vermilion 11,05 e
11,01 ms. Junto ao gerador (`--at=624,1034`), Usina 12,91 e 12,24 ms, Vermilion 11,51 e 12,84 ms; ali a simulação difere
(1 938 contra 2 725 derrotas), porque as peças bloqueiam corpo e tiro.

**Checks:** `power_plant map_fx regions site_k6 gym_k5b gym_k3_run relief_depth cerulean elite_four key_items infinite_map
scenery`: 24, sem falhas. `check_relief_depth.gd` ganhou a Usina. A suíte inteira não foi rodada.

#### Mapa inteiro (segunda parte, 2026-12-23)
Folha: `docs/map-mechanics/usina-mapa.png`. Ordem: máquinas, caldeiras, comando; bombas, caldeiras e comando ligados; atrás da
caldeira, dois caminhos; duas áreas distantes, horda nas bombas. Capturas: `tools/capture_power_plant.gd -- --tour` (`--wide`
recua a câmara e tira o escuro).

- **Setores:** 0 casa de máquinas (o trecho aprovado); 1 caldeiras, tijolo com fuligem; 2 comando e linhas de saída, ladrilho
  creme e verde; 3 bombas e resfriamento, ripas de ferro sobre a água. Cada um com máquinas e ramais de cabo próprios.
- **Resto do mapa:** regiões de 22 tiles; o hash sorteia um de 8 conjuntos (depósito, pátio de cabos, linha de saída, casa de
  bombas, caldeira morta, máquinas paradas, comando abandonado, nave de colunas), só vestígios de chão ou nada. Peça perto de
  parede, cabo, altar ou baú não entra. Braçadeiras com sinaleira a cada sete tiles acendem com o gerador.
- **Correções do trecho:** o óleo é película (as juntas aparecem por baixo) com fio de luz e reflexos; a ferrugem para na junta e
  alterna três tons; atrás de máquina o jogador ganha contorno claro (`rim` em `relief_actor.gdshader`, só na Usina); a luz do
  setor é mais forte e bate também nas máquinas dele.
- **Fica como está:** os tiros passam por cima das máquinas. Cobri-los pediria ler a profundidade em todos os shaders de tiro e
  efeito, que são de todos os mapas e rodam por projétil.
- **Alcance:** `check_power_plant.gd` ganhou `_layout()`: em ±88 tiles, com 128 peças e 297 bases, os 24 pontos do anel de cada
  gerador são alcançáveis pelo jogador (raio 12) e pela horda (raio 16), nenhuma célula deixa o jogador a salvo e nenhuma peça
  de setor tampa altar ou baú. Espécies de corpo maior que 16 px não entram na conta.

**Medição** (Intel, 1 000 inimigos vivos, duas vezes, em série, setores apagados):

| Lugar | Usina (ms) | Vermilion (ms) |
|---|---|---|
| Chegada | 11,39 e 11,24 | 10,87 e 11,52 |
| Gerador 0 | 12,38 e 12,37 | |
| Gerador 1 | 12,56 e 12,40 | |
| Gerador 2 | 12,06 e 12,16 | |
| Gerador 3 | 12,38 e 12,29 | |
| Andando (`--walk=600,170`) | 11,31 e 11,50 | 10,91 e 10,59 |

Andando, o pior quadro do fluxo do mapa foi de 4,73 e 5,04 ms (Vermilion: 4,37 e 3,07).

**Checks:** os mesmos filtros do trecho, 24 checks, sem falhas. A suíte inteira e o bot não foram rodados. **Falta:** o Cartão.

### Arena e entrada (S1f, 2026-12-23)
Roteiro: `docs/plans/2026-12-23-zapdos-usina-entrada.md`. Folhas: `docs/map-mechanics/usina-zapdos-entrada.png`,
`usina-zapdos-arena.png` e `usina-zapdos-comparacao.png` (lado a lado com a fenda). Ninguém jogou.

- **Arena:** dentro de um dínamo. Borda de estator (bobinas de cobre e polos de aço), piso de chapa da Usina, convés do
  rotor no meio com o ninho (coletor de cobre, fios arrancados e penas), 18 canaletas de 44 px com barra de cobre, 10
  isoladores de porcelana com colar no piso. Quatro baias com o piso de cada setor do mapa e o terminal do gerador na borda;
  disjuntores ao norte, porta de serviço ao sul, exaustores a leste e oeste.
- **Geradores na luta:** cada gerador religado acende o terminal dele, o feixe de três fios do mapa até o pilar de dentro, o
  fio solto até o ninho e um quarto do coletor (gerador 0 a sudeste, 1 a sudoeste, 2 a noroeste, 3 a nordeste).
- **Pilares:** livre (porcelana creme, piloto verde), carregado (saias acesas em dois quadros, arcos, 12 lâmpadas correndo no
  colar), queimado (preto, rachado, fumaça, fuligem no piso). No Apagão ficam por cima do escuro o piloto de cada pilar,
  tachas de cobre nas canaletas e a brasa do ninho.
- **Entrada (9,4 s, pula após 0,8 s):** no lugar do cartão só nos finais `legend` que têm `scripts/intro_<mecânica>.gd`. As
  luzes caem, a câmera sobe ao ninho, os quatro alimentadores respondem e o rodapé conta ("2/4 · ZAPDOS −12% DE VIDA"), os
  olhos abrem, as asas abrem com a placa do nome, a regra é mostrada uma vez sem ferir, a câmera volta.
- **Arquivos:** `tools/paint_plant_arena.gd` → `assets/arena/plant/floor.png` e `pylon.png`;
  `shaders/plant_arena_floor.gdshader`; `scripts/plant_arena_art.gd`; `scripts/intro_plant.gd`; estilo `pylon` em
  `arena_block.gd`; `gym_battle.gd` escolhe a entrada; `legend_finales.json` troca o estilo da peça (`pylon`, altura 96, só
  desenho) e o shader do piso.

**Para quem desenha os golpes (S1g)**
- O repouso saiu de `arena_plant.gd`: `_draw_floor` agora só tem golpes (aviso e choque dos cabos, faixas da Polaridade,
  abrigo e clarão da Descarga Total, seta). O cabo em repouso e os quadrados de estado dos pilares foram removidos de lá; o
  estado dos pilares é do `PlantArenaArt`. Pode reescrever `_draw_floor` inteiro sem tocar no repouso.
- A canaleta pintada tem os 44 px de `cable_w` e vai de colar a colar: 58 px do centro de cada pilar. O traço provisório
  começa a 41,6 px (`HALF × 1,3`), por cima do colar.
- `PlantGrid` continua em z 5, acima da escuridão. O `PlantArenaArt` tem `FloorFx` (z −2) e `DarkFx` (z 5, criado antes do
  `PlantGrid`, portanto por baixo do aviso). As tachas do escuro são `C_STUD`, 2 × 2 px a cada 44 px: se brigarem com o
  aviso novo, é uma constante.
- A entrada usa o desenho de golpes de verdade: `show_cable(e, aviso, choque)` e `show_pillar(i, ligado)` em
  `arena_plant.gd` escrevem em `cable_warn`, `cable_live` e `pillar_state` com a árvore parada. O que a S1g desenhar para o
  cabo aparece na entrada sem mais nada. Se `_draw_floor` passar a depender de `_body` ou `_player` para o cabo, a entrada
  precisa deles nulos.
- O cobre da barra em repouso é propositalmente apagado (`C[0..2]`); âmbar e amarelo ficam livres para aviso e choque.
- O piso tem classes acesas no alfa da metade direita de `floor.png` (cabeçalho de `paint_plant_arena.gd`): dá para acender
  mais coisas pelo shader sem custo.

**Medição** (Intel, `capture_power_plant.gd -- --bench`, 300 quadros por caso, em série, duas vezes; Zapdos e jogador presos
no mesmo ponto):

| Caso | Antes (ms) | Depois (ms) |
|---|---|---|
| Repouso | 5,74 e 5,73 | 5,22 e 5,83 |
| Polaridade | 5,60 e 5,56 | 5,24 e 5,27 |
| Apagão + Curto-Circuito | 5,66 e 5,81 | 5,24 e 5,20 |

Chamadas de desenho: 70 antes, 60 depois. O piso passou de shader procedural a duas leituras de textura.

**Checks:** `tools/run_checks.sh power_plant gym_k5b gym_kits gym_moves arena_props elite_four boss_true_damage relief_depth`: 14 checks, sem falhas (194 s). `check_power_plant.gd` ganhou a entrada: começa no lugar do cartão com a contagem da run, não pula antes de 0,8 s, mostra o choque e o pilar carregado sem ferir (jogador mortal), termina sozinha aos 9,4 s, devolve câmera, HUD, luz, cabos e pilares; tocada de novo, pula com a tecla; o Zapdos da cena sai quando o de verdade nasce. `-- --fall` também passa. A suíte inteira, o estresse de horda e o bot não foram rodados.

**Pontos fracos e pendências**
- O poleiro do Zapdos ([0, −9] tiles) fica fora da tela quando a câmera volta ao jogador: o nascimento de verdade não é
  visto, só a seta. A cena o mostra voando para lá.
- A faixa "A energia corre para o ninho!" aparece depois da entrada, quando a HUD volta, e já não combina.
- Peças giradas a 45° (terminais, feixes) têm serrilhado de pixel; as retas estão limpas.
- A escala 2,1 do Zapdos (dado da S1) não é inteira: o sprite da cena tem pixels desiguais, como o da luta.
- Sem música própria; a cena usa só sons da pasta `assets/audio/zapdos` e nenhum laço de tema.
- Tiros do jogador passam por cima dos pilares (igual às máquinas do mapa).

**Ajustes da sessão principal depois da S1f:** o Zapdos começa junto do ninho (`enter` [0, 2], `player` [0, 6]) para ser visto quando a
câmera volta; saiu a faixa "A energia corre para o ninho!", repetida depois da cena. Suíte inteira antes deles: 337, 0 falhas.

### Golpes (S1g, 2026-12-23)

Os 9 golpes têm desenho próprio, no método da Elite 4 (atlas de motivos; aviso, golpe e eco). Nenhum número, tempo, forma de
dano ou regra da IA mudou. O dono ainda não viu.

| Golpe | O que se vê |
|---|---|
| Curto-Circuito | A corrente enche a canaleta de 44 px, com setas no sentido dela e uma estrela na frente; no choque, raio de parede a parede; no eco, cobre em brasa. Um losango marca o pilar que vai carregar |
| Polaridade | O piso vira chapas: **+** âmbar grande na faixa que vai ferir (a carga fecha da moldura para o sinal), **−** verde-água pequeno na segura |
| Apagão | As lâmpadas dos pilares estouram em sequência e o breu fecha em volta do jogador; ficam os olhos do Zapdos |
| Descarga Total | A carga corre para o Zapdos. Atrás de cada pilar inteiro, faixa verde-água com escudo; seta até a mais perto; escudo com visto sobre o jogador abrigado. No escuro, a batida acende a arena inteira |
| Mergulho Trovão | Sombra de ave de rapina que cresce, três talhos de garra e o raio; uma centelha corre do impacto ao cabo que vai energizar |
| Bico Broca | Broca de aço presa ao bico, fantasma dela na pista, aparas e sulco |
| Raio | Lança com farpas que enche a faixa; penas caem no eco |
| Descarga | Leque de penas elétricas que parte em roda; a saída é verde-água |
| Trovão | Raio-lâmina maciço que cai do alto e crava na chapa |

- **Cores:** cobre e âmbar = aviso; amarelo com miolo branco = fere; verde-água = seguro.
- **Onde está:** `scripts/plant_moves_art.gd` (rede, olhos, setas, batida no pilar), `shaders/plant_grid.gdshader`,
  `plant_blast.gdshader`, `gym_plant.gdshaderinc` (motor comum; lugar 12 de `GymMon`, só ele carrega o shader). Folhas geradas
  por `tools/make_plant_volt_motifs.py`.
- **No escuro** o desenho do piso sobe por cima do breu, com uma janela de 26 px em volta do jogador para ele não sumir.
- **Só visual no `GymMon`:** `knocked` (corpo tombado depois da batida) e o corpo 36 px mais baixo no Bico Broca.
- **Folhas:** `docs/map-mechanics/usina-zapdos-golpes.png` e `usina-zapdos-golpes-escuro.png`
  (`tools/capture_power_plant.gd -- --moves [--dark]` e `tools/plant_moves_sheet.py`).

Tempo de quadro (`--bench`, Intel RPL-P, 299 quadros, média de duas execuções; a NVIDIA não estava disponível):

| Caso | Antes (ms) | Depois (ms) | Diferença |
|---|---|---|---|
| Repouso | 5,04 | 5,16 | +0,12 |
| Polaridade | 5,27 | 5,36 | +0,09 |
| Escuro com Curto-Circuito | 5,16 | 5,19 | +0,03 |
| Descarga Total | 5,16 | 5,65 | +0,49 |
| Roda de penas | 5,55 | 5,63 | +0,08 |

**Fechamento da S1:** suíte inteira com mapa, arena, entrada e golpes: total=337 falhas=0 tempo=356s. Falta o dono jogar.

## 14. Registro da S2 (2026-12-23)
Lógica da Zona Safari, com arte provisória. O dono mandou seguir para esta fatia sem relatar uma partida na Usina. Nada foi
publicado nem commitado.

**Como ficou**
- **Dentes de Ouro:** `key_spot.gd`, tile fixo (-110, 11) da Floresta, a 3 540 px do início. Existe só com Fuchsia vencido.
- **Caça:** `safari_hunt.gd` (evento da run toda), `safari_rare.gd`, `safari_bait.gd` e `safari_herd.gd`. Teclas: C Safari Ball,
  Z isca, X pedra; no controle, LB e RB. Números em `site_themes.json`, `events.safari_hunt`.
- **Áreas:** Savana, Beira do lago e Mata alta, uma ativa por vez, 200 s cada. Raros só saem nela.
- **Manada:** a faixa segue o jogador até 0,8 s antes; a isca vira a manada, também depois da trava.
- **Chefe:** o último raro que escapou (por tempo, por pedra ou soltando-se da bola); sem fuga, Tauros. `legend_finales.json`
  ganhou `variants`, e `Gyms.pick_legend` escolhe. Arena de 640 px; a investida que bate numa rocha derruba o raro por 2,6 s.
- **Horda 25% menor:** `SiteTheme.horde_k`, no goteio, na maré e no teto de vivos. Responde ao item em aberto da seção 11.

**Desvios**
- Chegar perto de um raro acordado gasta o tempo dele 3 vezes mais rápido: é a "pressa espanta" da frase da fase.
- Regra da rocha derrubar o chefe: não estava na seção 6.2.
- Cercas ainda não existem, nem inteiras nem derrubadas: ficam para a S2v.

**Verificação**
- `check_key_spot`, `check_safari` e `check_safari_boss` (este com os cinco chefes, `--dex=`, e a derrota, `--fall`); `economy.mjs`.
- Suíte inteira com a lógica da S2: total=340 falhas=0 tempo=368s.
- Bot em Fácil (seeds 1–3): morre aos 212, 163 e 184 s na Safari; na Usina, vive os 600 s, 142 e 153 s. Não chega ao chefe:
  a duração da luta **não foi medida**. O bot também não usa isca, pedra nem bola.
- Estresse com 1 000 inimigos, na Intel, duas vezes: Safari 9,88 e 10,35 ms; Usina 10,20 e 10,17 ms.
- Captura provisória: `docs/map-mechanics/safari-provisoria.png` (`tools/capture_safari.gd`).

**Contrato para o visual (S2v)**
- Trocar o desenho de `KeySpot`, `SafariRare` (capim mexendo, comendo, atordoado), `SafariBait`, `SafariHerd`, o placar de
  `SafariHunt._draw_hud`, o tema `safari_zone`, o piso e as rochas do recinto e os golpes dos cinco chefes. Números, tempos,
  áreas e formas de dano ficam.

### Recorte visual (S2v, 2026-12-23)
Trecho em volta da primeira área, para o dono aprovar antes do resto. Pranchas em `docs/map-mechanics/`: `safari-recorte.png`,
`safari-recorte-caca.png` e `safari-recorte-profundidade.png` (`tools/capture_safari.gd -- --recorte` e `tools/safari_sheet.py`).

**Como ficou**
- **Chão:** estilo 15 (`terrain_safari.gdshaderinc`): capim seco, terra batida com cascos, barro rachado na margem e barranco de
  arenito. O estilo, as árvores e os capinzais saem do ruído do terreno e já valem no mapa inteiro; peças de lugar fixo (porteira,
  cercas, torre, ossada) só no trecho.
- **Peças:** `scripts/safari_layout.gd`, atlas de `tools/paint_safari.gd`, desenho em lote no `SceneryDeco`. As árvores são as de
  sempre no lugar e na colisão. São 51 bases novas, só em cerca, porteira e torre.
- **Capim:** cobre no máximo a metade de baixo de qualquer corpo (canal G do campo de profundidade); não bloqueia nem freia.
- **Caça:** `safari_rare_view.gd` tem um desenho por estado, e as estrelas só aparecem com o raro atordoado. A faixa da manada é
  `safari_herd_lane.gdshader`, na largura exata do dano. Placar com ícones, recarga e seta de área.

**Verificação**
- `tools/run_checks.sh safari key_spot power_plant relief_depth map_fx specials chests viridian`: total=17 falhas=0. Novo:
  `check_safari_layout` (altar, baú, áreas e bolsos); `check_relief_depth` ganhou a Safari.
- Estresse com 1 000 inimigos, na Intel, em série: 11,03 e 11,10 ms (antes 9,88 e 10,35): **cerca de 1 ms mais caro**. Usina na
  mesma sessão: 10,65 e 10,63 ms. Andando, o pior quadro do fluxo do mapa foi 7,45 ms (Usina 5,91; Floresta 4,58), uma medida cada.
- A suíte inteira não foi rodada.

**Falta:** outras duas áreas, KeySpot, cercas derrubadas, recinto e golpes dos chefes.

### Mapa inteiro (S2v, 2026-12-23)

- **Ambientes** (`safari_layout.gd`): savana; beira do lago (píer quebrado, bote, casa de barcos, bebedouro, juncos e
  papiros, barro rachado); mata alta (capim escuro, figueiras e paineiras, cupinzeiros-catedral, esconderijo, tronco caído).
  Longe das áreas, uma região a cada 22 tiles sorteia um de oito marcos (baobá, curral, acampamento, jipe, cata-vento,
  matacões, ossada, cupinzeiros) ou fica vazia (30%).
- **Trecho corrigido**: contorno de barranco, margem e trilha quebrado por ruído; isca ao lado do raro, com uma fruta a menos
  por mordida, só enquanto ele come; jogador com contorno claro e corpo a meia tinta por cima da horda (`body_halo.gd`, só na
  Safari), e capim mais apagado perto dele.
- **Cercas**: a manada derruba a que pisa. Desenho e base mudam no mesmo tick, a navegação da horda abre na leitura seguinte
  das bases (até 0,35 s) e o destroço fica até a run seguinte. Rota, velocidade e dano da manada não mudam.
- **Dentes de Ouro**: cova em cinco passos (`tools/paint_key_spot.gd`), facho pontilhado, contas de progresso, terra no ar e
  ícones no padrão do Cartão. No mapa de Kanto, o pino da Safari foi de (490, 420) para (460, 420), sobre a reserva pintada, e
  a plaquinha passou para a direita.
- **Custo** (Intel RPL-P, estresse de 1.000 inimigos, duas vezes intercaladas): Safari 11,00 e 10,74 ms; Usina 12,21 e
  11,26 ms. Antes da mudança, na mesma máquina: Safari 10,84 e 10,89; Usina 10,68 e 10,80. As mortes na Safari foram de 1.555
  para 1.056, porque o cenário mudou a simulação: antes e depois não são a mesma carga. Dentro das áreas: savana 11,99, lago
  11,87 e mata 12,79 ms (uma medição cada; Usina na área dela, 11,99). Pior quadro de geração andando: 3,9 e 4,2 ms (Usina
  5,9 e 6,4), com o carimbo da profundidade em etapas.
- **Suíte inteira** com o mapa completo: total=342 falhas=0 tempo=419s.
- **Checks**: `check_safari_layout` cobre 352 × 352 tiles; `check_safari_fences` é novo; `check_relief_depth` confere as 14
  peças altas. Floresta (dois pontos longe dos Dentes), Usina e ginásio de Cerulean: capturas idênticas, pixel a pixel.
- Pranchas: `docs/map-mechanics/safari-mapa.png`, `safari-cercas.png`, `dentes-de-ouro.png`.

### Recinto e golpes (S2v, 2026-12-23)

- **Recinto** (`paddock_arena_art.gd`, `paddock_floor.gdshader`, atlas de `tools/paint_paddock_arena.py`): terra pisada com
  cascos, capim ralo, cerca de troncos e a savana por trás. Rocha em três desenhos: inteira; batida (trinca clara e pó);
  descansando (escombro cinza e baixo). **As oito rochas agora são desenhadas e sólidas**: antes, sem `pieces` em
  `legend_finales.json`, só existiam na conta da queda. Posições, raio, 2,6 s e 16 s não mudaram.
- **Golpes** (20 desenhos em `gym_safari.gdshaderinc`; atlas de `tools/make_safari_motifs.py`, 89 motivos, 44 vindos do Brock):
  contorno exato com o desenho do que vem, impacto, eco de 0,45 s que não fere e pose do corpo. Sem nó por perigo. O shader é
  aquecido no cartão, que ganhou fundo de savana (`intro_paddock.gd`).
- **Contorno do jogador**: só com cerca de um terço do corpo tampado por horda, chefe, rocha ou árvore; entra e sai em ~0,11 s.
- **Mata alta**: capim cobre 4 a 7 px de arte do corpo (era 8 a 12); quem pisa nele clareia e ganha um fio claro.
- **Dentes de Ouro**: facho em fios de 1 px de arte.
- **Custo da luta** (Intel RPL-P, duas vezes, média dos golpes por rodada): 4,5 a 5,4 ms; com o visual antigo, 5,2 a 5,4. Dentro
  da meta de +0,6 ms.
- **Estresse** (duas vezes, código final): Safari 12,49 e 12,88 ms (antes 11,82 e 11,74); Usina, sem mudança, 12,90 e 12,72 (antes
  12,55 e 12,72). Mesmas mortes e nós. Ligando e desligando o realce e o contorno na mesma hora, três vezes: 11,99 com tudo,
  12,23 sem o realce, 12,22 sem o contorno. A diferença contra o antes é variação entre rodadas.
- **Mata alta, não reduzida**: 14,63 e 14,84 ms (antes 13,36 e 14,56). O excesso é de CPU, em `horde_system.gd`: 9,7 ms por
  quadro contra 7,0 na chegada. Esconder chão ou peças não baixa o quadro. O código é o de todos os mapas; ficou fora da fatia.
- **Checks**: `tools/run_checks.sh safari key_spot power_plant relief_depth map_fx gym elite_four legend`, total=39 falhas=0;
  `check_safari_boss` com os cinco raros e com `--fall`, OK. Suíte inteira no fechamento: total=342 falhas=0 tempo=430s.
- Pranchas: `docs/map-mechanics/safari-recinto.png`, `safari-golpes-*.png` (cinco) e `safari-ajustes.png`, com
  `tools/capture_safari_boss.gd` e `tools/safari_boss_sheet.py`.

## 15. Registro da S3 (2026-12-23)

Lógica, dados, colisão, checks e servidor das Ilhas Espuma. O desenho era provisório (`docs/map-mechanics/espuma-provisoria.png`):
o trecho em pixel art, do Opus 5.6, está em "Recorte visual (S3v)"; a arena com a entrada do Articuno é do Fable 5.2.

**Carta das Marés** (`scripts/tide_whirl.gd`, `data/key_items.json` `whirl`): redemoinho aos 150 e 300 s, por 25 s, num lago com
margem alcançável a pé a 500–900 px. Encostar na margem marcada puxa. O boato vem de Cinnabar.

**Fase** (`scripts/seafoam_layout.gd`, `seafoam_tide.gd`, `seafoam_rock.gd`; números em `events.seafoam_tide`)

| Peça | Como ficou |
|---|---|
| Canais | 3, em volta da chegada (norte para leste; leste e oeste para o sul), 70 px/s. Ao sul não há canal: a horda a pé só vem por lá |
| Pedras | 3, em trilho reto; 62 px/s; na beira caem sozinhas (a corrente tirava o jogador do alinhamento). Represado, o canal vira chão de gelo rio abaixo |
| Gelo | Inverter a direção leva 0,35 s; Gelo tem firmeza, quem está no ar não sente |
| Gelo fino | Os lagos do sorteio. 3 estágios (nova passada ou 0,45 s parado) e abre. Aguenta com chefe vivo ou a menos de 14 s de chegar |
| Galeria | Gruta fechada longe do mapa, corrente de 120 px/s (−30% por canal represado), um baú grande por run, subida com 1,4 s no anel. A subida espera chefe vivo; a 14 s do final a maré devolve o jogador |

**Articuno** (`scripts/arena_frost.gd`, `legend_finales.json`): 110 000 de vida, 9 golpes, raio 832 px, 5 poças, 3 zonas de gelo, 4
muralhas. A rajada congela a faixa e fecha poças; muralha no caminho segura a rajada e quebra; investida ou pouso na muralha dá 3 s
de Exposto; o Zero Absoluto (aviso de 3,8 s) só poupa a até 80 px de água aberta, e sempre resta uma.

**Desvios do plano**
- A horda a pé **não entra** nos canais (`wall_foes`): é o "corrente cheia separa a horda" da tabela. Ela segue sem sentir o chão.
- As pedras represam o canal onde caem, e não descem pelos buracos; o efeito na galeria é a corrente mais fraca.
- A janela de punição é a queda na muralha e a recuperação dos golpes, não um pouso para recongelar.
- As pegadas da nevasca ficam para o visual.

**Verificação**
- `check_tide_whirl`, `check_seafoam`, `check_seafoam_boss` (e `--fall`): OK. Área: 17 checks, 0 falhas. `economy.mjs`: OK.
- Bot em Fácil (seeds 1–3): morre aos 200, 141 e 172 s (Usina: 202, 133 e 173). Não chega ao chefe: a duração da luta não foi medida.
- Estresse com 1 000 inimigos, na Intel, intercalado com a Usina: Espuma 15,53, 14,34, 13,29 e 13,73 ms; Usina 13,19, 18,01, 12,77 e
  13,56. Outra compilação disputava a máquina, e a Usina sem mudança variou 5 ms: não há diferença clara, mas a medição precisa ser
  refeita com a máquina livre, antes de julgar o custo do visual.
- Suíte inteira: total=345 falhas=1 (446 s). A falha era real: as ilhas usavam o chão 13 da Caverna Cerúlea como provisório
  (`check_cerulean_cave_data`). Passaram ao estilo próprio, 16; até o visual, ele cai no chão padrão do shader.

### Recorte visual (S3v, 2026-12-23)

Trecho para aprovação: a chegada (tiles x −30..34, y −32..24) e um pedaço da galeria. Chão, parede e água já valem no mapa
inteiro; as peças de lugar fixo, só no trecho. Pranchas em `docs/map-mechanics/`: `espuma-recorte.png` (lugar),
`espuma-recorte-gelo.png` (gelo fino, pedra e canal, galeria) e `espuma-recorte-profundidade.png`.

**Motivo.** Uma calçada de basalto hexagonal (como a dos costões vulcânicos) que afunda em areia preta na maré baixa, com um
veleiro que o gelo prendeu. Rocha e areia são quentes e escuras; **só gelo e água são frios**, e é isso que separa chão firme de
chão perigoso sem HUD. Não há o piso azul da Lorelei nem os veios de cristal da Cerúlea.

| Elemento | Como ficou |
|---|---|
| Chão (`shaders/terrain_seafoam.gdshaderinc`, estilo 16) | Colunas de basalto, areia com ondinhas, sal, poças. Gelo grosso leitoso com riscos de brilho; gelo fino em placas, com o mar escuro embaixo |
| Parede | Órgão de colunas de pés desencontrados, linha de cracas e limo, pingentes em feixes |
| Canais | Espuma com cabeça clara e cauda, na velocidade da correnteza (35 px de arte/s; 60 na galeria), leste ou sul. No encontro de dois canais a água ferve; no fim, some sob uma laje |
| Represado | O gelo desce o canal a 330 px de arte/s a partir da pedra. Só o desenho: a colisão muda na hora |
| Rachaduras | 1: estrela branca; 2: tile solto em cacos; 3: buraco com dentes de gelo e água preta. Passam da borda do tile |
| Pedras | Bloco de granito claro, a única peça bege. Sulco com setas em V que acendem com o jogador a 230 px; o que ela já andou fica raspado |
| Peças | 9 tipos altos e 6 baixos, 64 no total (`scripts/seafoam_art.gd`; atlas de `tools/paint_seafoam.gd`) |
| Subida da galeria (`scripts/seafoam_lift.gd`) | Bacia de 16 colunas do tamanho exato do anel, sob um facho de luz. As pedras acendem uma a uma e a água ferve do centro para fora nos 1,4 s |

Marcas por tile no canal A de `map_tex` (`SeafoamArt.mark`): estágio da rachadura, canal e galeria. A silhueta da pedra anda no
campo de profundidade (`ReliefField.move_guest`). O contorno do jogador (S2v) vale aqui. Névoa macia e vaga-lumes de lagoa foram
desligados no local. O desenho provisório (`_draw_decal`, `seafoam_rock._draw`) saiu. Regras, números e tiles não mudaram.

**Verificação**
- `run_checks.sh seafoam tide_whirl safari power_plant relief_depth map_fx cerulean`: 15 checks, 0 falhas (22 s). A suíte inteira não foi rodada.
- `check_seafoam_layout` (novo): peças em chão firme, longe de trilho, margem, gelo fino, altar, baú e pontos da galeria; 0 células
  fechadas e 0 a salvo da horda, na chegada e nos dois lados da galeria. `check_relief_depth` ganhou o caso das ilhas.
- Estresse (Intel, 1 000 inimigos, em série, intercalado, carga da máquina 0,9–1,7 nas duas rodadas):

| | Ilhas Espuma (média / p95, ms) | Usina |
|---|---|---|
| Antes | 12,22 / 17,20 e 13,16 / 19,00 | 12,52 / 19,30 e 12,63 / 19,89 |
| Depois | 14,54 / 20,30 e 14,76 / 20,58 | 12,51 / 19,54 e 11,99 / 18,76 |

  O recorte custa cerca de **2 ms** e a fase fica uns 2,4 ms acima da Usina. O custo não é do chão (trocado por uma cor lisa, deu o
  mesmo: 14,63 e 14,16), e sim das **bases sólidas** na chegada, com a horda espremida entre elas (sem as bases: 13,02 e 12,64).
  Usar menos bases, maiores, não ajudou (14,0 a 15,2) e foi desfeito.
  As mortes do teste mudaram um pouco (2 715 antes, 2 681 depois), porque agora há obstáculos.
- Nas capturas, a pedra do norte foi adiantada pela ferramenta; a do leste foi empurrada andando, até cair.
- Não verificado: uma run jogada por gente, outro protagonista além do Charmander e outra placa de vídeo.

**Pontos fracos**
- A fase passou do orçamento da Usina. Para voltar, o caminho é abrir a chegada (menos peças perto do centro).
- O gelo fino que o sorteio põe na beira de rocha abre num buraco estreito, cortado pela margem.
- As margens dos canais são retas, porque seguem os tiles; só a borda é irregular.
- O texto de estado do jogador (ESCORREGANDO, GELO FINO) continua nas capturas "sem HUD".
- Peças repetidas: o degrau de colunas aparece 9 vezes e o órgão, 6, sem variação nem espelho.
- Fora do trecho o mapa tem chão, parede e água prontos, mas nenhuma peça.

### Mapa inteiro (S3v, 2026-12-23)

O recorte aprovado, corrigido e levado ao mapa todo. Pranchas em `docs/map-mechanics/`: `espuma-mapa.png` (lugares),
`espuma-ajustes.png` (antes e depois) e `espuma-redemoinho.png` (redemoinho, ícone, fim de run e mapa de Kanto).
Regras, números e tiles de `SeafoamLayout` não mudaram.

**Correções**

| Ponto fraco | O que mudou |
|---|---|
| Custo | No miolo só o naufrágio é sólido, mais um órgão a nordeste. `ReliefField.blocks` lê as bases por célula em vez de percorrer a lista: mesmo resultado (mortes e nós iguais no estresse), vale para todos os mapas |
| Jogador coberto | `BodyHalo` só nas Ilhas: fio dourado e corpo a 86% (era branco e 55%, que sumia no gelo). A Safari continua com o dela |
| Peças repetidas | 20 peças novas no atlas, desenhadas com a luz do alto à esquerda, sem espelhar. O basalto tem 7 perfis: órgão, 2 grupos de colunas, chaminé, 2 degraus e colunas tombadas |
| Margens retas | Enseadas de até 3 px de arte (6 px de mundo) para cada lado, plataforma de gelo onde o gelo chega à água, colunas afogadas no raso, remansos de espuma |
| Buraco na beira da rocha | Do lado da pedra não há mais dentes: a água vai até ela, com linha de tinta e espuma. Do lado do gelo o dente come até 3 px do vizinho |

**Lugares.** O mapa se divide em regiões de 38 tiles (`SeafoamArt.biome`, função pura do tile), com chão comum entre elas.
Nenhuma repete a vizinha. Cada uma tem chão, marco e três conjuntos de peças (`SETS`); a peça só entra onde há chão livre (`fits`).

| Lugar | Chão | Marco |
|---|---|---|
| Cemitério de barcos | Areia ferrugem | Popa, proa ou casco virado |
| Jardim de coral | Crosta de alga rosa e roxa | Coral-cérebro, leque ou galhada |
| Órgão de basalto | Colunas largas e claras | Órgão, colunas ou chaminé |
| Praia de espuma | Areia clara, com a maré indo e vindo | Baleia (costelas e crânio) ou concha |
| Floresta de gelo | Colunas com geada na borda | Colunas e pingentes de gelo |

As pedras do norte, leste e oeste e a galeria inteira (queda, baú, subida) ganharam peças de lugar fixo (`PLACED`).
Montar uma região custa 8 ms em média; `SeafoamArt.warm` faz isso aos poucos, antes de a janela chegar. Andando a 300 px/s, o pior
quadro do fluxo do mapa é de 5,1–6,8 ms (sem esse preparo, 13–14 ms; Usina, 5,5–5,9 ms).

**Redemoinho de Cerulean** (`tide_whirl.gd`, `shaders/tide_whirl.gdshader`). Funil nas cores da piscina, com uma boia girando. A roda
da margem é um cordão de raia no raio exato da regra (46 px), com setas no piso molhado. Abre em 0,9 s e fecha em 0,7 s, dentro
dos 25 s. No puxão, uma cópia do jogador vai em espiral enquanto a tela escurece; na volta, a carta sobe por cima dele.
Tempos e regras são os mesmos.

**Carta das Marés.** Ícones `key_tide_chart` (fim de run e painel) e `key_tide_chart_floor` (a que sobe da água).

**Mapa de Kanto.** Em [300, 524] o número e o losango tapavam a ilha da esquerda e o selo OPCIONAL saía do quadro. O ponto foi para
[306, 537], logo abaixo das ilhas, com a plaquinha à direita. O arquivo do servidor foi reexportado e saiu igual.

**Verificação**
- `run_checks.sh seafoam tide_whirl key_ safari power_plant relief_depth map_fx cerulean regions gym_k5`: 33 checks, 0 falhas (42 s). A
  suíte inteira não foi rodada. Numa rodada anterior `check_relief_depth` falhou em paralelo e passou em série; depois passou em
  todas as vezes (três avulsas e a rodada final). A causa não foi achada.
- `check_seafoam_layout` cobre 144 regiões: 131 com peças, 13 sem lugar livre para o marco. Os cinco lugares aparecem, e há 0 células
  fechadas e 0 a salvo da horda na chegada, na galeria e em volta de uma região de cada tipo.
- Estresse (Intel, 1 000 inimigos, em série e intercalado), média / p95 em ms:

| Rodada (carga da máquina) | Ilhas Espuma | Usina |
|---|---|---|
| Antes (0,6–1,3) | 14,84 / 20,63 e 14,94 / 20,59 | 12,34 / 18,86 e 12,20 / 18,98 |
| Depois, final (2,6–3,8) | 13,00 / 18,91 e 12,42 / 18,03 | 11,47 / 17,65 e 12,51 / 19,45 |
| Depois, órgão distante (−3088, −2900) | 13,02 / 20,26 | — |

  A diferença para a Usina caiu de uns 2,6 ms para uns 0,7 ms. A carga da máquina variou entre as rodadas (as duas fases chegaram a
  16 ms juntas numa delas), então só vale comparar dentro da mesma rodada. As mortes foram de 2 681 para 2 421, porque os
  obstáculos mudaram.
- Compilar o shader do chão sem cache: 13,6 s (o do recorte, 16,4 s na mesma medição).
- Não verificado: run jogada por gente, outro protagonista, outra placa de vídeo, o redemoinho com a tela cheia de inimigos, e
  comparação pixel a pixel dos outros mapas (só os checks e a leitura do código).

**Pontos fracos**
- De longe, os canais ainda são faixas retas: o desvio de 6 px não esconde o traçado dos tiles.
- Uma em cada onze regiões fica só com o chão, sem peças.
- O buraco na beira da rocha continua com um tile de largura.
- O círculo do boato no painel encosta na borda de baixo do recorte do mapa.
- O custo que sobra é o caminho da horda. Em `flow_field.gd` daria para guardar o melhor vizinho por tile, sem mudar o resultado; não
  foi feito porque estava fora do pedido.

### Arena e entrada (S3f, 2026-12-23)

Roteiro, entrada e desenho da arena do Articuno (Fable 5.2). Regras, números, áreas e tempos da luta não mudaram. Pranchas em
`docs/map-mechanics/`: `espuma-articuno-entrada.png` (21 momentos e 3 variantes), `espuma-articuno-arena.png` (planta, passeio,
muralhas, gelo, fases, Zero Absoluto, vitória e derrota, com HUD) e `espuma-articuno-comparacao.png` (ao lado da fenda e do
Zapdos). Ninguém jogou.

**Roteiro: "A maré parada".** O lugar é o **Sorvedouro**: o fundo de um anfiteatro de colunas de basalto onde os três canais do
mapa acabam e a maré larga o que carrega. É o mesmo mundo, mais fundo: o paredão do norte é o órgão de colunas do mapa em
tamanho de penhasco, com a popa, o mastro e a ossada da baleia presos nos degraus; ao sul as colunas descem para um mar preto
com as cristas de espuma congeladas no lugar. Rocha e areia quentes, só gelo e água frios, como no mapa.

- **Por que surpreende:** o jogador passou a run mexendo na água (represar ou deixar correr), e a entrada mostra o que ele
  decidiu. Canal aberto chega ao Sorvedouro como maré rasa, e é essa água que o Articuno transforma no gelo que escorrega.
  Canal represado chega seco: leito de lama rachada, sem gelo. A sombra passa por cima e nada acontece.
- **Não é a fenda:** lá ele dorme dentro de uma cachoeira congelada numa gruta azul, e o gelo estoura. Aqui ele **vem de fora**,
  o lugar é escuro e quente, e o que congela é a água do mapa. Não há cachoeira, casulo, despertar nem clarão.
- **Não é o Zapdos:** lá a cena é um ninho no escuro que acende (luzes caem, olhos, clarão das asas). Aqui a luz não muda; o
  que muda é o movimento: a água corre, para, e vira chão. A conta do rodapé existe nas duas (geradores lá, canais aqui).

| Tempo (s) | Câmera | O que acontece | O que ensina |
|---|---|---|---|
| 0,0–2,1 | Do jogador para o norte, contra a corrente, até a boca do canal no paredão (0, −590) | A maré rasa dos canais abertos corre; som de correnteza e gotas | Os canais do mapa acabam aqui |
| 2,1–2,7 | Parada no norte | A água para no lugar (a espuma congela a pose), o som corta, começa a nevar | "A maré parada" |
| 2,7–4,3 | Desce com a sombra até o meio (0, +76) | A sombra das asas entra pelo norte; a zona de cada canal aberto vira gelo em 4 degraus (norte aos 3,1 s; leste e oeste aos 3,45 s). Rodapé: os três canais e a conta ("1 REPRESADO · 2 ZONAS DE GELO QUE ESCORREGA") | Canal aberto = gelo; represado = chão seco. Gelo escorrega |
| 4,3–5,3 | Meio | Ele desce do alto, no tamanho da luta, com a sombra encolhendo em três tamanhos | Onde ele começa (`enter`) |
| 5,3–6,9 | Meio, tranco de 4 px em 3 degraus | Asas, grito, anel de geada em 6 passos, placa do nome (laje de basalto com pingentes que crescem) | — |
| 6,9–8,9 | Meio | A junta da muralha B avisa, a muralha sobe (só desenho), a rajada em aviso sai dele e **para nela**; aos 8,5 s a faixa vira gelo e a muralha racha; aos 8,75 s quebra | Muralha segura a rajada e quebra; a rajada deixa gelo |
| 8,9–10,4 | Volta ao jogador | O abrigo de cada poça aberta aparece (anel do Zero Absoluto); rodapé "ZERO ABSOLUTO · SÓ A ÁGUA ABERTA ABRIGA"; as faixas abrem aos 9,5 s | Só a água aberta abriga |

Os tiros do jogador que já estavam no ar ficam escondidos durante a cena (`ShotSystem.visible`) e voltam como estavam; as
outras entradas não mudaram. Dura 10,4 s e pula depois de 0,8 s. A árvore fica parada e a mecânica não tica: nada fere. No fim e no pulo voltam câmera, gelo
(cópia de `ice`), canais, muralha, cacos e avisos; o Articuno da cena fica em `enter` até o de verdade nascer (0,6 s). Sons só da
pasta `assets/audio/articuno` (os da fenda); sem tema em laço.

**Arena**

| Elemento | Como ficou |
|---|---|
| Chão | Calçada de colunas hexagonais (a mesma grade do mapa, 13 px de arte), areia preta com ondinhas, areia clara junto da ossada, ferrugem junto dos cascos, crosta de alga ao sul, destroços rasos |
| Centro | **O ralo do Sorvedouro**, marco de chão sem colisão, com 264 px de mundo: sete anéis de colunas em espiral que descem para uma grade escura (cada degrau com a face clara de um lado e sombra do outro), sal seco nas beiras e três sulcos, um por canal, que entram retos e torcem com a espiral. Só tons do basalto e sal: não disputa com aviso. O Articuno pousa em cima dele |
| Borda | Norte e lados: penhasco de colunas em degraus (frente com luz à esquerda, cracas, pingentes), com popa, mastro, ossada, crânio e colunas de gelo do atlas do mapa em patamares, fora de onde se anda. Sul: colunas baixas que rareiam e somem no mar parado. Três bocas, uma por canal |
| Gelo (escorrega) | Placa leitosa azul-clara com o chão adivinhado embaixo e beira branca. **Cobre colunas inteiras**: cada hexágono pertence à célula de 64 px onde cai o meio dele, então a borda desenhada segue as juntas, a no máximo meia coluna (13 px de mundo) da célula real. Gelo novo fecha em 3 passos; gelo com prazo fica pontilhado em 3 degraus nos últimos 3 s |
| Poças (abrigam) | A margem deixou de seguir os hexágonos inteiros: é a borda das células com quinas arredondadas (raio 5 a 10 px de arte, um por quina) e uma ondulação própria de cada poça, de até 3,5 px. O desvio entre a água vista e a célula real fica em até ~8 px de arte (16 de mundo). O calçamento continua por baixo e desce em degraus: colunas afogadas claras, depois fundas, depois o poço; cada poça afunda depressa para um lado e tem o degrau largo do outro, e algumas colunas ainda põem a cabeça para fora. Pedra molhada escura na linha d'água. Congelada: gelo escuro vidrado com estrela de rachaduras. A silhueta por cima da névoa (`pools.png`) é a mesma |
| Canais do mapa | Aberto: a zona é gelo e um fio congelado vai da boca até ela. Represado: leito de lama clara rachada com sal na beira, fio seco, **sem gelo** |
| Muralhas | Crista de pressão de gelo do mar que rompe a junta do basalto (estilo `tidewall` da `ArenaBlock`): blocos de alturas e larguras diferentes, topo nevado em facetas, frente em duas facetas com o pé esverdeado, colunas de basalto arrancadas encostadas no pé. A silhueta passa até 8 px de arte da área sólida; colisão e células são as mesmas. No chão, enquanto está de pé: geada que se espalha da junta, lajes de basalto levantadas, lascas e sombra de contato. **Inteira**: alta e branca. **Rachada** (últimos 5 s): blocos mais baixos e baços, rachas escuras, pedaços caídos. **Quebrada**: só cacos baixos e basalto solto numa poça de degelo de borda irregular, por 9 s, derretendo no fim |
| Fase 2 | Neve pousa no canto de cima das colunas e nas cristas da areia; flocos leves |
| Fase 3 | Mais neve (nunca sobre gelo ou água, para o gelo continuar legível), flocos deitados pelo vento |
| Nevasca | A cor da névoa passou de quase branco (`#dcebf5`) para cinza-azulado (`#7f97ab`); a opacidade (0,8) e o raio de visão (230 px) são os dos dados. Por cima dela: **a água aberta de cada poça**, escura e pontilhada, e as pegadas do jogador (anel de 72; buraco escuro com a neve empurrada) |
| Zero Absoluto | No aviso, a poça aberta fica cheia e contornada por cima da névoa: é a única mancha escura da tela. Poça fechada não aparece. No impacto, uma geada pontilhada passa pelo chão em 4 degraus (não há clarão) |

**Arquivos**
- Novos: `tools/paint_frost_arena.py` → `assets/arena/frost/floor.png` (2 × 2 painéis: seco, gelo e dois de dados), `wall.png`,
  `rubble.png`, `pools.png`; `shaders/frost_arena_floor.gdshader`; `scripts/frost_arena_art.gd`; `scripts/intro_frost.gd`;
  `tools/frost_arena_sheet.py`.
- Mudados: `scripts/arena_frost.gd` (o `_draw_view` perdeu o chão; `zone_on`, `zone_cell`, `art`, ganchos da entrada);
  `scripts/arena_block.gd` (estilo `tidewall`); `scripts/gym_arena.gd` (`gate_style` dos dados; as outras arenas não têm a chave);
  `data/legend_finales.json` (`arenas.frost`: `floor.shader`, `floor.hall`, `gate_style`, `height.gate` 40 → 48, só desenho);
  `tools/capture_seafoam.gd` (`--intro`, `--arena`, `--fall`, `--bench`, `--dams=`); `tools/check_seafoam_boss.gd`.

**Para quem desenha os golpes**
- O que sobrou de provisório está em `arena_frost.gd`, `_draw_view` (nó `FrostView`, z −2): a faixa da rajada (`_gale_t`,
  `_gale_from`, `_gale_dir`, `_gale_len`, `_gale_w`) e o anel do abrigo no Zero Absoluto (`_zero_t`, `_zero_reach`). Pode
  reescrever inteiro. O aviso das muralhas é o `_draw_decal` comum da `GymArena` (cor `floor.warn`).
- A entrada usa esse desenho com a árvore parada: `show_gale` e `show_zero` só escrevem nesses campos. O que for desenhado
  a partir deles aparece na entrada sem mais nada; não dependa de `_physics_process`, de `_body` nem de `_player` para eles.
- Camadas: piso −3; `FrostView` −2 e, depois dele, `FloorFx` (cacos); `OverFx` em z 5, por cima da névoa (poças, pegadas,
  flocos). O que precisar ser visto na nevasca tem de ficar em z ≥ 5.
- Cores ocupadas: azul-claro com beira branca = gelo que escorrega; verde-mar escuro = água que abriga; bege = leito seco.
  Âmbar, amarelo e vermelho estão livres.
- Falta e é de golpe: seta para a poça aberta mais próxima quando ela está fora da tela; o anel de 80 px em volta da poça.
- `pools.png` tem a silhueta de cada poça (144 px de arte, meio = `pool_at`), pontilhada e cheia.
- O uniform `chill` do piso (geada do impacto) dispara quando `zeros` aumenta; `snow` segue a fase.

**Problema achado na regra (corrigido depois pela sessão principal: `_gale` decide as poças antes das células; a prancha já
mostra a poça fechada inteira):** em `_gale`, o laço da faixa congela primeiro as células que ela cobre e
só depois testa `pool_open(k)`. Se a faixa passou pelo meio da poça, o teste já dá fechada e o `freeze_pool` não roda: a poça
fica **meio congelada** (as células fora da faixa seguem como água, mas ela não abriga nem aparece por cima da névoa, e degela
em 14 s em vez de 26). Aparece em `rajada e poça fechada` da prancha. Basta guardar quais estavam abertas antes do laço.

**Medição** (Intel RPL-P, `capture_seafoam.gd -- --bench`, `--fixed-fps 60` sem vsync, em série; Articuno e jogador presos; a
entrada inteira e 299 quadros por caso; ms por quadro)

| Caso | Antes (13:57, carga 1,3–1,5) | Depois, execuções calmas |
|---|---|---|
| Entrada | 5,44 e 5,40 (cartão, 3,8 s) | 5,12, 4,59, 5,40 e 4,93 (cena, 10,4 s) |
| Repouso | 5,81 e 5,73 | 5,59 e 4,88 |
| Muralhas e rajada | 5,75 e 5,70 | 5,75, 4,96, 5,47 e 5,43 |
| Nevasca | 5,95 e 5,76 | 5,63, 5,78, 5,59 e 5,70 |
| Nevasca e Zero Absoluto | 5,77 e 5,80 | 5,77, 5,72 e 5,52 |

Depois dos ajustes de desenho (15:15, carga 1,9–2,8; só os dois casos pedidos, duas execuções em série): repouso 5,47 e 5,01;
muralhas e rajada 5,10 e 5,20.

Chamadas de desenho: 58 a 64 antes, 57 a 63 depois; 12 nós a mais. **A medição do depois não é limpa:** outros processos
disputavam a máquina (carga 1,1 a 3,6; uptime 16:27 a 16:38) e a mesma execução variou de 4,9 a 16 ms; não foi possível
refazer o antes sob a mesma carga. Não há sinal de custo acima do ruído, e as melhores execuções ficaram iguais ou abaixo do
antes. Achado à parte: o primeiro tiro de fogo que acerta algo monta o `FireFx` (76 `MultiMeshInstance2D` e os shaders) e trava
0,9 s; no teste isso cai dentro de um caso qualquer (numa run acontece muito antes do chefe). O relatório do teste agora conta
esses quadros à parte.

**Checks:** depois dos ajustes, `tools/run_checks.sh seafoam power_plant safari gym_intro arena_props relief_depth gym_k3`: 12
checks, 0 falhas (18 s); o check da entrada também confere que os tiros somem e voltam. Antes deles,
`tools/run_checks.sh seafoam power_plant safari legend articuno gym_battle gym_intro relief_depth`: 16 checks, 0 falhas (88 s). Mais `arena_props gym_k3 gym_k5b_run elite_four_kits` (5, 0 falhas) e `check_seafoam_boss -- --fall` (OK), por causa da
`ArenaBlock` e da `GymArena`. `check_seafoam_boss` ganhou a entrada: começa no lugar do cartão com os canais da run (norte
represado), não pula antes de 0,8 s, a água para e depois congela, a muralha sobe sem fechar a grade, a rajada deixa gelo e a
muralha racha, o abrigo aparece, termina sozinha aos 10,4 s; depois é tocada mais duas vezes e pulada com a tecla a 1,0 s e a
8,75 s (com gelo e cacos da regra em cena). Em cada fim confere câmera, `ice` igual à cópia, canais, muralha, cacos, avisos,
vida do jogador e HUD. Trocar o `ice_paste` por nada faz o check falhar ("o gelo volta ao que era"). A suíte inteira, o
estresse de horda e o bot não foram rodados.

**Ajustes pedidos na revisão (feitos):** muralhas como volume de gelo saído da junta, com chão em volta e três estados; poças
de margem própria; o ralo como marco do centro; tiros escondidos na entrada.

**Pontos fracos**
- As muralhas de pé (A e B) são vistas de ponta: ainda são uma barra comprida, agora de blocos. As colunas de basalto
  arrancadas têm 5 px de arte e quase somem na câmera da luta.
- As poças continuam com a área de um quadrado (ou cruz) de células; a margem é natural, mas o tamanho e a posição não.
- O ralo lê mais como calçamento de obra (tijolos em anel) do que como basalto natural.
- O penhasco, a parte mais imponente, só aparece no começo da entrada e quando a luta vai para a borda.
- Os avisos provisórios (faixa translúcida, anéis amarelos, aviso âmbar da muralha) destoam do resto até os golpes chegarem.
- Durante a entrada o parceiro ainda aparece andando.
- O texto do rodapé usa corpo 16 e a escala só cresce em múltiplos inteiros de 1280 × 720: em 1080p fica pequeno.
- A neve da fase 2 é pontilhada e pouco se nota fora da areia.
- A importação do projeto acusa dois erros que apareceram em todas as execuções (`Unrecognized UID uid://boq16uaukb2iq` e um
  recurso sem caminho); a origem não foi investigada.

**Não verificado:** run jogada por gente; os sons, de ouvido; outro protagonista (tipos Água e Gelo, quem voa); outra placa de
vídeo e outra resolução; a entrada com controle; a luta inteira com os golpes sorteados por cima do desenho novo.

#### Correção da rajada (2026-12-23)

A rajada congelava as células antes de decidir quais poças fechavam. Dois defeitos: poça meio congelada que não abrigava e,
pior, a última poça aberta podia fechar durante o Zero Absoluto, deixando o jogador sem abrigo. Agora `_gale` decide as poças
primeiro: a tocada fecha inteira; a que não fecha continua toda água. `check_seafoam_boss` cobre os dois casos e falha com o
código anterior.

### Golpes (S3g, 2026-12-23)

Desenho dos nove golpes do Articuno (Opus 5.6), no método da S1g: atlas de motivos, três tempos (aviso, golpe, eco), 12
quadros por segundo, grade de 2 px. Números, tempos, áreas, IA e regras não mudaram.

**Linguagem.** Aviso em brasa (a única cor quente sem dono na arena); golpe em gelo facetado de contorno quase preto; seguro
em verde-menta; eco em geada pontilhada. Nenhum aviso usa azul-claro com beira branca (gelo) nem verde-mar (água).

| Golpe | Aviso | Golpe | Eco |
|---|---|---|---|
| Rajada Congelante | cristas de vento em brasa correm a faixa, dentes de geada nas beiras; na muralha a faixa para e um escudo verde aparece nela | cristas de neve enchem a faixa e correm até o fim | lascas no gelo novo |
| Lança de Gelo | três lanças facetadas recuam no bico; fantasmas em brasa onde vão cravar | voam e cravam em fila | racham em cacos |
| Investida Glacial | a silhueta da ave corre a pista; com muralha no caminho, a pista acaba nela | proa de lascas no peito e dois sulcos das asas | sulcos, geada e penas |
| Mergulho | a sombra da ave cresce; na trava, quatro garras em brasa | garras de gelo cravam, rachas até a borda | garras somem, neve |
| Muralha de Gelo | contorno em brasa e blocos que rompem a junta do meio para as pontas, em quatro alturas | a muralha sobe | (a própria muralha) |
| Onda Gélida | crista que se junta em volta dele, rachas em brasa e o alcance; divisas verdes na brecha | anel de blocos que se abre | anel que se desfaz |
| Nevasca Branca | rolos de neve fecham de fora até o raio de visão | a névoa de sempre | na saída, a frente abre do jogador para fora |
| Granizo | pedra que desce girando sobre a sombra que cresce | esmaga e estilhaça | cova e cacos |
| Zero Absoluto | flocos crescem em todo o chão, viram placas que fecham de longe para a água, com as emendas em brasa; floco gigante sob ele | a placa fecha inteira, menos nos abrigos | placas se desfazem |

**Zero Absoluto, o que faltava.** O limite do abrigo (raio da poça + 80 px, a conta de `shelter_of`) é a linha onde pontas de
gelo encontram línguas de espuma. Escudo em cada poça aberta, seta em volta do jogador até a mais próxima, gota na borda da
tela quando ela está fora da vista e escudo com visto sobre quem está abrigado. A brasa acende uma vez e fica: nada pisca em
tela cheia.

**Exposto na muralha.** Estrela e blocos em arco na batida; depois, corpo caído e escuro, três estrelas girando e blocos em
volta até o fim dos 3 s.

**Arquivos.** Novos: `tools/make_frost_motifs.py`, `tools/frost_moves_sheet.py`, `assets/vfx/frost_{motifs,signs,fern}.png`,
`scripts/frost_moves_art.gd`, `shaders/{gym_hazard_frost,frost_gale,frost_zero}.gdshader`,
`shaders/{gym_frost,frost_moves_common}.gdshaderinc`. Alterados: `arena_frost.gd` (sai o desenho provisório; entra
`lane_stop`), `gym_mon.gd` (lugar 14 = FROST), `legend_hazard_art.gd`, `gym_arena.gd` (`own_warn`: a arena desenha o próprio
aviso), `frost_arena_art.gd` e `frost_arena_floor.gdshader` (sai o clarão de geada `chill`, que cobria também os abrigos),
`capture_seafoam.gd` (`--moves`, granizo no `--bench`), `check_seafoam_boss.gd`.

**Só no desenho:** a pista da investida é uma linha de dano 0; `thick` dela guarda onde o corpo vai bater. Antes o aviso
atravessava a muralha e a proa seguia até o jogador com o Articuno já caído.

**Pranchas:** `espuma-articuno-golpes.png`, `espuma-articuno-golpes-nevasca.png`; `espuma-articuno-entrada.png` refeita.

**Checks:** `seafoam power_plant safari legend articuno elite_four gym_`: 39, 0 falhas. Depois, `check_seafoam_boss` ganhou a
parada da pista na muralha e o sinal de caído; `seafoam` de novo: 3, 0 falhas.

**Medição** (`--bench`, `--fixed-fps 60`, 1280 × 720, Intel RPL-P, médias em ms, duas execuções; carga antes 0,76, depois
1,35 e 1,81):

| Caso | Antes | Depois | Diferença das médias |
|---|---|---|---|
| Entrada | 4,87 / 4,87 | 5,16 / 5,03 | +0,23 |
| Repouso | 5,62 / 5,61 | 5,50 / 5,54 | −0,10 |
| Rajada com muralhas | 5,56 / 5,65 | 5,77 / 5,63 | +0,10 |
| Nevasca | 5,68 / 5,55 | 5,73 / 5,95 | +0,23 |
| Nevasca com Zero Absoluto | 5,75 / 5,65 | 6,12 / 6,07 | +0,40 |
| Granizo na nevasca | 5,68 / 5,64 | 5,81 / 5,97 | +0,23 |

Um primeiro par "depois" (carga 6 a 7, com uma compilação alheia) foi descartado; deu +0,32 no Zero Absoluto. Nele a rajada
teve travadas de 0,7 e 1,2 s: o tiro do jogador, que segue o mouse, acertou a muralha e criou o `FireFx` pela primeira vez
(76 nós). Não vem dos golpes, e não apareceu no par válido; não foi investigado se acontece em jogo.

**Pontos fracos**
- Na nevasca o desenho do Zero Absoluto passa por cima do Articuno: no golpe ele some, e só o jogador tem janela.
- O Mergulho no quadro do impacto ainda é carregado: garras, corpo e rachas no mesmo lugar.
- As estrelas do caído giram sobre as costas, não sobre a cabeça, que tomba para o lado.
- O ladrilho de geada (512 px de mundo) se repete em tela cheia; o floco maior denuncia.
- O limite do abrigo continua um círculo, porque a regra é um círculo.

**Não verificado:** luta jogada por gente; outra placa de vídeo e outra resolução; no leito seco (bege), só a rajada e o Zero Absoluto foram vistos;
o conforto em movimento (só quadros parados); outro protagonista.

**Fechamento da S3:** suíte inteira com mapa, arena, entrada e golpes: total=346 falhas=0 tempo=413s. Falta o dono jogar.

## 16. Registro da S4: Estrada Vitória (lógica)

**Estado:** lógica, dados, checks e servidor prontos, com desenho provisório. Falta o visual (trecho, mapa, arena, golpes).

**Selos** (`data/key_items.json`): Colmeia em Viridian, Dança da Lua no Monte Lua e Marowak na Torre. Vencer o evento dá o selo.
Os três e o Ginásio de Viridian abrem a fase. Os boatos saem depois desse ginásio.

**Mapa** (`scripts/victory_layout.gd`): três salões empilhados para o norte, fechados, separados por faixas de rocha com duas
salas cada. No segundo, uma crista corta o caminho: fenda estreita no meio ou volta larga a leste. A horda só nasce no salão do
jogador (`EasyPhase.ring_point`).

**Subida** (`scripts/victory_climb.gd`, `victory_door.gd`; números em `site_themes.json`, `events.victory_climb`):

| Tempo | O que acontece |
|---|---|
| 0:00–3:20 | Primeiro salão. Empurrar a parede trincada por 1,5 s abre a sala do eco: baú grande, e a porta vencida dá também a vantagem da outra |
| 3:20 | Primeiro portão: Pedra (+15% de vida) ou Lutador (+10% de dano), 2 guardiões cada |
| 5:00 | Quem não passou vê o primeiro salão desabar |
| 6:20 | O segundo salão desaba: poeira a 90 px/s, pedras com aviso de 0,9 s; quem fica é arrastado e perde 30% da vida |
| 6:40 | Segundo portão: Fogo (−8% de recarga) ou Terra (+10% de velocidade), 3 guardiões cada |
| 10:00 | Moltres |

A sala tranca, a horda some e os guardiões vêm um por vez, com os kits dos ginásios de Pewter, Cinnabar e Viridian e do Bruno.
Passar pelo norte soterra o salão de trás e troca o elenco da horda. Os guardiões ficam no lugar dos chefes de marco.

**Moltres** (`scripts/arena_pyre.gd`, `legend_finales.json`): 140 000 de vida, raio 832 px, 10 golpes, 3 fases.
1. O chão pega fogo e vira cinza; cinza não pega fogo. O voo rasante deixa uma trilha, e depois as asas se apagam por 1,8 s.
2. Colunas de lava sobem e queimam quem encosta; o vento empurra para a mais perto. No Incêndio, só a cinza abriga; se não há
   nenhuma perto, um punhado cai antes.
3. No Sol Descendente, só a sombra de uma coluna abriga; sempre há pelo menos duas.
Na primeira queda ele vira brasa por 6 s com 20% da vida. O dano nela conta, e zerar vence.

**Mudanças em código comum:** `WildEnemy.on_lethal`; `GymMon.halt` e `fury_now`; `RunCast.favor`; `Charmander.add_gate_perk`.

**Desvios do plano**
- Cada selo tem o próprio boato, em vez de um só para os três.
- A sala secreta é uma parede para empurrar, e o prêmio dela é a segunda vantagem, além do baú.
- O primeiro salão também desaba (5:00), para ninguém esperar o final ali.

**Verificação**
- Novos: `check_victory_layout`, `check_victory_road`, `check_victory_boss` (e `--fall`): OK. Área: 16 checks, 0 falhas. `economy.mjs`: OK.
- Bot em Fácil (seeds 1–3): morre aos 205, 132 e 175 s, como nas outras fases. Não chega ao primeiro portão: guardiões, desabamento
  em horda cheia e Moltres **não foram medidos**.
- Estresse (Intel, 1 000 inimigos, em série e intercalado), média / p95: Estrada 13,75 / 21,95 e 13,76 / 22,26 ms; Usina 12,65 /
  19,42 e 12,70 / 19,83. São +1,1 ms antes de qualquer visual; a causa não foi investigada.
- Captura provisória: `docs/map-mechanics/estrada-provisoria.png` (`tools/capture_victory_road.gd`). O aviso das portas estourava a
  tela e foi encurtado depois dela.

- Suíte inteira da lógica: total=349 falhas=0 tempo=384s.

### Recorte visual (S4v)

Trecho para aprovação: o primeiro salão ao norte da chegada, o primeiro portão com as salas e o começo do segundo salão. Pranchas em
`docs/map-mechanics/`: `estrada-recorte.png` (o trecho como foi aprovado) e `estrada-recorte-profundidade.png`. As portas do
recorte estão agora em `estrada-portas.png`, do mapa inteiro.

**Motivo: a Via dos Desafiantes.** Uma via cerimonial de pedra clara, em lances de degraus afundados no meio por quem subiu, corre
dentro de uma montanha escura. Estátuas de treinadores (uma caiu), estandartes da Liga, marcos com os oito encaixes de insígnia,
oferendas e marcas de batalha acompanham a via. O pano anil é a única cor fria, o que o separa do calor e do Charmander. O vocabulário
evolui com a altura: a ardósia do piso ganha brasa nas juntas, o filete de bronze esquenta e o estandarte chamusca.

- **Chão** (estilo 17, `shaders/terrain_victory.gdshaderinc`): a via, os lances e as salas saem da posição e dos números de
  `VictoryLayout`. Ela se divide para as duas portas; o tronco velho segue reto, mais comido, e some na parede trincada.
- **Parede**: penhasco facetado de até 31 px de arte de frente; por cima, cristas que mergulham no escuro longe da beira. Sala ainda
  fechada é desenhada como rocha, e o que há dentro (altares, fontes, peças, saída) fica escondido até abrir.
- **Portas** (`VictoryDoor`): matacões e caracol fóssil na Pedra; braços de pedra com faixas vermelhas e punho no Lutador. Emblema
  partido nas folhas, tábua com ícone, número e nome da vantagem em Silkscreen 16. Abrem em 8 passos (0,95 s) e fecham em 0,32 s. As
  fachadas de Fogo e Terra já estão pintadas, mas não foram vistas no jogo.
- **Salas**: fóssil gigante na Pedra; dohyo de barro e palha no Lutador; anéis talhados que acendem do baú para fora no eco.
- **Parede trincada**: parada, um raio fino, lascas e um fio de pó a cada 4,2 s. Ao empurrar: treme e solta pó (1º terço), abre com
  ouro por trás (2º), racha inteira (3º); aberta, sobram cacos nas beiras.
- **Desabamento** (`VictoryDust`, `VictoryRocks`): fios de pó do teto no aviso; a crista da nuvem fica entre 0 e 4 px de arte abaixo
  de `dust_y`; o pó ralo à frente não fere. Em volta do jogador a nuvem rareia. O anel das pedras tem o raio exato do golpe (58 px).
- **Peças** (`VictoryArt`): 27 células no atlas; colisão só na base; a verga também encobre quem passa por baixo.

Regras, números, tempos e tiles de `VictoryLayout` não mudaram. Saíram `DustVeil` e o desenho provisório da porta.

**Comum a todas as fases**: `charmander.gd` e `pmd_sprite.gd` só ganharam a Estrada na lista dos mapas com contorno do jogador, e
`body_halo.gd`, a cor dela. O chão dos estilos 0 a 16 foi comparado com e sem os ramos da Estrada, em duas telas no mesmo quadro: 0
pixels diferentes em todos.

**Verificação**
- `tools/run_checks.sh victory seafoam safari power_plant relief_depth map_fx cerulean elite_four`: total=23 falhas=0. Numa rodada
  anterior com 8 processos, `check_relief_depth` falhou em paralelo e passou em série; o caso visto foi o do capim da Safari.
- Novo `check_victory_layout`: peças em chão livre, frente das portas e da parede livres, 0 células a salvo da horda e 0 fechadas nos
  três cenários. `check_relief_depth` ganhou a Estrada (peças e vergas).
- Estresse (Intel RPL-P, 1 000 inimigos, em série e intercalado, média / p95 em ms):

| | Estrada | Usina |
|---|---|---|
| antes | 11,57 / 18,83 e 11,44 / 19,06 | 11,72 / 18,25 e 11,68 / 17,66 |
| depois | 11,70 / 18,00 e 11,92 / 18,25 | 11,61 / 18,21 e 11,74 / 17,95 |
| depois do último ajuste | 11,76 / 17,83 | 11,91 / 18,43 |

  A média sobe perto de 0,3 ms, da mesma ordem da variação entre execuções, e as mortes mudam (3 762 para 3 294) porque agora há bases
  no caminho: não é conclusivo. O +1,1 ms anotado na lógica não se repetiu, então não havia causa a procurar. A carga da máquina ficou
  entre 1,4 e 1,7. A cena de estresse fica parada em 0,0: não mede portas, poeira nem entulho.

**Pontos fracos**
- A primeira compilação do shader de chão, sem cache, foi de 13,1–13,5 s para 17,1 s nesta máquina, e o shader é o mesmo de todos os
  mapas. Depois fica em cache. Separar um shader por fase resolveria os dois números, mas é mudança maior.
- Pico único de 3–3,7 ms no fluxo do mapa quando as portas nascem (antes 0,13 ms).
- Vistas de cima, as cristas do maciço são muito escuras; muros soltos de um tile de largura ainda parecem tocos.
- O miolo da nuvem de poeira pode lembrar pedras arredondadas numa imagem parada.
- O 1º terço do empurrão muda pouco em relação à parede parada.
- Peças só no trecho: o resto do segundo salão e o terceiro têm chão e parede, sem objetos.

**Depois do recorte:** as salas de duelo ficam sem armadilhas, altares e fontes do mapa (`VictoryLayout.in_gate` no `PropStream`), como
nas outras arenas. A barra do guardião não mostra mais o bônus de barras da Liga ("+24% dano e ritmo"), que já era descontado
no dano. `victory elite_four arena_props specials chests hud`:
21 checks, 0 falhas.

### Mapa inteiro (S4v)

Os três salões no vocabulário aprovado. Pranchas em `docs/map-mechanics/`: `estrada-mapa.png` (os três salões e a horda em seis
pontos), `estrada-portas.png` (quatro portas e salas, parede, poeira, entulho), `estrada-selos.png` (ícones e o pino em Kanto) e
`estrada-recorte-profundidade.png`, refeita com as peças novas. Refazer: `tools/capture_victory_road.gd -- --recorte --only=grupo`
e `tools/victory_sheet.py`.

**Correções do recorte**
- **Jogador** (`body_halo.gd`, só na Estrada): com 5 ou mais inimigos a 190 px, contorno branco, corpo inteiro por cima da horda e a
  flâmula azul da Liga sobre a cabeça, balançando 1 px de arte. Branco porque o escudo da horda é ciano e o reforço, dourado.
- **Poeira**: fileiras de nuvem com arcos grandes e pequenos, luz em cima desfeita em pontilhado, sem contorno, cada fileira correndo
  para um lado. A crista continua entre 0 e 4 px de arte abaixo de `dust_y`.
- **Montanha vista de cima**: três degraus de luz (0,86, 0,62 e 0,44), pedra mais fria que o chão; muro de até 3 tiles vira uma crista
  só, com um lado na luz e o outro na sombra.
- **Parede trincada**: 5 estágios em vez de 3. No primeiro toque a fresta engrossa e escurece, a parede treme e solta pó no pé; a
  partir de um quinto aparece ouro. Parada, continua o raio fino de antes.
- **Shader do chão** (`scripts/ground_shader.gd`): cada fase compila só o estilo dela, tirado do mesmo `terrain.gdshader` pela troca
  das comparações com `ground_style` por constantes. A Liga usa uma variante com os estilos das quatro câmaras, para não compilar no
  meio da run.

| Compilação do chão, sem cache (ms) | medida |
|---|---|
| inteiro, antes de completar o mapa | 17 021 |
| inteiro, com o mapa completo (é o que todos pagariam) | 20 762 |
| só a Estrada (17) | 2 641 |
| só o estilo 0 (acampamento e mapa comum) | 1 619 |
| só as Ilhas Espuma (16) | 2 186 |

  O preço: cada estilo novo compila uma vez, na primeira visita, em vez de tudo na primeira de todas. A variante da Liga não foi
  cronometrada. Comparação de pixels (`tools/check_ground_shader.gd -- --pixels`): 0 diferentes nos 18 estilos e nas 4 câmaras.

**Os salões**
- **Primeiro, cinza**: entrada desabada ao sul, acampamento a oeste, quadra de treino riscada a cal com bonecos a leste, memorial de
  lápides a noroeste, ardósia e escoras a leste.
- **Segundo, ferrugem**: ateliê do escultor a sudoeste, campo de estandartes a oeste, mirante a leste. A escolha se lê no chão: a via
  segue reta para a fenda, entre duas colunas; a trilha das carroças sai para leste, com placa, carroça quebrada e sulcos, e volta à
  via depois da crista. Passada a crista, obsidiana e a primeira estátua derretida.
- **Terceiro, carvão e cinza**: lava, estátuas derretidas, hastes sem pano, poleiros com penas e, atravessada na via, a sombra das asas
  dele queimada na pedra. Clarões do céu no chão. A via acaba na lava do norte. Arena, entrada e golpes do Moltres não foram tocados.
- **Fogo**: fornalha de tijolo com um sol de cobre fosco, forja e bigorna. **Terra**: cova de areia em caracol, potes e crânio.
- **Brasa e lava**: a lava fere de verdade (`"liquid": "lava"`) e é a única coisa laranja e amarela do chão, com margem de tinta e
  rocha avermelhada em volta. A brasa decorativa ficou em vermelho escuro, e as penas, foscas.
- **Entulho**: matacões maiores e menores que rolam até uns 3 tiles sobre o chão, com o próprio piso nos vãos; a uns 5 tiles vira
  montanha. Pilar cercado some debaixo dele.

**Selos e Kanto**: ícones 12 × 12 `key_seal_hive`, `key_seal_moon` e `key_seal_ghost`. O pino foi de [80, 164] para [118, 168], com a
placa à direita: antes cobria o monte, e a placa, a boca do túnel de baixo. A placa ainda cruza a estrada entre Viridian e Pewter.

**Verificação**
- `tools/run_checks.sh victory seafoam safari power_plant relief_depth map_fx cerulean elite_four key_items regions ground_shader gym viridian
  site camp`: total=55 falhas=0 tempo=213s. A suíte inteira não foi rodada.
- `check_victory_layout` passou a cobrir o segundo portão, a fenda, a volta larga e o terceiro salão: 0 células a salvo da horda e 0
  fechadas. Em `check_relief_depth`, a placa e a haste queimada entraram na exceção de silhueta fina dos estandartes.
- Estresse (1 000 inimigos, em série e intercalado, duas rodadas, média / p95 em ms; carga da máquina entre 0,8 e 2,2):

| | antes | depois |
|---|---|---|
| chegada (0,0) | 11,43 / 17,30 e 11,93 / 18,04 | 11,56 / 20,00 e 11,29 / 19,75 |
| Usina | 11,61 / 18,36 e 11,73 / 17,92 | 11,67 / 18,55 e 11,71 / 18,33 |
| segundo salão (60,-2760) | 12,21 / 17,45 e 12,22 / 17,93 | 12,28 / 17,51 e 12,44 / 17,96 |
| terceiro salão (0,-5300) | 11,68 / 17,15 (uma rodada; a outra falhou) | 11,53 / 17,35 e 11,61 / 17,88 |

  A média não mudou além da variação entre execuções. O p95 da chegada subiu perto de 2 ms no ponto 0,0 e não a 20 ou 30 px dali
  (18,18 e 17,85): as peças mudam o rumo da horda e as mortes (3 294 para 2 625 em 0,0; 3 728 e 3 842 ao lado), então não é conclusivo.
  No terceiro salão uma estátua derretida derrubava as mortes de 2 899 para 1 053 nesse ponto exato; ela foi afastada e voltaram a
  2 999 (11,86 / 17,27, uma rodada).

**Pontos fracos**
- Com muitos números de dano na tela, a flâmula do jogador fica parcialmente coberta por eles.
- O miolo da nuvem de poeira é pontilhado para deixar ver quem está dentro; numa tela cheia dela a trama aparece.
- Os clarões do céu são discretos: leem-se como manchas frias, não como teto aberto.
- Só o Charmander foi visto com a flâmula; a altura dela nas evoluções é calculada, não conferida.
- Portas, parede e poeira foram vistas em quadros parados e sequências, não jogadas. O estresse não mede poeira, entulho nem portas.

**Suíte inteira com o mapa completo:** total=350 falhas=0 tempo=392s.

### Arena e entrada (S4f)

Roteiro, entrada e desenho da arena do Moltres (Fable 5.2). Regras, números, áreas e tempos da luta não mudaram. Pranchas em
`docs/map-mechanics/`: `estrada-moltres-entrada.png` (24 momentos) e `estrada-moltres-arena.png` (planta inteira e consumida,
passeio, fogo e cinza, colunas, fases, Incêndio, Sol, brasa, vitória e derrota, com HUD). Ninguém jogou.

**Roteiro: "A oitava insígnia".** O lugar é o **Relógio do Cume**: o último patamar da Via dos Desafiantes, a céu aberto, no
alto da montanha. É a estela de oito encaixes do mapa (o marco das insígnias) em tamanho de terraço: um sol de cobre no meio
(o mesmo sol da fornalha da porta de Fogo), oito encaixes de insígnia em volta, cada um com o desenho da sua gravado em bronze,
ligados ao sol por um filete de bronze, e, para fora de cada encaixe, a **laje da hora** dele, com 1 a 8 entalhes. O último lance
da via chega pelo sul e acaba no sol. Em volta, parapeito da pedra clara da via, as estátuas derretidas, as hastes sem pano e os
poleiros do terceiro salão; ao norte o cume continua em penhasco, com o ninho dele; para fora, a encosta desce em cristas até as
nuvens escuras lá embaixo.

- **Por que surpreende:** os encaixes não são enfeite. São as bocas por onde a montanha responde: cada coluna de lava sai de um
  deles, e a laje da hora é exatamente onde a sombra daquela coluna cai quando o sol desce. O terraço é um relógio de sol, e a
  luta usa o relógio. Quem chegou aqui tem as oito insígnias (o Ginásio de Viridian abre a fase), e a entrada conta as oito.
- **Não é a fenda:** lá ele nasce de uma pira num estádio, ao pôr do sol, sobre um mosaico da própria ave. Aqui não há pira,
  arquibancada, mosaico nem céu rosa: é pedra da montanha, de noite, e quem o chama é o marco.
- **Não é Cinnabar:** lá o chão é basalto em hexágonos com rios de magma e um lago de lava em volta. Aqui não há lava no chão:
  o calor aparece só nas juntas, nas bocas e no que ele acende.
- **Não é o Articuno nem o Zapdos:** calçamento em anéis de ardósia e bronze, borda de parapeito e encosta, sem água nem aço.

| Tempo (s) | Câmera | O que acontece | O que ensina |
|---|---|---|---|
| 0,0–1,9 | Do jogador para o norte, pela via, até o quadro único da cena (24, −36), onde cabem o sol, ele de asas abertas, a faixa de cinza, a coluna C e o jogador | Vento. Os oito encaixes acendem em dourado, um a cada 0,16 s, na ordem das insígnias, com um tinido que sobe; no rodapé, oito marcas acendem junto | O lugar reconhece as oito insígnias |
| 1,9–2,35 | Parada | No oitavo, todos viram brasa, piscam e apagam; o vento corta | A virada |
| 2,35–3,7 | Parada | A sombra dele atravessa o terraço de norte a sul a 1 150 px/s: é o próprio sprite, com as asas e as penas dele, escuro e chapado no chão, batendo asas nos passos da folha (sem contorno). O que ela cobre avisa (0,28 s), queima (1,25 s) e vira cinza: uma faixa de duas células com a beira em dentes | O chão queima e vira cinza (e o voo rasante deixa trilha) |
| 3,75–4,75 | Parada | Ele desce do alto no tamanho da luta; a sombra fica embaixo e escurece em três degraus conforme ele chega | Onde ele começa (`enter`) |
| 4,75–6,2 | Tranco de 4 px em 3 degraus | Asas, canto, placa do nome (laje da via com filete de bronze e os oito encaixes acendendo). Duas penas caem: uma na cinza, outra na pedra | — |
| 6,2–8,55 | Parada | A onda dele sai em roda (620 px/s): aviso pelas juntas e depois fogo em tudo a até 372 px, **menos na cinza**. A pena da pedra queima em três quadros; a da cinza fica. O fogo para uma célula antes do jogador | A cinza não pega fogo: o que está nela se salva |
| 8,2–9,85 | Parada | O encaixe C (leste) racha em três degraus, a coluna de lava sobe em cinco (só desenho) e depois afunda. A onda não chega a 104 px dela: sobe em pedra limpa, inteira no quadro, com ele e o jogador | As colunas saem dos encaixes |
| 9,3–10,6 | Volta ao jogador | A cinza some em três degraus pontilhados; as faixas abrem | — |

Não há texto de regra: só a placa do nome e "Espaço pula a entrada". As faixas de cinema têm 20 px (nas outras entradas, 48), para caber tudo no quadro. Dura 10,6 s e pula depois de 0,8 s. A árvore fica parada e a
mecânica não tica: nada fere. A cena escreve em `warn`, `fire` e `ash` da mecânica e o desenho é o mesmo da luta; no fim e no pulo
`floor_clear` apaga tudo, a coluna e a crosta saem (`reset_columns`), a câmera e os tiros voltam. O Moltres da cena fica em `enter`
até o de verdade nascer (0,6 s). Sons só da pasta `assets/audio/moltres` (os da fenda): nenhum som novo foi gerado.

**Arena**

| Elemento | Como ficou |
|---|---|
| Chão | Calçamento em anéis de lajes de ardósia escura de fuligem (quina clara a noroeste, junta escura, rachas, algumas lajes faltando), com manchas de rocha viva em degraus onde ele cedeu. Sem cinza decorativa: no terraço, claro e frio é só a cinza da regra |
| Centro | O sol de cobre (disco gravado e dezesseis raios) embutido no último degrau da via, com 224 px de mundo; marco de chão, sem colisão |
| Encaixes | Oito, um por coluna (`walls`): colar de pedra clara com aro de bronze e tampão com a insígnia gravada (octógono, gota, sol, flor, coração, círculos, chama, folha), na ordem horária a partir do sudoeste |
| Lajes da hora | Uma por encaixe, para fora do centro: pedra fosca com filete de bronze e os entalhes do número. **É o retângulo de `shelter_of`** (92 × 232 px a partir do meio da coluna), pintado dos mesmos números dos dados |
| Borda | Parapeito de blocos da pedra da via, com falhas; patamar de rocha com estátuas derretidas, hastes, colunas quebradas, poleiro e a estela do mapa (peças de `assets/maps/victory.png`); dois braseiros apagados no portão da via, ao sul. Norte: penhasco em facetas com o ninho (vigas, poleiro, penas, obsidiana). Fora: encosta em cristas radiais, três degraus de luz, e nuvens escuras que andam em passos |
| Aviso do fogo | As juntas das lajes acendem (três degraus, pelo tempo que falta: > 0,6 s, > 0,25 s, menos) e a beira da área marcha em tracejado; no último degrau a beira fica amarela inteira. O miolo das lajes continua escuro, para quem está em cima aparecer |
| Fogo | Cama de brasa **escura** (carvão, vermelho fundo e juntas acesas, em blocos de 3 × 2 px que trocam devagar) com a beira amarela, e por cima um campo de chamas pintado que se repete a cada 192 × 144 px de arte: chamas em gota (pé escuro e estreito, barriga laranja, ponta clara que balança e solta um pedaço), em três alturas (8, 14 e 21 px), nascendo em moitas com vazios onde se vê a cama, cada uma no seu quadro e metade num passo mais lento; a de baixo fica na frente. Perto de qualquer beira só passam as baixas, e no miolo as altas. Fagulhas brancas sobem em colunas. Acende e apaga em três degraus (primeiro só as baixas). As chamas passam no máximo 8 px de arte da beira norte e são cortadas dos lados |
| Cinza | Pó solto: montinhos largos com a encosta de cima e da esquerda clara e a de baixo na sombra, mais cheio no miolo e ralo na beira, onde a pedra do piso aparece pontilhada; fio escuro na beira, sombra curta colada por fora e pó soprado para fora, ralo, até 3 a 8 px. Enquanto é nova (1,6 s) tem brasas morrendo. Pegadas do jogador (buraco escuro e pó empurrado) enquanto a cinza existe. Some em três degraus pontilhados nos últimos 3 s |
| Área desenhada | A das células de 64 px, olhando as oito vizinhas, sem mentir. **Fogo e aviso (ferem):** a quina de fora arredonda só 3 px de arte; o canto de dentro de cada degrau de escada é preenchido por um chanfro de 14 px de cateto (brasa baixa pontilhada, sem chama, com a beira amarela seguindo o chanfro), então uma trilha em diagonal vira faixa quase reta. O desenho **nunca esconde onde fere**; passa da célula só no chanfro, até 10 px de arte (20 de mundo) no canto. Uma célula livre cercada de fogo aparece menor do que é. **Cinza (abriga):** a quina de fora arredonda 12 px e a beira ondula até 2,5 px **para dentro**; o desenho nunca passa da célula (recua até ~7 px de arte na quina) e o canto de dentro não é preenchido |
| Colunas | Toco alto de basalto fresco (ArenaBlock `lavacol`, quadro de 56 × 128 px de arte; corpo de 62 px, contra 36 da frente comum: 124 px de mundo acima da boca). A base sólida e a sombra da regra são as dos dados. Coroa de lava viva com três labaredas que trocam de altura, três fios grossos que descem em passos e empoçam em manchas, gomos de crosta com luz à esquerda, respingos. A boca em volta é crosta com brasa em pedaços (sem arco contínuo). **Aviso**: o tampão racha de dentro para fora em três degraus e a beira da área quente aparece tracejada. **Subida** e **descida**: cinco degraus, saindo de dentro da boca. **De pé**: sombra de contato a sudeste e o chão em volta rachado e aceso até onde encostar queima (a área sólida + 20 px); nos últimos 2 s ela pisca entre quente e fria. **Depois**: crosta acesa por 1,2 s e fria até 6 s |
| Fases | 1: terraço inteiro. 2: metade se consome, do sol e das bocas para fora, com beira pontilhada: lajes chamuscadas, algumas afundadas, tampões abertos. 3: quase tudo. O bronze (raios, aro, filetes) e as juntas viram **brasa morta**: três tons de vinho escuro (o mais claro é `#4c1e16`), abaixo do primeiro tom de qualquer aviso (`#9e3015`); respiram +18% devagar e não acendem com a luz do Sol |
| Incêndio | No aviso, as juntas de tudo o que não é cinza acendem em ordem (dez degraus) e as lajes escurecem para o vermelho; a cinza fica quase branca, com a beira piscando em passos: é a única coisa clara da tela. No impacto uma onda em anel sai dele em seis degraus e as juntas ficam em brasa por 1,3 s. Não há clarão |
| Sol Descendente | O chão clareia em cinco degraus (até +42% e um tom de âmbar); a sombra de cada coluna de pé é o retângulo da regra, frio e escuro, com fio de contorno; coluna que ainda vai subir mostra a sombra pontilhada. A coluna fica fria e o chão dela apaga (ela não queima durante o aviso). No impacto, um anel pontilhado em cinco degraus, fora das sombras |
| Brasa | O corpo dele some e fica um monte de brasas no lugar, com duas penas espetadas; encolhe em quatro tamanhos conforme a vida que sobra, pisca claro a cada golpe, e tem quatro cantos de mira que abrem e fecham. Em volta, doze penas: acendem uma a cada 0,5 s, com um tinido, e quando a roda fecha ele renasce (as penas abrem em roda em seis passos) |
| Vitória | Concentrada no primeiro meio segundo (a tela de fim entra aos ~0,7 s e o tempo dela não mudou): doze penas dele estouram em roda de onde ele caiu, em cinco degraus (0,42 s), e ficam no chão; os veios apagam em 0,4 s; os braseiros do portão acendem |
| Derrota | O chão inteiro acende pelas juntas, sem piscar, e as fagulhas aumentam |
| Jogador | O destaque da Estrada (`body_halo.gd`: contorno branco e flâmula azul) fica ligado a luta inteira |
| Ar | Fagulhas e flocos de cinza de 2 px que sobem em passos, mais com a fase |

**Arquivos**
- Novos: `tools/paint_pyre_arena.py` e `tools/paint_pyre_sprites.py` → `assets/arena/pyre/floor.png` (inteiro, consumido e dados),
  `flames.png` (campo de chamas em 8 quadros, com os dados de cada ponto), `column.png`, `socket.png`, `ember.png`, `bits.png`; `shaders/pyre_arena_floor.gdshader`;
  `scripts/pyre_arena_art.gd`; `scripts/intro_pyre.gd`.
- Mudados: `scripts/arena_pyre.gd` (saiu o desenho de células, sombra e brasa; `art`, `floor_clear`); `scripts/arena_block.gd`
  (estilo `lavacol`); `scripts/body_halo.gd` (grupo `pyre_arena`); `data/legend_finales.json` (`arenas.pyre`: `floor.shader`,
  `floor.hall`, `gate_style`; as cores de pedra do piso provisório saíram); `tools/capture_victory_road.gd` (`--intro`, `--arena`,
  `--fall`, `--bench`); `tools/check_victory_boss.gd`. As pranchas usam `tools/frost_arena_sheet.py`.

**Para quem desenha os golpes**
- (Feito na S4g, abaixo.) O que sobrou de provisório está em `arena_pyre.gd`, `_draw_moves` (o nó `_floor`, z −2): o disco do sol (`sun_t`) e os riscos
  do vento (`gale_t`, `gale_warn`, `gale_dir`). Pode reescrever inteiro. Trilha de fogo, voo rasante, leque, mergulho, onda,
  chuva e o resto do kit continuam com o desenho comum do motor.
- **Já é da arena, não redesenhar:** células em aviso, fogo e cinza; a sombra das colunas e a luz do chão no Sol; as juntas e a
  onda em anel do Incêndio; a coluna, o aviso e o chão dela; a brasa e o renascer. A trilha de fogo e o voo rasante só precisam
  do que voa: o chão que eles acendem já avisa e queima sozinho.
- Camadas: piso −3 (shader, com o fogo); `_floor` (provisório) e `FloorFx` (encaixes) em −2; colunas no Y-sort do mundo; `EmberFx`
  em 1; `OverFx` (fagulhas e penas da vitória) em 5. O fogo fica embaixo de quem anda, de propósito.
- Cores ocupadas: laranja e amarelo vivos = fogo que fere e coluna quente; cinza claro e frio com contorno = abrigo do Incêndio;
  escuro frio de contorno reto = sombra do Sol; vermelho escuro e ralo = enfeite da fase. Branco, ciano, azul e roxo estão livres
  (a flâmula do jogador é azul). Um golpe laranja no chão vai se confundir com fogo de célula: prefira miolo claro com contorno
  escuro, ou cor livre.
- O sol desce em `arena.center`, em cima do sol de cobre (224 px de mundo). A luz do chão sobe em 5 degraus com `sun_t` e o anel
  do impacto sai do centro quando `suns` aumenta; o Incêndio usa `inferno_t` e `infernos` do mesmo jeito.
- A área de fogo desenhada inclui um chanfro nos cantos de dentro: um golpe que acende células em diagonal aparece como faixa,
  não como escada. A regra continua por célula.
- A entrada não usa desenho de golpe: só o estado das células e uma coluna. O que for desenhado de `sun_t` e `gale_*` não aparece nela.
- Falta e é de golpe: seta para a cinza ou a sombra mais próxima quando ela está fora da tela; o vento em si.
- O destaque do jogador fica sempre ligado na arena (grupo `pyre_arena`); conte com o contorno branco em volta dele.

**Medição** (Intel RPL-P, `capture_victory_road.gd -- --bench`, `--fixed-fps 60` sem vsync, 1280 × 720, em série, duas vezes;
Moltres e jogador presos; a entrada inteira e 299 quadros por caso; média / p95 em ms por quadro)

| Caso | Antes (18:50, uptime 1:49, carga 0,8–0,9) | Primeira passada (19:22, uptime 2:21, carga 1,5) | Segunda passada (19:52, uptime 2:51, carga 1,2–1,5) |
|---|---|---|---|
| Entrada | 4,28 / 5,42 e 4,30 / 5,48 (cartão, 3,8 s) | 4,00 / 5,28 e 3,98 / 5,26 | 4,00 / 5,25 e 4,00 / 5,24 (cena, 10,6 s) |
| Repouso | 4,46 / 7,11 e 4,52 / 7,04 | 4,26 / 6,58 e 4,30 / 6,98 | 4,17 / 6,58 e 4,26 / 6,92 |
| Fogo e cinza em metade das células (xadrez) | 4,46 / 6,48 e 4,53 / 6,88 | 5,07 / 7,68 e 4,91 / 7,50 | 4,94 / 7,45 e 4,94 / 7,61 |
| Incêndio em aviso | 4,45 / 7,24 e 4,50 / 6,98 | 4,34 / 7,05 e 4,25 / 6,97 | 4,60 / 7,34 e 4,30 / 7,00 |
| Sol com quatro colunas | 4,43 / 7,09 e 4,45 / 6,95 | 4,51 / 7,17 e 4,46 / 7,08 | 4,50 / 7,27 e 4,49 / 7,15 |

O pior caso (338 células queimando ao mesmo tempo, em xadrez, que a luta não produz) custa +0,41 a +0,48 ms: dentro da meta de +0,6.
Os outros ficaram iguais ou abaixo do antes (o piso pintado é mais barato que o de pedra comum), salvo uma execução do Incêndio a
+0,1. A primeira versão da segunda passada (chamas por grade no shader, três bordas com oito vizinhas) media 5,56 a 5,61 no fogo
(+1,1): as chamas viraram um campo pintado (uma leitura de textura em vez de quatro candidatas com sorteio), o piso só lê a
vizinhança das células marcadas, cada borda só é calculada se o tipo dela existe por perto, e a luz da cinza sai dos mesmos quatro
sorteios do ruído. 17 nós e 3 chamadas de desenho a mais que antes. **Limites da medição:** o antes não pôde ser refeito sob a
mesma carga; depois da medição das 19:52 entraram só dois retoques (a brasa morta não acende no Sol: uma mistura dentro do ramo do
Sol; a opacidade da sombra na entrada), e a medição seguinte (20:05, uptime 3:04) saiu com a máquina ocupada por outro trabalho
do dono (carga 1,1 a 9; rustc e navegador): uma execução deu 4,34 / 4,25 / 5,04 / 4,36 / 4,42 e a outra variou sem sentido
(repouso 5,00 e fogo 4,24). Ela não contradiz a das 19:52, mas não serve de prova. O estresse de horda não foi rodado: a arena
não tem horda.

**Checks:** depois do último retoque, `tools/run_checks.sh victory seafoam power_plant safari moltres elite_four gym_ legend
arena_props`: total=42 falhas=0 tempo=213s, e `check_victory_boss -- --fall`: OK. `check_victory_boss` cobre a entrada: começa no
lugar do cartão com o jogo parado, a câmera dela, a HUD e os tiros escondidos; não pula antes de 0,8 s; a câmera sobe; antes da
sombra não há fogo; a faixa queima (3,3 s) e vira cinza (5,0 s), e ele pousa; aos 7,5 s a cinza não queima, a pedra queima e o
fogo não chega ao jogador; aos 9,2 s a coluna C está de pé sem fechar a grade; termina sozinha aos 10,6 s. Depois é tocada mais
duas vezes e pulada com a tecla a 1,0 s e a 8,75 s (com fogo, cinza e coluna em cena). Em cada fim confere câmera, tiros, HUD,
nenhum fogo, cinza ou aviso, nenhuma coluna, crosta ou grupo fechado, vida e golpes no jogador. Na primeira passada, tirar o
`floor_clear` ou o `reset_columns` do fim fez o check falhar (não repetido na segunda). Numa das execuções do `--fall` o Godot
avisou "1 resources still in use at exit" ao sair; na seguinte, não. A suíte inteira e o bot não foram rodados.

**Segunda passada (revisão da sessão principal)**
1. **Fogo:** era uma textura uniforme de línguas iguais; agora cama de brasa escura e chamas em gota, em moitas, com vazios,
   alturas e tempos diferentes, baixas na beira e altas no miolo, e fagulhas.
2. **Cinza:** era mancha clara com contorno de tinta; agora pó em montinhos, com a pedra aparecendo na beira, brasas morrendo,
   sombra e sopros por fora, e pegadas.
3. **Escada:** as bordas olham as oito vizinhas. Fogo e aviso ganham chanfro no canto de dentro (nunca escondem onde fere); a
   cinza recua nas quinas (nunca promete abrigo onde não há).
4. **Coluna da entrada:** passou do encaixe D (cortado embaixo e coberto de cinza) para o C, a leste, em pedra limpa e inteiro
   no quadro.
5. **Sombra das asas:** os retângulos e o contorno laranja saíram; é o sprite dele escurecido, batendo asas.
6. **Enquadramento:** um quadro só, com faixas de 20 px; a asa não sai por cima e o jogador aparece inteiro embaixo.
7. **Colunas:** 72% mais altas no desenho, com lava viva na coroa e nos fios; a boca não tem mais arco contínuo.
8. **Linhas vermelhas:** viraram brasa morta, mais escura que qualquer aviso, e não acendem no Sol.
9. **Vitória:** as penas estouram em roda em 0,42 s, em vez de cair por 0,75 s.

**Pontos fracos**
- A diagonal de fogo ficou quase reta, mas a da cinza continua em degraus (só as quinas de fora arredondam): preencher o canto
  de dentro seria prometer abrigo onde não há.
- O chanfro desenha brasa onde não fere (até 20 px de mundo no canto), e uma célula livre cercada de fogo parece menor do que é.
- O campo de chamas se repete a cada 384 × 288 px de mundo e todas as chamas trocam de quadro no mesmo relógio de 9 por segundo
  (metade a cada dois): num campo muito grande dá para achar o padrão. As fagulhas são poucas e não há fumaça.
- Um campo grande de cinza é uma massa de montinhos parecidos; as pegadas são dois pontos de 4 px.
- As lajes da hora são grandes e retas (pás de hélice na planta).
- O penhasco do norte é uma cerca de facetas regulares e o ninho é só um punhado de peças do mapa; a encosta e as nuvens quase
  não se veem, e as nuvens não foram olhadas em movimento.
- Nas fases 2 e 3 o chão fica bem escuro; com a brasa morta, o lugar perde contraste e detalhe.
- A coluna está mais alta mas continua estreita (a área sólida é de 64 px); os fios de lava são quase retos.
- A vitória continua curta (a tela de fim entra aos ~0,7 s); a derrota só acende as juntas.
- Na entrada: a sombra é a vista de frente do sprite deitada no chão, não uma vista de cima; fica clara sobre o piso escuro; as
  faixas de 20 px são mais finas que as das outras entradas; o jogador encosta na faixa de baixo; o parceiro aparece andando;
  os encaixes acesos são discretos.
- O jogador fica com contorno e flâmula a luta inteira, mesmo sem nada o tampando.
- Durante a brasa o corpo dele é escondido (`Sprite.visible`): outro efeito que mexa nisso ao mesmo tempo briga com a arena.
- A primeira compilação do shader do piso cai na montagem da arena (antes da entrada), e não foi cronometrada.
- A comparação lado a lado com as pranchas do Articuno e do Zapdos foi feita de olho, sobre quadros ampliados; não há prancha
  de comparação nova.

**Não verificado:** run jogada por gente; os sons, de ouvido (nem os volumes); outro protagonista e as evoluções (tamanho, cor,
quem voa); outra placa de vídeo e outra resolução; a entrada com controle; a luta inteira com os golpes sorteados por cima do
desenho novo; o vento empurrando com o chão novo; a derrota e a vitória além de quadros parados; o tempo de compilação do shader.

### Golpes (S4g)

Desenho dos dez golpes do Moltres, das asas apagadas e do renascido (Opus 5.6), no método da S1g e da S3g: atlas de motivos em
pixel art, três tempos (aviso, golpe, eco), 12 quadros por segundo, grade de 2 px. Números, tempos, áreas, IA, regras e o desenho
da arena não mudaram.

**Linguagem.** Aviso no rosa das penas dele com contorno vinho; fogo que ele lança com miolo creme e contorno escuro (o laranja
cheio é do chão); vento branco com tinta azul-escura; seguro em verde-menta; brasa em carvão preto; renascido em violeta.

| Golpe | Aviso | Golpe | Eco |
|---|---|---|---|
| Trilha de Fogo | três avezinhas de fogo nascem no peito dele: faísca, contorno, ave | cada uma corre a sua trilha à velocidade do golpe; as células acendem atrás dela | fagulhas; labareda onde a trilha acaba |
| Voo Rasante | fila de Moltres vistos de cima na pista, que acendem do corpo para a ponta | corpo rente ao chão virado para onde voa, proa de ar no bico, esteiras brancas das asas | penas soltas; asas apagadas |
| Golpe de Ar | as três lâminas giram na asa; fantasmas em rosa no caminho | meias-luas brancas em fila | talhos na pedra |
| Mergulho em Brasa | a sombra da ave cresce; na trava ele desce de bico, em chamas | estrela, dez penas cravadas em roda | asas queimadas na pedra, fumaça |
| Colunas de Lava | leque de penas sobre ele, uma por encaixe | cada pena voa em arco e crava quando a coluna sobe | estrela no encaixe |
| Vento das Asas | rajadas em seta só no contorno, divisas vazadas do jogador à coluna, cantos na área dela que queima | rajadas cheias na tela toda, divisas acesas, um tapa de ar por batida de asa, sulcos nos pés do jogador | rajadas se desfazem |
| Onda de Calor | vaga que se arma em volta dele, ar tremendo até o alcance, divisas verdes na brecha | anel de vagas que se enrolam para fora, vinho, rosa e creme | espuma pontilhada |
| Incêndio | ele sobe em seis degraus, aspira fagulhas, uma coroa de labaredas cresce; seta e escudo até a cinza | bate no chão e abre uma roda de labaredas | (a onda é da arena) |
| Chuva de Brasas | carvão rachado de luz desce girando com fumaça; a sombra cresce | esmaga e estoura em cacos | cacos esfriam, pedra tisnada |
| Sol Descendente | o sol de raios retos e ondulados (o mesmo do disco de cobre) nasce pequeno e desce em cinco tamanhos, alimentado pelas penas dele; escudo em cada sombra, seta até a mais próxima | encosta no disco, clareia dois quadros e os 16 raios se soltam | o disco se desfaz em 0,6 s; ele cai para trás apagado |

**Asas apagadas (todo Exposto dele).** O próprio sprite troca de paleta (`pyre_body.gdshader`): plumagem em carvão e cinza, fio
claro na silhueta, poucas brasas; preso no quadro de asas caídas, com fumaça e quatro cantos de mira brancos. No último 0,5 s
as penas reacendem do peito para as pontas: a janela está fechando. **Renascido:** corpo marfim, fogo violeta, chamas violeta
subindo atrás dele. A primeira versão era azul e branca e parecia o Articuno.

**Achado do check:** na derrota a árvore para com o golpe no meio, e o vento e o sol ficavam congelados na tela. O desenho agora
sai sozinho no fim da corrida.

**Arquivos.** Novos: `tools/make_pyre_motifs.py`, `tools/pyre_moves_sheet.py`, `assets/vfx/pyre_{motifs,signs,sun}.png`,
`scripts/pyre_moves_art.gd`, `shaders/{gym_hazard_pyre,pyre_stamp,pyre_sheet,pyre_body}.gdshader`,
`shaders/{gym_pyre,pyre_moves_common}.gdshaderinc`. Alterados: `arena_pyre.gd` (saíram `_draw_moves` e o nó `_floor`; entrou
`moves`), `gym_mon.gd` (lugar 15 = PYRE; `art_lift` e `rage_tint`, só visuais), `legend_hazard_art.gd`, `pmd_sprite.gd`
(`hold_frame`, `release_frame`, `look_lock`), `capture_victory_road.gd` (`--moves`, `--clean`, vento e chuva no `--bench`),
`check_victory_boss.gd`.

**Prancha:** `docs/map-mechanics/estrada-moltres-golpes.png`.

**Checks** (depois do último retoque): `victory seafoam power_plant safari moltres articuno elite_four gym_ legend`: total=43
falhas=0 tempo=213s; `check_victory_boss -- --fall`: OK. O check novo confere, nas três fases, que as asas apagam em todo Exposto
e só nele (até 2 quadros de atraso), com a cor e o quadro certos; que não sobra desenho de golpe na entrada, na brasa, na vitória
e na derrota, com vento, sol, colunas e trilha em cena; e a cor do renascido.

**Medição** (`--bench`, `--fixed-fps 60`, 1280 × 720, Intel, média / p95 em ms, duas execuções em série; antes às 20:10, uptime
3:09, carga 0,5 a 1,0; depois às 20:41, uptime 3:40, carga 2,2 a 1,9, em queda):

| Caso | Antes | Depois | Diferença das médias |
|---|---|---|---|
| Entrada | 3,98 / 5,28 e 4,01 / 5,25 | 3,98 / 5,20 e 3,97 / 5,23 | −0,02 |
| Repouso | 4,23 / 6,72 e 4,21 / 6,56 | 4,22 / 6,49 e 4,25 / 6,70 | +0,02 |
| Fogo | 4,88 / 7,57 e 4,89 / 7,38 | 4,99 / 7,69 e 5,07 / 7,81 | +0,15 |
| Incêndio | 4,34 / 6,95 e 4,48 / 6,93 | 4,33 / 6,57 e 4,34 / 6,83 | −0,08 |
| Sol | 4,51 / 7,09 e 4,61 / 7,53 | 4,50 / 7,02 e 4,48 / 7,08 | −0,07 |
| Vento | 4,44 / 7,18 e 4,37 / 6,97 | 4,58 / 7,21 e 4,56 / 7,16 | +0,17 |
| Chuva | 4,34 / 6,88 e 4,28 / 6,74 | 4,42 / 6,69 e 4,37 / 6,75 | +0,09 |

Dentro da meta de +0,6 ms, sem engasgos; 7 nós a mais. Um par anterior (20:34, carga até 9, com uma compilação alheia) foi
descartado: repouso 4,26 e 6,53, vento 8,03 e 14,39.

**Pontos fracos**
- O corpo apagado é cinza-claro, perto da cor da cinza que abriga: a silhueta, a fumaça e a mira separam os dois, não a cor.
- O sol cobre o Moltres quando ele está perto do centro, no fim da descida e no começo do recuo (0,6 s).
- Com o jogador longe do centro o sol só aparece no fim: quem avisa são as sombras, a luz do chão e os escudos.
- As penas das colunas são pequenas perto do encaixe aceso, e saem da vista quando ele está no alto da tela.
- No Mergulho, estrela, penas e marcas caem em cima do jogador atingido, e o corpo surge acima da cratera.
- As rajadas do vento são setas quase de sinalização: claras, mas o desenho menos natural do conjunto.
- A Onda de Calor em rosa e vinho lembra água; o ar tremendo é o que a liga ao calor.
- Os golpes do renascido continuam nas cores normais; só o corpo, o Incêndio e as penas do Sol ficam violeta.

**Não verificado:** luta jogada por gente; conforto e leitura em movimento (só quadros parados); outra placa de vídeo e outra
resolução; outro protagonista; os outros golpes sobre fogo e cinza (nesse chão só o Golpe de Ar e a Onda de Calor
foram olhados); o tempo de compilação dos shaders na entrada; estresse de horda e bot; a suíte inteira.

**Fechamento da S4:** suíte inteira com mapa, arena, entrada e golpes: total=350 falhas=0 tempo=399s. Falta o dono jogar.

## 17. S5: fechamento

### Regras (S5)

- **Penas** (`feather_storm`, `feather_frost`, `feather_flame`): itens-chave com `on_win`; a vitória no `source` entrega, em
  qualquer dificuldade, com a data do local vencido (`KeyItems.grant_win`). Com as três, `KeyItems.world_hint` mostra o boato no
  mapa-múndi. No servidor, `finish` as põe na conta; o evento `key` as recusa e o cliente não as escreve sozinho.
- **Visuais:** `data/skins_port.json`, somado a `skins.json` na carga. O local os dá por `first_reward.skin`, só na dificuldade que
  entrega prêmio, e não dependem da marca `gift`: quem venceu antes de eles existirem ganha na próxima vitória. A ficha
  trancada diz "Prêmio de um lugar secreto de Kanto", sem o nome.
- **Captura da ave:** `LegendCapture.site_win`, rolagem do Mewtwo: garantida se o jogador não a tem, senão a chance da fenda.
  Respeita a liberação da Caverna Cerúlea; antes dela, o resumo avisa.
- **Check:** `tools/check_secret_rewards.gd`; servidor em `supabase/tests/economy.mjs`.

### Calibragem (S5)

`tools/sim_run.gd` ganhou `--immortal=1` (não morre e soma o dano) e `--level=N` (chega ao chefe nesse nível). Normal, seeds 1–3. O
bot não desvia, não tem melhorias e pega sempre a primeira carta: vale para comparar locais, não como dificuldade real.

**Horda até 470 s**, em barras de vida cheias (seeds 1 / 2 / 3):

| Local | Barras | Golpes que tirariam a vida cheia |
|---|---|---|
| Usina | 12 / 30 / 34 | 0 / 0 / 0 |
| Cinnabar (referência) | 61 / 70 / 32 | 9 / 0 / 0 |
| Viridian (referência) | 76 / 51 / 38 | 0 / 0 / 11 |
| Safari | 223 / 103 / 141 | 54 / 0 / 18 |
| Espuma | 205 / 280 / 303 | 5 / 4 / 75 |
| Caverna Cerúlea (referência) | 486 / 429 / 656 | 157 / 185 / 335 |
| Estrada Vitória | 415 / 367 / 870 | 110 / 7 / 256 |

**Chefes, nível 45** (duração limitada a 900 s; barras de vida por minuto):

| Final | Seed 1 | Seed 2 | Seed 3 |
|---|---|---|---|
| Giovanni | > 900 s; 2,5 | > 900 s; 1,2 | 414 s; 2,6 |
| Zapdos | 708 s; 1,8 | > 900 s; 2,1 | 151 s; 2,2 |
| Articuno | não chegou | > 900 s; 2,5 | 148 s; 0,2 |
| Moltres | > 900 s; 3,7 | > 900 s; 2,6 | 253 s; 1,0 |
| Raro da Safari | > 900 s; 1,1 | não chegou | não chegou |

**Conclusão:** a ordem dos mapas é a planejada, e a Estrada fica no nível da Caverna Cerúlea, que abre no mesmo ponto. Nenhum
número mudou. A duração varia demais com as cartas para afirmar a meta de 3 a 4 minutos. A observar na partida do dono: o
salto da Usina para a Safari (cerca de 6×) e a luta do raro da Safari, quase não medida.

### Arte dos prêmios (S5v)

Só arte e tela: nenhuma regra nem número mudou. Prancha: `docs/map-mechanics/segredos-premios.png` (cada forma em três linhas:
original, visual e visual brilhante; à esquerda andando, à direita atacando, no mapa do prêmio).

**Visuais.** `tools/paint_port_skins.py` lê a folha comum e grava as 64 folhas (8 formas × 4 animações × normal e brilhante).
A troca é por região, não só por cor: a mesma cor serve a partes diferentes, e o script separa as partes pela mancha, pela
grossura e pela posição no quadro. Contorno externo, alfa e tamanho das folhas são os originais.

| Visual | Normal | Brilhante | Golpes |
|---|---|---|---|
| Cobre | corpo de cobre, pátina na sombra, ímãs e parafusos de ferro arroxeado; no Magnezone a tampa é toda pátina | o inverso: pátina no corpo, cobre gasto na sombra, ímãs de latão | Elétrico amarelo com borda de cobre; Aço em prata esverdeada |
| Savana | pelo de capim dourado, pés e ponta da cauda sujos de terra, capacete de barro, filhote verde | pelo de entardecer, capacete roxo, filhote azul-claro | Normal em palha |
| Aurora | corpo azul-noite; em cada plano claro a luz nasce verde embaixo e sobe até o violeta; casco de gelo | aurora vermelha: vinho, rosa e ouro, casco lilás | Gelo verde-água; Água azul-violeta |
| Campeão | azul da Liga, crista e cinto de ouro, calção vermelho; as veias do Machoke viram frisos de ouro | vinho, ouro claro e calção azul | Lutador vermelho-alaranjado com brilho de ouro |

- As duas versões saem da folha comum: a brilhante do jogo tem a mesma geometria.
- O Machop não tem cinto na folha; o script pinta um de 1 px na cintura, na linha que o braço menos corta.

**Penas.** `key_feather_storm` (farpas em degrau), `key_feather_frost` (pluma longa que dobra na ponta) e `key_feather_flame`
(ponta em duas labaredas), 12 × 12, em `pixel_icon.gd`.

**Fim da run.** O selo do visual ganha um nicho com o Pokémon já com ele, em escala inteira (2×; o Lapras, grande, em 1×).

**Mapa-múndi.** Com as três penas, elas cercam o anel de ilhotas ao sul de Johto e apontam para o meio dele, avançando uma de
cada vez em passos de 0,28 s; no centro gira um redemoinho pequeno. A placa de Johto fica dourada ("BOATO · BLOQ."). A barra
diz "BOATO", "A região ainda não abre: por ora, só as penas sabem o caminho." e "AINDA FECHADA". Como os marcadores fechados
não recebem foco, o boato também aparece na barra de Kanto, para quem joga no teclado ou no controle; ali ele ocupa a linha
que dizia "Próxima fronteira" ou como entrar.

**Verificação**
- Capturas em 1280 × 720 (`tools/capture_secret_rewards.gd`, prancha por `tools/secret_rewards_sheet.py`): as 8 formas, as 8
  direções, andando e atacando; a aba Visual trancada (Lapras; a do Magnemite foi gerada, não olhada) e liberada; o fim da run; o mapa-múndi antes e depois.
- `tools/run_checks.sh skins key_ secret_rewards regions run_end pokedex`: total=17 falhas=0 tempo=27s. O `check_skins` acha as
  41 formas × 4 animações.

**Pontos fracos**
- O Magnemite é pequeno e, na Usina, o cobre fica perto da cor da ferrugem do chão: quem o separa é o contorno.
- Quando os ímãs cruzam na frente da bola (ataque do Magnemite e do Magneton), alguns pixels do ímã saem de cobre.
- O filhote do Kangaskhan tem poucos pixels; de frente é uma mancha verde na bolsa.
- O cinto do Machop muda de linha em 1 px entre alguns quadros.
- A Pena da Geada, em 12 px, também pode ser lida como onda ou garra.

**Não verificado:** os quadros de Idle e Charge dentro do mapa (só nas folhas ampliadas, e não em todas as formas brilhantes);
as cores de todos os golpes (só o golpe inicial de cada forma, em quadros parados); evolução com o visual em jogo; animação
vista em movimento por gente; o Lapras em mapa claro; desempenho; a suíte inteira.

**Fechamento da S5:** suíte inteira: total=351 falhas=0 tempo=431s; `ECONOMY_OK`. Falta o dono jogar os quatro mapas.
