extends SceneTree

func _initialize() -> void:
	var idle: Texture2D = load("res://assets/pokemon/1/Idle.png")
	var charm: Texture2D = load("res://assets/pokemon/4/Idle.png")
	if idle == null or charm == null:
		push_error("folha sem loader")
		quit(1)
		return
	print("T5_OK")
	quit()
