# Online 01 — Fundação do banco

Pedido original — iniciar o backend Supabase para autenticação obrigatória, vínculo único do save beta e conversão de todas as cópias TCG.

Resultado visível — nesta etapa de infraestrutura o jogo continua igual. Não distribuir como atualização online até concluir login, migração, persistência e recompensas. Ficam para as próximas etapas a interface, a autorização dos testers, a validação e importação efetiva, as operações de escrita do servidor e os recursos sociais.

Referências — no web, js/core/db.js newSave usa created/updated em ms e backupOf limita a cópia a uma por 600000 ms. No Godot, scripts/save_game.gd new_save e migrate preservam o documento. scripts/tcg_collection.gd card_count aceita quantidade simples ou objeto com count. data/tcg_catalog.json contém 309 IDs únicos.

## Passos e contrato

1. Inspecionar o banco e versionar a migração. Vincular progresso a auth.users sem criar progresso no cadastro. A ausência de linha permite oferecer a escolha inicial.
2. Preservar o documento completo exceto tcg.cards, inclusive tcg.chests_opened. A revisão servirá para controle de concorrência. O servidor deverá atualizar a revisão na mesma transação das mudanças.
3. Registrar o catálogo e emitir futuramente um UUID por cópia, com proprietário inicial, atual e data original quando conhecida. Identificar cada emissão por origem, operação e posição. Não confiar em IDs ou sorteios do cliente.
4. Para a migração futura, calcular SHA-256 no servidor sobre conteúdo normalizado. Gravar recibo, progresso e exemplares em uma transação apenas para conta vazia autorizada. Hash detecta repetição, não prova legitimidade. Não apagar o arquivo antes da conferência. Bloquear importações posteriores inclusive do web.
5. Testar permissões e restrições com rollback. O cliente autenticado só lê seu progresso e exemplares. Catálogo e recibos são internos.

## Aceite

- Migração registrada no projeto Apokelypse, catálogo idêntico ao JSON e nenhuma conta de jogador criada pela implantação.
- Leitura isolada por conta, sem escrita direta ou acesso anônimo. Recibos únicos por conta e hash, emissões sem repetição.
- Rodar supabase/tests/foundation.sql com privilégios administrativos em sessão isolada e tools/run_checks.sh.

## Verificação no Supabase

Aplicadas 20261213231338 e 20261213231422. A segunda remove EXECUTE de clientes na função administrativa preexistente rls_auto_enable. O gatilho ensure_rls permaneceu habilitado. O teste SQL com duas contas temporárias passou com rollback. Após a execução, zero contas e exemplares, 309 IDs de catálogo com zero diferenças. O verificador de segurança apontou apenas as duas tabelas internas sem políticas de acesso, intencional para negar acesso aos clientes. O de desempenho indicou dois índices ainda sem uso em card_instances vazia.
