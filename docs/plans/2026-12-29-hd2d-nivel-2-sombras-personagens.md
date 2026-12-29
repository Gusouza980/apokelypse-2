# HD-2D nível 2: sombras dos personagens (Floresta de Viridian)

**Estado:** planejada, aguardando o "executar" do dono.

## Pedido

Depois de remover as copas em primeiro plano, o dono pediu o plano da próxima etapa: os
personagens lançarem sombra na mesma direção das árvores e dos muros.

## Resultado visível

No estilo HD-2D, na Floresta de Viridian, Charmander, horda e chefes projetam no chão uma sombra
com a própria silhueta, animada junto com o quadro, inclinada para baixo e para a direita como as
sombras longas do cenário. Quem voa tem a sombra afastada do corpo, o que mostra a altura.

## Fora de escopo

Outros mapas, Clássico, normal maps, projéteis, gemas e pickups, colisão e balanceamento.

## Contexto

- Não há mecânica do jogo web a portar: é efeito visual autoral.
- Direção do sol: `LOW_SUN = (0,62; 0,42)` por px de altura (`shaders/low_sun.gdshaderinc`).
  Um pixel do sprite a `h` px acima dos pés cai em `(x + 0,62h; pés + 0,42h)`.
- Horda (`scripts/horde_render.gd`): um `MultiMesh` em ordem de Y; a instância já leva o quadro no
  atlas (`INSTANCE_CUSTOM`) e o Y dos pés (`COLOR.r`). Não há sombra desenhada para ela hoje.
- Charmander: elipse fixa (`Charmander/Shadow` em `scenes/slice_clearing.tscn`).

## Desenho

- **Horda:** um segundo `MultiMeshInstance2D` usando **o mesmo `MultiMesh`**, com um shader de
  sombra que achata e inclina o quad a partir dos pés. Sem cálculo novo na CPU, sem nó por
  inimigo; custo esperado de 1 draw call mais preenchimento.
- **Ordem:** abaixo de todos os corpos e das árvores, acima do chão.
- **Jogador e chefes:** o mesmo shader num sprite que acompanha quadro, direção e deslocamento.
  A elipse do jogador continua como sombra de contato, mais fraca.
- **Sobreposição:** na horda densa as sombras somam e podem virar uma mancha. Começar com alfa
  baixo; se não bastar, avaliar alternativas e medir antes (um `CanvasGroup` custa uma passada).
- **Sumir junto:** sombra não aparece para morto, Fantasma fora do alcance, debaixo da terra
  (Cavar), e acompanha a névoa do clima.
- Liga e desliga pelo `Hd2dStyle`, só com o `hd2d_depth` do tema.

## Passos

1. **S0** (visual): inventariar como chefes, legendários e aliados são desenhados e quais já têm
   sombra; medir a base no `stress_horde`.
2. **S1** (visual): sombra da horda; check e medição.
3. **S2** (visual): jogador, chefes, legendários e aliados; check.
4. **S3**: capturas, medição final, suíte inteira e registro. Parar para o dono jogar.

Passos visuais por subagente Opus, esforço `medium`; um commit por passo.

## Critérios de aceite

1. Clássico e os outros mapas com a mesma imagem de antes.
2. Sombras na direção das árvores, presas aos pés, acompanhando animação e voo.
3. Com 1000 inimigos, inimigos, tiros, avisos e gemas continuam legíveis.
4. Sombra some junto com o corpo (morte, Fantasma, Cavar, névoa).
5. A etapa soma no máximo 0,5 ms no `stress_horde` (`--fixed-fps 60`, 1000 inimigos, duas
   rodadas, 720p e 1080p). Se passar, a horda usa uma elipse em lote no lugar da silhueta.
   O orçamento total do HD-2D (+1,5 ms) já está estourado na Intel pelo nível 1 e não é
   resolvido aqui.
6. Checks: `hd2d`, `visual_style`, `horde`, `relief` durante o trabalho; suíte inteira no fim.
7. Aprovação do dono jogando.

## Registro

(a preencher)
