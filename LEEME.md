# Pelea en el callejón

F5 abre el callejón. Las flechas mueven al oso. Pulsa E una vez para el jab, dos para jab y cross y tres para añadir la patada frontal. Suelta E entre pulsaciones. Las entradas se guardan y cada golpe termina antes del siguiente.

Los ataques se reproducen a 10 FPS, a velocidad ×1 y sin bucle. El jab dura 450 ms, el cross 700 ms y la patada 850 ms. El combo dura 2 segundos de animación.

## Saltos

Pulsa Arriba para saltar en vertical. Combina Arriba con Derecha para avanzar o con Izquierda para retroceder. Puedes mantener la dirección antes de pulsar Arriba o añadirla dentro de los 80 ms siguientes. Suelta Arriba antes de iniciar otro salto.

Selecciona Oso en el inspector para ajustar altura_salto (105 px), velocidad_horizontal_salto (285 px/s), gravedad_salto (1600 px/s²), recuperacion_salto (35 ms adicionales) y tolerancia_direccion (80 ms). En AnimatedSprite2D → SpriteFrames se pueden editar las duraciones de preparación y aterrizaje en los tres saltos de 10 FPS. La pose aérea sigue la duración del vuelo físico y el aterrizaje espera el contacto con el suelo.

## Defensa

Mantén Q para bloquear de frente. Suelta Q para bajar la guardia. Las teclas 1, 2 y 3 simulan un jab, un cross y una patada que llegan desde delante. Prueba con Q pulsada y suelta para comparar el retroceso.

En Oso → Inspector → Defensa se ajusta la recuperación (0,30 / 0,45 / 0,60 segundos), el retroceso por ataque (15 / 28 / 45 píxeles), el factor de retroceso al bloquear (30 %) y su duración (0,14 segundos). En AnimatedSprite2D → SpriteFrames se ajusta cada pose. La reacción de daño conserva la proporción entre duraciones de poses y reproduce el conjunto dentro del tiempo de recuperación elegido.

Para conectar un rival, llama a recibir_golpe con el tipo de golpe y la posición global del atacante. El método devuelve si hubo bloqueo. Las reacciones de esta prueba se aplican en el suelo.

## Caída y KO

4 simula una caída. El oso queda en el suelo durante 0,8 s y se levanta automáticamente. 5 simula una derrota y mantiene la última pose. Pulsa R cuando termine el KO para volver al punto de inicio.

En Oso → Inspector → Caída y KO se ajustan permanencia_suelo y retroceso_caida. En AnimatedSprite2D → SpriteFrames se ajustan los multiplicadores de knockdown, get_up y ko. Las animaciones se reproducen a 10 FPS y sin bucle. El tiempo en el suelo se controla aparte. El sistema de vida podrá llamar a provocar_caida, provocar_ko y reiniciar_ronda.

## Combate contra Oso Gris

Abre project.godot y pulsa F5. Flechas para moverte y saltar, E para jab, cross y patada, Q para bloquear, R para reiniciar la ronda y F3 para mostrar las zonas físicas (azul), receptoras (verde) y ofensivas (rojo). Con F3 activo, 1–5 vuelven a simular golpes, caída y KO.

En Callejon → Inspector puedes elegir Fácil, Normal o Difícil, ajustar los 99 s de ronda, cambiar el hitstop de 30/50/70 ms, reducir la sacudida de la patada o desactivar el efecto de impacto. La dificultad cambia el comportamiento y la reacción de la IA, manteniendo los mismos atributos.

En los nodos Oso y Rival → Combate se ajustan vida, daño, reducción de daño por bloqueo y rectángulos y fotogramas de impacto. Los fotogramas se numeran desde cero. En Defensa se ajustan recuperación y retroceso. El tamaño físico de la cápsula compartida es radio 88 px y altura 320 px. La colocación y la escala de los sprites conservan sus valores de edición originales. La cápsula física se usa para el suelo y las paredes. Las pushboxes rectangulares mantienen separados a los luchadores.

## Distancia entre luchadores

En los nodos Oso y Rival → Pushbox se pueden editar el ancho (224 px), la altura (185 px) y el centro local (0, −105 px). F3 activa el contorno azul de la pushbox. Las zonas verdes reciben golpes y la zona roja aparece en el fotograma ofensivo. En Callejon → Inspector, distancia_combate_ia (238 px) marca dónde deja de avanzar el rival. Si amplías las cajas, la IA respeta el nuevo mínimo. Los personajes pueden cruzarse en el aire cuando las pushboxes quedan separadas verticalmente. Los saltos por defecto conservan su altura original.

## Caja sorpresa

Pulsa E y W juntas. La ventana para añadir W tras E es de 65 ms. E sola empieza el jab al soltar E o al vencer esa ventana. El ataque es exclusivo del jugador y las teclas mantenidas no se repiten. F3 muestra el rectángulo del guante solo durante el impacto.

En Oso → Inspector → Caja sorpresa se ajustan daño (5 % de vida máxima), reutilización (5 s), aturdimiento (0,4 s), alcance de empuje (1,5 anchos de la pushbox del receptor), reducción del empuje bloqueado (50 %), duración (0,9 s) y zona del guante. El bloqueo frontal evita el daño. En Callejon, espera_adicional_caja_ia añade 0,7 s tras el aturdimiento.
