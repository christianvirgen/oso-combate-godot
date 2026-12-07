extends RefCounted

enum Estado { REPOSO, APROXIMACION, RETROCESO, ATAQUE, COMBO, BLOQUEO, ESQUIVA, DANIO, CAIDA, RECUPERACION, KO, CAJA }
enum Estilo { OFENSIVO, DEFENSIVO, PRECAVIDO }
enum Distancia { LARGA, MEDIA, CORTA, DEMASIADO_CORTA }

var estado := Estado.REPOSO
var estilo := Estilo.PRECAVIDO
var zona := Distancia.LARGA
var tiempo_decision := 0.4
var tiempo_estilo := 1.3
var espera_ataque := 0.0
var combo_elegido := 0
var indice_encolado := -1
var venia_atacando := false
var combos_recientes := 0.0
var golpes_recientes := 0.0
var guardia_observada := 0.0
var ataque_observado := -1
var fallo_reciente := 0.0


func reiniciar() -> void:
	estado = Estado.REPOSO
	estilo = Estilo.PRECAVIDO
	zona = Distancia.LARGA
	tiempo_decision = 0.4
	tiempo_estilo = 1.3
	espera_ataque = 0.0
	combo_elegido = 0
	indice_encolado = -1
	venia_atacando = false
	combos_recientes = 0.0
	golpes_recientes = 0.0
	guardia_observada = 0.0
	ataque_observado = -1
	fallo_reciente = 0.0


func registrar_impacto() -> void:
	golpes_recientes = minf(4.0, golpes_recientes + 1.0)


func actualizar(partida, delta: float) -> void:
	var oso = partida.rival
	var jugador = partida.jugador
	var nivel: int = partida.dificultad
	oso.orden_golpe = false
	oso.orden_caja = false
	oso.orden_salto = false
	_observar(jugador, delta)
	espera_ataque = maxf(0.0, espera_ataque - delta)

	if partida.espera_tras_caja > 0.0:
		partida.espera_tras_caja = maxf(0.0, partida.espera_tras_caja - delta)
		oso.orden_direccion = 0.0
		estado = Estado.DANIO if oso.defensa == oso.Defensa.DANIO else Estado.RECUPERACION
		return

	if oso.estado_caida != oso.Caida.LIBRE or oso.defensa == oso.Defensa.DANIO:
		oso.orden_direccion = 0.0
		oso.orden_bloqueo = false
		combo_elegido = 0
		venia_atacando = false
		tiempo_decision = _reaccion(nivel)
		if oso.estado_caida == oso.Caida.KO:
			estado = Estado.KO
		elif oso.estado_caida == oso.Caida.LEVANTANDO:
			estado = Estado.RECUPERACION
		elif oso.estado_caida != oso.Caida.LIBRE:
			estado = Estado.CAIDA
		else:
			estado = Estado.DANIO
		return

	if oso.caja_activa or oso.golpe_actual >= 0:
		venia_atacando = true
		oso.orden_direccion = 0.0
		if oso.caja_activa:
			estado = Estado.CAJA
			return

		estado = Estado.COMBO if combo_elegido > 1 else Estado.ATAQUE
		var indice: int = oso.golpe_actual
		if indice + 1 < combo_elegido and indice != indice_encolado and oso.sprite.frame >= 2:
			oso.orden_golpe = true
			indice_encolado = indice
		return
	if oso.fase_salto != oso.FaseSalto.SUELO:
		return

	var separacion: float = absf(jugador.global_position.x - oso.global_position.x)
	var hacia: float = signf(jugador.global_position.x - oso.global_position.x)
	var minimo: float = (jugador.ancho_pushbox + oso.ancho_pushbox) * 0.5
	var alcance: float = _alcance_efectivo(oso, jugador)
	var objetivo := clampf(partida.distancia_combate_ia, minimo + 8.0, maxf(minimo + 8.0, alcance - 6.0))
	zona = _clasificar(separacion, minimo, alcance)
	if oso.orden_direccion * hacia > 0.0 and separacion <= objetivo:
		oso.orden_direccion = 0.0

	if venia_atacando:
		venia_atacando = false
		espera_ataque = randf_range(0.48, 0.82) - nivel * 0.09
		tiempo_decision = _reaccion(nivel)
		var espacio := _espacio_atras(oso, hacia)
		estado = Estado.RETROCESO if espacio and separacion <= alcance + 22.0 else Estado.REPOSO
		oso.orden_direccion = -hacia * 0.65 if estado == Estado.RETROCESO else 0.0
		return

	tiempo_estilo -= delta
	tiempo_decision -= delta
	if tiempo_decision > 0.0:
		return

	if tiempo_estilo <= 0.0:
		_elegir_estilo(oso, jugador)

	tiempo_decision = _reaccion(nivel)
	oso.orden_direccion = 0.0
	oso.orden_bloqueo = false
	_decidir(oso, jugador, nivel, hacia, separacion, minimo, alcance, objetivo)


func _observar(jugador, delta: float) -> void:
	combos_recientes = maxf(0.0, combos_recientes - delta * 0.21)
	golpes_recientes = maxf(0.0, golpes_recientes - delta * 0.85)
	fallo_reciente = maxf(0.0, fallo_reciente - delta)
	var cubierto: bool = jugador.defensa in [jugador.Defensa.SUBIENDO, jugador.Defensa.BLOQUEO]
	guardia_observada = clampf(guardia_observada + (delta if cubierto else -delta * 0.85), 0.0, 2.0)
	var actual: int = jugador.tipo_impacto()
	if actual == 1 and actual != ataque_observado:
		combos_recientes = minf(3.0, combos_recientes + 1.0)
	ataque_observado = actual

	# Solo cuenta como fallo cuando la pose activa ya pasó y no hubo contacto.
	var impactos := [jugador.fotograma_impacto_jab, jugador.fotograma_impacto_cross, jugador.fotograma_impacto_patada, jugador.POSE_GUANTE]
	if actual >= 0 and jugador.sprite.frame > impactos[actual] and not jugador.contacto_realizado:
		fallo_reciente = 0.24


func _elegir_estilo(oso, jugador) -> void:
	var vida_propia: float = oso.vida / maxf(1.0, oso.vida_maxima)
	var vida_rival: float = jugador.vida / maxf(1.0, jugador.vida_maxima)
	var ofensivo := 0.37 + (0.24 if vida_propia + 0.12 < vida_rival else 0.0)
	var defensivo := 0.29 + (0.19 if golpes_recientes > 1.25 or combos_recientes > 1.0 else 0.0)
	var tirada := randf()
	if tirada < ofensivo:
		estilo = Estilo.OFENSIVO
	elif tirada < ofensivo + defensivo:
		estilo = Estilo.DEFENSIVO
	else:
		estilo = Estilo.PRECAVIDO
	tiempo_estilo = randf_range(2.8, 5.1)


func _clasificar(separacion: float, minimo: float, alcance: float) -> int:
	if separacion <= minimo + 8.0:
		return Distancia.DEMASIADO_CORTA
	if separacion <= alcance:
		return Distancia.CORTA
	if separacion <= alcance + maxf(55.0, minimo * 0.38):
		return Distancia.MEDIA
	return Distancia.LARGA


func _alcance_efectivo(atacante, receptor) -> float:
	return atacante.alcance_jab.end.x + maxf(receptor.zona_cuerpo.end.x, receptor.zona_cabeza.end.x)


func _espacio_atras(oso, hacia: float) -> bool:
	return not oso.test_move(oso.global_transform, Vector2(-hacia * 38.0, 0.0))


func _decidir(oso, jugador, nivel: int, hacia: float, separacion: float, minimo: float, alcance: float, objetivo: float) -> void:
	estado = Estado.REPOSO
	var tirada := randf()
	var espacio := _espacio_atras(oso, hacia)
	var en_guardia := guardia_observada > 0.47
	var prob_bloqueo := 0.23 + nivel * 0.10 + minf(combos_recientes * 0.085, 0.23)
	if estilo == Estilo.DEFENSIVO:
		prob_bloqueo += 0.16
	var listo: bool = espera_ataque <= 0.0 and oso.defensa == oso.Defensa.LIBRE and oso.is_on_floor()
	var amenazado: bool = jugador.tipo_impacto() >= 0 and fallo_reciente <= 0.0 and separacion <= _alcance_amenaza(jugador, oso)
	var presion := golpes_recientes > 1.3
	var posible_caja: bool = listo and oso.caja_disponible_en <= 0.0 and separacion <= oso.zona_guante.end.x + jugador.zona_cuerpo.end.x

	if posible_caja and (zona == Distancia.DEMASIADO_CORTA or presion) and (presion or not espacio or tirada < 0.36 + nivel * 0.06):
		estado = Estado.CAJA
		oso.orden_caja = true
		return

	if amenazado and tirada < prob_bloqueo:
		estado = Estado.BLOQUEO
		oso.orden_bloqueo = true
		return
	if espacio and (presion or (amenazado and tirada > 0.80 - nivel * 0.04)):
		_retroceder(oso, hacia, true)
		return

	match zona:
		Distancia.LARGA:
			if estilo != Estilo.DEFENSIVO or tirada < 0.78:
				estado = Estado.APROXIMACION
				oso.orden_direccion = hacia
				oso.orden_salto = separacion > minimo * 1.65 and tirada < 0.15 + nivel * 0.04
		Distancia.MEDIA:
			if espacio and (en_guardia or estilo == Estilo.DEFENSIVO) and tirada < 0.33:
				_retroceder(oso, hacia, false)
			elif tirada < (0.68 if estilo == Estilo.OFENSIVO else 0.47):
				estado = Estado.APROXIMACION
				oso.orden_direccion = hacia * 0.7
		Distancia.CORTA, Distancia.DEMASIADO_CORTA:
			if zona == Distancia.DEMASIADO_CORTA and espacio and tirada < 0.42:
				_retroceder(oso, hacia, false)
				return
			if en_guardia and tirada < 0.58:
				if espacio and tirada < 0.25:
					_retroceder(oso, hacia, false)
				return
			var iniciativa := (0.69 if estilo == Estilo.OFENSIVO else 0.49) + nivel * 0.06
			if listo and (fallo_reciente > 0.0 or tirada < iniciativa):
				_iniciar_ataque(oso, nivel, fallo_reciente > 0.0)
			elif espacio and (estilo == Estilo.DEFENSIVO or separacion < objetivo) and tirada > 0.76:
				_retroceder(oso, hacia, false)


func _alcance_amenaza(atacante, receptor) -> float:
	var alcances := [atacante.alcance_jab.end.x, atacante.alcance_cross.end.x, atacante.alcance_patada.end.x, atacante.zona_guante.end.x]
	return alcances[atacante.tipo_impacto()] + receptor.zona_cuerpo.end.x + 18.0


func _retroceder(oso, hacia: float, saltar: bool) -> void:
	estado = Estado.ESQUIVA if saltar else Estado.RETROCESO
	oso.orden_direccion = -hacia * (1.0 if saltar else 0.65)
	oso.orden_salto = saltar


func _iniciar_ataque(oso, nivel: int, contraataque: bool) -> void:
	var tendencia := 0.21 + nivel * 0.14 + (0.12 if estilo == Estilo.OFENSIVO else 0.0)
	var eleccion := randf()
	combo_elegido = 1
	if eleccion < tendencia:
		combo_elegido = 3 if eleccion < tendencia * (0.40 if contraataque else 0.29) else 2
	indice_encolado = -1
	estado = Estado.COMBO if combo_elegido > 1 else Estado.ATAQUE
	oso.orden_golpe = true


func _reaccion(nivel: int) -> float:
	match nivel:
		0:
			return randf_range(0.43, 0.50)
		2:
			return randf_range(0.25, 0.36)
		_:
			return randf_range(0.31, 0.46)
