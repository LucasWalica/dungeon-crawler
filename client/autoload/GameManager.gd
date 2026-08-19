extends Node
## Gestor global del estado del juego (autoload).
##
## Fase 2: estado de la run (grafo de salas con seed, sala actual, oro),
## progresión de personaje (XP/nivel/perks) y navegación entre salas.
## El progreso persistente se comunica con el backend vía NetworkManager en Fase 3.

signal run_iniciada
signal run_terminada(resultado)
signal sala_cambiada(pos: Vector2i, total: int)
signal loot_cambiado(total: int)
signal xp_cambio(nivel: int, xp: int, necesaria: int)
signal perk_disponible
signal perk_cambio
signal mochila_cambio
signal equip_cambio
signal fragmentos_cambio(valor: int)
signal clase_cambio

const MAX_MOCHILA: int = 12

## Catálogo de clases jugables (id -> stats base y color).
const CLASES := {
    "guerrero": {
        "nombre": "Guerrero",
        "descripcion": "+50 vida, +10% daño",
        "vida": 50, "dano": 10, "velocidad": 0, "crit": 0, "armadura": 0,
        "color": Color(0.85, 0.55, 0.3),
    },
    "ladron": {
        "nombre": "Ladrón",
        "descripcion": "+15% velocidad, +15% crítico",
        "vida": 0, "dano": 0, "velocidad": 15, "crit": 15, "armadura": 0,
        "color": Color(0.5, 0.75, 0.95),
    },
    "mago": {
        "nombre": "Mago",
        "descripcion": "+30% daño, -20 vida",
        "vida": -20, "dano": 30, "velocidad": 0, "crit": 0, "armadura": 0,
        "color": Color(0.7, 0.5, 0.95),
    },
    "clerigo": {
        "nombre": "Clérigo",
        "descripcion": "+25 vida, -15% daño recibido",
        "vida": 25, "dano": 0, "velocidad": 0, "crit": 0, "armadura": 15,
        "color": Color(0.9, 0.8, 0.5),
    },
}

## Catálogo de perks disponibles (id -> nombre y descripción).
const PERKS := {
    "dano": {"nombre": "Fuerza", "descripcion": "+15% daño"},
    "vida": {"nombre": "Vitalidad", "descripcion": "+25 vida máxima"},
    "velocidad": {"nombre": "Celeridad", "descripcion": "+12% velocidad"},
    "dash_cd": {"nombre": "Reflejos", "descripcion": "-20% recarga de dash"},
    "giro_cd": {"nombre": "Maestría", "descripcion": "-25% recarga de giro"},
    "armadura": {"nombre": "Templanza", "descripcion": "-12% daño recibido"},
    "crit": {"nombre": "Precisión", "descripcion": "+10% crítico"},
    "regen": {"nombre": "Regeneración", "descripcion": "+1 PV/s"},
    "vampiro": {"nombre": "Robavida", "descripcion": "+1 PV por golpe"},
    "xp": {"nombre": "Sabio", "descripcion": "+25% XP ganada"},
    "brutal": {"nombre": "Furia", "descripcion": "+25% daño del giro"},
}

## Perks con afinidad por clase: siempre sale al menos uno al subir de nivel.
const PERKS_CLASE := {
    "guerrero": ["dano", "vida", "brutal"],
    "ladron": ["velocidad", "crit", "dash_cd"],
    "mago": ["dano", "giro_cd", "xp"],
    "clerigo": ["vida", "armadura", "regen"],
}

var partida_actual: Dictionary = {}
var loot_total: int = 0
var run: Dictionary = {}
var sala_actual: Vector2i = Vector2i.ZERO
var jefe: Vector2i = Vector2i.ZERO
var bioma: String = "cripta"
var xp: int = 0
var nivel: int = 1
var perk_puntos: int = 0
var perks: Array[String] = []
var mochila: Array[Dictionary] = []
var equipadas: Dictionary = {
    "arma": {}, "escudo": {}, "casco": {}, "pechera": {}, "pantalones": {}, "botas": {}, "collar": {},
}
var fragmentos: int = 0
var clase: String = "guerrero"


func set_clase(id: String) -> void:
    if not CLASES.has(id) or clase == id:
        return
    clase = id
    clase_cambio.emit()


func iniciar_run(seed_run: int, biome: String = "cripta") -> void:
    """Arranca una nueva run con una semilla y bioma concreto (del servidor).
    El mapa interconectado lo genera RunGenerator en una cuadrícula."""
    bioma = biome
    partida_actual = {"seed": seed_run, "iniciada": true}
    loot_total = 0
    xp = 0
    nivel = 1
    perk_puntos = 0
    perks.clear()
    mochila.clear()
    equipadas = {
        "arma": {}, "escudo": {}, "casco": {}, "pechera": {}, "pantalones": {}, "botas": {}, "collar": {},
    }
    fragmentos = 0
    var generador := RunGenerator.new()
    generador.generar(seed_run, bioma)
    run = generador.salas
    sala_actual = generador.inicio
    jefe = generador.jefe
    run_iniciada.emit()


func sala_config() -> Dictionary:
    """Configuración de la sala en la que está el jugador."""
    return run[sala_actual]


func entrar_sala(pos: Vector2i) -> void:
    """Mueve al jugador a una sala vecina del mapa (sin recargar la escena)."""
    if not run.has(pos) or pos == sala_actual:
        return
    sala_actual = pos
    sala_cambiada.emit(sala_actual, run.size())


func terminar_run(resultado: Dictionary) -> void:
    """Cierra la run actual y emite el resultado para que la UI lo muestre."""
    partida_actual = {}
    run = {}
    run_terminada.emit(resultado)


func anadir_loot(cantidad: int) -> void:
    """Suma oro a la run actual y notifica a la UI."""
    loot_total += cantidad
    loot_cambiado.emit(loot_total)


func anadir_xp(cantidad: int) -> void:
    """Suma XP (bonificada por el perk Sabio) y sube de nivel cuando toca."""
    var mult: float = 1.0 + 0.25 * perk_cuenta("xp")
    xp += int(round(cantidad * mult))
    var necesaria: int = xp_necesaria()
    while xp >= necesaria:
        xp -= necesaria
        nivel += 1
        perk_puntos += 1
        perk_disponible.emit()
        necesaria = xp_necesaria()
    xp_cambio.emit(nivel, xp, necesaria)


func xp_necesaria() -> int:
    return 15 + (nivel - 1) * 10


func perk_cuenta(id: String) -> int:
    var c: int = 0
    for p in perks:
        if p == id:
            c += 1
    return c


func perks_disponibles() -> Array[String]:
    """Tres perks para elegir al subir de nivel.
    Garantiza al menos un perk afín a la clase y dos del catálogo general."""
    var afinidad: Array = (PERKS_CLASE.get(clase, []) as Array).duplicate()
    var general: Array = []
    for id in PERKS.keys():
        if not (id in afinidad):
            general.append(id)
    afinidad.shuffle()
    general.shuffle()
    var res: Array[String] = []
    if not afinidad.is_empty():
        res.append(afinidad[0])
    for i in range(2):
        if general.size() > i:
            res.append(general[i])
    res.shuffle()
    return res


func ganar_perk(id: String) -> void:
    perks.append(id)
    perk_puntos = maxi(perk_puntos - 1, 0)
    perk_cambio.emit()


func anadir_item(item: Dictionary) -> bool:
    """Mete un objeto en la mochila. Devuelve false si está llena."""
    if mochila.size() >= MAX_MOCHILA:
        return false
    mochila.append(item)
    mochila_cambio.emit()
    return true


func equipar_item_uid(uid: int) -> void:
    """Equipa el objeto de la mochila en su hueco (el anterior vuelve a la bolsa)."""
    var indice: int = _indice_item(uid)
    if indice == -1:
        return
    var item: Dictionary = mochila[indice]
    mochila.remove_at(indice)
    var slot: String = item.get("slot", "arma")
    var previo: Dictionary = equipadas[slot]
    if previo:
        mochila.append(previo)
    equipadas[slot] = item
    mochila_cambio.emit()
    equip_cambio.emit()


func extraer_todo() -> void:
    """Convierte toda la mochila en fragmentos (más según la rareza)."""
    for item in mochila:
        fragmentos += _fragmentos_item(item)
    mochila.clear()
    mochila_cambio.emit()
    fragmentos_cambio.emit(fragmentos)


func stats_equipadas() -> Dictionary:
    """Suma de stats de todos los objetos equipados (arma + 6 piezas de armadura)."""
    var total := {"dano": 0, "vida": 0, "velocidad": 0, "dash_cd": 0, "giro_cd": 0, "armadura": 0, "crit": 0}
    for slot in equipadas:
        var item: Dictionary = equipadas[slot]
        if not item.is_empty():
            for k in total:
                total[k] += item.get("stats", {}).get(k, 0)
    return total


func _indice_item(uid: int) -> int:
    for i in range(mochila.size()):
        if mochila[i].get("uid", -1) == uid:
            return i
    return -1


func _fragmentos_item(item: Dictionary) -> int:
    match item.get("raridad", "comun"):
        "comun":
            return 1
        "raro":
            return 2
        "epico":
            return 4
        _:
            return 1