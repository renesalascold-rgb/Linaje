class_name DatosNaciones
extends RefCounted
## Números y textos de la etapa de las naciones. Todo se mide por mes de juego.

## La guía de tropas y zoom (dibujos en Guia).
const GUIA_TROPAS := [
	{"t": "Mover tus tropas", "x": "Toca tu banderita (la de borde claro) y luego la región a donde van. También puedes arrastrarla hasta allá.", "d": "tropas"},
	{"t": "Acercar y alejar", "x": "Con dos dedos: sepáralos para acercarte y júntalos para alejarte. También con los botones + y - de abajo.", "d": "zoom"},
]

const SEG_MES := 5.0                ## Segundos reales que dura un mes a velocidad normal
const N_REGIONES := 34
const REL_ALIANZA := 50.0           ## Relación mínima para aliarse
const REL_SUBE := 5.0              ## Con cada nación que ya tienes, las demás piden más confianza
const MESES_REGALO := 3.0          ## Entre un regalo y otro a la misma nación
const REL_ROMPE := 28.0             ## Por debajo de esto, la alianza se rompe
const VENTAJA_RIVAL := 0.92         ## Cuánto más producen los rivales (dificultad)
const VENTAJA_POR_ANO := 0.010

const BIENES := ["comida", "madera", "hierro", "cristal", "bienes"]
const PRECIO := {"comida": 2.6, "madera": 3.2, "hierro": 5.0, "cristal": 7.0, "bienes": 11.0}
const NOMBRE_BIEN := {"comida": "Comida", "madera": "Madera", "hierro": "Hierro", "cristal": "Cristal", "bienes": "Bienes"}

const TERRENOS := {
	"llanura": {"nombre": "Llanura", "comida": 1.5, "madera": 0.8, "hierro": 0.6, "cristal": 0.5, "defensa": 1.0},
	"bosque": {"nombre": "Bosque", "comida": 0.9, "madera": 1.7, "hierro": 0.7, "cristal": 0.6, "defensa": 1.15},
	"montana": {"nombre": "Montaña", "comida": 0.5, "madera": 0.7, "hierro": 1.8, "cristal": 1.0, "defensa": 1.35},
	"desierto": {"nombre": "Desierto", "comida": 0.45, "madera": 0.3, "hierro": 1.0, "cristal": 1.9, "defensa": 1.0},
}

## da: lo que produce al mes cada uno. gasta: lo que consume. mant: dinero de mantenimiento.
const EDIFICIOS := {
	"granja": {"nombre": "Granja", "dinero": 30, "madera": 10, "hierro": 0, "da": {"comida": 1.7}, "mant": 0.2, "meses": 2, "que": "Comida. Rinde más en llanura"},
	"aserradero": {"nombre": "Aserradero", "dinero": 30, "madera": 5, "hierro": 0, "da": {"madera": 1.35}, "mant": 0.3, "meses": 2, "que": "Madera. Rinde más en bosque"},
	"mina": {"nombre": "Mina", "dinero": 45, "madera": 14, "hierro": 0, "da": {"hierro": 1.15}, "mant": 0.4, "meses": 3, "que": "Hierro. Rinde más en montaña"},
	"pozo": {"nombre": "Pozo de cristal", "dinero": 60, "madera": 18, "hierro": 4, "da": {"cristal": 0.95}, "mant": 0.5, "meses": 3, "que": "Cristal. Rinde más en desierto"},
	"fabrica": {"nombre": "Fábrica", "dinero": 85, "madera": 18, "hierro": 12, "da": {"bienes": 1.5}, "gasta": {"hierro": 0.9, "madera": 0.6}, "mant": 0.7, "meses": 4, "que": "Hace bienes con hierro y madera"},
	"mercado": {"nombre": "Mercado", "dinero": 60, "madera": 15, "hierro": 0, "da": {}, "mant": 0.2, "meses": 3, "que": "Más impuestos, rutas e influencia"},
	"academia": {"nombre": "Academia", "dinero": 70, "madera": 15, "hierro": 5, "da": {}, "mant": 1.0, "meses": 4, "que": "Produce ciencia"},
	"cuartel": {"nombre": "Taller de guerra", "dinero": 70, "madera": 15, "hierro": 14, "da": {}, "mant": 0.6, "meses": 3, "que": "Aquí se construyen vehículos"},
	"muralla": {"nombre": "Muralla", "dinero": 50, "madera": 24, "hierro": 0, "da": {}, "mant": 0.2, "meses": 3, "que": "La región resiste mucho más"},
}

## Vehículos. gana: contra quién pega 1.8 veces más.
const VEHICULOS := {
	"rodador": {"nombre": "Rodador", "dinero": 30, "hierro": 6, "cristal": 0, "vida": 20.0, "dano": 6.0, "vel": 66.0, "mant": 0.6, "gana": "canon", "pide": "", "que": "Rápido y barato. Gana al cañón"},
	"blindado": {"nombre": "Blindado", "dinero": 60, "hierro": 14, "cristal": 0, "vida": 46.0, "dano": 9.0, "vel": 44.0, "mant": 1.1, "gana": "rodador", "pide": "acero", "que": "Aguanta mucho. Gana al rodador"},
	"canon": {"nombre": "Cañón", "dinero": 68, "hierro": 12, "cristal": 0, "vida": 18.0, "dano": 15.0, "vel": 38.0, "mant": 1.1, "gana": "blindado", "pide": "polvora", "que": "Pega durísimo. Gana al blindado"},
	"dirigible": {"nombre": "Dirigible", "dinero": 105, "hierro": 6, "cristal": 10, "vida": 34.0, "dano": 14.0, "vel": 60.0, "mant": 1.7, "gana": "blindado", "pide": "vuelo", "que": "Vuela sobre las murallas"},
}

## rama: economia, guerra o ciencia. Cada uno pide el anterior de su lista.
const INVENTOS := {
	"riego": {"nombre": "Riego", "rama": "economia", "costo": 24, "pide": [], "que": "Las granjas dan 35% más"},
	"engranes": {"nombre": "Engranes", "rama": "economia", "costo": 42, "pide": ["riego"], "que": "Aserraderos, minas y pozos dan 30% más"},
	"banca": {"nombre": "Banca", "rama": "economia", "costo": 70, "pide": ["engranes"], "que": "Más impuestos; invertir cuesta 25% menos"},
	"vapor": {"nombre": "Vapor", "rama": "economia", "costo": 110, "pide": ["banca"], "que": "Las fábricas dan 50% más"},
	"riel": {"nombre": "Ferrocarril", "rama": "economia", "costo": 165, "pide": ["vapor"], "que": "Las rutas dan 60% más y tropas más rápidas"},
	"acero": {"nombre": "Acero", "rama": "guerra", "costo": 38, "pide": [], "que": "Permite construir blindados"},
	"polvora": {"nombre": "Pólvora", "rama": "guerra", "costo": 60, "pide": ["acero"], "que": "Permite construir cañones"},
	"fuertes": {"nombre": "Fuertes", "rama": "guerra", "costo": 85, "pide": ["polvora"], "que": "Murallas y milicias 50% más fuertes"},
	"vuelo": {"nombre": "Vuelo", "rama": "guerra", "costo": 130, "pide": ["fuertes"], "que": "Permite construir dirigibles"},
	"radio": {"nombre": "Radio", "rama": "guerra", "costo": 180, "pide": ["vuelo"], "que": "Tus vehículos pegan 25% más"},
	"imprenta": {"nombre": "Imprenta", "rama": "ciencia", "costo": 30, "pide": [], "que": "Las academias dan 35% más"},
	"medicina": {"nombre": "Medicina", "rama": "ciencia", "costo": 55, "pide": ["imprenta"], "que": "La gente crece más rápido y caben más"},
	"optica": {"nombre": "Óptica", "rama": "ciencia", "costo": 95, "pide": ["medicina"], "que": "Las academias dan 35% más"},
	"luz": {"nombre": "Electricidad", "rama": "ciencia", "costo": 150, "pide": ["optica"], "que": "Todo produce 18% más"},
	"cohetes": {"nombre": "Satélites", "rama": "ciencia", "costo": 240, "pide": ["luz"], "que": "Todos te admiran: tu relación con cada nación sube sola"},
}

const IMPUESTOS := [
	{"nombre": "Bajos", "tasa": 0.34, "animo": 9.0},
	{"nombre": "Justos", "tasa": 0.54, "animo": 0.0},
	{"nombre": "Altos", "tasa": 0.78, "animo": -15.0},
]

## `ser`: de Datos.FAUNA_TIERRA. clan: cuál de la tribu son, para recordar cómo los trataste.
const RIVALES := [
	{"nombre": "Imperio Colmillo", "corto": "Colmillo", "pide": "fuerza", "porque": "Respeta la fuerza: iguala su ejército", "ser": [3, 3], "clan": 3, "color": Color("a98bff"), "guerra": 1.0, "dinero": 0.35, "ciencia": 0.4, "lema": "El continente cabe en un puño."},
	{"nombre": "República Zancón", "corto": "Zancón", "pide": "ciencia", "porque": "Admira el saber: ten tantos inventos como ella", "ser": [0, 2], "clan": 1, "color": Color("ff9ec4"), "guerra": 0.25, "dinero": 0.6, "ciencia": 1.0, "lema": "Primero se entiende, luego se construye."},
	{"nombre": "Casa Duna", "corto": "Duna", "pide": "dinero", "porque": "Sigue al dinero: iguala su economía", "ser": [2, 1], "clan": 6, "color": Color("ffd45e"), "guerra": 0.35, "dinero": 1.0, "ciencia": 0.5, "lema": "Todo tiene un precio."},
	{"nombre": "Horda Púa", "corto": "Púa", "pide": "fuerza2", "porque": "Solo sigue a quien le gana: supera su ejército por mucho", "ser": [2, 3], "clan": 2, "color": Color("ff7a6b"), "guerra": 0.9, "dinero": 0.4, "ciencia": 0.3, "lema": "Quien pega primero come caliente."},
	{"nombre": "Liga Trompa", "corto": "Trompa", "pide": "regiones", "porque": "Busca un aliado grande: iguala sus regiones", "ser": [1, 1], "clan": 4, "color": Color("6fb8ff"), "guerra": 0.45, "dinero": 0.7, "ciencia": 0.6, "lema": "Muchos pasos juntos hacen temblar."},
]

const SILABAS := [["Al", "Bor", "Cal", "Den", "Er", "Fal", "Gor", "Hul", "Is", "Jar", "Kel", "Lum", "Mar", "Nor", "Or", "Pal", "Quin", "Ros", "Sal", "Tor", "Ul", "Val", "Xal", "Yor", "Zen"],
	["a", "e", "i", "o", "u", "an", "en", "ar", "il", "or"], ["bra", "dal", "dor", "fira", "gar", "lia", "mar", "nia", "pola", "ria", "sca", "tania", "tera", "via", "zul"]]

## Sucesos: cada uno con dos salidas. Los efectos se aplican en naciones.gd (_efecto).
const SUCESOS := [
	{"clave": "sequia", "texto": "Una sequía seca los campos. La comida sube de precio en todo el mundo.", "a": ["Repartir comida (-20)", {"comida": -20, "animo": 8}], "b": ["Que aguanten", {"animo": -12}], "mundo": {"comida": 1.7}},
	{"clave": "huelga", "texto": "Los trabajadores piden mejores condiciones.", "a": ["Escucharlos (-40)", {"dinero": -40, "animo": 12}], "b": ["Mandarlos a trabajar", {"animo": -14}], "mundo": {}},
	{"clave": "veta", "texto": "Encontraron una veta enorme. El hierro se abarata.", "a": ["Guardar todo", {"hierro": 25}], "b": ["Venderla ya", {"dinero": 70}], "mundo": {"hierro": 0.6}},
	{"clave": "inventora", "texto": "Una joven inventora pide apoyo para su taller.", "a": ["Apoyarla (-50)", {"dinero": -50, "ciencia": 30}], "b": ["Otro día será", {}], "mundo": {}},
	{"clave": "feria", "texto": "Quieren hacer una gran feria en la capital.", "a": ["Que sea enorme (-45)", {"dinero": -45, "animo": 14, "fama": 8}], "b": ["Algo sencillo", {"animo": 3}], "mundo": {"bienes": 1.25}},
	{"clave": "refugiados", "texto": "Llega gente que huye de una guerra lejana.", "a": ["Recibirla (-15 comida)", {"comida": -15, "gente": 3, "fama": 5}], "b": ["Cerrar la frontera", {"fama": -8}], "mundo": {}},
	{"clave": "cristal", "texto": "Una tormenta cerró los pozos del desierto. El cristal escasea.", "a": ["Comprar reservas (-60)", {"dinero": -60, "cristal": 14}], "b": ["Esperar", {}], "mundo": {"cristal": 1.8}},
	{"clave": "espias", "texto": "Tus guardias atraparon a un espía extranjero.", "a": ["Devolverlo", {"fama": 6}], "b": ["Sacarle los planos", {"ciencia": 22, "fama": -10}], "mundo": {}},
]

const MISIONES := [
	["granja", "Toca tu capital (la corona) y construye una granja"],
	["ciencia", "Abre Ciencia y elige qué inventar"],
	["mercado", "Construye un mercado para ganar más dinero"],
	["invertir", "Toca una región libre vecina e invierte en ella"],
	["region", "Consigue tu tercera región"],
	["tratado", "Firma un tratado comercial en Naciones"],
	["ejercito", "Ten 3 vehículos para defenderte"],
	["seis", "Llega a 6 regiones"],
	["alianza", "Consigue tu primera alianza en Naciones"],
	["ganar", "Ten a todas las naciones: aliadas o conquistadas"],
]
