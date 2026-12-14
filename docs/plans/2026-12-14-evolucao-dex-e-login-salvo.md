# Evolução na Pokédex e login salvo

## Pedido original

1. Ao evoluir um Pokémon durante a partida, a evolução não é registrada na dex do jogador.
2. Na tela de login, opções de salvar e-mail e senha e de manter o jogador logado.

## Resultado visível

- A forma nova aparece na Pokédex como **vista** (selo VISTO), também depois de reabrir o jogo.
- Login com "Lembrar e-mail e senha" e "Manter conectado"; com a segunda, a próxima abertura entra direto.
- Ajustes do acampamento ganha "Sair da conta", que apaga o que foi salvo.

## Fora de escopo

Recuperação de senha, cofre do sistema operacional (o Godot não tem) e posse da forma evoluída (ver abaixo).

## Evolução

Causa: a evolução do companheiro chamava `RunConfig.note_seen` (`run_ally.gd`), a do jogador
(`charmander.gd`, `evolve_species`) não chamava nada.

Desvio do web: lá (`js/systems/evolve.js`, `finish`) a evolução dá a **posse** (`G.DB.grant`, ou `grantShiny`). Aqui
ela só marca como vista, como a do companheiro (plano 2026-12-03-companheiros-captura). Dar a posse exige mudar a
função `economy` no Supabase: ela recusa espécie nova em `owned` que não venha de captura ou de brilhante selvagem, e
a recusa bloqueia a gravação da conta. A seção `seen` é aceita como está. Megaevolução não muda a espécie; o
brilhante já vale para a linha toda (`ShinyCollection.grant_line`).

## Login salvo

Substitui o "não salvar senha ou tokens em arquivo" do plano 2026-12-13-online-auth.

- `scripts/online/login_store.gd`: `user://login.cfg`, separado do save, cifrado com chave derivada do computador
  (`OS.get_unique_id`). Impede ler num editor ou copiar para outra máquina; **não** protege de quem tem acesso ao
  mesmo usuário do sistema, porque o jogo consegue decifrar.
- "Manter conectado" guarda só o refresh token (trocado pelo servidor a cada renovação). A senha só é gravada com
  "Lembrar e-mail e senha" e depois que a conta a aceita.
- Sem rede na abertura, o token fica e há um botão para tentar de novo. Token recusado é apagado.
- "Sair da conta" espera a fila de gravação (até 5 s), revoga a sessão no servidor (`logout?scope=local`) e apaga o
  arquivo. Desmarcar uma opção apaga o dado na hora.

## Passos e aceite

- [x] `tools/check_evolution_dex.gd`: vista, enviada em `seen` e não em `owned`, presente depois de recarregar.
- [x] `tools/check_online_login_store.gd`: salvar, não salvar senha errada, arquivo sem texto puro, retomar,
  sem rede, token recusado, desmarcar, sair da conta.
- [x] Visual da tela de login e do botão (subagente), com capturas (`tools/capture_online_login.gd`).
- [x] `tools/run_checks.sh online camp title save evo pokedex allies`: 52 checks, 0 falhas.
- [ ] Login com conta real e reabertura do jogo (só o dono tem a conta). Publicado na v0.1.18 sem esse teste.
