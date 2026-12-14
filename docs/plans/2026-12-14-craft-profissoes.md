# Craft e profissões (visão geral)

Situação: **ideias registradas em 2026-12-14, nada implementado**. É um documento de desenho, não um plano de fatia:
antes de implementar, detalhar aqui e abrir um plano por fatia (`CLAUDE.md` §2.1). O dono quer fazer isto **antes da
Torre de Batalha**.

## Pedido original

"Antes da torre de batalha, eu queria que implementar algo relacionado a craft e profissões."

"Vamos começar com 3 profissões: Pesquisador, Cozinheiro e Forjador."

## Decisões do dono

- **Três profissões:** Cozinheiro, Pesquisador e Forjador.
- **Escolha definitiva:** o jogador escolhe uma e fica para sempre com ela.
- **Comércio:** jogadores de profissões diferentes precisam trocar ou vender entre si o que só cada um produz.
- **Cozinheiro:** consumíveis, com efeitos permanentes ou buffs que duram uma run.
- **Pesquisador:** livros e pergaminhos que ensinam golpes ou dão experiência de maestria, mapas de fases ocultas etc.
- **Forjador:** itens para levar na run (ocupam o espaço de item ativo ou equipável e somem depois dela), mega pedras,
  TMs etc.
- **Tiers:** alguns itens têm raridade, que aumenta o efeito; o tier é sorteado na hora da produção.
- **Nível de profissão:** fabricar dá experiência; o nível libera receitas e melhora a chance de tier maior.
- **Portas para o futuro:** item que invoca raid em grupo, mapas secretos com versão especial de um chefe e
  recompensas únicas, entre outros.

## Ideias de craftáveis (propostas, ainda não aprovadas)

Tiers nas raridades que o jogo já usa (Comum, Raro, Épico, Lendário). O nível I, II ou III indica quando a receita é
liberada; os números de nível, custos, ingredientes e chances estão em aberto.

### Cozinheiro: o Pokémon em si

| Nível | Craftável | Efeito | O tier muda |
|---|---|---|---|
| I | Marmita | Cura durante a run | Quanto cura |
| I | Curry | Um bônus na run (dano, velocidade, XP); só um por run | Força do bônus |
| I | Petisco de tipo | Mais dano com um tipo na run | Porcentagem |
| II | Poffin | Sobe um IV para sempre, com teto | Quanto sobe |
| II | Menta | Troca a natureza | Escolher ou sortear |
| II | Isca aromática | Atrai um tipo específico na run | Frequência |
| III | Bolo shiny | Mais chance de shiny na run | Chance |
| III | Banquete | Bônus para o grupo (raids no futuro) | Força e duração |

### Pesquisador: conhecimento e acesso

| Nível | Craftável | Efeito | O tier muda |
|---|---|---|---|
| I | Caderno de campo | Experiência de maestria em um tipo | Quantidade |
| I | Lente de análise | Mais materiais na run | Quantidade extra |
| II | Tomo de golpe | Ensina um golpe exclusivo, que não existe em TM | Força do golpe |
| II | Mapa de fase oculta | Uma entrada em um local secreto | Recompensas |
| II | Pergaminho de clima | Escolhe o clima da run | Duração |
| III | Pergaminho de emblema | Troca a raridade ou o tipo de um emblema | Chance de melhorar |
| III | Mapa de chefe distorcido | Chefe especial com recompensas únicas | Dificuldade e prêmio |
| III | Sinal de raid | Abre uma raid em grupo (futuro) | Chefe |

### Forjador: equipamento

| Nível | Craftável | Efeito | O tier muda |
|---|---|---|---|
| I | Item equipável temporário | Começa a run já com o item | Potência |
| I | Item ativo | Bomba, ímã, escudo e afins | Potência ou cargas |
| I | Poké Bola especial | Melhor resultado na captura | Bônus |
| II | TM | Ensina um golpe dos jogos | Sem tier |
| II | Pedra elemental | Ingrediente de evolução ou de receitas | Sem tier |
| II | Totem de campo | Torre ou armadilha usada na run | Dano e duração |
| III | Mega pedra | Libera a megaevolução | Sem tier |
| III | Relíquia | Item equipável forte e exclusivo, com poucas cargas | Potência e cargas |

## Dependência entre profissões (proposta)

Cada receita de nível II e III pede um componente de outra profissão:

- Cozinheiro → Forjador: combustível da forja.
- Forjador → Pesquisador: lentes e ferramentas.
- Pesquisador → Cozinheiro: receitas e temperos identificados.

## Ideias anteriores ainda não avaliadas

- Materiais de run que dependem do local (cogumelos na Floresta de Viridian, fragmentos no Monte Lua, algas em
  Cerulean), o que dá motivo para voltar a locais vencidos.
- Primeira fatia pequena com uma profissão só (Cozinheiro: cerca de 5 ingredientes, 6 receitas e uma fogueira de
  cozinha no acampamento), para testar se o ciclo diverte.

## Pontos em aberto

1. **TM × tomo:** os dois ensinam golpe. Proposta: TM para golpes dos jogos, tomo para exclusivos.
2. **TMs da Loja Kecleon** (`data/tms.json`): se o Forjador as produz, a loja para de vender ou cobra muito mais.
3. **Efeitos permanentes:** com o teto atingido a procura acaba; o grosso do mercado deve ser de consumíveis.
4. **Falta de vendedor:** com poucos jogadores pode faltar uma profissão. Ideias: quadro de encomendas e Kecleon
   vendendo o básico bem caro.
5. **Escolha definitiva e várias contas:** pensar no abuso com contas secundárias (limites de troca, itens presos à
   conta).
6. **Venda:** "trocar/vender" pede preço em moedas. O roteiro social (`2026-12-13-online-social-roadmap.md`) deixou
   mercado e comércio por moedas fora de escopo; este sistema reabre essa decisão.

## Restrições técnicas

- Fabricação, gasto de materiais e sorteio do tier precisam acontecer no servidor (RPCs no padrão do roteiro social).
- As trocas online foram desenhadas para cartas do TCG; precisam ser estendidas para itens de craft.
- Materiais caídos na run são massa: usar o sistema de pickups em lote, sem nó por item (`CLAUDE.md` §1.2).
- Receitas, custos e chances em `data/*.json` (`CLAUDE.md` §2.3).
