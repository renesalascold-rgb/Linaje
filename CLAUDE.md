# Guía para trabajar este proyecto

Juego Android de evolución en pixel art. Godot 4.8, GDScript, renderizador Compatibilidad, 320×180 con escala entera.
Todo (código, comentarios, textos) en español. Responder breve.
Para ahorrar: leer solo los archivos de la tarea. No abrir `arte/`, `sonido/` ni `*.import`.

## Dónde está cada cosa
- `scripts/datos.gd`: números, fauna, zonas, mutaciones, dones y textos.
- `scripts/especie.gd` (autoload): genes, costumbres, efectos de cada mutación, nombre, linaje, guardado, ajustes.
- `scripts/oceano.gd`: la partida (jugador, contactos, comida, población, fuentes, cámara, dibujo).
- `scripts/ser.gd`: inteligencia de los seres. `scripts/mundo.gd`: generación del mar, plantas, choques y rumbo.
- `scripts/cuerpo.gd`: dibuja cualquier ser a partir de sus genes. `sombreadores/mar.gdshader`: agua y roca.
- `scripts/demostracion.gd`: animación de cada mutación y don; una función `_clave()` por cada uno.
- `scripts/hud.gd`: barras y ventanas. `controles.gd`: táctil. `interfaz.gd`: estilo. `menu.gd`, `linaje.gd`, `retrato.gd`.

## Reglas que no hay que romper
- Diseño original: inspirarse en el género, sin copiar nombres, criaturas, editor ni interfaz de otros juegos.
- Una mutación nueva: entrada en `Datos.MUTACIONES`, su efecto en `especie.gd`, su dibujo en `cuerpo.gd` y su animación en `demostracion.gd`.
- Una costumbre nueva: `Datos.COSTUMBRES`, `Datos.PESOS` y un `Especie.anotar()` donde ocurra.
- Todo se dibuja en coordenadas enteras, sin suavizado, para que siga siendo pixel art.
- En la partida, nada de `Button`: solo atiende un dedo. Va en `controles.gd`. En ventanas sí se usa.
- Con `set_anchors_and_offsets_preset`, no `set_anchors_preset` (deja el tamaño en cero).
- Si cambia el guardado, subir `Especie.VERSION`.

## Probar antes de entregar
Ver los comandos en LEEME.md. Todo debe terminar en `Fallos: 0`. El bot debe completar la etapa en 5 a 10 minutos y, con `hasta=12`, morir varias veces.

## Estado
Etapa 1 (mar) jugable. Ideas siguientes: etapa de tierra, más fauna, jefe del Antiguo. Pendiente: nombre definitivo,
anuncios y compra para quitarlos.
