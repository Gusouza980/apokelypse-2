# Ampliação do álbum TCG — 14/12/2026

Pedido original — Rodar o scraper de cartas TCG para pegar todos os sets e cartas ainda ausentes.

O álbum passa de 2 sets e 309 cartas para 177 sets e 20.811 cartas. Os registros de Base e 151 permanecem iguais. O escopo é a carga de conteúdo do álbum já portado, sem mudanças de mecânica, balanceamento ou serviços online. Não há fórmulas do jogo web a converter nesta carga.

## Carga e fontes

1. Consultar os sets do Pokéfiles e processar os IDs com as funções de `tools/scrape_pokefiles.py`, reutilizando PNGs existentes. A API retornou 20.461 IDs distintos. Em xy7, smp, sm10, sm11, svp e sve, manter também os 19 registros que excedem os totais anunciados.
2. Em cinco sets a API só devolveu 100 registros por set, inclusive após consultar a página seguinte. Completar por ID com [Pokémon TCG Data](https://github.com/PokemonTCG/pokemon-tcg-data/tree/master/cards/en), usando os campos de imagem small e large e a normalização do scraper.

| Set | Cartas complementares | Total |
| --- | ---: | ---: |
| ecard2 | 82 | 182 |
| pl3 | 53 | 153 |
| bw10 | 5 | 105 |
| sm4 | 26 | 126 |
| swsh8 | 184 | 284 |

3. Para links de imagem indisponíveis, usar o [Pokellector](https://www.pokellector.com/sets) após conferir set, número e nome. São as 12 cartas de cada um dos sets mcd14, mcd15, mcd17 e mcd18, além de hsp-HGSS18 e svp-102.
4. Consolidar por data e ID e importar no Godot. Os complementos foram feitos nesta carga. Ao atualizar os cinco sets da tabela, comparar os IDs antes de substituir o catálogo, pois o scraper padrão substitui o set inteiro.

## Aceite

- [x] 177 sets, 20.811 IDs únicos, todos os IDs anteriores preservados.
- [x] Validar os 21.165 PNGs, incluindo os 354 logos e símbolos.
- [x] Atualizar os totais esperados e executar `tools/run_checks.sh tcg` com save isolado, sem falhas.

## Compressão WebP

Pedido complementar — Reduzir o tamanho das imagens com uma pequena perda de qualidade. Mantivemos a resolução de cada carta e os PNGs de logos e símbolos. Não houve mudança nos IDs, metadados ou regras do álbum.

- Converter as 20.811 cartas com Pillow em WebP, qualidade 90 e método 4. O conjunto de cartas caiu de 2.993.332.696 para 587.816.868 bytes (redução de 80,4%). O total inclui apenas as imagens de cartas, sem o custo de alocação do sistema de arquivos.
- Aplicar a mesma codificação nas próximas coletas. Usar o importador keep e ler os bytes via res:// para evitar nova compressão no pacote exportado.
- [x] Decodificar todas as cartas e conferir dimensões, comparar a amostra base1-4 e validar que apenas a extensão mudou no catálogo.
- [x] Conferir o scraper com uma carta e um logo locais. Executar os checks tcg, online_chat_ui, online_trades_ui e online_wishlist_ui (4 passaram).
- [x] Exportar o pacote Linux no Godot 4.7.2, montar o PCK em projeto isolado, localizar as 20.811 cartas e decodificar uma a cada 100. Persistem os dois erros conhecidos do UID de áudio durante a varredura.
