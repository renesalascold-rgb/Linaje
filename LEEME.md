# Linaje (nombre provisional)

Juego de evolución en pixel art para Android. Prototipo con dos etapas: el mar y la tierra. Hecho en Godot 4.8.

Comes, creces y, en cada generación, **tu forma de vivir decide qué mutaciones aparecen**: si cazas salen mandíbulas,
si te muerden salen espinas, si cantas sale una cresta.

- **El mar:** se completa con las 4 fuentes y la generación 8. Entonces se puede salir a la tierra (al evolucionar,
  en la pausa o en la portada).
- **La tierra:** correr, saltar, morder y cantar. Fuera del agua te secas. Cantarle a otro ser cuando brilla lo une a tu
  manada. Se completa al despertar los 4 árboles madre y llegar a 7 generaciones en tierra.

## Sacar el APK
Al subir el proyecto a la rama `main` de GitHub, se compila solo: Actions > la corrida > Artifacts > Linaje.

## Abrirlo en la computadora
1. Descarga Godot 4.8 (versión estándar, no .NET) de https://godotengine.org
2. Importar > elige `project.godot` > Importar y editar. F5 para jugar.
3. Mar: WASD o flechas para nadar, Espacio impulso. Tierra: A y D caminan, Espacio salta, J muerde, L canta, S baja de
   una repisa. En las dos: E don, Q evolucionar, Esc pausa. El ratón funciona como un dedo.

## Cambiar cosas sin programar
Casi todo está en `scripts/datos.gd`:

| Quiero cambiar | Dónde |
| --- | --- |
| Qué tan rápido se crece | `META_INICIAL`, `META_FACTOR` |
| Vida, velocidad, impulso | sección Jugador |
| Seres: tamaño, color, velocidad, qué tan comunes | `FAUNA` |
| Textos y origen de las mutaciones | `MUTACIONES` |
| Colores y nombres de las zonas | `ZONAS` |
| Qué tan difícil es: hambre, daño, alfas | sección Dificultad |
| Todo lo de la tierra: humedad, salto, daño, zonas, fauna | desde el letrero `TIERRA` |
| Qué costumbre pesa más | `PESOS` |

Los seres se dibujan con código a partir de sus genes (`scripts/cuerpo.gd`): para crear uno, agrega una línea en `FAUNA`.
Sonidos: `sonido/`, con el mismo nombre de archivo. Corales e ícono: `arte/`.

## Pruebas
    godot --headless res://pruebas/prueba.tscn
    godot --headless --fixed-fps 30 res://pruebas/bot.tscn -- partidas=3 minutos=35
    godot --headless --fixed-fps 30 res://pruebas/bot_tierra.tscn -- partidas=3 minutos=30 estilo=mixto
    xvfb-run -a godot --rendering-driver opengl3 res://pruebas/fotos.tscn -- fotos=/tmp        # también fotos_tierra
    xvfb-run -a godot --rendering-driver opengl3 --resolution 400x240 res://pruebas/demos.tscn -- fotos=/tmp tierra=1

La primera revisa las reglas, las de bot juegan solas para medir la dificultad y las demás toman retratos.
Todas borran la especie guardada en esa computadora.

## Antes de publicar
- El identificador `com.rene.linaje` ya no se puede cambiar una vez publicado.
- `herramientas/prueba.keystore` es solo para probar. Google Play necesita tu propia llave y formato AAB.

Fuente Tiny5: licencia SIL OFL (`fuentes/Tiny5-LICENCIA.txt`).
