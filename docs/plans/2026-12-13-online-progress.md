# Online 04 — Persistência contínua da prévia

Pedido — continuar a implementação online após o vínculo. Objetivo visível — recuperar no login as ações confirmadas, informar a gravação e as falhas, aguardar a fila ao sair e impedir sobrescrita entre sessões. Sem gravação local de progresso.

Contexto — js/game.js applyPayout usa floor(segundos / 5), floor(abates × 0,25), 80 por chefe, moedas recolhidas, multiplicador e ticket depois de 60 s. No Godot os valores já vêm de data/balance.json e data/difficulty.json. SaveGame.commit copia RunConfig, mas a loja, as melhorias, a Pokédex e outros também chamam save_file diretamente. Journal pode salvar durante a partida. Não há alteração de balanceamento.

Limite de confiança — durante a prévia as ações e os sorteios ainda são calculados pelo cliente. Guardar as alterações de seções permitidas em game.preview_progress isoladas do documento inicial, do inventário e dos recibos. O cliente não envia um save inteiro nem define dono, revisão resultante, campos de vínculo ou cartas. A revisão do jogador é comum às operações. Saldos e desbloqueios da prévia não são prova de legitimidade. Não promover a camada da prévia automaticamente quando a economia passar a ser validada pelo servidor. Ficam para Online 05 validação de partidas, transações econômicas autoritativas, baús e emissão de novas cartas. Nesta prévia as cartas de novos baús só aparecem na sessão. Não distribuir.

Passos e aceite
- Leitura consistente com revisão no bootstrap, gravação restrita ao usuário autenticado, controle de revisão e reenvio idempotente. Preservar dados legados e não aceitar TCG.
- Consolidar mudanças por evento, uma chamada por vez, sem descartar mudanças em trânsito. Retentar erros transitórios e informar falhas. Proteger saída normal. Nenhuma operação de disco, nenhuma chamada por entidade.
- Testar isolamento, alterações de vários sistemas, conflito, repetição e recuperação no login. Executar a suíte em save isolado.

## Implementação e verificações

- Migração 20261213234825 aplicada ao Apokelypse. public.bootstrap_player retorna estado composto e revisão sob o mesmo bloqueio de transação do vínculo e da gravação. public.save_preview_progress usa auth.uid(), revisão esperada e UUID de operação. Repetir a última operação idêntica devolve a mesma revisão. Conflitos posteriores pedem novo login. O documento inicial permanece em player_progress.state, portanto não consultar esse campo isoladamente para reconstruir o progresso da prévia.
- A fila consolida commits por 250 ms. A cada 30 s confere também campos modificados sem commit, como missões. Não envia nada se não há diferença. Mantém uma requisição em voo com corpo imutável. Retentativas em 2, 4, 8, 16 e 30 segundos. Não há fila em disco. Queda do processo, saída forçada, revogação da sessão e perda de conflito podem descartar mudanças pendentes.
- Testes SQL foundation, beta_import e preview_progress com rollback aprovados após a migração. Repetição, sessão concorrente, isolamento entre jogadores, redução indevida das estatísticas, parceiro ausente, tentativa de mudar cartas e campos reservados foram cobertos. Nenhuma conta, cópia ou gravação de teste permaneceu. Verificador de segurança retornou apenas INFO das quatro tabelas internas fechadas ao cliente.
- Reproduzidos no PostgreSQL os corpos JSON do check_online_progress.gd com conta descartável na revisão 8. A sequência incluiu um reenvio. Ao recarregar, revisão 11, 638 moedas, 2 tickets simples, 1 partida, 24 abates, Pokémon 7 e melhoria de nível 2. Testes de cliente simulam as respostas e cobrem também erro temporário, mudança em trânsito, conflito e fechamento. Ainda sem teste com credenciais de uma conta real no cliente.
- Godot 4.7.2, tools/run_checks.sh com save isolado, 319 checks e zero falhas em 393 s.
