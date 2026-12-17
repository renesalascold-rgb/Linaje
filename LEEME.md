# Linaje (nombre provisional)

Juego de evolución en pixel art para Android, en un mar que brilla. Prototipo, etapa 1: el mar. Hecho en Godot 4.8.

Empiezas como un ser diminuto. Comes, creces y, en cada generación, **tu forma de vivir decide qué mutaciones
aparecen**: si cazas salen mandíbulas, si te muerden salen espinas, si exploras salen ojos. La etapa se completa con
las 4 fuentes encontradas y la generación 8.

## Sacar el APK
Al subir el proyecto a la rama `main` de GitHub, se compila solo: Actions > la corrida > Artifacts > Linaje.

## Abrirlo en la computadora
1. Descarga Godot 4.8 (versión estándar, no .NET) de https://godotengine.org
2. Importar > elige `project.godot` > Importar y editar. F5 para jugar.
3. WASD o flechas para nadar, Espacio impulso, E don, Q evolucionar, Esc pausa. El ratón funciona como un dedo.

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
| Qué costumbre pesa más | `PESOS` |

Los seres se dibujan con código a partir de sus genes (`scripts/cuerpo.gd`): para crear uno, agrega una línea en `FAUNA`.
Sonidos: `sonido/`, con el mismo nombre de archivo. Corales e ícono: `arte/`.

## Pruebas
    godot --headless res://pruebas/prueba.tscn
    godot --headless --fixed-fps 30 res://pruebas/bot.tscn -- partidas=3 minutos=35
    xvfb-run -a godot --rendering-driver opengl3 res://pruebas/fotos.tscn -- fotos=/tmp

La primera revisa las reglas, la segunda juega sola para medir la dificultad y la tercera toma retratos.
Las tres borran la especie guardada en esa computadora.

## Antes de publicar
- El identificador `com.rene.linaje` ya no se puede cambiar una vez publicado.
- `herramientas/prueba.keystore` es solo para probar. Google Play necesita tu propia llave y formato AAB.

Fuente Tiny5: licencia SIL OFL (`fuentes/Tiny5-LICENCIA.txt`).
