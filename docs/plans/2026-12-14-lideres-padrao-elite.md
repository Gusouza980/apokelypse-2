# Líderes de ginásio no padrão da Elite 4

Situação: **em andamento** (fatia 1, Brock). Vem antes da Torre de Batalha.

## Pedido original

"Precisamos dar uma lapidada nos ataques dos líderes de ginásios, assim como fizemos com a Elite 4. Analise bem como
fizemos com eles, os padrões visuais, de dificuldade, etc, e aplique nos ataques de todos os líderes de ginásio do
jogo que ainda não estão dentro do padrão."

Decisões do dono (14/12/2026): dificuldade em **curva crescente** (a Elite 4 segue sendo o topo); desenho por
**subagente Fable 5.2**, pelo método aprovado no Bruno; **Brock primeiro**, para o dono jogar e aprovar.

## Situação atual

Os 8 líderes (29 Pokémon) sorteiam 3 golpes (o ás, 4) da lista do tipo em `data/gym_moves.json`: 13 geometrias
genéricas, um visual por tipo, repertório diferente a cada tentativa. Nenhum está no padrão.

## O padrão (do plano `2026-12-12-elite-quatro-ataques.md`, §3, §6 e §17)

1. Kit fixo por Pokémon, em dados; o sorteio só varia a ordem.
2. Fases por vida e fúria no ás.
3. Leitura antes de volume: golpe pesado deixa janela de punição (`recover`, Exposto) ou canal que se interrompe.
4. Uma regra por líder, escrita no cartão de apresentação.
5. Cada golpe tem **desenho reconhecível** (atlas de motivos), em três tempos: aviso, golpe e eco; o corpo faz a pose.
6. Aviso nunca fere; nada de área cheia; pixel art em grade de 2 px.

## Curva de dificuldade

Valores na dificuldade Normal. O dano por segundo de cada Pokémon fica igual ao atual ou até 10% acima.

| Ginásio | Aviso mínimo | Golpes (equipe / ás) | Fases | Combos | Punição (`recover`) |
|---|---|---|---|---|---|
| Brock | 0,6 s | 3 / 4 | 2 | só na fúria do ás | longa (1,2–1,6 s) |
| Misty, Surge | 0,55 s | 3 / 4 | 2 | ás | 1,0–1,4 s |
| Erika, Koga | 0,5 s | 3 / 4–5 | 2 | ás | 0,9–1,2 s |
| Sabrina, Blaine | 0,45 s | 4 / 5 | 3 | ás e um da equipe | 0,8–1,0 s |
| Giovanni | 0,4 s | 4 / 5 | 3 | vários | 0,6–0,9 s |
| Elite 4 (referência) | 0,3 s | 4 / 5 | 3 | muitos | 0,6–1,2 s |

## Fora de escopo

Mecânicas de arena (pedregulhos, muros etc.), horda, vida e velocidade, recompensas, Elite 4, lendários, Torre.

## Contexto do jogo web

Os kits são desenho próprio deste port, como na Elite 4; não há número do web a seguir.

## Brock (fatia 1)

Regra **Guarda de Pedra**: "A defesa dele é dura. Depois de um golpe pesado, fica exposto: ataque nessa hora."
Ensina a janela de punição no primeiro ginásio.

| Pokémon | Golpe (fase) | O que faz | Desenho |
|---|---|---|---|
| Geodude | Rolamento (1) | duas investidas seguidas; depois fica exposto | Geodude vira pedra rolando, sulco no chão |
| | Arremesso de Pedra (1) | 3 pedras onde o jogador está | braço que arremessa e pedra caindo com sombra |
| | Magnitude (2) | anel com abertura saindo do corpo | punhos no chão, onda de entulho |
| Onix | Tumba de Rochas (1) | cela de pedras com uma saída e pedras dentro | muralha que cai pedra a pedra |
| | Constrição (1) | anel que fecha com a abertura girando | o corpo do Onix em gomos apertando |
| | Paciência (2) | canal; se não for interrompido, solta um anel forte | Onix encolhe, pedras sobem, explode |
| Kabutops | Foice Cruzada (1) | duas linhas em X no jogador | dois cortes de foice |
| | Jato d'Água (1) | investida que deixa poça lenta | foices à frente, rastro de água |
| | Deslize de Pedras (2) | pedras em sequência pela arena | avalanche com sombras |
| | Dança das Foices (fúria) | combo: jato, cruz e giro; exposto no fim | arcos de foice e estrela de impacto |

## Passos

1. **B0. Infraestrutura:** kit em ginásio comum (fase por fração de vida, regra no cartão, skins por líder, família de
   shader); nada muda para quem não tem kit.
2. **B1. Brock, lógica e dados:** kits em `data/gyms.json`, check novo, ajuste dos checks K3.
3. **B1v. Brock, visual:** subagente Fable 5.2; capturas em `docs/gym-moves/brock*.png`.
4. **Dono joga** e aprova o padrão. Só então os outros 7, um por fatia, na ordem de Kanto.

## Critérios de aceite (Brock)

- [ ] Cada Pokémon do Brock tem kit fixo, igual em toda tentativa.
- [ ] Todo golpe avisa por 0,6 s ou mais e nenhum fere no aviso.
- [ ] Golpe pesado deixa o Exposto; Paciência pode ser interrompida.
- [ ] Os outros 7 ginásios se comportam como antes.
- [ ] Cada golpe é reconhecível na captura sem ler o nome.
- [ ] Desempenho: pior caso com até 48 perigos, custo do desenho < 0,6 ms.
- [ ] O dono jogou e aprovou.
