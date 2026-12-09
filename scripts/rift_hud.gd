extends Control

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	var view := get_viewport().get_visible_rect().size
	position = Vector2.ZERO
	size = view
	queue_redraw()


func _draw() -> void:
	var rift := get_parent().get_parent()
	if rift and rift.has_method("paint"):
		rift.paint(self)
