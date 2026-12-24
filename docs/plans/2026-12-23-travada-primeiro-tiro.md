# Travada no primeiro tiro

**Pedido:** "Corrigir a travada" (cerca de 1 s no primeiro tiro de fogo que acerta algo, achada nas capturas dos mapas secretos).

**Resultado visível:** a partida começa sem congelar; a preparação acontece na tela de loading.

**Fora de escopo:** encurtar o loading, separar o `shot_blob.gdshader` por tipo.

## Causa
- O tranco visto nas capturas era o `FireFx` nascendo no primeiro acerto. Numa partida real isso já era feito no loading (`RunLoader._warm_up`); as capturas montam a cena sem ele.
- A travada real era outra: o `ShotSystem` nascia no primeiro disparo, e o driver compilava ali o `shot_blob.gdshader` (86 KB, o visual de todos os tiros).

## Correção
`RunLoader._warm_up` prepara também o `ShotSystem` e o `EnemyShots` (`warm()`: uma instância de tamanho zero) e cria o `AreaSystem`, que já se aquece sozinho.

## Medição
`tools/measure_hitches.gd` (loading real, com janela, tempo real, seed 1, Intel; a NVIDIA segue sem driver). Pior quadro depois do loading:

| Caso | Antes | Depois |
|---|---|---|
| Primeira abertura (caches do Godot e do Mesa vazios) | 4406 ms | 178 a 181 ms |
| Segunda abertura | 3640 ms | 29 a 37 ms |
| Cache cheio | 156 ms | 25 ms (Squirtle, Usina) |

O tempo vai para o loading: a primeira abertura foi de 33 para 38 s, e a segunda de 8 para 13 s. O tranco de 0,18 s que sobra é só da primeira
abertura; aquecer as partículas do rastro não mudou nada (testado e desfeito), e a origem não foi achada.
