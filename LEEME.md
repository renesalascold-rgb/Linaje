# Linaje (nombre provisional)

Juego de evolución en pixel art para Android. Prototipo con cinco etapas: el mar, la tierra, la tribu, la ciudad y el espacio. Hecho en Godot 4.8.

Comes, creces y, en cada generación, **tu forma de vivir decide qué mutaciones aparecen**: si cazas salen mandíbulas,
si te muerden salen espinas, si cantas sale una cresta.

- **El mar:** se completa con las 4 fuentes y la generación 8. Entonces se puede salir a la tierra (al evolucionar,
  en la pausa o en la portada).
- **La tierra:** correr, saltar, morder y cantar. Fuera del agua te secas. Cantarle a otro ser cuando brilla lo une a tu
  manada. Se completa al despertar los 4 árboles madre y llegar a 7 generaciones en tierra.
- **La tribu:** gestión vista desde arriba. Se reparten oficios, se juntan comida, madera y piedra, se construye y se
  pasan las noches alrededor del fuego. Se completa al reunir a 6 de los 7 clanes, con regalos y canto o por la fuerza.
- **La ciudad:** un continente con 34 regiones y seis naciones. Cada región produce según su terreno y sus edificios; hay un
  mercado mundial con precios que cambian, 15 inventos, vehículos, tratados y guerras. Gana quien tenga a todas las demás
  naciones, aliadas o conquistadas. Cada una pide algo distinto para aliarse, y los rivales pueden ganar antes.
  Las tropas se arrastran en el mapa; hay alertas para defender, consejos y una práctica guiada.
- **El espacio:** pilotas tu nave viva (palanca, disparo, impulso y tu don) dentro de cada sistema y saltas entre estrellas
  desde el mapa, que es distinto en cada viaje. Comercias con cinco pueblos, cuidas mundos hasta que tu especie pueda vivir
  ahí, fundas colonias y peleas con las polillas que se comen la luz de las estrellas. Seis rastros llevan al Jardín: ahí
  siembras y empieza una especie nueva en el mar, con un regalo tuyo. Pierdes si se apagan todos tus mundos.
  Guías cortas explican cada cosa la primera vez (y desde la pausa). Arriba, la tira de recursos se toca para ver de dónde
  sale cada uno. Cada mundo tiene una ficha: qué da, qué esconde y su rasgo (luna, vetas, suelo fértil, auroras o fósiles).
  Minijuegos opcionales: Excavar y Atrapar gas sacan bienes; A tiempo impulsa una colonia o cuida un mundo sin gastar;
  Regatear mejora 6% los precios de un mercado por cada acierto, durante unos ciclos.

En la portada hay un botón para **saltar de etapa**, solo para probar: hay que quitarlo antes de publicar
(`scripts/menu.gd`, junto a `_saltar`).

## Sacar el APK
Al subir el proyecto a la rama `main` de GitHub, se compila solo: Actions > la corrida > Artifacts > Linaje.

## Abrirlo en la computadora
1. Descarga Godot 4.8 (versión estándar, no .NET) de https://godotengine.org
2. Importar > elige `project.godot` > Importar y editar. F5 para jugar.
3. Mar: WASD o flechas para nadar, Espacio impulso. Tierra: A y D caminan, Espacio salta, J muerde, L canta, S baja de
   una repisa. Tribu y ciudad: todo con el ratón (en la ciudad, la rueda o los botones + y - acercan; en el celular, dos dedos). Espacio: WASD vuela, Espacio dispara, Mayús impulso, M mapa, Q bajar. En mar y tierra: E don, Q evolucionar, Esc pausa. El ratón funciona como un dedo.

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
| Todo lo de la tribu: edificios, clanes, tradiciones, noches, misiones | `scripts/datos_tribu.gd` |
| Todo lo de la ciudad: precios, edificios, vehículos, inventos, rivales, dificultad | `scripts/datos_naciones.gd` |
| Todo lo del espacio: guías, recursos, rasgos de los mundos, minijuegos | `scripts/datos_espacio.gd` |
| Los dibujos de la aldea | `arte/aldea/*.png` (los de la ciudad, `arte/naciones/`) |
| Qué costumbre pesa más | `PESOS` |

Los seres se dibujan con código a partir de sus genes (`scripts/cuerpo.gd`): para crear uno, agrega una línea en `FAUNA`.
Sonidos: `sonido/`, con el mismo nombre de archivo. Corales e ícono: `arte/`.

## Pruebas
    godot --headless res://pruebas/prueba.tscn
    godot --headless --fixed-fps 30 res://pruebas/bot.tscn -- partidas=3 minutos=35
    godot --headless --fixed-fps 30 res://pruebas/bot_tierra.tscn -- partidas=3 minutos=30 estilo=mixto
    godot --headless res://pruebas/bot_aldea.tscn -- partidas=3 dias=25 estilo=canto        # o guerra, o mixto
    godot --headless res://pruebas/bot_naciones.tscn -- partidas=30 tribu=mixta estilo=habil   # diplomatico, guerrero, mixto, quieto
    godot --headless res://pruebas/bot_espacio.tscn -- partidas=12 estilo=habil ver=1          # torpe, quieto
    xvfb-run -a godot --rendering-driver opengl3 res://pruebas/fotos.tscn -- fotos=/tmp        # también fotos_tierra, fotos_aldea, fotos_naciones, fotos_tropas y fotos_espacio
    xvfb-run -a godot --rendering-driver opengl3 --resolution 400x240 res://pruebas/demos.tscn -- fotos=/tmp tierra=1

La primera revisa las reglas, las de bot juegan solas para medir la dificultad y las demás toman retratos.
Todas borran la especie guardada en esa computadora.

## Antes de publicar
- El identificador `com.rene.linaje` ya no se puede cambiar una vez publicado.
- `herramientas/prueba.keystore` es solo para probar. Google Play necesita tu propia llave y formato AAB.

Fuente Tiny5: licencia SIL OFL (`fuentes/Tiny5-LICENCIA.txt`).
