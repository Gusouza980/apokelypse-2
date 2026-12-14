# Online 05 — Economia no servidor

Pedido — continuar após a persistência, incluindo compras, gacha, partidas e emissão de cartas definitivas. Resultado esperado — o cliente envia ações. A função autenticada confere sessão e revisão, calcula pagamentos e sorteios e usa uma transação PostgreSQL para confirmar estado e exemplares. Os testes locais e a cena de estresse continuam em memória.

Contexto — js/systems/gacha.js pull, linhas 30–205, usa 1/100 de shiny e reembolso 12/23/45/90/225 por raridade. Mantemos o desvio já adotado no port em data/balance.json, reembolso pela bola 12/23/45/90, pesos 50/30/18/2, IV 0–31, chance de trait 30% em data/traits.json. js/data/shop.js compra do dia com 8 MTs e Menta 1500. js/data/upgrades.js cost arredonda base × grow^nível para dezena, cap 60/70/85/100. js/game.js applyPayout soma floor(tempo/5), floor(abates × 0,25), chefes × 80 e coletas, ticket após 60 s. Usar data/difficulty.json e as regras de baú do port em data/tcg_config.json, 3/3/4 sorteios com uma carta e moedas garantidas.

Passos e aceite
- Gerar os dados do servidor a partir dos JSON e dos pools reais do Godot. Isolar RPCs administrativas e bloquear o caminho de escrita da prévia. Nenhuma conta existente na inspeção. Não promover automaticamente progresso não validado.
- Validar custos, estoque, tickets, escolha de banner, evolução da partida e resgate único. Usar aleatoriedade privada do servidor para sorteios econômicos. Testes injetam uma sequência determinística.
- Centralizar envio e reenvio na fila existente, exibir o baú e a tiragem confirmados, validar duplicatas, alterações concorrentes e separação entre jogadores.
- Fora de escopo — simulação completa do combate no servidor, moderação, amigos, chat e trocas. Checkpoints e limites reduzem fraude, mas não provam a simulação executada pelo cliente. Não tratar testes simulados como validação de uma sessão real.

## Contrato instalado

Migração 20261214000515 registrada. A função economy exige Bearer validado por Auth em /auth/v1/user antes de qualquer leitura privilegiada. A verificação interna atende às chaves assimétricas, por isso verify_jwt do gateway está desligado. O UUID do dono vem de Auth. Somente a função usa service_role nas RPCs de leitura e confirmação. O banco confere revisão, impressão SHA-256 do pedido, UUID de operação e, na emissão, a partida ativa. Em caso de reenvio idêntico da última operação devolve o mesmo resultado. Gravações antigas conflitantes exigem recarregar. A RPC de escrita da prévia foi revogada. Não havia contas nem dados de prévia na implantação. A nova gravação usa player_progress.state e card_instances juntos na transação.

As compras são mostradas provisoriamente na interface até o servidor validar a ação. O cliente aguarda a resposta para exibir sorteios de gacha e baús. Gacha e distribuição de cartas usam crypto.getRandomValues no servidor. Para atualizar dados, executar Godot 4.7 com --headless --path . --script tools/export_economy.gd e publicar de novo a pasta supabase/functions/economy com rules.js. Incluir novos IDs no catálogo SQL antes de emitir novas cartas. Testes de regras com node supabase/tests/economy.mjs. Regressão da etapa 04 abre permissões antigas exclusivamente dentro do teste SQL com rollback.

## Limites da prévia

- data/online_economy.json centraliza limites provisórios. Há checkpoints a cada 30 s, tolerância de 20 s, limite de 150 s entre amostras de jogo e 6 h de idade. O relógio da função vem do banco. A validação é por partida e sessão. A quantidade de capturas, coletas, tickets, multiplicadores e eventos tem limites iniciais de plausibilidade a calibrar. A mudança do dia do Diário online segue Brasília como a loja. Os testes locais continuam com calendário anterior.
- O cliente ainda simula combate, capturas, bônus, progresso de missões e atributos auxiliares. Mesmo com limites, um cliente alterado pode relatar dados falsos. Não há reprodução autoritativa nem comprovação de cada abate. Interrupções longas podem invalidar a recompensa. O fim da partida precisa da rede e a fila não persiste em disco.
- Não foram validados entrega do e-mail de cadastro, retorno do link de confirmação, uma partida completa em tempo real nem os executáveis distribuídos. Esta atualização ainda não é uma release.

## Verificação

- Banco, testes economy, beta_import, foundation e regressão da prévia com rollback. Bloqueio do cliente nas RPCs internas e na escrita antiga, conflito, reenvio, emissão de cópias e reversão após ID inválido. Verificador de segurança somente INFO sobre seis tabelas internas sem políticas de acesso direto.
- Conta descartável confirmada sem envio de e-mail, usando Godot e a função publicada v1. Login, migração de duas cópias, tiragem de dez com repetição idêntica, saldo de tickets 0, compra de melhoria por 70 e recarga com 2930 de 3000 moedas. Duas vitórias de Viridian com relógio e 23 checkpoints anteriores simulados na fixture. A primeira consulta de confirmação do script auxiliar parou em pausa. O banco registrou a emissão e o segundo teste com HTTP ativo durante a pausa confirmou o álbum após recarregar. Na revisão 7 havia dois baús, quatro novos exemplares e dois migrados. A conta, suas sessões e os dados artificiais foram removidos. A sequência de números de série pode ter lacunas pelos testes.
- v2 publicada após apertar validações de arredondamento, recordes e capturas. Testes JS e reprodução das mensagens do Godot no motor de regras aprovados. 18 checks focados iniciais e mais 7 de online e diário após o ajuste de fuso. O teste de cena isolado informa objetos RefCounted ao sair. Não foi feita medição de vazamento durante uma partida longa.
- Suíte Godot 4.7.2 completa com 320 checks, 0 falhas finais em 403 s. check_gacha_iv_t9 passou na repetição em série. A função publicada v2 recusou chamada sem sessão com HTTP 401. Acesso à escrita antiga continuou revogado após os testes.
