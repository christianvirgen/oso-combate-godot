extends Node2D

enum Dificultad { FACIL, NORMAL, DIFICIL }
enum EstadoIA { REPOSO, APROXIMACION, RETROCESO, ATAQUE, COMBO, BLOQUEO, ESQUIVA, DANIO, CAIDA, RECUPERACION, KO }

@export var dificultad := Dificultad.NORMAL
@export var duracion_ronda := 99.0
@export var hitstop_jab := 0.03
@export var hitstop_cross := 0.05
@export var hitstop_patada := 0.07
@export var sacudida_patada := 3.5
@export var efecto_impacto := true
@export var ia_activa := true
@export_range(0.0, 3.0) var espera_adicional_caja_ia: float = 0.7
@export_range(100.0, 500.0) var distancia_combate_ia: float = 238.0

@onready var jugador = $AparicionJugador/Oso
@onready var rival = $AparicionRival/Rival
@onready var camara: Camera2D = $Camara

var estado_ia := EstadoIA.REPOSO
var tiempo_decision := 0.4
var espera_ataque := 0.5
var combo_ia := 0
var indice_encolado := -1
var tiempo := 99.0
var terminado := false
var resultado := ""
var pausa := 0.0
var efecto := 0.0
var sacudida := 0.0
var punto_impacto := Vector2.ZERO
var bloqueado_ultimo := false
var debug := false
var espera_tras_caja := 0.0
var lado_jugador := -1.0
var hud: Node2D
var z_jugador := 0
var z_rival := 0
var ultimo_atacante: CharacterBody2D


func _ready() -> void:
	process_physics_priority = 10
	z_jugador = jugador.sprite.z_index
	z_rival = rival.sprite.z_index
	var material_gris := ShaderMaterial.new()
	material_gris.shader = preload("res://rival_gris.gdshader")
	rival.sprite.material = material_gris
	var capa := CanvasLayer.new()
	add_child(capa)
	hud = preload("res://marcador.gd").new()
	capa.add_child(hud)
	hud.partida = self
	_reiniciar()


func _process(_delta: float) -> void:
	var ataca_jugador := _dibuja_ataque(jugador)
	var ataca_rival := _dibuja_ataque(rival)
	var delante: CharacterBody2D
	if ataca_jugador and ataca_rival:
		delante = jugador if jugador.sprite.animation == &"caja_sorpresa" else ultimo_atacante
	elif ataca_jugador:
		delante = jugador
	elif ataca_rival:
		delante = rival
	else:
		ultimo_atacante = null

	var z_delante := maxi(z_jugador, z_rival) + 1
	jugador.sprite.z_index = z_delante if delante == jugador else z_jugador
	rival.sprite.z_index = z_delante if delante == rival else z_rival


func _dibuja_ataque(oso) -> bool:
	return oso.sprite.is_playing() and (oso.sprite.animation in oso.COMBO or oso.sprite.animation == &"caja_sorpresa")


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.physical_keycode == KEY_F3 and event.pressed and not event.echo:
		debug = not debug
		jugador.depuracion = debug
		queue_redraw()
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed(&"reiniciar_ko"):
		_reiniciar()
		return

	if not terminado:
		tiempo = maxf(0.0, tiempo - delta)
	if pausa > 0.0:
		pausa = maxf(0.0, pausa - delta)
		if pausa <= 0.0:
			_congelar(false)
	elif not terminado:
		_resolver_pushboxes()
		var ida := _contacto(jugador, rival)
		var vuelta := _contacto(rival, jugador)
		var tipo_jugador: int = jugador.tipo_impacto()
		var tipo_rival: int = rival.tipo_impacto()
		if ida.has_area():
			_conectar(jugador, rival, ida, tipo_jugador)
		if vuelta.has_area():
			_conectar(rival, jugador, vuelta, tipo_rival)
		if ia_activa:
			var separacion := absf(jugador.global_position.x - rival.global_position.x)
			var minimo: float = (jugador.ancho_pushbox + rival.ancho_pushbox) * 0.5
			var objetivo_distancia := maxf(minimo + 8.0, distancia_combate_ia)
			if estado_ia == EstadoIA.APROXIMACION and separacion <= objetivo_distancia:
				rival.orden_direccion = 0.0
			_actualizar_ia(delta)

	if not terminado:
		if jugador.vida <= 0.0 or rival.vida <= 0.0 or jugador.estado_caida == jugador.Caida.KO or rival.estado_caida == rival.Caida.KO:
			_cerrar_ronda(true)
		elif is_zero_approx(tiempo):
			_cerrar_ronda(false)

	efecto = maxf(0.0, efecto - delta)
	sacudida = move_toward(sacudida, 0.0, 45.0 * delta)
	camara.offset = Vector2(sin(efecto * 110.0) * sacudida, 0.0)
	queue_redraw()


func _resolver_pushboxes() -> void:
	var a: Rect2 = jugador.pushbox()
	var b: Rect2 = rival.pushbox()
	if not a.intersects(b):
		var distancia := a.get_center().x - b.get_center().x
		if absf(distancia) > 2.0:
			lado_jugador = signf(distancia)
		return
	var izquierda = jugador if lado_jugador < 0.0 else rival
	var derecha = rival if lado_jugador < 0.0 else jugador
	var caja_izquierda: Rect2 = izquierda.pushbox()
	var caja_derecha: Rect2 = derecha.pushbox()
	var solape := caja_izquierda.end.x - caja_derecha.position.x
	if solape <= 0.1:
		return

	# El límite del escenario tiene prioridad. El otro oso absorbe el movimiento restante.
	var avance_izquierda := _separar(izquierda, -solape * 0.5)
	var avance_derecha := _separar(derecha, solape - avance_izquierda)
	var pendiente := solape - avance_izquierda - avance_derecha
	if pendiente > 0.1:
		_separar(izquierda, -pendiente)


func _separar(oso: CharacterBody2D, distancia: float) -> float:
	var anterior := oso.global_position.x
	oso.move_and_collide(Vector2(distancia, 0.0))
	return absf(oso.global_position.x - anterior)


func _contacto(atacante, receptor) -> Rect2:
	if atacante.contacto_realizado or not receptor.es_vulnerable():
		return Rect2()
	var zona: Rect2 = atacante.zona_ofensiva()
	if not zona.has_area():
		return Rect2()
	for cuerpo: Rect2 in receptor.zonas_receptoras():
		if zona.intersects(cuerpo):
			return zona.intersection(cuerpo)
	return Rect2()


func _conectar(atacante, receptor, interseccion: Rect2, tipo: int) -> void:
	if tipo < 0:
		return
	atacante.contacto_realizado = true
	ultimo_atacante = atacante
	if tipo == atacante.IMPACTO_CAJA:
		bloqueado_ultimo = receptor.aplicar_caja(atacante)
		if receptor == rival:
			espera_tras_caja = atacante.aturdimiento_caja + espera_adicional_caja_ia
	else:
		var danos := [atacante.dano_jab, atacante.dano_cross, atacante.dano_patada]
		bloqueado_ultimo = receptor.aplicar_impacto(tipo, atacante.global_position, tipo == 2, danos[tipo])
	punto_impacto = interseccion.get_center()
	efecto = 0.16
	if tipo == 2 and not bloqueado_ultimo:
		sacudida = sacudida_patada
	var pausas := [hitstop_jab, hitstop_cross, hitstop_patada]
	pausa = maxf(pausa, hitstop_cross if tipo == atacante.IMPACTO_CAJA else pausas[tipo])
	if pausa > 0.0:
		_congelar(true)


func _congelar(valor: bool) -> void:
	for luchador in [jugador, rival]:
		luchador.congelado = valor
		luchador.sprite.speed_scale = 0.0 if valor else 1.0


func _cerrar_ronda(es_ko: bool) -> void:
	terminado = true
	var a: float = 0.0 if jugador.estado_caida == jugador.Caida.KO else jugador.vida
	var b: float = 0.0 if rival.estado_caida == rival.Caida.KO else rival.vida
	var ganador := "EMPATE" if is_equal_approx(a, b) else ("GANA OSO" if a > b else "GANA OSO GRIS")
	resultado = ("KO\n" if es_ko else "TIEMPO\n") + ganador
	for luchador in [jugador, rival]:
		luchador.ronda_activa = false
		luchador.orden_direccion = 0.0
		luchador.orden_golpe = false
		luchador.orden_bloqueo = false
		luchador.orden_salto = false
		if luchador.estado_caida == luchador.Caida.LIBRE and luchador.fase_salto == luchador.FaseSalto.SUELO:
			luchador.sprite.play(&"reposo")


func _reiniciar() -> void:
	ultimo_atacante = null
	espera_tras_caja = 0.0
	_congelar(false)
	for luchador in [jugador, rival]:
		luchador.ronda_activa = true
		luchador.reiniciar_ronda()
	jugador._encarar_rival()
	rival._encarar_rival()
	tiempo = duracion_ronda
	terminado = false
	resultado = ""
	pausa = 0.0
	efecto = 0.0
	sacudida = 0.0
	tiempo_decision = 0.4
	espera_ataque = 0.5
	combo_ia = 0
	indice_encolado = -1
	estado_ia = EstadoIA.REPOSO
	lado_jugador = signf(jugador.global_position.x - rival.global_position.x)
	hud.reiniciar()


func _actualizar_ia(delta: float) -> void:
	rival.orden_golpe = false
	rival.orden_salto = false
	espera_ataque -= delta
	if espera_tras_caja > 0.0:
		espera_tras_caja = maxf(0.0, espera_tras_caja - delta)
		rival.orden_direccion = 0.0
		estado_ia = EstadoIA.DANIO if rival.defensa == rival.Defensa.DANIO else EstadoIA.RECUPERACION
		return
	if rival.estado_caida != rival.Caida.LIBRE or rival.defensa == rival.Defensa.DANIO:
		rival.orden_direccion = 0.0
		rival.orden_bloqueo = false
		combo_ia = 0
		if rival.estado_caida == rival.Caida.KO:
			estado_ia = EstadoIA.KO
		elif rival.estado_caida == rival.Caida.LEVANTANDO:
			estado_ia = EstadoIA.RECUPERACION
		elif rival.estado_caida != rival.Caida.LIBRE:
			estado_ia = EstadoIA.CAIDA
		else:
			estado_ia = EstadoIA.DANIO
		tiempo_decision = _reaccion()
		return

	if rival.golpe_actual >= 0:
		estado_ia = EstadoIA.COMBO if combo_ia > 1 else EstadoIA.ATAQUE
		var indice: int = rival.golpe_actual
		if indice + 1 < combo_ia and indice != indice_encolado and rival.sprite.frame >= 2:
			rival.orden_golpe = true
			indice_encolado = indice
		return
	if rival.fase_salto != rival.FaseSalto.SUELO:
		return

	tiempo_decision -= delta
	if tiempo_decision > 0.0:
		return
	tiempo_decision = _reaccion()
	rival.orden_direccion = 0.0
	rival.orden_bloqueo = false
	var hacia := signf(jugador.global_position.x - rival.global_position.x)
	var distancia := absf(jugador.global_position.x - rival.global_position.x)
	var minimo: float = (jugador.ancho_pushbox + rival.ancho_pushbox) * 0.5
	var objetivo_distancia := maxf(minimo + 8.0, distancia_combate_ia)
	var peligro: bool = jugador.golpe_actual >= 0 and distancia < 275.0
	var dificultad_factor := float(dificultad)
	var tirada := randf()
	var vida_baja: bool = rival.vida < rival.vida_maxima * 0.35
	if peligro and tirada < 0.27 + 0.19 * dificultad_factor:
		estado_ia = EstadoIA.BLOQUEO
		rival.orden_bloqueo = true
	elif peligro and tirada > 0.8 and dificultad != Dificultad.FACIL:
		estado_ia = EstadoIA.ESQUIVA
		rival.orden_direccion = -hacia
		rival.orden_salto = true
	elif distancia > objetivo_distancia + 5.0:
		estado_ia = EstadoIA.APROXIMACION
		rival.orden_direccion = hacia
		rival.orden_salto = distancia > 365.0 and tirada < 0.13 + dificultad_factor * 0.05
	elif espera_ataque <= 0.0 and tirada < 0.78 and rival.defensa == rival.Defensa.LIBRE:
		estado_ia = EstadoIA.ATAQUE
		combo_ia = 1
		if tirada < 0.16 + 0.16 * dificultad_factor:
			combo_ia = 3 if tirada < 0.07 + 0.10 * dificultad_factor else 2
		indice_encolado = -1
		rival.orden_golpe = true
		espera_ataque = randf_range(0.92, 1.4) - dificultad_factor * 0.16
	elif tirada < (0.68 if vida_baja else 0.44):
		estado_ia = EstadoIA.RETROCESO
		rival.orden_direccion = -hacia
	else:
		estado_ia = EstadoIA.REPOSO


func _reaccion() -> float:
	match dificultad:
		Dificultad.FACIL:
			return randf_range(0.43, 0.50)
		Dificultad.DIFICIL:
			return randf_range(0.25, 0.36)
		_:
			return randf_range(0.31, 0.46)


func _draw() -> void:
	if not is_instance_valid(jugador):
		return
	if efecto_impacto and efecto > 0.0:
		var color := Color(0.55, 0.86, 1.0) if bloqueado_ultimo else Color(1.0, 0.78, 0.35)
		color.a = efecto / 0.16
		var radio := 6.0 + (0.16 - efecto) * 68.0
		for i in range(6):
			var normal := Vector2.from_angle(i * TAU / 6.0)
			draw_line(punto_impacto + normal * radio, punto_impacto + normal * (radio + 8), color, 2.0, true)
	if debug:
		for oso in [jugador, rival]:
			draw_rect(oso.pushbox(), Color.SKY_BLUE, false, 2.0)
			for zona: Rect2 in oso.zonas_receptoras():
				draw_rect(zona, Color.LIME_GREEN, false, 2.0)
			var ataque: Rect2 = oso.zona_ofensiva()
			if ataque.has_area():
				draw_rect(ataque, Color.ORANGE_RED, false, 2.0)
