extends Node2D

enum Vuelo { TIERRA, DESPEGUE, SOSTENIDO, CAIDA, ATERRIZAJE }

@export var velocidad := 105.0
@export var velocidad_propulsion := 330.0
@export_group("Jetpack")
@export_range(0.1, 30.0) var duracion_combustible := 4.0
@export_range(0.1, 60.0) var tiempo_recarga := 12.0
@export_range(50.0, 295.0) var altura_vuelo := 275.0
@export_range(50.0, 1000.0) var velocidad_ascenso := 550.0
@export_range(30.0, 500.0) var velocidad_vuelo_horizontal := 185.0
@export_range(200.0, 4000.0) var gravedad_jetpack := 1450.0

@onready var gato: AnimatedSprite2D = $Gato
@onready var suelo_y := gato.position.y
@onready var camara: Camera2D = $CamaraPractica
@onready var barra_combustible: ProgressBar = $Interfaz/Combustible
@onready var combustible := duracion_combustible

var estado_vuelo := Vuelo.TIERRA
var velocidad_caida := 0.0
var bloqueo_sostenido := false


func _physics_process(delta: float) -> void:
	if estado_vuelo == Vuelo.TIERRA or estado_vuelo == Vuelo.ATERRIZAJE:
		combustible = minf(duracion_combustible, combustible + delta * duracion_combustible / tiempo_recarga)
		if estado_vuelo == Vuelo.TIERRA:
			_procesar_tierra(delta)
		elif not gato.is_playing():
			estado_vuelo = Vuelo.TIERRA
			gato.play(&"reposo")
	else:
		_procesar_vuelo(delta)
	barra_combustible.value = combustible / duracion_combustible
	var objetivo_camara := -clampf((suelo_y - gato.position.y - 170.0) * 0.72, 0.0, 80.0)
	camara.offset.y = move_toward(camara.offset.y, objetivo_camara, 450.0 * delta)


func _procesar_tierra(delta: float) -> void:
	if gato.animation == &"ko":
		return
	if gato.animation == &"knockdown":
		if not gato.is_playing():
			gato.play(&"get_up")
		return
	if gato.animation == &"get_up" and gato.is_playing():
		return
	if gato.animation == &"patada_propulsion" and gato.is_playing():
		if gato.frame >= 2 and gato.frame <= 5:
			var frente := -1.0 if gato.flip_h else 1.0
			_mover_horizontal(frente * velocidad_propulsion, delta)
		return
	if gato.animation == &"hit_reaction" and gato.is_playing():
		return
	if Input.is_physical_key_pressed(KEY_W):
		if not bloqueo_sostenido:
			bloqueo_sostenido = true
			gato.play(&"bloqueo_entrada")
		return
	if bloqueo_sostenido:
		bloqueo_sostenido = false
		gato.play(&"bloqueo_salida")
		return
	if gato.animation == &"bloqueo_salida" and gato.is_playing():
		return
	if combustible > 0.0 and Input.is_action_just_pressed(&"bloquear"):
		estado_vuelo = Vuelo.DESPEGUE
		gato.play(&"despegue_jetpack")
		return
	if Input.is_action_just_pressed(&"jab"):
		gato.play(&"patada_propulsion")
		return

	var direccion := Input.get_axis(&"ui_left", &"ui_right")
	var anterior := gato.position.x
	_mover_horizontal(direccion * velocidad, delta)
	if is_equal_approx(anterior, gato.position.x):
		gato.play(&"reposo")
	else:
		gato.flip_h = direccion < 0.0
		gato.play(&"caminar")


func _procesar_vuelo(delta: float) -> void:
	if estado_vuelo == Vuelo.CAIDA:
		velocidad_caida += gravedad_jetpack * delta
		gato.position.y = minf(suelo_y, gato.position.y + velocidad_caida * delta)
		if gato.position.y >= suelo_y:
			estado_vuelo = Vuelo.ATERRIZAJE
			velocidad_caida = 0.0
			gato.play(&"aterrizaje_jetpack")
		return

	combustible = maxf(0.0, combustible - delta)
	if is_zero_approx(combustible):
		combustible = 0.0
		estado_vuelo = Vuelo.CAIDA
		velocidad_caida = 0.0
		gato.play(&"caida_jetpack")
		return

	var direccion := Input.get_axis(&"ui_left", &"ui_right")
	if not is_zero_approx(direccion):
		gato.flip_h = direccion < 0.0
		_mover_horizontal(direccion * velocidad_vuelo_horizontal, delta)

	if estado_vuelo == Vuelo.DESPEGUE:
		var destino := suelo_y - altura_vuelo
		gato.position.y = move_toward(gato.position.y, destino, velocidad_ascenso * delta)
		if gato.position.y == destino and not gato.is_playing():
			estado_vuelo = Vuelo.SOSTENIDO
			gato.play(&"vuelo_jetpack")


func _mover_horizontal(pixeles_por_segundo: float, delta: float) -> void:
	gato.position.x = clampf(gato.position.x + pixeles_por_segundo * delta, 170.0, 1110.0)


func recibir_golpe(desde_enfrente: bool, fuerte: bool = false) -> void:
	if estado_vuelo != Vuelo.TIERRA or (desde_enfrente and bloqueo_sostenido):
		return
	if gato.animation in [&"knockdown", &"ko"] or (gato.animation == &"get_up" and gato.is_playing()):
		return
	bloqueo_sostenido = false
	gato.stop()
	gato.play(&"knockdown" if fuerte else &"hit_reaction")


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_1:
		recibir_golpe(true)
		get_viewport().set_input_as_handled()
	elif event.physical_keycode == KEY_2:
		recibir_golpe(true, true)
		get_viewport().set_input_as_handled()
	elif event.physical_keycode == KEY_3 and estado_vuelo == Vuelo.TIERRA:
		bloqueo_sostenido = false
		gato.play(&"ko")
		get_viewport().set_input_as_handled()
	elif event.physical_keycode == KEY_R and gato.animation == &"ko":
		gato.play(&"reposo")
		get_viewport().set_input_as_handled()
	elif event.physical_keycode == KEY_G:
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file("res://callejon.tscn")
