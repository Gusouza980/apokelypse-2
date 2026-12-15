# Fatia: reações com companheiros e Barra de Sintonia

- Data: 2026-12-14
- Estado: implementada e verificada por checks, capturas e estresse; falta o dono jogar.
- Desenho: `2026-12-14-reacoes-com-parceiros.md`.
- Pedido original (dono): "Pode desenvolver com base no planejamento. As animações de efeito devem seguir o padrão
  pixel art do jogo, porém serem bem bonitas, agradáveis e bem desenhadas. Utilize um subagente fable 5.2 para elas.
  Para questões de HUD e interface utilize um submodelo com opus 5.5. Para o restante pode utilizar o sonnet."

## Resultado visível ao jogador

Com um ou dois companheiros, golpes de fontes e famílias diferentes no mesmo inimigo disparam uma das 15 reações (ou o
Impacto, com Normal). Cada reação enche a Barra de Sintonia; cheia, `Espaço` (controle: ombro direito; toque: botão da
HUD) solta um golpe combinado.

## Fora de escopo

Pratos e andares que mexem em reações, sinergias com maestria, reações sem companheiros. O mecanismo é novo: não existe
no jogo web, então não há números de referência; todos os valores de `data/reactions.json` são iniciais.

## Decisões para os pontos em aberto do desenho (minhas; o dono pode mudar)

1. **Condução × Encharcado:** o bônus atual de Água sobre Elétrico fica como está; a Condução só acrescenta o salto.
2. **Dois tipos:** vale o tipo do golpe que acertou, não o da espécie.
3. **Marca própria em vez dos estados:** cada acerto deixa uma marca (família + quem acertou) por 4 s. É o "estado
   posto por um membro", uniforme para os 18 tipos (Fantasma, Inseto e Sombrio usam mecânicas diferentes) e sem
   varrer os arrays da horda.
4. **Praga:** o alvo é vigiado por 4 s; se morrer, envenena quem está perto.
5. **Forma do golpe combinado:** pelo primeiro tipo do Pokémon do jogador. **Camadas:** efeito pela família do
   primeiro tipo de cada companheiro; o desenho usa o tipo.
6. **Intervalo global:** a mesma reação não repete em menos de 0,2 s, e no máximo 6 são resolvidas por tick (custo e
   leitura na tela).

## Como é feito

- `scripts/reactions.gd`: marcas em arrays por slot (sem tocar na horda), fila de capacidade fixa e um
  `_physics_process`. `Combat.strike` só lê a marca e enfileira; sem companheiro, custa um teste de nulo.
- Quem acertou: a vaga do companheiro vai nos bits altos de `Combat.ally_kit`, que os tiros e terrenos já carregam.
- `data/reactions.json`: famílias, reações e números.
- `scripts/reaction_fx.gd`: desenho (subagente Fable 5.2). HUD e telas: subagente Opus 5.5.

## Desempenho (antes)

`scenes/stress_horde.tscn -- --count=1000 --horde=1 --cast=1 --fire=1 --allies=2`, `--fixed-fps 60`, Intel RPL-P,
1280×720, duas execuções iguais: média 18,11 / 18,13 ms, p95 26,4 / 26,2 ms, p99 32,5 / 32,6 ms, 6588 mortes,
2805 nós.

## Critérios de aceite

1. Dois companheiros e o jogador com tipos de famílias diferentes disparam as três reações do time.
2. Fonte repetida, mesma família ou inimigo em intervalo não reagem; sem companheiro nada acontece.
3. As 15 reações e o Impacto têm efeito de jogo e desenho próprio em pixel art.
4. A barra enche (mais ao variar a dupla), respeita o teto por segundo, cai à metade ao trocar de companheiro.
5. O golpe combinado sai no botão, só com a barra cheia, e o dano em chefe tem teto.
6. HUD com a barra e o botão; a tela de comparação mostra as reações que se ganha e perde.
7. Checks novos e os de companheiros, golpes e HUD passam; estresse medido depois.

## Resultado (2026-12-14)

- Suíte inteira: 335 checks, 0 falhas (inclui `check_reactions` e `check_reactions_hud`).
- Capturas em `docs/reacoes/`: cada reação, o golpe combinado nas 4 formas, barra, comparação e pausa.
- Arte: atlas `assets/vfx/reaction_fx_atlas.png` (`tools/make_reaction_fx_atlas.py`); regerar exige `--import`.

### Desempenho (depois)

A máquina tinha acabado de reiniciar e os tempos absolutos oscilaram, então o código de `HEAD` e o novo foram medidos
alternados, três pares, mesmo comando de cima (média / p95, em ms):

| Par | Antes | Depois |
|---|---|---|
| 1 | 21,19 / 31,44 | 18,98 / 28,09 |
| 2 | 25,37 / 41,64 | 22,53 / 33,80 |
| 3 | 21,98 / 33,71 | 21,22 / 31,77 |

Sem custo mensurável. Mortes: 6588 antes e 8582 depois (+30%), ou seja, as reações deixam o time bem mais forte. Com
mais mortes a carga não é idêntica; os dois lados seguram 1000 inimigos vivos.

### Não verificado ou a observar

- Partida real e animação em movimento (só quadros parados); equilíbrio dos números.
- Toque em aparelho, botão do controle e clarão ao soltar o golpe.
- O desenho principal cobre o inimigo-alvo por cerca de 0,5 s; a Explosão quase cobre o chão por 0,15 s.
- Na pausa, a terceira reação do time só aparece rolando a lista.
- Na comparação, se a linha de bônus quebrar em duas, o quarto trait de um lendário corta um pouco (já acontecia).
