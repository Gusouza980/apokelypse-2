# Plano: importar a partida do web no Godot

- Data: 2026-12-13
- Estado: **implementado; falta jogar com um save real do web** (ver critérios)
- Pedido original (dono): "Pode adicionar o botão de exportar na versão web e o de importar no godot". Antes, o dono pediu que o jogador traga do web maestrias, skins, shinies, Pokédex, vínculos e megapedras.

## 1. Resultado visível ao jogador

- **Web:** em Ajustes → Conta, o botão **Exportar partida** baixa `apokelypse-partida-AAAA-MM-DD.json` com a partida atual (modo local e nuvem; convidado não tem partida para exportar).
- **Godot:** no acampamento, em Ajustes, o botão **Importar partida do web** abre o seletor de arquivo. Depois de escolher o JSON, o jogo mostra o que entrou (Pokémon e brilhantes novos) e reinicia a tela para tudo aparecer.
- Antes de importar, o save atual é copiado para `user://save.antes-do-web.json`. Nada que o jogador já tinha no Godot se perde.

## 2. Fora de escopo

- Ler a nuvem do Firebase a partir do Godot (ver a análise da conversa: chave restrita aos domínios do site, login com Google, e Firebase fora do escopo pelo `CLAUDE.md` 2.4).
- Aplicar skins no jogador (fatia 2 do plano `2026-12-12-skins-e-shinies-do-web.md`). Aqui só entram os dados de `skins` e `skinPick`, guardados como vieram.
- Importar em Android pelo seletor nativo: o `FileDialog` do Godot é o da própria engine. Fica para ver na exportação Android.

## 3. Formato do arquivo (contrato entre web e Godot)

```json
{ "app": "apokelypse-web", "format": 1, "exported": "2026-12-13T12:00:00.000Z", "save": { ...partida como em js/core/db.js... } }
```

- `save` é exatamente `G.DB.save` (`newSave` do web, `VERSION` 4). O Godot aceita também um save cru (sem o envelope), para quem extrair à mão.
- Rejeitado: JSON que não é do web, `format` diferente de 1, ou `owned` vazio.

## 4. Regras de fusão (`scripts/web_import.gd`)

Feita sobre o save do Godot (`SaveGame.data()`), sem apagar nada local. Idempotente: importar duas vezes dá o mesmo resultado.

| Tipo de valor | Regra |
| --- | --- |
| Número | máximo (moedas, tickets, estatísticas, vínculos, maestria, quantidades de megapedra) |
| `at` (data de conquista) | o menor, ignorando zero |
| `iv` (IVs de um Pokémon) | o de maior soma |
| Booleano | ou (`true` se um dos lados for `true`) |
| Lista só de textos (ex.: `ptm`) | união, na ordem do local e depois a que faltar |
| Outras listas (`pnat`, `ptraitSel`) | fica a do local, se não estiver vazia; senão a do web |
| Texto e `null` | fica o do local; se o local não tiver, o do web |
| Chave que só o web tem (ex.: `skins`, `skinPick`, `fxOwn`, `pity`) | copiada como veio |
| `v`, `created`, `updated`, `name` | não são importados |

Depois da fusão, `SaveGame.migrate` sanitiza tudo, como já faz com um save de disco.

## 5. Passos

| # | Passo | Entrega | Como confirmar |
| --- | --- | --- | --- |
| I1 | Web: botão de exportar | `js/ui/settings-ui.js` (`exportSave`, botão `set-export` em Conta) e `node tools/build.js` | build gera `js/app.min.js`; botão aparece fora do convidado |
| I2 | Godot: fusão e leitura | `scripts/web_import.gd` (`read_export`, `merge`, `apply`) | `tools/check_web_import.gd` com um JSON de exemplo |
| I3 | Godot: botão e seletor | `camp_menu.gd` (botão em Ajustes) e `title_screen.gd` (`FileDialog`, aviso, reinício da tela) | abrir o acampamento, escolher o arquivo de exemplo |

## 6. Critérios de aceite

- [x] Web: `node --check` e `node tools/build.js` passam. *Não rodei o botão no navegador:* o JSON de exportação não foi gerado de verdade.
- [x] Godot: `check_web_import` passa (fusão de número, data, IV, booleano, união, chave só do web, rejeição de arquivo inválido, `apply` grava). A cópia `user://save.antes-do-web.json` não é conferida pelo check.
- [x] `run_checks.sh web_import camp title save trait`: 25 checks, 0 falhas.
- [ ] Um JSON exportado de verdade do web importa no Godot sem erro. O teste usa `tools/fixtures/web_export_sample.json`, escrito à mão a partir do `newSave` do web.

## Correção (2026-12-13)

- `apply` chama `apply_to_config`: sem isso o jogo aberto não via a importação e o commit seguinte gravava por cima o parceiro e os tickets antigos.
- `partner` não entra mais na regra do máximo: vale o do web (o `migrate` troca se o jogador não o tiver).
