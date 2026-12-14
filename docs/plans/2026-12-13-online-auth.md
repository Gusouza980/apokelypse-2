# Online 02 — Login obrigatório

Pedido original — autenticação obrigatória ao iniciar, antes de qualquer vínculo. Resultado visível nesta prévia interna — entrar ou cadastrar por e-mail e senha, confirmar pelo e-mail e acessar o acampamento em memória. Avisar antes de entrar que o progresso temporário será perdido. Não distribuir até concluir as fases 03–05.

Referências — js/core/db.js linhas 1327 e 1338 usa Firebase e nameToEmail. Aqui usamos e-mail real, Supabase Auth e o expires_in em segundos retornado pelo servidor, com renovação antecipada em até 60 s. Nenhum dado de balanceamento muda. O save v4 permanece intacto.

Passos e aceite
- Trocar cena inicial, manter testes -s isolados e suspender escrita e importação local.
- Exigir login, tratar cadastro pendente, entradas inválidas, indisponibilidade, limitação e sessão expirada. Renovar em memória, inclusive em pausa. Não salvar senha ou tokens em arquivo.
- Testar o formulário, respostas simuladas e inicialização com save sentinela. Verificar configuração real sem enviar e-mails para terceiros.
- Fora de escopo nesta prévia — vínculo, persistência remota, recuperação via link e cofre nativo para restaurar sessão entre execuções. Login a cada abertura até o cofre estar disponível.

## Verificação

- Godot 4.7.2 GL Compatibility, captura a 800 × 450 e abertura normal headless com save sentinela. Mesmo SHA-256 antes e depois e sem arquivo auxiliar de progresso.
- GET em auth/v1/settings feito pelo HTTPRequest do Godot com a chave publicável. HTTP 200, e-mail habilitado, cadastro aberto e confirmação exigida.
- tools/check_online_auth.gd injeta respostas sem enviar credenciais. Entrega de e-mail, link de confirmação e login com conta real permanecem sem validação. Verificar remetente e URL de retorno antes de convidar testers.
- Suíte completa tools/run_checks.sh em 411 s com 318 checks e zero falhas finais. check_gacha_sfx passou na repetição em série.
