extends RefCounted

## O que o jogador pediu para lembrar neste computador (plano 2026-12-14-evolucao-dex-e-login-salvo): `email` e
## `password` ("Lembrar e-mail e senha") e `token`, o refresh token da sessão ("Manter conectado"). Fica num arquivo
## à parte do save, cifrado com uma chave derivada deste computador: não é legível num editor nem abre em outra
## máquina, mas quem tem acesso a este usuário do sistema consegue decifrar, porque o próprio jogo consegue.

const SALT := "apokelypse-login-v1"

## Os checks apontam para outro arquivo.
static var path := "user://login.cfg"


static func value(key: String) -> String:
	return str(_open().get_value("login", key, ""))


## "" apaga a chave; sem nenhuma, o arquivo some.
static func put(key: String, text: String) -> void:
	var file := _open()
	if str(file.get_value("login", key, "")) == text:
		return
	file.set_value("login", key, null if text.is_empty() else text)
	if not file.has_section("login"):
		clear()
		return
	var tmp := path + ".tmp"
	if file.save_encrypted_pass(tmp, _key()) != OK \
			or DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path)) != OK:
		push_warning("não gravou %s" % path)


static func clear() -> void:
	for file: String in [path, path + ".tmp"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))


static func _open() -> ConfigFile:
	var file := ConfigFile.new()
	# Arquivo de outra máquina ou estragado: vale como vazio e é regravado no próximo `put`.
	if FileAccess.file_exists(path) and file.load_encrypted_pass(path, _key()) != OK:
		return ConfigFile.new()
	return file


static func _key() -> String:
	return (SALT + OS.get_unique_id()).sha256_text()
