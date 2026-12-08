extends Node2D

@export var velocidad := 105.0
@export var velocidad_propulsion := 330.0
@onready var gato: AnimatedSprite2D = $Gato


func _physics_process(delta: float) -> void:
	if gato.animation == &"patada_propulsion" and gato.is_playing():
		if gato.frame >= 2 and gato.frame <= 5:
			var frente := -1.0 if gato.flip_h else 1.0
			gato.position.x = clampf(gato.position.x + frente * velocidad_propulsion * delta, 170.0, 1110.0)
		return
	if Input.is_action_just_pressed(&"jab"):
		gato.play(&"patada_propulsion")
		return


	var direccion := Input.get_axis(&"ui_left", &"ui_right")
	var anterior := gato.position.x
	gato.position.x = clampf(anterior + direccion * velocidad * delta, 170.0, 1110.0)
	if is_equal_approx(anterior, gato.position.x):
		gato.play(&"reposo")
	else:
		gato.flip_h = direccion < 0.0
		gato.play(&"caminar")


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.physical_keycode == KEY_G and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file("res://callejon.tscn")
