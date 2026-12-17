class_name DatosTribu
extends RefCounted
## Números y textos de la etapa de la tribu.

const DIA := 130.0                  ## Segundos de un día
const NOCHE_DESDE := 0.66           ## Parte del día en que anochece
const GENTE_INICIAL := 6
const CUPO_INICIAL := 8
const BODEGA_INICIAL := 80
const RECURSOS_INICIALES := {"comida": 40.0, "madera": 30.0, "piedra": 0.0}
const COME := 0.042                 ## Comida por aldeano por segundo
const FUEGO_DIA := 0.035            ## Madera por segundo que quema la fogata
const FUEGO_NOCHE := 0.085
const PASO := 35.0                  ## Velocidad al caminar
const VIDA := 30.0
const DANO := 5.0
const COSTO_CRIA := 14.0
const CADA_CRIA := 29.0             ## Segundos entre nacimientos
const TERRITORIO := 150.0
const TERRITORIO_NIVEL := 42.0
const SABER_INICIAL := 24.0
const SABER_FACTOR := 1.36

const OFICIOS := {
	"recolector": {"nombre": "Recolectar", "icono": "comida", "da": "comida", "fuente": "arbusto", "tiempo": 2.6, "carga": 4.0, "que": "Juntan bayas y cosechan huertos"},
	"lenador": {"nombre": "Talar", "icono": "madera", "da": "madera", "fuente": "arbol", "tiempo": 3.4, "carga": 4.0, "que": "Traen madera para construir y para el fuego"},
	"cantero": {"nombre": "Picar", "icono": "piedra", "da": "piedra", "fuente": "roca", "tiempo": 4.4, "carga": 3.0, "que": "Traen piedra de las rocas"},
	"guerrero": {"nombre": "Cuidar", "icono": "lanza", "que": "Cazan de día y defienden la aldea"},
	"cantor": {"nombre": "Cantar", "icono": "nota", "que": "Suben el ánimo y conquistan con música"},
}

## cupo: gente que suma. maximo: cuántos se pueden tener (0 sin límite).
const EDIFICIOS := {
	"choza": {"nombre": "Choza", "madera": 24, "piedra": 0, "que": "Caben 4 más en la tribu", "maximo": 6, "obra": 12.0},
	"huerto": {"nombre": "Huerto", "madera": 20, "piedra": 0, "que": "Da comida cerca, una y otra vez", "maximo": 6, "obra": 10.0},
	"granero": {"nombre": "Granero", "madera": 30, "piedra": 10, "que": "Guarda 60 más; aquí también entregan", "maximo": 4, "obra": 14.0},
	"taller": {"nombre": "Taller", "madera": 35, "piedra": 25, "que": "Todos trabajan 25% más rápido", "maximo": 2, "obra": 20.0},
	"circulo": {"nombre": "Círculo de canto", "madera": 25, "piedra": 20, "que": "Los cantores rinden 50% más", "maximo": 2, "obra": 18.0},
	"torre": {"nombre": "Torre", "madera": 25, "piedra": 30, "que": "Ataca a quien se acerque", "maximo": 5, "obra": 18.0},
	"hoguera": {"nombre": "Avivar el fuego", "madera": 40, "piedra": 35, "que": "Más luz, más territorio y caben 3 más", "maximo": 3, "obra": 0.0},
}

# --- Costumbres de la tribu: deciden qué tradiciones propone el consejo ---
const COSTUMBRES := {
	"cosecha": "juntaron comida %d veces",
	"tala": "trajeron madera %d veces",
	"piedra": "picaron piedra %d veces",
	"caza": "cazaron %d animales",
	"guerra": "pelearon %d veces",
	"canto": "cantaron %d veces",
	"obra": "levantaron %d obras",
}
const PESOS := {"cosecha": 0.22, "tala": 0.24, "piedra": 0.34, "caza": 1.2, "guerra": 1.5, "canto": 0.8, "obra": 2.2}

const TRADICIONES := {
	"cestas": {"nombre": "Cestas", "efecto": "Cargan 35% más en cada viaje", "de": ["cosecha", "tala"]},
	"riego": {"nombre": "Riego", "efecto": "Los huertos dan 40% más rápido", "de": ["cosecha"]},
	"hachas": {"nombre": "Filo de piedra", "efecto": "Talan y pican 30% más rápido", "de": ["tala", "piedra"]},
	"senderos": {"nombre": "Senderos", "efecto": "Todos caminan 12% más rápido", "de": ["tala", "piedra", "caza"]},
	"lanzas": {"nombre": "Lanzas largas", "efecto": "Los guerreros pegan 35% más", "de": ["caza", "guerra"]},
	"pieles": {"nombre": "Pieles curtidas", "efecto": "Todos aguantan 25% más", "de": ["caza", "guerra"]},
	"tambores": {"nombre": "Tambores", "efecto": "El coro gana 35% más amistad", "de": ["canto"]},
	"cuentos": {"nombre": "Cuentos del fuego", "efecto": "Sube el ánimo y el fuego gasta menos", "de": ["canto", "obra"]},
	"manos": {"nombre": "Manos expertas", "efecto": "Construir cuesta 20% menos", "de": ["obra", "piedra"]},
	"cunas": {"nombre": "Cunas tibias", "efecto": "Nacen crías más seguido", "de": ["cosecha", "obra"]},
	"vigias": {"nombre": "Vigías", "efecto": "Más luz de noche y torres más fuertes", "de": ["guerra", "obra"]},
	"trueque": {"nombre": "Trueque", "efecto": "Los regalos valen 35% más", "de": ["canto", "cosecha"]},
}
const NIVEL_MAX := 3

# --- Los cuatro clanes. `ser` apunta a Datos.FAUNA_TIERRA ---
const CLANES := [
	{"nombre": "Clan Caparazón", "ser": [0, 1], "amistad": 45.0, "gusta": "regalo", "gente": 5, "color": Color("7fd6a0"), "da": "comida",
		"saludo": "Nos gusta la calma y comer bien."},
	{"nombre": "Clan Zancón", "ser": [0, 2], "amistad": 38.0, "gusta": "canto", "gente": 6, "color": Color("ff9ec4"), "da": "madera",
		"saludo": "¿Ustedes también cantan? Queremos oírlos."},
	{"nombre": "Clan Púa", "ser": [2, 3], "amistad": 16.0, "gusta": "fuerza", "gente": 8, "color": Color("ff7a6b"), "da": "piedra",
		"saludo": "Aquí se respeta a quien no se deja."},
	{"nombre": "Clan Colmillo", "ser": [3, 3], "amistad": 26.0, "gusta": "fuerza", "gente": 10, "color": Color("a98bff"), "da": "piedra",
		"saludo": "La montaña es nuestra. ¿A qué vienen?"},
]
const REGALO := 25                  ## Comida que cuesta un regalo
const ESPERA_REGALO := 65.0
const ESPERA_CORO := 80.0
const INCURSION_DESDE := 2          ## Día en que los clanes hostiles empiezan a atacar
const CADA_INCURSION := [95.0, 150.0]
const HOSTIL := 30.0                ## Con menos amistad que esto, atacan

## Lo que se va pidiendo al principio. La condición se revisa en aldea.gd.
const MISIONES := [
	["reparte", "Toca Oficios y pon a 3 a recolectar"],
	["madera", "Pon a alguien a talar y junta 24 de madera"],
	["choza", "Construye una choza"],
	["huerto", "Construye un huerto para no pasar hambre"],
	["noche", "Pasa la noche con el fuego encendido"],
	["guerreros", "Ten 2 que cuiden la aldea"],
	["explorar", "Usa Enviar para explorar y encontrar un clan"],
	["cantores", "Ten 2 cantores y visita a un clan"],
	["clan1", "Gana tu primer clan, por las buenas o por las malas"],
	["clan4", "Reúne a los cuatro clanes"],
]
