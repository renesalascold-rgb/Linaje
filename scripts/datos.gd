class_name Datos
extends RefCounted
## Números y textos del juego. Aquí se ajusta casi todo sin tocar la lógica.

# --- Costumbres: lo que haces en cada generación decide qué mutaciones aparecen ---
const COSTUMBRES := {
	"caza": {"frase": "cazaste %d presas", "tono": 0.985, "genero": "Vorax"},
	"pasto": {"frase": "comiste %d brotes", "tono": 0.36, "genero": "Algivor"},
	"huida": {"frase": "escapaste %d veces", "tono": 0.72, "genero": "Velox"},
	"golpe": {"frase": "te mordieron %d veces", "tono": 0.10, "genero": "Durax"},
	"viaje": {"frase": "exploraste %d rincones", "tono": 0.52, "genero": "Abyssor"},
	"nado": {"frase": "te impulsaste %d veces", "tono": 0.60, "genero": "Natator"},
	"salto": {"frase": "saltaste %d veces", "tono": 0.15, "genero": "Saltator"},
	"canto": {"frase": "cantaste %d veces", "tono": 0.86, "genero": "Cantor"},
}
## Cuánto pesa cada acción al decidir (una presa vale más que un brote).
const PESOS := {"caza": 1.0, "pasto": 0.12, "huida": 2.5, "golpe": 2.0, "viaje": 0.55, "nado": 0.14, "salto": 0.07, "canto": 0.5}

# --- Mutaciones (hasta 3 niveles cada una) ---
const MUTACIONES := {
	"mandibula": {"etapa": "ambas", "nombre": "Mandíbulas", "efecto": "Muerdes presas más grandes", "de": ["caza"], "epiteto": "dentata"},
	"tentaculos": {"nombre": "Tentáculos", "efecto": "Atrapas comida de más lejos", "de": ["caza", "pasto"], "epiteto": "tentaculata"},
	"filtros": {"nombre": "Branquias pluma", "efecto": "Los brotes alimentan 40% más", "de": ["pasto"], "epiteto": "plumosa"},
	"simbiontes": {"etapa": "ambas", "nombre": "Simbiontes", "efecto": "Recuperas luz poco a poco", "de": ["pasto"], "epiteto": "symbiotica"},
	"aletas": {"nombre": "Aletas", "efecto": "Nadas 12% más rápido", "de": ["nado", "viaje"], "epiteto": "pinnata"},
	"cola": {"nombre": "Cola larga", "efecto": "El impulso dura más", "de": ["nado", "huida"], "epiteto": "caudata"},
	"sombra": {"nombre": "Piel de sombra", "efecto": "Te detectan de más cerca", "de": ["huida"], "epiteto": "umbrosa"},
	"espinas": {"etapa": "ambas", "nombre": "Espinas", "efecto": "Hieres a quien te muerde", "de": ["golpe"], "epiteto": "spinosa"},
	"coraza": {"etapa": "ambas", "nombre": "Coraza", "efecto": "Recibes 22% menos daño", "de": ["golpe"], "epiteto": "loricata"},
	"corazon": {"etapa": "ambas", "nombre": "Corazón doble", "efecto": "+30 de luz máxima", "de": ["golpe", "caza"], "epiteto": "cordata"},
	"ojos": {"nombre": "Más ojos", "efecto": "Ves más lejos en lo oscuro", "de": ["viaje"], "epiteto": "ocularis"},
	"linterna": {"nombre": "Señuelo", "efecto": "Las presas chicas se acercan", "de": ["viaje", "caza"], "epiteto": "lucifera"},
	# Solo en tierra
	"patas": {"etapa": "tierra", "nombre": "Patas fuertes", "efecto": "Corres 11% más rápido", "de": ["viaje", "huida"], "epiteto": "cursoria"},
	"muelle": {"etapa": "tierra", "nombre": "Patas de resorte", "efecto": "Saltas más alto", "de": ["salto"], "epiteto": "saltans"},
	"planeo": {"etapa": "tierra", "nombre": "Membranas", "efecto": "Mantén el salto para planear", "de": ["salto", "viaje"], "epiteto": "volans"},
	"garras": {"etapa": "tierra", "nombre": "Garras", "efecto": "Tu mordida hiere más", "de": ["caza"], "epiteto": "unguiculata"},
	"lengua": {"etapa": "tierra", "nombre": "Lengua larga", "efecto": "Alcanzas comida y presas de lejos", "de": ["caza", "pasto"], "epiteto": "linguata"},
	"cuernos": {"etapa": "tierra", "nombre": "Cuernos", "efecto": "Tu mordida empuja y aturde", "de": ["golpe", "caza"], "epiteto": "cornuta"},
	"escamas": {"etapa": "tierra", "nombre": "Piel de escamas", "efecto": "Te secas 22% más lento", "de": ["viaje", "golpe"], "epiteto": "squamata"},
	"joroba": {"etapa": "tierra", "nombre": "Joroba", "efecto": "Guardas más humedad", "de": ["pasto", "viaje"], "epiteto": "gibbosa"},
	"cresta": {"etapa": "tierra", "nombre": "Cresta sonora", "efecto": "Tu canto convence más rápido", "de": ["canto"], "epiteto": "cristata"},
	"lazo": {"etapa": "tierra", "nombre": "Lazo de manada", "efecto": "Cabe un aliado más y todos pegan más", "de": ["canto", "huida"], "epiteto": "socialis"},
}
const NIVEL_MAX := 3

# --- Dones: los dan las fuentes. Solo se puede tener uno ---
const DONES := {
	"destello": {"nombre": "Destello", "efecto": "Aturde a todos a tu alrededor", "espera": 9.0, "color": Color("fff3b0")},
	"esporas": {"nombre": "Nube de esporas", "efecto": "Te esconde unos segundos", "espera": 11.0, "color": Color("9dff9a")},
	"remolino": {"nombre": "Remolino", "efecto": "Arrastra presas a tu boca", "espera": 10.0, "color": Color("ff9ee8")},
	"descarga": {"nombre": "Descarga", "efecto": "Daña a todos los que estén cerca", "espera": 10.0, "color": Color("9fe8ff")},
}

# --- Zonas, de arriba hacia abajo ---
const ZONAS := [
	{
		"nombre": "Bajío de la Luna", "don": "destello", "sesgo": -0.20, "escala": Vector2(1.0, 1.0),
		"agua_a": Color("1d6f8f"), "agua_b": Color("123a63"), "roca": Color("14233f"), "borde": Color("3f7f93"),
		"brillo": Color("7df3e1"), "comida": Color("d8ff8a"), "luz": 1.0,
	},
	{
		"nombre": "Bosque Sumergido", "don": "esporas", "sesgo": -0.13, "escala": Vector2(1.7, 0.6),
		"agua_a": Color("10425a"), "agua_b": Color("0c2b41"), "roca": Color("0c1d26"), "borde": Color("2e6b4f"),
		"brillo": Color("6dff9c"), "comida": Color("b7ff5e"), "luz": 0.72,
	},
	{
		"nombre": "Jardín de Coral", "don": "remolino", "sesgo": -0.11, "escala": Vector2(1.1, 1.1),
		"agua_a": Color("2a1c52"), "agua_b": Color("1b1240"), "roca": Color("1a0f2c"), "borde": Color("8a3a78"),
		"brillo": Color("ff8fd8"), "comida": Color("ffd166"), "luz": 0.5,
	},
	{
		"nombre": "La Fosa", "don": "descarga", "sesgo": -0.10, "escala": Vector2(0.7, 1.5),
		"agua_a": Color("0d0b1f"), "agua_b": Color("060510"), "roca": Color("0a0810"), "borde": Color("6b2b22"),
		"brillo": Color("ff7a3d"), "comida": Color("7df0ff"), "luz": 0.22,
	},
]

# --- Fauna. modo: pastor (huye), cardumen (en grupo), cazador (persigue), medusa (flota y pica) ---
# radio: [mínimo, máximo] en pixeles. peso: qué tan común es.
const FAUNA := [
	[
		{"nombre": "pulga", "modo": "cardumen", "radio": [1.6, 2.4], "peso": 5, "vel": 34, "grupo": 6, "genes": {"seg": 3, "perfil": 1, "tono": 0.47, "tono2": 0.14}},
		{"nombre": "chispa", "modo": "cardumen", "radio": [2.4, 3.2], "peso": 4, "vel": 42, "grupo": 5, "genes": {"seg": 5, "perfil": 0, "tono": 0.13, "tono2": 0.16}},
		{"nombre": "rumiante", "modo": "pastor", "radio": [3.4, 5.2], "peso": 4, "vel": 26, "genes": {"seg": 5, "perfil": 3, "tono": 0.40, "tono2": 0.28, "filtros": 1}},
		{"nombre": "campana", "modo": "medusa", "radio": [4.0, 6.5], "peso": 2, "vel": 12, "genes": {"tono": 0.80, "tono2": 0.88}},
		{"nombre": "mordelón", "modo": "cazador", "radio": [5.6, 8.0], "peso": 4, "vel": 54, "genes": {"seg": 7, "perfil": 0, "tono": 0.02, "tono2": 0.06, "mandibula": 1, "aletas": 1}},
	],
	[
		{"nombre": "hojita", "modo": "cardumen", "radio": [2.6, 3.6], "peso": 5, "vel": 44, "grupo": 7, "genes": {"seg": 5, "perfil": 0, "tono": 0.30, "tono2": 0.22, "aletas": 1}},
		{"nombre": "pastador", "modo": "pastor", "radio": [4.6, 7.4], "peso": 4, "vel": 30, "genes": {"seg": 6, "perfil": 3, "tono": 0.24, "tono2": 0.16, "coraza": 2}},
		{"nombre": "cinta", "modo": "pastor", "radio": [3.6, 5.2], "peso": 3, "vel": 46, "genes": {"seg": 13, "perfil": 2, "tono": 0.50, "tono2": 0.42}},
		{"nombre": "farolilla", "modo": "medusa", "radio": [5.0, 8.5], "peso": 2, "vel": 13, "genes": {"tono": 0.36, "tono2": 0.25}},
		{"nombre": "acechador", "modo": "cazador", "radio": [7.5, 10.5], "peso": 5, "vel": 63, "genes": {"seg": 11, "perfil": 2, "tono": 0.07, "tono2": 0.12, "mandibula": 2, "espinas": 1}},
	],
	[
		{"nombre": "pétalo", "modo": "cardumen", "radio": [3.4, 4.8], "peso": 5, "vel": 50, "grupo": 7, "genes": {"seg": 5, "perfil": 0, "tono": 0.92, "tono2": 0.12, "aletas": 2}},
		{"nombre": "tortugón", "modo": "pastor", "radio": [7.0, 10.0], "peso": 3, "vel": 30, "genes": {"seg": 5, "perfil": 3, "tono": 0.55, "tono2": 0.48, "coraza": 3, "aletas": 2}},
		{"nombre": "listón", "modo": "pastor", "radio": [5.0, 7.0], "peso": 3, "vel": 54, "genes": {"seg": 15, "perfil": 2, "tono": 0.14, "tono2": 0.95, "filtros": 2}},
		{"nombre": "velo", "modo": "medusa", "radio": [8.0, 13.0], "peso": 2, "vel": 14, "genes": {"tono": 0.95, "tono2": 0.08}},
		{"nombre": "erizo cazador", "modo": "cazador", "radio": [10.0, 13.5], "peso": 5, "vel": 71, "genes": {"seg": 8, "perfil": 0, "tono": 0.83, "tono2": 0.02, "mandibula": 2, "espinas": 3, "aletas": 2}},
	],
	[
		{"nombre": "brasa", "modo": "cardumen", "radio": [4.4, 6.0], "peso": 5, "vel": 54, "grupo": 6, "genes": {"seg": 4, "perfil": 1, "tono": 0.05, "tono2": 0.11}},
		{"nombre": "ciego", "modo": "pastor", "radio": [7.5, 11.0], "peso": 4, "vel": 40, "genes": {"seg": 8, "perfil": 1, "tono": 0.62, "tono2": 0.50, "filtros": 2, "sin_ojos": 1}},
		{"nombre": "lámpara", "modo": "cazador", "radio": [11.0, 15.0], "peso": 4, "vel": 70, "genes": {"seg": 6, "perfil": 1, "tono": 0.68, "tono2": 0.50, "mandibula": 3, "linterna": 2}},
		{"nombre": "corona", "modo": "medusa", "radio": [11.0, 17.0], "peso": 2, "vel": 13, "genes": {"tono": 0.02, "tono2": 0.09}},
		{"nombre": "serpiente", "modo": "cazador", "radio": [13.0, 17.0], "peso": 4, "vel": 80, "genes": {"seg": 18, "perfil": 2, "tono": 0.98, "tono2": 0.10, "mandibula": 3, "espinas": 2, "ojos": 2}},
	],
]
## Gigante único de la Fosa. No cabe en ningún lado, así que atraviesa la roca.
const ANTIGUO := {"nombre": "el Antiguo", "modo": "cazador", "radio": [27.0, 27.0], "peso": 0, "vel": 44, "genes": {"seg": 20, "perfil": 2, "tono": 0.58, "tono2": 0.46, "mandibula": 3, "espinas": 3, "ojos": 3, "tentaculos": 3}}

# --- Jugador ---
const RADIO_INICIAL := 4.0
const RADIO_POR_GENERACION := 1.15
const RADIO_MAX := 16.5
const VIDA_BASE := 100.0
const VELOCIDAD_BASE := 62.0
const IMPULSO := 2.1            ## Cuántas veces más rápido al impulsarse
const ALIENTO_BASE := 1.3       ## Segundos de impulso
const META_INICIAL := 24.0      ## Comida para la primera evolución
const META_FACTOR := 1.46       ## Cuánto crece esa meta por generación

# --- Dificultad ---
const HAMBRE := 0.5             ## Luz que se pierde por segundo
const HAMBRE_POR_GENERACION := 0.06
const DANO_BASE := 15.0         ## Daño de una mordida...
const DANO_POR_RADIO := 1.6     ## ...más esto por cada pixel de radio del cazador
const ALFA_DESDE := 4           ## Generación en la que aparecen los alfas
const ALFA_PROB := 0.16         ## Probabilidad de que un cazador sea alfa; sube con cada generación
const ALFA_PROB_POR_GENERACION := 0.04
const ALFA_PROB_MAX := 0.5
const ALFA_TAMANO := [1.12, 1.38] ## Cuántas veces más grande que tú
const GENERACION_FINAL := 8     ## Con las 4 fuentes y esta generación se completa la etapa


# ============================== TIERRA ==============================
const RADIO_TIERRA := 5.6
const RADIO_TIERRA_GEN := 0.65
const RADIO_TIERRA_MAX := 12.0
const PASO_TIERRA := 84.0       ## Velocidad al correr
const SALTO_TIERRA := 232.0     ## Impulso del salto (unos 50 pixeles de alto)
const GRAVEDAD := 540.0
const META_TIERRA := 44.0
const META_TIERRA_FACTOR := 1.44
const GENERACION_FINAL_TIERRA := 7
const SECADO := 0.0135          ## Humedad que se pierde por segundo (dura ~75 s)
const DANO_TIERRA := 1.4        ## Cuánto más duelen las mordidas en tierra
const CANTOS_ARBOL := [5.0, 7.0, 9.0, 11.0]  ## Cantos para despertar cada árbol; cada aliado suma medio
const CURA_COMIDA := 0.6         ## Luz que da cada punto de comida en tierra
const CURA_EVOLUCION := 0.4     ## Parte de la luz que devuelve evolucionar en tierra
const DANO_SECO := 4.5          ## Luz por segundo que se pierde estando seca
const DIA := 170.0              ## Segundos que dura un día completo

## ancho de cada tierra en pixeles: ver Terreno.ANCHO_ZONA
const ZONAS_TIERRA := [
	{
		"nombre": "Orilla de Marea", "seco": 0.7, "amplitud": 34.0, "escala": 1.0, "altura": 0.0, "escalon": 0.0, "charcas": 470.0, "repisas": 620.0,
		"cielo_a": Color("17285a"), "cielo_b": Color("d98a78"), "lejos": Color("2c4a78"), "suelo": Color("14233a"), "borde": Color("3d8a86"),
		"brillo": Color("7df3d6"), "comida": Color("ffd98a"), "arbol": Color("8ffff0"),
	},
	{
		"nombre": "Selva de Esporas", "seco": 0.5, "amplitud": 62.0, "escala": 1.5, "altura": 20.0, "escalon": 0.0, "charcas": 640.0, "repisas": 250.0,
		"cielo_a": Color("0f2440"), "cielo_b": Color("4f9f86"), "lejos": Color("1c4a4c"), "suelo": Color("0f2022"), "borde": Color("3c8a4a"),
		"brillo": Color("a6ff6a"), "comida": Color("ff9edb"), "arbol": Color("b8ff7a"),
	},
	{
		"nombre": "Dunas de Vidrio", "seco": 1.55, "amplitud": 58.0, "escala": 0.7, "altura": 10.0, "escalon": 0.0, "charcas": 900.0, "repisas": 560.0,
		"cielo_a": Color("38204f"), "cielo_b": Color("f2a866"), "lejos": Color("74406a"), "suelo": Color("331f36"), "borde": Color("c48a58"),
		"brillo": Color("ffe09a"), "comida": Color("8affd8"), "arbol": Color("ffc46b"),
	},
	{
		"nombre": "Cumbres del Eco", "seco": 1.0, "amplitud": 96.0, "escala": 1.3, "altura": 120.0, "escalon": 34.0, "charcas": 760.0, "repisas": 330.0,
		"cielo_a": Color("0b1030"), "cielo_b": Color("6484cf"), "lejos": Color("2b3a72"), "suelo": Color("161a33"), "borde": Color("7488c4"),
		"brillo": Color("c6e6ff"), "comida": Color("ff8f7a"), "arbol": Color("d3b8ff"),
	},
]

## modo: chico (huye a brincos), pastor (social: puede unirse a tu manada), volador, cazador, rapaz (cazador que vuela).
const FAUNA_TIERRA := [
	[
		{"nombre": "brinquitos", "modo": "chico", "radio": [2.3, 3.0], "peso": 4, "vel": 52, "grupo": 4, "genes": {"seg": 3, "perfil": 1, "tono": 0.12, "tono2": 0.16, "pares": 1}},
		{"nombre": "caparazón", "modo": "pastor", "radio": [4.8, 6.2], "peso": 4, "vel": 26, "grupo": 2, "genes": {"seg": 5, "perfil": 3, "tono": 0.44, "tono2": 0.14, "pares": 2, "coraza": 3}},
		{"nombre": "zancón", "modo": "pastor", "radio": [4.2, 5.2], "peso": 3, "vel": 44, "grupo": 2, "genes": {"seg": 5, "perfil": 0, "tono": 0.94, "tono2": 0.12, "pares": 1, "zanco": 3, "cresta": 1}},
		{"nombre": "chispero", "modo": "volador", "radio": [2.2, 2.8], "peso": 3, "vel": 34, "grupo": 3, "genes": {"seg": 4, "perfil": 1, "tono": 0.52, "tono2": 0.15, "alas": 1}},
		{"nombre": "acechador", "modo": "cazador", "radio": [6.2, 7.6], "peso": 3, "vel": 74, "genes": {"seg": 8, "perfil": 0, "tono": 0.02, "tono2": 0.07, "pares": 2, "mandibula": 1}},
	],
	[
		{"nombre": "hojarascas", "modo": "chico", "radio": [2.6, 3.6], "peso": 4, "vel": 56, "grupo": 4, "genes": {"seg": 4, "perfil": 3, "tono": 0.26, "tono2": 0.18, "pares": 2, "filtros": 1}},
		{"nombre": "trompudo", "modo": "pastor", "radio": [7.0, 8.6], "peso": 3, "vel": 30, "grupo": 2, "genes": {"seg": 6, "perfil": 3, "tono": 0.58, "tono2": 0.30, "pares": 2, "tentaculos": 2}},
		{"nombre": "ciempasos", "modo": "pastor", "radio": [4.4, 5.6], "peso": 3, "vel": 48, "grupo": 2, "genes": {"seg": 12, "perfil": 2, "tono": 0.80, "tono2": 0.40, "pares": 4}},
		{"nombre": "polilla", "modo": "volador", "radio": [2.6, 3.4], "peso": 3, "vel": 36, "grupo": 3, "genes": {"seg": 4, "perfil": 1, "tono": 0.32, "tono2": 0.90, "alas": 2}},
		{"nombre": "emplumado", "modo": "cazador", "radio": [7.6, 9.4], "peso": 4, "vel": 84, "genes": {"seg": 8, "perfil": 0, "tono": 0.06, "tono2": 0.30, "pares": 1, "zanco": 2, "mandibula": 2, "cresta": 3, "garras": 1}},
	],
	[
		{"nombre": "vidriecitos", "modo": "chico", "radio": [2.8, 3.8], "peso": 4, "vel": 64, "grupo": 4, "genes": {"seg": 4, "perfil": 1, "tono": 0.50, "tono2": 0.12, "pares": 2}},
		{"nombre": "caravanero", "modo": "pastor", "radio": [7.8, 9.8], "peso": 4, "vel": 34, "grupo": 3, "genes": {"seg": 6, "perfil": 0, "tono": 0.09, "tono2": 0.14, "pares": 2, "zanco": 2, "joroba": 3}},
		{"nombre": "lagartija", "modo": "pastor", "radio": [4.6, 6.0], "peso": 3, "vel": 66, "grupo": 2, "genes": {"seg": 11, "perfil": 0, "tono": 0.46, "tono2": 0.10, "pares": 2, "escamas": 2}},
		{"nombre": "púas", "modo": "cazador", "radio": [8.8, 10.8], "peso": 4, "vel": 84, "genes": {"seg": 9, "perfil": 2, "tono": 0.97, "tono2": 0.12, "pares": 3, "espinas": 3, "mandibula": 2}},
		{"nombre": "carroñero", "modo": "rapaz", "radio": [6.4, 7.8], "peso": 2, "vel": 78, "genes": {"seg": 6, "perfil": 0, "tono": 0.88, "tono2": 0.08, "pares": 1, "alas": 3, "mandibula": 2}},
	],
	[
		{"nombre": "copitos", "modo": "chico", "radio": [3.2, 4.4], "peso": 4, "vel": 68, "grupo": 4, "genes": {"seg": 3, "perfil": 3, "tono": 0.60, "tono2": 0.55, "pares": 1, "lazo": 2}},
		{"nombre": "lanudo", "modo": "pastor", "radio": [9.0, 11.5], "peso": 4, "vel": 34, "grupo": 2, "genes": {"seg": 6, "perfil": 3, "tono": 0.64, "tono2": 0.55, "pares": 2, "lazo": 3, "cuernos": 2}},
		{"nombre": "cabritel", "modo": "pastor", "radio": [5.2, 6.6], "peso": 3, "vel": 62, "grupo": 2, "genes": {"seg": 5, "perfil": 0, "tono": 0.12, "tono2": 0.55, "pares": 2, "zanco": 2, "cuernos": 3}},
		{"nombre": "colmillo", "modo": "cazador", "radio": [10.0, 12.5], "peso": 4, "vel": 92, "genes": {"seg": 9, "perfil": 0, "tono": 0.72, "tono2": 0.98, "pares": 2, "zanco": 1, "mandibula": 3, "cuernos": 2, "garras": 2, "lazo": 2}},
		{"nombre": "sombra alada", "modo": "rapaz", "radio": [8.4, 10.4], "peso": 3, "vel": 88, "genes": {"seg": 10, "perfil": 0, "tono": 0.78, "tono2": 0.05, "pares": 1, "alas": 3, "mandibula": 3, "espinas": 1}},
	],
]
