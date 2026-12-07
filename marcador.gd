extends Node2D

var partida
var salud_visible: Array[float] = [1.0, 1.0]
var perdida_visible: Array[float] = [1.0, 1.0]
var espera: Array[float] = [0.0, 0.0]
var objetivos: Array[float] = [1.0, 1.0]


func reiniciar() -> void:
	salud_visible = [1.0, 1.0]
	perdida_visible = [1.0, 1.0]
	espera = [0.0, 0.0]
	objetivos = [1.0, 1.0]


func _process(delta: float) -> void:
	if not is_instance_valid(partida):
		return
	var luchadores := [partida.jugador, partida.rival]
	for i in range(2):
		var objetivo: float = clampf(luchadores[i].vida / maxf(luchadores[i].vida_maxima, 1.0), 0.0, 1.0)
		if objetivo < objetivos[i]:
			espera[i] = 0.32
		objetivos[i] = objetivo
		salud_visible[i] = move_toward(salud_visible[i], objetivo, delta * 1.7)
		espera[i] = maxf(0.0, espera[i] - delta)
		if espera[i] <= 0.0:
			perdida_visible[i] = move_toward(perdida_visible[i], objetivo, delta * 0.63)
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(partida):
		return
	var font := ThemeDB.fallback_font
	var marfil := Color(1.0, 0.93, 0.80)
	var ancho := get_viewport_rect().size.x
	var medio := ancho * 0.5
	var barra := minf(455.0, medio - 100.0)
	_barra(Rect2(38, 44, barra, 24), 0, false, Color(0.89, 0.52, 0.21))
	_barra(Rect2(ancho - 38 - barra, 44, barra, 24), 1, true, Color(0.38, 0.67, 0.78))
	draw_string(font, Vector2(38, 35), "OSO", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, marfil)
	draw_string(font, Vector2(ancho - 38 - barra, 35), "OSO GRIS", HORIZONTAL_ALIGNMENT_RIGHT, barra, 21, marfil)
	draw_rect(Rect2(medio - 43, 19, 86, 63), Color(0.09, 0.07, 0.08, 0.92))
	draw_rect(Rect2(medio - 43, 19, 86, 63), Color(0.95, 0.70, 0.39), false, 2.0)
	draw_string(font, Vector2(medio - 43, 66), "%02d" % ceili(partida.tiempo), HORIZONTAL_ALIGNMENT_CENTER, 86, 43, marfil)
	if partida.terminado:
		var centro := get_viewport_rect().size * 0.5
		var panel := Rect2(centro - Vector2(220, 104), Vector2(440, 208))
		draw_rect(panel, Color(0.08, 0.06, 0.08, 0.93))
		draw_rect(panel, Color(0.95, 0.70, 0.39), false, 2.0)
		var lineas: PackedStringArray = partida.resultado.split("\n")
		draw_string(font, panel.position + Vector2(0, 80), lineas[0], HORIZONTAL_ALIGNMENT_CENTER, 440, 58, marfil)
		draw_string(font, panel.position + Vector2(0, 128), lineas[1], HORIZONTAL_ALIGNMENT_CENTER, 440, 29, marfil)
		draw_string(font, panel.position + Vector2(0, 174), "R  Reiniciar", HORIZONTAL_ALIGNMENT_CENTER, 440, 19, Color(0.92, 0.72, 0.52))


func _barra(rect: Rect2, i: int, derecha: bool, color: Color) -> void:
	draw_rect(rect.grow(4), Color(0.07, 0.05, 0.07, 0.93))
	draw_rect(rect.grow(4), Color(0.80, 0.58, 0.36), false, 2.0)
	draw_rect(rect, Color(0.24, 0.17, 0.18))
	_relleno(rect, perdida_visible[i], derecha, Color(0.92, 0.27, 0.22))
	_relleno(rect, salud_visible[i], derecha, color)
	var brillo := Rect2(rect.position, Vector2(rect.size.x, 3.0))
	_relleno(brillo, salud_visible[i], derecha, color.lightened(0.38))


func _relleno(rect: Rect2, proporcion: float, derecha: bool, color: Color) -> void:
	var largo := rect.size.x * proporcion
	var x := rect.end.x - largo if derecha else rect.position.x
	draw_rect(Rect2(x, rect.position.y, largo, rect.size.y), color)
