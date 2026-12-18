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

## Para qué sirve cada recurso y de dónde sale (la ventana Recursos).
const INFO := {
	"lumen": {"nombre": "Lumen", "sirve": "Tu dinero: compras, construyes y haces crecer la nave", "sale": "Vendiendo, con encargos, tus colonias y las polillas que vences"},
	"energia": {"nombre": "Luz", "sirve": "Gastas luz en cada salto a otra estrella", "sale": "Se recarga sola si vuelas cerca de una estrella viva"},
	"vida": {"nombre": "Vida", "sirve": "Si llega a cero tu nave cae y pierdes lo que traes", "sale": "Se cura cerca de la estrella, o rápido en un puerto"},
	"hielo": {"nombre": "Hielo", "sirve": "Para dar lluvia a un mundo y fundar colonias", "sale": "Mundos helados y océanos"},
	"metal": {"nombre": "Metal", "sirve": "Para hacer crecer tu nave, construir y fundar colonias", "sale": "Mundos rocosos y volcánicos"},
	"esporas": {"nombre": "Esporas", "sirve": "Para sembrar vida de tu linaje en tus colonias", "sale": "Océanos y selvas"},
	"gas": {"nombre": "Gas", "sirve": "Para dar aire (musgo) a un mundo", "sale": "Gigantes gaseosos"},
	"cristal": {"nombre": "Cristal", "sirve": "Para las mejores partes de la nave y los faros", "sale": "Desiertos; a veces en ruinas"},
}

## Lo que cada mundo esconde además de su bien. Sale en los minijuegos.
const VETA := {"oceano": "hielo", "selva": "gas", "rocoso": "cristal", "desierto": "metal", "helado": "gas", "volcan": "cristal", "gas": "hielo", "muerto": "metal"}

## Cada mundo puede tener algo especial. Se decide con su semilla, así que no cambia.
const RASGOS := {
	"luna": {"nombre": "Una luna", "que": "Cabe un edificio más en tu colonia", "icono": "luna"},
	"vetas": {"nombre": "Vetas ricas", "que": "Da más de su bien al recoger, excavar y en colonia", "icono": "cristal"},
	"fertil": {"nombre": "Suelo fértil", "que": "La gente de tu colonia crece más rápido", "icono": "semilla"},
	"auroras": {"nombre": "Auroras", "que": "Al bajar aquí tu nave se llena de luz", "icono": "energia"},
	"fosiles": {"nombre": "Fósiles", "que": "Al excavar también encuentras lumen", "icono": "lumen"},
}
const NIVEL_COLONIA := [[0.0, "Campamento"], [4.0, "Poblado"], [8.0, "Ciudad"]]

# --- Minijuegos: para quien quiera trabajar en vez de esperar ---
const MINI_DURA := 15.0               ## Segundos que dura excavar o atrapar
const MINI_ESPERA := 8.0              ## Ciclos para volver a jugar en el mismo mundo
const REBAJA := 6                     ## Por ciento que se gana al regatear con cada acierto
const MINI := {
	"excavar": {"nombre": "Excavar", "como": "Toca las vetas que brillan antes de que se apaguen. No toques las polillas."},
	"atrapar": {"nombre": "Atrapar gas", "como": "Arrastra el dedo para mover la red. Atrapa las burbujas y esquiva las rocas."},
	"ritmo": {"nombre": "A tiempo", "como": "Toca cuando la aguja pase por la zona verde. Son cinco intentos."},
	"regatear": {"nombre": "Regatear", "como": "Toca cuando la aguja pase por la zona verde. Son tres intentos: cada acierto te deja comprar 6% más barato y vender 6% más caro aquí, por unos ciclos."},
}

## Guías cortas que salen la primera vez. Cada página: título, texto y un dibujo.
const GUIAS := {
	"inicio": [
		{"t": "Tu nave viva", "x": "Arrastra el dedo en la mitad izquierda para volar. El botón de la mira dispara y el de flechas te impulsa.", "d": "controles"},
		{"t": "Tus recursos", "x": "Arriba ves tu vida, tu luz para saltar, tu lumen (el dinero) y lo que llevas en el buche. Tócalos para ver de dónde sale cada uno.", "d": "recursos"},
		{"t": "Qué hacer", "x": "Sigue la flecha violeta. Cerca de un mundo aparece BAJAR: ahí comercias, cuidas mundos y juegas minijuegos para sacar recursos.", "d": "flecha"},
	],
	"mapa": [{"t": "Saltar a otra estrella", "x": "Toca una estrella y luego Saltar. El aro verde es hasta donde llegas. Cada salto gasta luz: se recarga cerca de una estrella.", "d": "mapa"}],
	"mercado": [{"t": "Comerciar", "x": "Lo verde lo venden barato; lo amarillo lo pagan bien. Compra aquí y véndelo en otra estrella. Regatea para mejores precios.", "d": "mercado"}],
	"puerto": [{"t": "Hacer crecer tu nave", "x": "Elige una parte y tócala para crecer. Pide lumen y metal; las mejores, cristal. La Vela te deja saltar más lejos.", "d": "nave"}],
	"cuidar": [
		{"t": "Cuidar un mundo", "x": "Cada mundo tiene calor, agua y aire. Acércalos a la raya blanca y se vuelve cómodo para tu especie.", "d": "cuidar"},
		{"t": "Fundar una colonia", "x": "Con 40% de comodidad puedes fundar una colonia. Si no quieres gastar, juega A tiempo: cuida el mundo a mano.", "d": "colonia"},
	],
	"colonia": [{"t": "Tu colonia", "x": "Te da lumen cada ciclo y junta el bien de su mundo: vuelve a recogerlo. Los domos la hacen crecer. Con Impulsar la aceleras.", "d": "colonia"}],
	"recoger": [{"t": "Sacar recursos", "x": "Llévate un poco sin esfuerzo, o juega el minijuego para sacar mucho más. Después hay que esperar unos ciclos.", "d": "mini"}],
	"pelea": [{"t": "Las polillas", "x": "Se comen la luz de las estrellas. Dispárales (el aguijón apunta solo) y suelta lumen. Si te hieren mucho, huye lejos.", "d": "pelea"}],
}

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
