# Guía para trabajar este proyecto

Juego Android de evolución en pixel art. Godot 4.8, GDScript, renderizador Compatibilidad, 320×180 con escala entera.
Todo (código, comentarios, textos) en español. Responder breve.
Para ahorrar: leer solo los archivos de la tarea. No abrir `arte/`, `sonido/` ni `*.import`.

## Dónde está cada cosa
- `scripts/datos.gd`: números, fauna, zonas, mutaciones, dones y textos.
- `scripts/especie.gd` (autoload): genes, costumbres, efectos de cada mutación, nombre, linaje, guardado, ajustes.
- `scripts/partida.gd`: base de las dos etapas (estado del jugador, partículas, letreros).
- `scripts/oceano.gd`: la partida en el mar (jugador, contactos, comida, población, fuentes, cámara, dibujo).
- `scripts/ser.gd`: inteligencia de los seres. `scripts/mundo.gd`: generación del mar, plantas, choques y rumbo.
- `scripts/cuerpo.gd`: dibuja cualquier ser a partir de sus genes. `sombreadores/mar.gdshader`: agua y roca.
- Tierra: `tierra.gd` (partida), `terreno.gd` (suelo, charcas, repisas, plantas), `andante.gd` (física de caminar y saltar),
  `bestia.gd` (seres), `cuerpo_tierra.gd` (patas y mutaciones de tierra), `hud_tierra.gd`, `controles_tierra.gd`,
  `sombreadores/tierra.gdshader`.
- Tribu: `datos_tribu.gd` (números y textos), `aldea.gd` (simulación, dibujo y guardado), `aldeano.gd` (inteligencia),
  `comarca.gd` (mapa, recursos, caminos, niebla), `cuerpo_arriba.gd`, `hud_aldea.gd`, `coro.gd`, `demo_tribu.gd`,
  `sombreadores/aldea.gdshader`, `herramientas/generar_arte_aldea.py`.
- Ciudad (naciones): `datos_naciones.gd` (números y textos), `naciones.gd` (TODAS las reglas, sin dibujo: economía, mercado,
  ciencia, ejércitos, diplomacia y rivales en `pensar()`), `continente.gd` (mapa y sus texturas), `mapa_naciones.gd` (escena:
  dibujo, toques, guardado), `hud_naciones.gd`, `demo_naciones.gd` (animaciones), `sombreadores/naciones.gdshader`,
  `consejero.gd` (alertas de ataque y consejos: cada uno con su botón), `practica.gd` (práctica guiada de tropas en un mapa aparte),
  `herramientas/generar_arte_naciones.py` y `generar_sonidos_naciones.py`.
- `scripts/demostracion.gd`: animación de cada mutación y don; una función `_clave()` por cada uno.
- `scripts/hud.gd`: barras y ventanas. `controles.gd`: táctil. `interfaz.gd`: estilo. `menu.gd`, `linaje.gd`, `retrato.gd`.

## Reglas que no hay que romper
- Diseño original: inspirarse en el género, sin copiar nombres, criaturas, editor ni interfaz de otros juegos.
- `Datos.MUTACIONES[m]["etapa"]`: sin valor es del mar, `tierra` o `ambas`.
- Una mutación nueva: entrada en `Datos.MUTACIONES`, su efecto en `especie.gd`, su dibujo en `cuerpo.gd` y su animación en `demostracion.gd`.
- Una tradición nueva: `DatosTribu.TRADICIONES`, su efecto en `aldea.gd` (buscar `trad(`) y su animación en `demo_tribu.gd`.
- El estado de la tribu vive en `Especie.tribu`: lo que se agregue va en `Aldea.empacar()` y `_desempacar()`.
- Un invento, edificio o vehículo nuevo: `DatosNaciones`, su efecto en `naciones.gd` y su animación en `demo_naciones.gd`.
  El estado vive en `Especie.nacion`: lo nuevo se lee con respaldo en `Naciones.desempacar()`.
- Tropas: se mueven arrastrando la banderita (`MapaNaciones._input`), con la ventana Ejército o con los botones de la tarjeta. El
  número siempre es la fuerza, comparable con la defensa. Nada tuyo debe perderse sin un aviso antes y un botón para evitarlo.
- Un consejo nuevo: agregarlo en `Consejero.consejos()` en su orden de importancia, con un botón que lo resuelva.
- En las naciones todas siguen las mismas reglas; la dificultad está en `VENTAJA_RIVAL` y en lo bien que decide `pensar()`.
- Una costumbre nueva: `Datos.COSTUMBRES`, `Datos.PESOS` y un `Especie.anotar()` donde ocurra.
- Todo se dibuja en coordenadas enteras, sin suavizado, para que siga siendo pixel art.
- En la partida, nada de `Button`: solo atiende un dedo. Va en `controles.gd`. En ventanas sí se usa.
- Con `set_anchors_and_offsets_preset`, no `set_anchors_preset` (deja el tamaño en cero).
- René ya tiene partidas guardadas: lo nuevo en el guardado se lee con `d.get(clave, respaldo)`. No subir `Especie.VERSION`
  (borraría su especie) salvo que no haya otra forma.

## Probar antes de entregar
Ver los comandos en LEEME.md. Todo debe terminar en `Fallos: 0`. El bot debe completar la etapa en 5 a 10 minutos y, con `hasta=12`, morir varias veces.

En tierra el bot debe tardar de 8 a 25 minutos y morir de 0 a 5 veces.

En la tribu (siete clanes que crecen y se someten entre ellos) el bot con `estilo=canto` o `mixto` debe ganar de la mitad a
cuatro quintos de las partidas, perdiendo gente; con `guerra`, cerca de la mitad; con `descuidado`, siempre debe perder.

En la ciudad, `bot_naciones` con `tribu=mixta`: `habil` debe ganar de la mitad a dos tercios, `mixto` cerca de un quinto,
`diplomatico` parecido, `guerrero` (pura guerra, sin alianzas) rara vez y `quieto` nunca; deben verse victorias "alianza" y "mixta". Con 30 partidas o más: varía mucho.

## Estado
Mar, tierra, tribu y ciudad jugables. René probó mar y tierra: fluidas y con dificultad a su gusto; no cambiarlas sin que lo pida.
La tribu le gustó, pero la pidió más difícil (0.5). La ciudad (0.6) le gustó y se entiende, pero le costaba
mover y defender tropas: en la 0.6.1 se arrastran, hay alertas, práctica y consejos (le gustaron).
En la 0.6.2, por pedido suyo, la ciudad la gana quien tenga a todas las naciones, aliadas o conquistadas (`cuenta`, `requisito`, `confianza` en `naciones.gd`), y se quitó el Proyecto Estrella. Sigue el espacio. Pendiente: nombre definitivo, quitar el botón de saltar etapa, anuncios y compra para quitarlos.
