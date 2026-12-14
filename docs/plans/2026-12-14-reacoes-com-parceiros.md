# Reações com companheiros e Barra de Sintonia (visão geral)

Situação: **desenho registrado em 2026-12-14, nada implementado**. É um documento de desenho, não um plano de fatia:
antes de implementar, fechar os números aqui e abrir um plano por fatia (`CLAUDE.md` §2.1).

## Pedido original

"Vamos pensar agora em outra mecânica que podemos adicionar ao jogo alem da torre e das profissões." Entre as ideias, o
dono escolheu as reações com o parceiro: "Vamos lapidar melhor essa questão dos parceiros. Como funcionaria a reação
quando o jogador tiver 2 parceiros capturados?"

É o caminho para a mistura de tipos que o dono já tinha reservado ao sistema de parceiro
(`2026-12-01-estados-de-tipo.md`, Q2): as cartas continuam saindo só pelos tipos do Pokémon jogado.

## Decisões do dono

- Reações entre o jogador e os companheiros capturados.
- Trio completo: **Barra de Sintonia**.
- O golpe combinado dispara **no botão**.

O restante abaixo é proposta, ainda não aprovada item a item.

## Regras das reações

1. A reação nasce de um **estado no inimigo** posto por um membro do time e detonado pelo golpe de outro.
2. Cada dupla do time tem sua reação; três membros formam três duplas.
3. Uma reação por inimigo por vez, com intervalo de cerca de 1,5 s. O golpe que acabou de acertar escolhe a dupla.
4. O dano escala com o nível do jogador, não com a força do companheiro.
5. Dois membros da mesma família não reagem entre si; só acumulam o estado mais rápido.

## Famílias

| Família | Tipos |
|---|---|
| Água | Água, Gelo |
| Choque | Elétrico, Psíquico, Voador |
| Ferida | Fogo, Veneno, Dragão |
| Prisão | Planta, Terra, Inseto |
| Quebra | Pedra, Lutador, Aço |
| Sombra | Fantasma, Sombrio, Fada |

**Normal** é coringa: detona qualquer estado com um impacto simples.

## As 15 reações

| Famílias | Reação | Efeito |
|---|---|---|
| Água + Choque | Condução | O choque salta entre os molhados |
| Água + Ferida | Vapor | Nuvem que cega |
| Água + Prisão | Brotação | Raízes se espalham pelo grupo |
| Água + Quebra | Estilhaço | O inimigo trinca e solta lascas |
| Água + Sombra | Névoa | Inimigos atacam mais fraco |
| Choque + Ferida | Sobrecarga | Explosão que empurra |
| Choque + Prisão | Curto-circuito | Os presos tomam choque contínuo |
| Choque + Quebra | Colapso | Atordoa em área |
| Choque + Sombra | Pesadelo | Inimigos atacam uns aos outros |
| Ferida + Prisão | Incêndio | O dano contínuo passa aos vizinhos |
| Ferida + Quebra | Fratura | O inimigo recebe mais dano |
| Ferida + Sombra | Praga | Ao morrer, o inimigo contamina quem está perto |
| Prisão + Quebra | Soterramento | Dano forte em quem está preso |
| Prisão + Sombra | Colheita | Cura o jogador |
| Quebra + Sombra | Execução | Elimina inimigos com pouca vida, menos chefes |

Proposta de entrega: 6 reações primeiro, o restante depois.

## Barra de Sintonia

- Cada reação enche a barra. Variar vale mais: cerca de 4 pontos ao repetir a dupla e 7 ao usar outra, numa barra de
  100.
- Teto de ganho por segundo, para a horda não encher a barra num instante.
- Meta: um golpe combinado a cada 60 a 90 s. Números iniciais, a medir.
- Com um companheiro só, a barra funciona e solta um golpe em dupla, mais fraco.
- Trocar um companheiro mantém metade da barra.
- Dano com teto em chefes.
- Animação curta, com menos de 1 s de pausa.

## Golpe combinado

Montado em camadas, para não desenhar um golpe por trio:

| Quem | O que define |
|---|---|
| Pokémon do jogador | A forma: onda, chuva, explosão ou feixe |
| Primeiro companheiro | Uma camada de efeito do tipo dele |
| Segundo companheiro | Outra camada |

## Interface

- A tela de comparação de companheiros mostra as reações que se ganha e perde ao trocar.
- A HUD ganha a Barra de Sintonia.
- O botão precisa de tecla, controle e toque; a tecla está em aberto (`C` já lança a Pokébola).

## Pontos em aberto

1. **Condução × Encharcado:** hoje Água já aumenta o dano Elétrico (até +48%). Esse bônus passa a fazer parte da
   Condução, para não contar duas vezes, ou continua e a Condução só acrescenta o salto?
2. **Pokémon de dois tipos:** qual família vale em cada golpe (proposta: a do tipo do golpe, não a da espécie).
3. **Frequência do segundo companheiro:** medir em quanto tempo de run o time costuma ficar completo; se for tarde,
   a barra quase não aparece.
4. **Modos:** como Agressivo, Defensor e Suporte mudam onde os estados e as reações acontecem.
5. **Visual** das 15 reações e das camadas do golpe combinado.

## O que já existe no port

- Companheiros: até 2, com três modos (`2026-12-03-companheiros-captura.md`, `scripts/ally_team.gd`,
  `scripts/run_ally.gd`).
- Estados na horda em arrays paralelos (`scripts/horde_system.gd`): queimadura, veneno, encharcado, paralisia, frio,
  confusão, cegueira, drenado, raízes, fragmentado, vulnerável, quebra, fraqueza, anticura e ferida, entre outros.
- Ponto de acerto comum: `Combat.strike` (`scripts/combat.gd`). Conferir antes de planejar que estado cada tipo aplica
  em todos os golpes (Fantasma, Inseto e Sombrio usam mecânicas próprias).

## Restrições técnicas

- Reação é processada em lote, junto da horda, sem nó nem alocação por inimigo (`CLAUDE.md` §1.2 e §1.4).
- VFX em massa: medir com `scenes/stress_horde.tscn` antes e depois (`CLAUDE.md` §1.6).
- Famílias, reações e números da barra em `data/*.json` (`CLAUDE.md` §2.3).

## Ligações com outros planos

- `2026-12-14-craft-profissoes.md`: o Cozinheiro pode fazer um prato que fortalece uma reação.
- Torre de Batalha: andares podem anular ou ampliar reações.
