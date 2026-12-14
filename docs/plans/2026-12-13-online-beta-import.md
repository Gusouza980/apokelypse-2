# Online 03 — Vínculo beta

Pedido — após login, oferecer vínculo único do save local à conta vazia e converter todas as cópias do álbum. Se a conta já existe, carregá-la sem mesclar. Resultado — escolha com resumo e confirmação, retorno ao acampamento com o progresso inicial vindo do servidor. Até Online 04–05 as mudanças posteriores da sessão ainda são temporárias. Não distribuir a prévia.

Referências — js/core/db.js newSave e backupOf preservam campos desconhecidos e cópia .bak a cada 600000 ms. No port, scripts/save_game.gd versão 4 usa timestamps em ms, parceiro 4 e data/balance.json payout.start_coins 500. scripts/tcg_collection.gd guarda quantidade e só a primeira data. data/tcg_config.json tem 3/3/4 sorteios com uma moeda garantida, no máximo 3 cartas por baú atual. Não inferir limites históricos com base apenas na versão atual.

Passos e aceite
- Consultar primeiro a conta autenticada. Não ler o disco em conta existente. Oferecer escolha em arquivo válido, avisar sobre backup e bloquear descarte acidental de arquivo ilegível. Nunca apagar o original. Importação web direta fora desta etapa.
- Autorizar testers individualmente no banco. Validar estrutura e catálogo, limitar volume por autorização, normalizar o hash sem updated e emitir UUID por cópia na mesma transação do recibo e progresso. Repetição retorna estado da conta. Impedir reutilização do save em outra conta.
- Conferir recibo e contagens, testar isolamento, duplicação, conta nova, data e rollback. Servidor só aceita estado externo nesta operação. Não há como comprovar retroativamente a legitimidade de um arquivo local modificado.

## Operação durante o beta

A conta precisa confirmar o e-mail. Para importar, o administrador confere a identidade do tester e o total de cópias informado na tela. Em SQL Editor do projeto, substituir os valores de exemplo pelo UUID confirmado em Authentication → Users, limite revisado e prazo desejado. O exemplo não concede acesso a nenhuma conta real.

```sql
insert into game.beta_access (user_id, max_copies, expires_at)
select id, 42, now() + interval '24 hours'
from auth.users
where id = '00000000-0000-0000-0000-000000000000' and email_confirmed_at is not null
and not exists (select 1 from public.player_progress where user_id = auth.users.id)
on conflict (user_id) do update
set max_copies = excluded.max_copies, expires_at = excluded.expires_at;
```

Sem autorização, o jogo mostra o ID. Depois da liberação, usar Consultar novamente, escolher Vincular progresso e confirmar. A autorização é consumida ao vincular. Para revogar um acesso pendente antes do prazo, excluir apenas a linha daquele UUID em game.beta_access. Para encerrar a janela, expirar as autorizações pendentes e não conceder novas. Começar do zero dispensa autorização e ocupa a conta definitivamente.

A função aceita save Godot v1–4 até 4 MiB de JSON normalizado, entre zero e o total autorizado (teto operacional de cem mil exemplares). Arquivos maiores, inválidos ou com IDs desconhecidos precisam de análise. A lista individual e o limite não validam a origem de cada raridade. O SHA-256 identifica conteúdo jsonb idêntico ignorando updated, sem impedir toda adulteração. Não há conta nem convite criado automaticamente.

A versão atual recupera o documento e o inventário agregado na mesma chamada. O total inicial do recibo só vale como conferência da migração, jamais como saldo após novas recompensas ou trocas. Manter a fonte de dados do catálogo em data/tcg_catalog.json e incluir novos IDs no banco antes de distribuir.

## Verificação

Migração 20261213233614 aplicada ao Apokelypse. supabase/tests/beta_import.sql com rollback validou duas contas, usuário sem autorização, teto, carta desconhecida, três exemplares, data original, estado extra, repetição, hash, início do zero e ausência de gravação parcial. O ensaio também passou com um documento emitido por SaveGame.new_save no Godot. Conferência posterior com zero contas, autorizações, recibos, exemplares e progressos. Testes de INSERT podem consumir números da sequência mesmo com rollback. Nenhum aviso de segurança do nível WARN ou ERROR. As tabelas internas têm RLS sem políticas de acesso do cliente por decisão de projeto.

Cliente com respostas simuladas em tools/check_online_auth.gd e captura GL Compatibility. Falta validação de ponta a ponta com conta real confirmada e envio de e-mail. O arquivo original permanece no dispositivo como cópia de segurança, sem novas gravações.

Suíte tools/run_checks.sh no Godot 4.7.2 com 318 checks, zero falhas em 384 s. Aviso de 78 RefCounted ao encerrar o teste isolado também observado ao abrir e fechar apenas a cena title.tscn. Não investigado além dessa reprodução.

## Ajuste da autorização beta

Pedido — permitir copiar ou selecionar o ID informado ao responsável. Usar campo somente leitura e botão Copiar ID com retorno visual. Confirmar que apenas o UUID é copiado e que Consultar novamente oculta o campo e consulta a conta sem reenviar o save. Sem mudança no backend.
