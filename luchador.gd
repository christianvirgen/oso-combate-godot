extends CharacterBody2D

@export var velocidad: float = 250.0
@export var gravedad: float = 1400.0
@export var objetivo: Node2D

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

const COMBO: Array[StringName] = [&"jab", &"cross", &"patada_frontal"]

var golpe_actual := -1
var pulsaciones_guardadas := 0


enum FaseSalto { SUELO, ESPERANDO_DIRECCION, PREPARACION, AIRE, ATERRIZAJE }

@export_group("Salto")
@export_range(10.0, 250.0) var altura_salto: float = 105.0
@export_range(0.0, 500.0) var velocidad_horizontal_salto: float = 285.0
@export_range(200.0, 4000.0) var gravedad_salto: float = 1600.0
@export_range(0.0, 0.5) var recuperacion_salto: float = 0.035
@export_range(0.0, 0.2) var tolerancia_direccion: float = 0.08

var fase_salto := FaseSalto.SUELO
var tiempo_salto := 0.0
var direccion_salto := 0.0


enum TipoGolpe { JAB, CROSS, PATADA }
enum Defensa { LIBRE, SUBIENDO, BLOQUEO, BAJANDO, DANIO }

@export_group("Defensa")
@export_range(0.05, 2.0) var recuperacion_jab: float = 0.30
@export_range(0.05, 2.0) var recuperacion_cross: float = 0.45
@export_range(0.05, 2.0) var recuperacion_patada: float = 0.60
@export_range(0.0, 200.0) var retroceso_jab: float = 15.0
@export_range(0.0, 200.0) var retroceso_cross: float = 28.0
@export_range(0.0, 200.0) var retroceso_patada: float = 45.0
@export_range(0.0, 1.0) var factor_retroceso_bloqueo: float = 0.3
@export_range(0.05, 0.5) var duracion_retroceso_bloqueo: float = 0.14

var defensa := Defensa.LIBRE
var retroceso_inicial := 0.0
var retroceso_restante := 0.0
var duracion_retroceso := 0.0


enum Caida { LIBRE, CAYENDO, EN_SUELO, LEVANTANDO, KO }

@export_group("Caída y KO")
@export_range(0.0, 3.0) var permanencia_suelo: float = 0.8
@export_range(0.0, 200.0) var retroceso_caida: float = 48.0

@onready var posicion_inicial: Vector2 = position
var estado_caida := Caida.LIBRE
var tiempo_suelo := 0.0
var impulso_caida := 0.0


@export_group("Combate")
@export var vida_maxima: float = 100.0
@export var dano_jab: float = 5.0
@export var dano_cross: float = 8.0
@export var dano_patada: float = 12.0
@export_range(0.0, 1.0) var reduccion_bloqueo: float = 0.8
@export var alcance_jab := Rect2(86, -235, 87, 82)
@export var alcance_cross := Rect2(92, -248, 119, 87)
@export var alcance_patada := Rect2(83, -169, 101, 99)
@export_range(0, 20) var fotograma_impacto_jab := 2
@export_range(0, 20) var fotograma_impacto_cross := 2
@export_range(0, 20) var fotograma_impacto_patada := 2
@export var zona_aerea := Rect2(-87, -322, 174, 283)
@export var zona_caido := Rect2(-150, -125, 300, 125)
@export var zona_cuerpo := Rect2(-83, -245, 166, 235)
@export var zona_cabeza := Rect2(-61, -327, 152, 117)
@export var controlado_por_ia := false

@onready var vida := vida_maxima
@onready var origen_visual := absf(sprite.position.x)
var orden_direccion := 0.0
var orden_golpe := false
var orden_caja := false
var orden_salto := false
var orden_bloqueo := false
var congelado := false
var ronda_activa := true
var depuracion := false
var contacto_realizado := false

@export_group("Pushbox")
@export_range(32.0, 320.0) var ancho_pushbox: float = 224.0
@export_range(32.0, 360.0) var alto_pushbox: float = 185.0
@export var centro_pushbox := Vector2(0.0, -105.0)


func pushbox() -> Rect2:
	var tamano := Vector2(ancho_pushbox, alto_pushbox)
	var centro := centro_pushbox
	if sprite.flip_h:
		centro.x = -centro.x
	return Rect2(global_position + centro - tamano * 0.5, tamano)


func _mover_con_pushbox(delta: float) -> void:
	if is_instance_valid(objetivo) and objetivo.has_method(&"pushbox") and not is_zero_approx(velocity.x):
		var propia := pushbox()
		var otra: Rect2 = objetivo.pushbox()
		var proxima_y := propia.position.y + velocity.y * delta
		var solapa_altura := proxima_y < otra.end.y and proxima_y + propia.size.y > otra.position.y
		if solapa_altura:
			var izquierda := propia.get_center().x <= otra.get_center().x
			if izquierda and velocity.x > 0.0:
				velocity.x = minf(velocity.x, maxf(0.0, otra.position.x - propia.end.x) / delta)
			elif not izquierda and velocity.x < 0.0:
				velocity.x = maxf(velocity.x, minf(0.0, otra.end.x - propia.position.x) / delta)
	move_and_slide()


const IMPACTO_CAJA := 3
const POSE_GUANTE := 4

@export_group("Caja sorpresa")
@export_range(0.0, 1.0) var dano_caja: float = 0.05
@export_range(0.0, 20.0) var reutilizacion_caja: float = 5.0
@export_range(0.05, 2.0) var aturdimiento_caja: float = 0.4
@export_range(0.0, 3.0) var distancia_caja_en_anchos: float = 1.5
@export_range(0.0, 1.0) var empuje_caja_bloqueada: float = 0.50
@export_range(0.15, 3.0) var duracion_caja: float = 0.9
@export_range(0.0, 0.2) var ventana_e_w: float = 0.065
@export var zona_guante := Rect2(157, -230, 110, 84)

var caja_activa := false
var caja_disponible_en := 0.0
var e_pendiente := false
var espera_combinacion := 0.0


func _direccion_control() -> float:
	return orden_direccion if controlado_por_ia else Input.get_axis(&"ui_left", &"ui_right")


func _pulso_ataque(delta: float) -> bool:
	if controlado_por_ia:
		if orden_caja:
			orden_caja = false
			if golpe_actual < 0:
				_intentar_caja()
			return false
		var pendiente := orden_golpe
		orden_golpe = false
		return pendiente

	var nueva_e := Input.is_action_just_pressed(&"jab")
	if golpe_actual >= 0:
		e_pendiente = false
		return nueva_e and not Input.is_action_pressed(&"caja_w")
	if nueva_e and Input.is_action_pressed(&"caja_w"):
		e_pendiente = false
		_intentar_caja()
		return false
	if nueva_e and e_pendiente:
		e_pendiente = false
		pulsaciones_guardadas = 1
		return true
	if nueva_e:
		e_pendiente = true
		espera_combinacion = ventana_e_w
		if espera_combinacion > 0.0 and Input.is_action_pressed(&"jab"):
			return false
	if not e_pendiente:
		return false
	if Input.is_action_just_pressed(&"caja_w") and Input.is_action_pressed(&"jab"):
		e_pendiente = false
		_intentar_caja()
		return false
	espera_combinacion -= delta
	if espera_combinacion > 0.0 and Input.is_action_pressed(&"jab"):
		return false
	e_pendiente = false
	return true


func _intentar_caja() -> void:
	if caja_disponible_en > 0.0 or not is_on_floor():
		return
	caja_activa = true
	caja_disponible_en = reutilizacion_caja
	contacto_realizado = false
	velocity = Vector2.ZERO
	sprite.play(&"caja_sorpresa", _duracion_animacion(&"caja_sorpresa") / duracion_caja)


func _duracion_animacion(animacion: StringName) -> float:
	var frames := sprite.sprite_frames
	var total := 0.0
	for i in range(frames.get_frame_count(animacion)):
		total += frames.get_frame_duration(animacion, i)
	return total / frames.get_animation_speed(animacion)


func tipo_impacto() -> int:
	return IMPACTO_CAJA if caja_activa else golpe_actual


func _pulso_salto() -> bool:
	if not controlado_por_ia:
		return Input.is_action_just_pressed(&"ui_up")
	var pendiente := orden_salto
	orden_salto = false
	return pendiente


func _encarar_rival() -> void:
	if is_instance_valid(objetivo):
		var distancia := objetivo.global_position.x - global_position.x
		if absf(distancia) > 8.0:
			sprite.flip_h = distancia < 0.0
	sprite.position.x = -origen_visual if sprite.flip_h else origen_visual


func _zona_mundial(zona: Rect2) -> Rect2:
	if sprite.flip_h:
		zona.position.x = -zona.end.x
	zona.position += global_position
	return zona


func zonas_receptoras() -> Array[Rect2]:
	if estado_caida != Caida.LIBRE:
		return [_zona_mundial(zona_caido)]
	if fase_salto == FaseSalto.AIRE:
		return [_zona_mundial(zona_aerea)]
	return [_zona_mundial(zona_cuerpo), _zona_mundial(zona_cabeza)]


func zona_ofensiva() -> Rect2:
	if caja_activa:
		return _zona_mundial(zona_guante) if sprite.is_playing() and sprite.frame == POSE_GUANTE else Rect2()
	if golpe_actual < 0 or not sprite.is_playing():
		return Rect2()
	var fotogramas := [fotograma_impacto_jab, fotograma_impacto_cross, fotograma_impacto_patada]
	if sprite.frame != fotogramas[golpe_actual]:
		return Rect2()
	var alcances := [alcance_jab, alcance_cross, alcance_patada]
	return _zona_mundial(alcances[golpe_actual])


func es_vulnerable() -> bool:
	return vida > 0.0 and estado_caida == Caida.LIBRE


func aplicar_impacto(tipo: int, origen: Vector2, remate: bool, dano: float) -> bool:
	if not es_vulnerable():
		return false
	var bloqueado := recibir_golpe(tipo, origen)
	vida = maxf(0.0, vida - dano * (1.0 - reduccion_bloqueo if bloqueado else 1.0))
	if is_zero_approx(vida):
		provocar_ko(origen)
	elif remate and not bloqueado:
		provocar_caida(origen)
	return bloqueado


func aplicar_caja(atacante) -> bool:
	if not es_vulnerable():
		return false
	var frente := -1.0 if sprite.flip_h else 1.0
	var distancia: float = atacante.global_position.x - global_position.x
	var protege := is_on_floor() and defensa in [Defensa.SUBIENDO, Defensa.BLOQUEO] and distancia * frente > 0.0
	var recorrido: float = ancho_pushbox * atacante.distancia_caja_en_anchos
	if protege:
		recorrido *= atacante.empuje_caja_bloqueada
	var bloqueado := recibir_golpe(TipoGolpe.JAB, atacante.global_position, atacante.aturdimiento_caja, recorrido)
	if not bloqueado:
		vida = maxf(0.0, vida - vida_maxima * atacante.dano_caja)
		if is_zero_approx(vida):
			provocar_ko(atacante.global_position)
	return bloqueado


func _physics_process(delta: float) -> void:
	if congelado:
		if not controlado_por_ia and golpe_actual >= 0 and Input.is_action_just_pressed(&"jab") and not Input.is_action_pressed(&"caja_w"):
			if golpe_actual + pulsaciones_guardadas + 1 < COMBO.size():
				pulsaciones_guardadas += 1
		return
	caja_disponible_en = maxf(0.0, caja_disponible_en - delta)
	if ronda_activa and not caja_activa and golpe_actual < 0 and fase_salto == FaseSalto.SUELO and estado_caida == Caida.LIBRE and defensa == Defensa.LIBRE:
		_encarar_rival()
	if _procesar_caida(delta):
		return

	if not ronda_activa:
		if fase_salto != FaseSalto.SUELO:
			_procesar_salto(delta)
		return

	if caja_activa:
		if sprite.is_playing():
			return
		caja_activa = false

	if _procesar_defensa(delta):
		e_pendiente = false
		return

	if _procesar_salto(delta):
		e_pendiente = false
		return

	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y += gravedad * delta

	var pulso_golpe := _pulso_ataque(delta)
	if caja_activa:
		return
	if golpe_actual >= 0:
		if pulso_golpe and golpe_actual + pulsaciones_guardadas + 1 < COMBO.size():
			pulsaciones_guardadas += 1
			pulso_golpe = false

		if not sprite.is_playing():
			if pulsaciones_guardadas > 0:
				pulsaciones_guardadas -= 1
				golpe_actual += 1
				contacto_realizado = false
				sprite.play(COMBO[golpe_actual])
			else:
				golpe_actual = -1

	var atacando := golpe_actual >= 0
	if not atacando:

		if is_on_floor() and pulso_golpe:
			sprite.stop()
			golpe_actual = 0
			contacto_realizado = false
			sprite.play(COMBO[golpe_actual])
			atacando = true

	velocity.x = 0.0 if atacando else _direccion_control() * velocidad
	_mover_con_pushbox(delta)
	if atacando:
		return

	var avance := get_position_delta().x
	if absf(avance) < 0.05:
		sprite.play(&"reposo")
	else:
		var frente := -1.0 if sprite.flip_h else 1.0
		sprite.play(&"walk_forward", 1.0 if avance * frente > 0.0 else -1.0)


func _procesar_salto(delta: float) -> bool:
	match fase_salto:
		FaseSalto.SUELO:
			if golpe_actual >= 0 or not is_on_floor() or not _pulso_salto():
				return false
			fase_salto = FaseSalto.ESPERANDO_DIRECCION
			tiempo_salto = tolerancia_direccion
			velocity = Vector2.ZERO
			_elegir_direccion_salto(0.0)
		FaseSalto.ESPERANDO_DIRECCION:
			_elegir_direccion_salto(delta)
		FaseSalto.PREPARACION:
			tiempo_salto -= delta
			if tiempo_salto <= 0.0:
				fase_salto = FaseSalto.AIRE
				velocity.x = direccion_salto * velocidad_horizontal_salto
				velocity.y = -sqrt(2.0 * gravedad_salto * altura_salto)
				_mostrar_pose_salto(1)
				_mover_con_pushbox(delta)
		FaseSalto.AIRE:
			velocity.x = direccion_salto * velocidad_horizontal_salto
			velocity.y += gravedad_salto * delta
			_mover_con_pushbox(delta)
			if is_on_floor():
				velocity = Vector2.ZERO
				fase_salto = FaseSalto.ATERRIZAJE
				_mostrar_pose_salto(2)
				tiempo_salto = _duracion_pose_salto(2) + recuperacion_salto
		FaseSalto.ATERRIZAJE:
			tiempo_salto -= delta
			if tiempo_salto <= 0.0:
				fase_salto = FaseSalto.SUELO
	return true


func _elegir_direccion_salto(delta: float) -> void:
	var direccion := _direccion_control()
	tiempo_salto -= delta
	if is_zero_approx(direccion) and tiempo_salto > 0.0:
		return

	direccion_salto = signf(direccion)
	var animacion: StringName = &"jump_vertical"
	if direccion_salto * (-1.0 if sprite.flip_h else 1.0) > 0.0:
		animacion = &"jump_forward"
	elif not is_zero_approx(direccion_salto):
		animacion = &"jump_backward"

	fase_salto = FaseSalto.PREPARACION
	sprite.animation = animacion
	_mostrar_pose_salto(0)
	tiempo_salto = _duracion_pose_salto(0)


func _mostrar_pose_salto(fotograma: int) -> void:
	sprite.pause()
	sprite.set_frame_and_progress(fotograma, 0.0)


func _duracion_pose_salto(fotograma: int) -> float:
	var frames := sprite.sprite_frames
	return frames.get_frame_duration(sprite.animation, fotograma) / frames.get_animation_speed(sprite.animation)


func _procesar_defensa(delta: float) -> bool:
	if not is_on_floor() and defensa != Defensa.DANIO:
		return false

	var q := orden_bloqueo if controlado_por_ia else Input.is_action_pressed(&"bloquear")
	match defensa:
		Defensa.LIBRE:
			if q and golpe_actual < 0:
				_iniciar_bloqueo()
		Defensa.SUBIENDO, Defensa.BLOQUEO:
			if not q:
				defensa = Defensa.BAJANDO
				sprite.play(&"block_exit")
			elif defensa == Defensa.SUBIENDO and not sprite.is_playing():
				defensa = Defensa.BLOQUEO
				sprite.play(&"block_hold")
		Defensa.BAJANDO:
			if q:
				_iniciar_bloqueo()
			elif not sprite.is_playing():
				defensa = Defensa.LIBRE
		Defensa.DANIO:
			if not sprite.is_playing() and retroceso_restante <= 0.0:
				defensa = Defensa.LIBRE
				if q:
					_iniciar_bloqueo()
				else:
					sprite.play(&"reposo")

	if depuracion and not controlado_por_ia:
		_simular_golpe()
	if defensa == Defensa.LIBRE and retroceso_restante <= 0.0:
		return false

	velocity.x = 0.0
	if retroceso_restante > 0.0:
		var siguiente := maxf(0.0, retroceso_restante - delta)
		var tramo := retroceso_restante - siguiente
		velocity.x = retroceso_inicial * (retroceso_restante + siguiente) / duracion_retroceso * tramo / delta * 0.5
		retroceso_restante = siguiente
	velocity.y = gravedad * delta if is_on_floor() else velocity.y + gravedad * delta
	_mover_con_pushbox(delta)
	return true


func _iniciar_bloqueo() -> void:
	defensa = Defensa.SUBIENDO
	sprite.play(&"block_enter")


# Devuelve true si el golpe fue bloqueado. El atacante debe pasar su posición global.
func recibir_golpe(tipo: TipoGolpe, origen: Vector2, tiempo_especial := 0.0, distancia_especial := 0.0) -> bool:
	if estado_caida != Caida.LIBRE:
		return false
	var frente := -1.0 if sprite.flip_h else 1.0
	var distancia := origen.x - global_position.x
	var bloqueado := is_on_floor() and defensa in [Defensa.SUBIENDO, Defensa.BLOQUEO] and distancia * frente > 0.0
	var duraciones := [recuperacion_jab, recuperacion_cross, recuperacion_patada]
	var retrocesos := [retroceso_jab, retroceso_cross, retroceso_patada]
	var tiempo: float = duracion_retroceso_bloqueo if bloqueado else duraciones[tipo]
	var recorrido: float = retrocesos[tipo] * (factor_retroceso_bloqueo if bloqueado else 1.0)
	if tiempo_especial > 0.0:
		tiempo = tiempo_especial
		recorrido = distancia_especial
	var sentido := -signf(distancia) if not is_zero_approx(distancia) else -frente
	retroceso_inicial = sentido * recorrido * 2.0 / tiempo
	duracion_retroceso = tiempo
	retroceso_restante = tiempo
	if bloqueado:
		defensa = Defensa.BLOQUEO
		sprite.play(&"block_hold")
		return true

	golpe_actual = -1
	pulsaciones_guardadas = 0
	fase_salto = FaseSalto.SUELO
	defensa = Defensa.DANIO
	caja_activa = false
	e_pendiente = false
	var frames := sprite.sprite_frames
	var total := 0.0
	for i in range(frames.get_frame_count(&"hit_reaction")):
		total += frames.get_frame_duration(&"hit_reaction", i)
	sprite.stop()
	sprite.play(&"hit_reaction", total / frames.get_animation_speed(&"hit_reaction") / tiempo)
	return false


func _simular_golpe() -> void:
	var frente := -1.0 if sprite.flip_h else 1.0
	var origen := global_position + Vector2(100.0 * frente, 0.0)
	if Input.is_action_just_pressed(&"prueba_jab"):
		recibir_golpe(TipoGolpe.JAB, origen)
	elif Input.is_action_just_pressed(&"prueba_cross"):
		recibir_golpe(TipoGolpe.CROSS, origen)
	elif Input.is_action_just_pressed(&"prueba_patada"):
		recibir_golpe(TipoGolpe.PATADA, origen)


func provocar_caida(origen: Vector2) -> void:
	if estado_caida == Caida.LIBRE:
		_iniciar_caida(Caida.CAYENDO, &"knockdown", origen)


func provocar_ko(origen: Vector2) -> void:
	if estado_caida != Caida.KO:
		_iniciar_caida(Caida.KO, &"ko", origen)


func reiniciar_ronda() -> void:
	caja_disponible_en = 0.0
	vida = vida_maxima
	orden_direccion = 0.0
	orden_bloqueo = false
	orden_salto = false
	orden_golpe = false
	orden_caja = false
	contacto_realizado = false
	_limpiar_acciones_para_caida()
	estado_caida = Caida.LIBRE
	tiempo_suelo = 0.0
	impulso_caida = 0.0
	position = posicion_inicial
	velocity = Vector2.ZERO
	sprite.play(&"reposo")
	sprite.set_frame_and_progress(0, 0.0)


func _limpiar_acciones_para_caida() -> void:
	caja_activa = false
	e_pendiente = false
	golpe_actual = -1
	pulsaciones_guardadas = 0
	fase_salto = FaseSalto.SUELO
	defensa = Defensa.LIBRE
	retroceso_restante = 0.0


func _iniciar_caida(estado: Caida, animacion: StringName, origen: Vector2) -> void:
	_limpiar_acciones_para_caida()
	estado_caida = estado
	var sentido := signf(global_position.x - origen.x)
	impulso_caida = sentido * retroceso_caida * 4.0
	sprite.play(animacion)


func _procesar_caida(delta: float) -> bool:
	var frente := -1.0 if sprite.flip_h else 1.0
	var origen_prueba := global_position + Vector2(100.0 * frente, 0.0)
	if ronda_activa and depuracion and not controlado_por_ia and Input.is_action_just_pressed(&"prueba_ko"):
		provocar_ko(origen_prueba)
	elif ronda_activa and depuracion and not controlado_por_ia and Input.is_action_just_pressed(&"prueba_caida"):
		provocar_caida(origen_prueba)

	if estado_caida == Caida.LIBRE:
		return false


	velocity.y = gravedad * delta if is_on_floor() else velocity.y + gravedad * delta
	velocity.x = impulso_caida
	impulso_caida = move_toward(impulso_caida, 0.0, absf(retroceso_caida) * 8.0 * delta)
	_mover_con_pushbox(delta)

	match estado_caida:
		Caida.CAYENDO:
			if not sprite.is_playing() and is_on_floor():
				impulso_caida = 0.0
				estado_caida = Caida.EN_SUELO
				tiempo_suelo = permanencia_suelo
		Caida.EN_SUELO:
			tiempo_suelo -= delta
			if tiempo_suelo <= 0.0:
				estado_caida = Caida.LEVANTANDO
				sprite.play(&"get_up")
		Caida.LEVANTANDO:
			if not sprite.is_playing():
				estado_caida = Caida.LIBRE
				sprite.play(&"reposo")
	return true
