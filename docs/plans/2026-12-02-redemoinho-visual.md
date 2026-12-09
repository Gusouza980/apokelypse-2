# Plano: Redemoinho (Água) mais bonito e realista

- Data: 2026-12-02
- Estado: **concluída** em 2026-12-02 (feita direto, por ser um ajuste visual pedido sem mudar mecânica).
- Pedido original (dono): "melhore a animação do ataque whirlpool. Hoje ele é um círculo reto sem muitos
  detalhes. Quero que deixe a animação dele bem mais bonita e realista, com mais particulas, porém
  sempre tomando o cuidado com a performance".

## Resultado visível ao jogador

O Redemoinho deixa de ser um disco plano com listras e vira uma **depressão de água em movimento**:
- **Nasce inchando** (do olho para fora, com onda de choque no chão e um esguicho de gotas) e **esvazia no fim**,
  encolhendo e girando mais rápido até um esguicho para cima, a poça molhada e anéis de onda que se abrem.
- **Gira de verdade:** rotação diferencial (mais rápido perto do olho), **braços largos e filetes finos em
  espiral**, **fiapos de espuma presos na água** que giram com cada anel, o **olho escuro** com um anel, **luz
  de cima à esquerda** dando profundidade e uma **borda ondulante**.
- **Lábio de espuma com bolhas** na beira, e **ondas** que saem dele; um **lábio e jatos finos por cima dos
  personagens** (a crista da frente e colunas de respingo que sobem da borda e se desfazem).
- **Partículas** (todas no sistema em lote): gotas que saem da borda **na direção do giro** e caem respingando,
  **bolhas novas** (anel claro com reflexo, sobem balançando e estouram) e as gotas do nascimento e do fim.

## Fora de escopo

Mecânica (dano, puxão, raio, duração e a defesa por categoria não mudam), os outros golpes de água e som.

## 1. O que existia

`shaders/fx_water.gdshader` modo 5: um quad achatado com braços em espiral de 3 tons, anel de espuma de
pontinhos na borda e 2 gotas por tique (0,4 s). Captura: `docs/plans/redemoinho-visual-antes.png`.

## 2. Decisões técnicas (todas dentro de CLAUDE.md 1.5 e 1.6)

- **A maior parte do detalhe é shader, sem custo de CPU:** o modo 5 do `fx_water.gdshader` foi reescrito (rotação
  diferencial, dois conjuntos de espirais, fiapos por anel, olho, lábio, ondas) e ganhou o **modo 6** (crista e
  jatos acima dos personagens), um segundo quad (`Fx.W_WHIRL_TOP`, camada 4) com o raio da borda em `extra`.
  GL Compatibility, pixel art de 2 px com os mesmos 5 tons de azul da Água.
- **Partículas no `FxParticles`** (lote, capacidade fixa, simulação simples): novo tipo **`BUBBLE`** (cap 192,
  sobe com balanço lateral, `look` 7 no `fx_particle_common.gdshaderinc`: anel, reflexo, estouro no fim) e as
  gotas `DROP` de sempre. A emissão é por cadência da idade do golpe (`area_system._whirl_fx`), **sem estado
  novo por redemoinho**: uma gota a cada 0,04 s e uma bolha a cada 0,07 s (≈ 40 partículas/s por redemoinho, no
  máximo 2 vivos), no nascimento 12 gotas e no fim 18; nada de objeto por partícula.
- **Sem aleatoriedade de jogo:** a posição das partículas vem de senos da idade; o resultado é igual em toda
  execução com a mesma seed.
- Foi tirada uma névoa com `DUST` que eu tinha posto: virava quadrados cinzentos; o respingo do tique antigo
  (2 gotas por 0,4 s) saiu, trocado pela emissão contínua.

## 3. Medição (`stress_horde --fixed-fps 60`, 1000 inimigos, mesma seed, 3 rodadas, na tomada)

Antes = a versão anterior (cópia do projeto); depois = esta. Tempo médio por quadro / p95:

| Caso | Antes | Depois |
| --- | --- | --- |
| só Redemoinho (Squirtle) | 11,35 ms / 17,3 | 11,26 ms / 17,0 |
| 8 golpes de água (com o Redemoinho) | 11,00 ms / 17,8 | 10,89 ms / 17,3 |

Sem perda: a diferença está dentro do ruído entre rodadas (± 0,3 ms). As **mortes são idênticas** (8522 e 5718),
confirmando que só o visual mudou; os nós aumentaram em 1 (o quad novo). Os shaders compilam no carregamento
(o `FireFx` já desenha todas as camadas por dois quadros), então não há engasgo no primeiro uso.

## 4. Verificação

- `tools/capture_whirlpool.gd` (novo; `--tag=antes|depois`): lança o Redemoinho sobre dez inimigos e salva recortes
  ampliados no nascimento, no meio, no fim e na poça. Capturas revistas: `redemoinho-visual-antes.png` e
  `redemoinho-visual-depois.png`.
- **83 checks passam** (nenhum precisou mudar); `save.json` sem alteração.
- **Não verificado:** máquina fraca; o Redemoinho evoluído e com o alcance máximo (+30 % de raio, +50 % de duração)
  só foi visto pelo tamanho proporcional do quad.
