# Plano: Sistema de Atualização Automática via GitHub Releases

- Data: 2026-12-10
- Repositório: `Gusouza980/apokelypse-2`
- Plataformas suportadas: **Windows** e **Linux**
- Estado: **implementado e verificado**

## 1. Como funciona para o jogador
1. Ao abrir o jogo (fora do editor), a tela inicial (`title_screen.gd`) dispara uma verificação assíncrona em segundo plano para `https://api.github.com/repos/Gusouza980/apokelypse-2/releases/latest` (timeout de 6 s; se offline ou erro, falha silenciosamente).
2. Se `tag_name` da última release (ignorando `draft` e `prerelease`) for mais nova que `application/config/version` do `project.godot`, aparece o modal pixel art **Nova Atualização** (`scripts/update_modal_ui.gd`) com versão atual → nova versão, tamanho, notas da release e botões **Atualizar Agora** / **Depois**.
3. Ao confirmar:
   - Verifica permissão de escrita na pasta de instalação (se bloqueada, oferece abrir a release no navegador).
   - Baixa `checksums.txt` (se presente) e faz o download em streaming do pacote da plataforma (`Apokelypse2-Windows.zip` ou `Apokelypse2-Linux.zip`) para `user://updates/` com barra de progresso em tempo real (MB, %, velocidade) e botão **Cancelar**.
   - Valida o **SHA-256** em streaming (`HashingContext`, blocos de 256 KB).
   - Extrai via `ZIPReader` nativo do Godot 4 para `.update_staging/`, valida a presença do executável, renomeia os arquivos atuais para `.old` (o Windows permite renomear um `.exe` em execução sem precisar de `.bat`/PowerShell!) e move os novos arquivos com **rollback automático** em caso de falha.
   - No Linux aplica `chmod +x` no executável (e `.sh` se presente).
   - Inicia o novo processo via `OS.create_process()` e encerra a instância antiga. Na próxima abertura, o jogo limpa automaticamente os arquivos `.old` e temporários.
4. O save do jogador fica em `user://` (fora da pasta do jogo) e permanece intacto.

## 2. Como publicar uma nova release
Execute o script padronizado informando a nova versão:
```bash
bash tools/make_release.sh 0.1.3
```
Ele atualiza `config/version` no `project.godot`, exporta os presets `Windows Desktop` e `Linux`, empacota `Apokelypse2-Windows.zip` e `Apokelypse2-Linux.zip` em `Releases/dist/v0.1.3/` e gera `checksums.txt` (SHA-256). Depois basta subir esses 3 arquivos na GitHub Release da tag `v0.1.3`.

## 3. Arquivos criados/alterados
- `project.godot` — `application/config/version="0.1.2"`.
- `scripts/auto_updater.gd` (`class_name AutoUpdater`) — lógica de SemVer, API do GitHub, download em streaming, SHA-256, `ZIPReader`, troca atômica com `.old` + rollback e limpeza.
- `scripts/update_modal_ui.gd` (`class_name UpdateModalUi`) — modal pixel art na tela inicial (`available`, `progress`, `error`, `restarting`).
- `scripts/title_screen.gd` — instancia `AutoUpdater` e `UpdateModalUi` (em `CanvasLayer` layer 3) e dispara `start_check()` no `_ready()`.
- `tools/make_release.sh` — exportação e empacotamento padronizados com `checksums.txt`.
- `tools/check_auto_updater.gd` — suíte automatizada offline/headless (SemVer, matching de assets, SHA-256, staging/extração/troca atômica/rollback em `/tmp`, limpeza de `.old`, modal e integração com `TitleScreen`).
