class_name DatosEspacio
extends RefCounted
## Números y textos de la etapa del espacio. El tiempo se mide en ciclos.

const SEG_CICLO := 12.0             ## Segundos de vuelo que dura un ciclo
const N_ESTRELLAS := 32
const MAPA := Vector2(560, 360)
const FORMAS := ["nube", "espiral", "anillo", "racimos", "brazo"]
const SEPARA := 44.0                ## Distancia mínima entre estrellas

# --- La Penumbra: polillas que se comen la luz de las estrellas ---
const PLAGA_CRECE := 0.14           ## Cuánto crece por ciclo en una estrella sin defensa
const PLAGA_COME := 0.40            ## Luz que pierde la estrella por ciclo y por punto de plaga
const PLAGA_MAX := 10.0
const PLAGA_BROTA := 14.0           ## Ciclos entre un brote nuevo y otro
const PLAGA_BROTA_MIN := 7.0
const PLAGA_GRACIA := 26.0          ## Antes de esto no salen de su nido
const PLAGA_CERCA := 30.0           ## Antes de estos ciclos extra no llegan a tu estrella

const BIENES := ["hielo", "metal", "esporas", "gas", "cristal"]
const PRECIO := {"hielo": 6.0, "metal": 10.0, "esporas": 14.0, "gas": 19.0, "cristal": 27.0}
const NOMBRE_BIEN := {"hielo": "Hielo", "metal": "Metal", "esporas": "Esporas", "gas": "Gas", "cristal": "Cristal"}

const ESTRELLAS := [
	{"nombre": "roja", "color": Color("ff8a6b"), "carga": 0.75},
	{"nombre": "naranja", "color": Color("ffb45e"), "carga": 0.9},
	{"nombre": "amarilla", "color": Color("ffe08a"), "carga": 1.0},
	{"nombre": "blanca", "color": Color("eafff8"), "carga": 1.2},
	{"nombre": "azul", "color": Color("9fd0ff"), "carga": 1.5},
]

## Cómo empieza cada mundo. Los gaseosos no se pueden habitar.
const PLANETAS := {
	"oceano": {"nombre": "Océano", "calor": 52, "agua": 92, "aire": 62, "bien": "esporas", "a": Color("2f7fb8"), "b": Color("1f4f8f"), "c": Color("7fd0d8")},
	"selva": {"nombre": "Selva", "calor": 64, "agua": 68, "aire": 74, "bien": "esporas", "a": Color("3f9a5a"), "b": Color("24604a"), "c": Color("9fd870")},
	"rocoso": {"nombre": "Rocoso", "calor": 44, "agua": 14, "aire": 24, "bien": "metal", "a": Color("9a8478"), "b": Color("62525a"), "c": Color("c8b098")},
	"desierto": {"nombre": "Desierto", "calor": 80, "agua": 8, "aire": 40, "bien": "cristal", "a": Color("d8a860"), "b": Color("a8704a"), "c": Color("f4d898")},
	"helado": {"nombre": "Helado", "calor": 8, "agua": 58, "aire": 26, "bien": "hielo", "a": Color("b8d8f0"), "b": Color("7898c8"), "c": Color("f4ffff")},
	"volcan": {"nombre": "Volcánico", "calor": 96, "agua": 10, "aire": 52, "bien": "metal", "a": Color("5a3a44"), "b": Color("34222e"), "c": Color("ff7a3d")},
	"gas": {"nombre": "Gaseoso", "calor": 30, "agua": 20, "aire": 96, "bien": "gas", "a": Color("d8a0c0"), "b": Color("a8689a"), "c": Color("f4d0d8")},
	"muerto": {"nombre": "Mundo muerto", "calor": 20, "agua": 4, "aire": 4, "bien": "", "a": Color("6a6e7a"), "b": Color("44485a"), "c": Color("8a8e9a")},
}

## Para cambiar un mundo: cada uso mueve 12 puntos y gasta esto.
const CUIDADOS := {
	"calor": {"nombre": "Calor", "mas": "Espejo", "menos": "Sombra", "bien": "metal", "n": 1, "lumen": 14, "icono": "sol"},
	"agua": {"nombre": "Agua", "mas": "Lluvia", "menos": "Secar", "bien": "hielo", "n": 2, "lumen": 10, "icono": "gota"},
	"aire": {"nombre": "Aire", "mas": "Musgo", "menos": "Filtrar", "bien": "gas", "n": 1, "lumen": 8, "icono": "aire"},
}
const PASO_CUIDADO := 12.0
const HAB_COLONIA := 40.0           ## Habitable mínimo para poner una colonia
const HAB_VIDA := 62.0              ## Para sembrar vida de tu linaje

const EDIFICIOS := {
	"domo": {"nombre": "Domos", "lumen": 60, "metal": 3, "que": "Cabe más gente y crece más rápido"},
	"extractor": {"nombre": "Extractor", "lumen": 55, "metal": 4, "que": "Saca el doble del bien de este mundo"},
	"puerto": {"nombre": "Puerto", "lumen": 80, "metal": 5, "que": "Repara y mejora tu nave, y vende solo lo que sobra"},
	"faro": {"nombre": "Faro", "lumen": 95, "metal": 4, "cristal": 2, "que": "Su luz protege a la estrella de las polillas"},
	"astillero": {"nombre": "Astillero", "lumen": 110, "metal": 8, "que": "Te da una nave escolta"},
}

## Partes de la nave viva. Cada nivel cuesta más.
const PARTES := {
	"casco": {"nombre": "Caparazón", "que": ["Aguanta más golpes"], "valor": [60, 90, 130, 180], "dato": "%d de vida"},
	"canon": {"nombre": "Aguijón", "que": ["Cada disparo hiere más"], "valor": [6, 9, 13, 18], "dato": "%d de daño"},
	"escudo": {"nombre": "Membrana", "que": ["Un escudo que se rehace solo"], "valor": [0, 25, 45, 70], "dato": "%d de escudo"},
	"motor": {"nombre": "Cola", "que": ["Vuelas más rápido"], "valor": [80, 94, 108, 122], "dato": "%d de velocidad"},
	"vela": {"nombre": "Vela", "que": ["Saltas a estrellas más lejanas y guardas más luz"], "valor": [92, 114, 138, 168], "dato": "alcance %d"},
	"bodega": {"nombre": "Buche", "que": ["Llevas más carga"], "valor": [10, 18, 28, 40], "dato": "%d de carga"},
	"antena": {"nombre": "Antenas", "que": ["Ves polillas, precios y mundos desde más lejos"], "valor": [95, 150, 215, 320], "dato": "ve hasta %d"},
}
const COSTO_PARTE := [{"lumen": 75, "metal": 4, "cristal": 0}, {"lumen": 170, "metal": 7, "cristal": 2}, {"lumen": 340, "metal": 10, "cristal": 6}]
const ENERGIA := [100.0, 125.0, 155.0, 190.0]
const GASTO_SALTO := 0.42           ## Luz por cada unidad de distancia en el mapa

## `ser`: de Datos.FAUNA_TIERRA. gusto: qué tan de acuerdo están con cada forma de ser.
const PUEBLOS := [
	{"nombre": "Los Zumba", "corto": "Zumba", "ser": [0, 3], "color": Color("ffd45e"), "guerra": 0.25, "comercio": 1.0, "defensa": 3.4, "lema": "Todo lo que brilla se puede cambiar por algo.", "saludo": ["¡Pasa, pasa! Traemos precios frescos.", "Si vuela, se vende."]},
	{"nombre": "Concilio Hojarasca", "corto": "Hojarasca", "ser": [1, 0], "color": Color("7fd08a"), "guerra": 0.1, "comercio": 0.6, "defensa": 2.8, "lema": "Un mundo vivo vale más que cien vacíos.", "saludo": ["¿Ya sembraste algo hoy?", "Las raíces también viajan, solo que despacio."]},
	{"nombre": "La Marcha", "corto": "Marcha", "ser": [1, 2], "color": Color("ff7a6b"), "guerra": 1.0, "comercio": 0.35, "defensa": 5.0, "lema": "El que se detiene estorba.", "saludo": ["Di tu asunto y sigue volando.", "Tenemos cien pies y ninguna paciencia."]},
	{"nombre": "Trompudos de Brom", "corto": "Brom", "ser": [1, 1], "color": Color("6fb8ff"), "guerra": 0.5, "comercio": 0.6, "defensa": 4.4, "lema": "Hablamos poco. Recordamos todo.", "saludo": ["Te recordaremos. Para bien o para mal.", "Hm."]},
	{"nombre": "Las Tejedoras", "corto": "Tejedoras", "ser": [2, 0], "color": Color("c89bff"), "guerra": 0.3, "comercio": 0.5, "defensa": 4.0, "lema": "Guardamos una canción que no es nuestra.", "saludo": ["Tu luz nos suena conocida.", "Alguien cantaba como tú, hace mucho."]},
]

const ENEMIGOS := {
	"polilla": {"vida": 14.0, "vel": 78.0, "dano": 6.0, "radio": 5.0, "lumen": 2},
	"escupidora": {"vida": 30.0, "vel": 52.0, "dano": 8.0, "radio": 7.0, "lumen": 5},
	"capullo": {"vida": 90.0, "vel": 0.0, "dano": 0.0, "radio": 9.0, "lumen": 14},
	"madre": {"vida": 900.0, "vel": 34.0, "dano": 14.0, "radio": 22.0, "lumen": 180},
	"remora": {"vida": 40.0, "vel": 76.0, "dano": 8.0, "radio": 7.0, "lumen": 9},
	"guardia": {"vida": 56.0, "vel": 72.0, "dano": 9.0, "radio": 7.0, "lumen": 4},
	"roca": {"vida": 18.0, "vel": 0.0, "dano": 6.0, "radio": 7.0, "lumen": 0},
}

## Los rastros de quien sembró tu mar. El último es el Jardín.
const RASTROS := [
	{"clave": "capsula", "nombre": "La cápsula", "pista": "Algo muy viejo brilla en %s, en tu propio sistema",
		"hallazgo": "Una semilla de metal, vacía y más vieja que tu mar. Tu vida no empezó aquí: alguien la sembró."},
	{"clave": "nombres", "nombre": "El muro de los nombres", "pista": "La cápsula apunta a unas ruinas en %s",
		"hallazgo": "Miles de formas talladas en un muro. Una de ellas es tu primera célula. Dejaron sitio para más."},
	{"clave": "cancion", "nombre": "La canción guardada", "pista": "Las Tejedoras guardan una canción de los sembradores en %s",
		"hallazgo": "Es la misma melodía con la que tu tribu convencía a los clanes. La trajiste desde antes de tener voz."},
	{"clave": "dormida", "nombre": "La semilla dormida", "pista": "En %s hay un mundo muerto con una semilla que solo despierta si revive",
		"hallazgo": "La semilla despertó. No era de ellos: es una como la tuya, que nunca tuvo mar."},
	{"clave": "nido", "nombre": "El nido", "pista": "La Madre de las polillas anida en %s y lleva un mapa en las alas",
		"hallazgo": "En sus alas hay polvo de semillas. También las sembraron, pero en un cielo sin estrellas, y les dio hambre."},
	{"clave": "jardin", "nombre": "El Jardín", "pista": "El Jardín está en %s. Ve cuando te sientas lista",
		"hallazgo": "No hay nadie. Solo un surco recién abierto y tus herramientas. El sembrador siempre fue el que llegaba."},
]
const PRECIO_CANCION := 300
const REL_CANCION := 36.0
const HAB_DORMIDA := 64.0

## Expediciones a ruinas: en cada paso una salida usa lo que tu especie ya sabe hacer.
const RUINAS := [
	{"texto": "Una puerta cerrada, sin manija. Alrededor hay marcas que solo se ven con luz propia.", "gen": ["linterna", "ojos"], "si": "Iluminas las marcas y la puerta se abre sola.",
		"otra": ["Abrirla a disparos", {"vida": -18}], "lento": "Buscar otra entrada"},
	{"texto": "Un pasillo inundado que sigue en lo oscuro.", "gen": ["aletas", "cola", "tentaculos"], "si": "Nadas como en tu primer mar y sales del otro lado.",
		"otra": ["Vaciarlo con gas", {"gas": -2}], "lento": "Esperar a que baje el agua"},
	{"texto": "Un puente roto sobre un hueco sin fondo.", "gen": ["muelle", "planeo", "patas"], "si": "De un salto llegas al otro lado.",
		"otra": ["Tender metal", {"metal": -3}], "lento": "Dar toda la vuelta"},
	{"texto": "El techo cruje. Algo muy pesado está por caer.", "gen": ["coraza", "escamas", "espinas"], "si": "Aguantas el golpe con el lomo y pasas.",
		"otra": ["Correr y que pase lo que pase", {"vida": -22}], "lento": "Apuntalarlo con calma"},
	{"texto": "Una máquina vieja espera una voz. Repite una nota una y otra vez.", "gen": ["cresta", "lazo"], "si": "Le contestas con tu canto y se aparta.",
		"otra": ["Darle un cristal", {"cristal": -1}], "lento": "Probar sonidos uno por uno"},
	{"texto": "Raíces secas tapan el camino. Todavía huelen a comida.", "gen": ["mandibula", "garras", "filtros", "lengua"], "si": "Te abres paso a mordidas.",
		"otra": ["Quemarlas", {"energia": -25}], "lento": "Quitarlas una por una"},
]

const SILABAS := [["A", "Be", "Ca", "De", "E", "Fo", "Gi", "Ha", "I", "Ke", "Lu", "Mi", "Na", "O", "Pe", "Qui", "Ra", "So", "Te", "U", "Ve", "Xi", "Ya", "Zo"],
	["ba", "den", "fi", "gor", "la", "lis", "mar", "no", "pal", "ran", "ris", "sa", "tor", "va", "zul"], ["", "", "na", "ria", "th", "x", "nis", "bo", "lia"]]

const MISIONES := [
	["volar", "Vuela: arrastra el dedo del lado izquierdo"],
	["rastro0", "Sigue la flecha violeta y baja al mundo donde algo brilla"],
	["mapa", "Abre el Mapa y salta a otra estrella"],
	["comercio", "Compra barato en un mundo habitado y vende en otro"],
	["parte", "Haz crecer una parte de tu nave en un puerto"],
	["limpiar", "Limpia de polillas una estrella"],
	["rastro1", "Encuentra el muro de los nombres"],
	["colonia", "Cuida un mundo y pon tu primera colonia"],
	["rastros", "Reúne los rastros que faltan"],
	["jardin", "Llega al Jardín y siembra"],
]
