extends Node
## Gestor global del estado del juego (autoload).
##
## Estado de la run (grafo de salas con seed, sala actual, oro), progresión de
## personaje persistente (XP/nivel/puntos de árbol) y navegación entre salas.
## Cada clase tiene su recurso (Furia/Energía/Maná/Carga), su kit de habilidades
## y un árbol de nivel propio de 15+ nodos (3 sub-ramas + puentes) donde se
## gastan los puntos ganados al subir de nivel (1 punto por nivel).

signal run_iniciada
signal run_terminada(resultado)
signal sala_cambiada(pos: Vector2i, total: int)
signal loot_cambiado(total: int)
signal xp_cambio(nivel: int, xp: int, necesaria: int)
signal perk_cambio
signal mochila_cambio
signal equip_cambio
signal fragmentos_cambio(valor: int)
signal clase_cambio

const MAX_MOCHILA: int = 12

## Catálogo de clases (alineado con las docs: Guerrero, Pícaro, Clérigo, Druida).
## Cada clase define sus stats base, el recurso que gestiona, su arma (melee o
## rango) y el kit de habilidades activas (teclas 1-9).
const CLASES := {
    "guerrero": {
        "nombre": "Guerrero",
        "descripcion": "Tank de primera línea. Recurso: Furia",
        "vida": 50, "dano": 10, "velocidad": 0, "crit": 0, "armadura": 0,
        "color": Color(0.85, 0.55, 0.3),
        "arma": "melee",
        "recurso": {"nombre": "Furia", "max": 100, "regen": 0.0, "ataque": 4, "danio": 12},
        "habilidades": [
            {"id": "golpe_escudo", "nombre": "Golpe de escudo", "descripcion": "Embestida que daña y aturde", "tecla": 1, "coste": 25, "cooldown": 5.0, "tipo": "dash_golpe"},
            {"id": "ciclon", "nombre": "Ciclón", "descripcion": "Giro que daña a todos a tu alrededor", "tecla": 2, "coste": 40, "cooldown": 8.0, "tipo": "giro"},
            {"id": "ira", "nombre": "Ira de guerra", "descripcion": "+50% daño durante 6 s", "tecla": 3, "coste": 30, "cooldown": 15.0, "tipo": "buff"},
        ],
    },
    "picaro": {
        "nombre": "Pícaro",
        "descripcion": "Arquero escurridizo. Recurso: Energía",
        "vida": 0, "dano": 0, "velocidad": 15, "crit": 15, "armadura": 0,
        "color": Color(0.5, 0.75, 0.95),
        "arma": "rango",
        "recurso": {"nombre": "Energía", "max": 100, "regen": 10.0, "ataque": 8, "danio": 0},
        "habilidades": [
            {"id": "flecha_perforante", "nombre": "Flecha perforante", "descripcion": "Flecha que atraviesa enemigos", "tecla": 1, "coste": 20, "cooldown": 4.0, "tipo": "proyectil_perforante"},
            {"id": "doble_disparo", "nombre": "Doble disparo", "descripcion": "Dos flechas en abanico", "tecla": 2, "coste": 30, "cooldown": 6.0, "tipo": "proyectiles_abanico"},
            {"id": "finta", "nombre": "Finta", "descripcion": "Esquiva hacia atrás con inmunidad breve", "tecla": 3, "coste": 25, "cooldown": 8.0, "tipo": "finta"},
        ],
    },
    "clerigo": {
        "nombre": "Clérigo",
        "descripcion": "Sanador y daño sagrado. Recurso: Maná",
        "vida": 25, "dano": 0, "velocidad": 0, "crit": 0, "armadura": 15,
        "color": Color(0.9, 0.8, 0.5),
        "arma": "rango",
        "recurso": {"nombre": "Maná", "max": 100, "regen": 8.0, "ataque": 0, "danio": 0},
        "habilidades": [
            {"id": "lluvia_sagrada", "nombre": "Lluvia sagrada", "descripcion": "Área que daña y te cura", "tecla": 1, "coste": 30, "cooldown": 6.0, "tipo": "aoe_cura"},
            {"id": "bendicion", "nombre": "Bendición", "descripcion": "Cura 40 PV", "tecla": 2, "coste": 25, "cooldown": 8.0, "tipo": "cura"},
            {"id": "escudo_fe", "nombre": "Escudo de fe", "descripcion": "Inmunidad 2 s", "tecla": 3, "coste": 40, "cooldown": 12.0, "tipo": "escudo"},
        ],
    },
    "druida": {
        "nombre": "Druida",
        "descripcion": "Elementalista cambiante. Recurso: Carga",
        "vida": -20, "dano": 30, "velocidad": 0, "crit": 0, "armadura": 0,
        "color": Color(0.7, 0.5, 0.95),
        "arma": "rango",
        "recurso": {"nombre": "Carga", "max": 100, "regen": 3.0, "ataque": 8, "danio": 0},
        "habilidades": [
            {"id": "rafaga", "nombre": "Ráfaga elemental", "descripcion": "Cono de daño frente a ti", "tecla": 1, "coste": 25, "cooldown": 5.0, "tipo": "cono"},
            {"id": "cambio", "nombre": "Cambio de elemento", "descripcion": "Alterna fuego/hielo/rayo", "tecla": 2, "coste": 10, "cooldown": 2.0, "tipo": "elemento"},
            {"id": "zona", "nombre": "Zona elemental", "descripcion": "Zona que daña y ralentiza", "tecla": 3, "coste": 40, "cooldown": 10.0, "tipo": "zona"},
        ],
    },
}

## Árboles de nivel por clase (15 nodos cada uno: 3 sub-ramas de 4 + 3 puentes).
## Cada nodo: nombre, descripción, rama, posición de UI, prerequisitos y stats.
const ARBOLES := {
    "guerrero": {
        "g_t1": {"nombre": "Firmeza", "descripcion": "-5% daño recibido", "rama": "tanque", "pos": Vector2i(0, 0), "prereq": [], "stats": {"armadura": 5}},
        "g_t2": {"nombre": "Coraza", "descripcion": "+25 vida", "rama": "tanque", "pos": Vector2i(0, 1), "prereq": ["g_t1"], "stats": {"vida": 25}},
        "g_t3": {"nombre": "Muro", "descripcion": "-8% daño recibido, +20 vida", "rama": "tanque", "pos": Vector2i(0, 2), "prereq": ["g_t2"], "stats": {"armadura": 8, "vida": 20}},
        "g_t4": {"nombre": "Rey de la colina", "descripcion": "+1 PV/s", "rama": "tanque", "pos": Vector2i(0, 3), "prereq": ["g_t3"], "stats": {"regen": 1}},
        "g_c1": {"nombre": "Marca de guerra", "descripcion": "+8% daño", "rama": "guerra", "pos": Vector2i(1, 0), "prereq": [], "stats": {"dano": 8}},
        "g_c2": {"nombre": "Arranque", "descripcion": "-15% recarga de dash", "rama": "guerra", "pos": Vector2i(1, 1), "prereq": ["g_c1"], "stats": {"dash_cd": 15}},
        "g_c3": {"nombre": "Grito de batalla", "descripcion": "+1 PV por golpe", "rama": "guerra", "pos": Vector2i(1, 2), "prereq": ["g_c2"], "stats": {"vampiro": 1}},
        "g_c4": {"nombre": "Berserker", "descripcion": "+12% daño", "rama": "guerra", "pos": Vector2i(1, 3), "prereq": ["g_c3"], "stats": {"dano": 12}},
        "g_b1": {"nombre": "Puño de hierro", "descripcion": "+10% daño", "rama": "berserker", "pos": Vector2i(2, 0), "prereq": [], "stats": {"dano": 10}},
        "g_b2": {"nombre": "Rabia", "descripcion": "+10% crítico", "rama": "berserker", "pos": Vector2i(2, 1), "prereq": ["g_b1"], "stats": {"crit": 10}},
        "g_b3": {"nombre": "Ciclón mejorado", "descripcion": "+50% daño del giro", "rama": "berserker", "pos": Vector2i(2, 2), "prereq": ["g_b2"], "stats": {"dano_giro": 50}},
        "g_b4": {"nombre": "Furia sangrienta", "descripcion": "+8% daño, +2 Furia por golpe", "rama": "berserker", "pos": Vector2i(2, 3), "prereq": ["g_b3"], "stats": {"dano": 8, "recurso_ataque": 2}},
        "g_p1": {"nombre": "Veterano", "descripcion": "+15 vida, +5% daño", "rama": "puente", "pos": Vector2i(1, 2), "prereq": ["g_t2", "g_c1"], "stats": {"vida": 15, "dano": 5}},
        "g_p2": {"nombre": "Carnicero", "descripcion": "+8% daño, +5% crítico", "rama": "puente", "pos": Vector2i(1, 2), "prereq": ["g_b2", "g_c2"], "stats": {"dano": 8, "crit": 5}},
        "g_p3": {"nombre": "Imparable", "descripcion": "-10% daño recibido, +8% daño", "rama": "puente", "pos": Vector2i(1, 3), "prereq": ["g_t4", "g_b4", "g_c4"], "stats": {"armadura": 10, "dano": 8}},
    },
    "picaro": {
        "p_t1": {"nombre": "Puntería", "descripcion": "+8% daño", "rama": "disparos", "pos": Vector2i(0, 0), "prereq": [], "stats": {"dano": 8}},
        "p_t2": {"nombre": "Flecha veloz", "descripcion": "-10% recarga de habilidades", "rama": "disparos", "pos": Vector2i(0, 1), "prereq": ["p_t1"], "stats": {"skill_cd": 10}},
        "p_t3": {"nombre": "Perforación", "descripcion": "+12% daño", "rama": "disparos", "pos": Vector2i(0, 2), "prereq": ["p_t2"], "stats": {"dano": 12}},
        "p_t4": {"nombre": "Lluvia de flechas", "descripcion": "+10% daño, +10% crítico", "rama": "disparos", "pos": Vector2i(0, 3), "prereq": ["p_t3"], "stats": {"dano": 10, "crit": 10}},
        "p_c1": {"nombre": "Instinto", "descripcion": "+8% velocidad", "rama": "instinto", "pos": Vector2i(1, 0), "prereq": [], "stats": {"velocidad": 8}},
        "p_c2": {"nombre": "Finta mejorada", "descripcion": "-15% recarga de dash", "rama": "instinto", "pos": Vector2i(1, 1), "prereq": ["p_c1"], "stats": {"dash_cd": 15}},
        "p_c3": {"nombre": "Trampero", "descripcion": "+2 Energía por golpe", "rama": "instinto", "pos": Vector2i(1, 2), "prereq": ["p_c2"], "stats": {"recurso_ataque": 2}},
        "p_c4": {"nombre": "Sangre fría", "descripcion": "+10% crítico", "rama": "instinto", "pos": Vector2i(1, 3), "prereq": ["p_c3"], "stats": {"crit": 10}},
        "p_b1": {"nombre": "Agilidad", "descripcion": "+10% velocidad", "rama": "sombra", "pos": Vector2i(2, 0), "prereq": [], "stats": {"velocidad": 10}},
        "p_b2": {"nombre": "Cuchillas", "descripcion": "+8% crítico", "rama": "sombra", "pos": Vector2i(2, 1), "prereq": ["p_b1"], "stats": {"crit": 8}},
        "p_b3": {"nombre": "Emboscada", "descripcion": "+10% daño", "rama": "sombra", "pos": Vector2i(2, 2), "prereq": ["p_b2"], "stats": {"dano": 10}},
        "p_b4": {"nombre": "Asesino", "descripcion": "+8% daño, +8% crítico", "rama": "sombra", "pos": Vector2i(2, 3), "prereq": ["p_b3"], "stats": {"dano": 8, "crit": 8}},
        "p_p1": {"nombre": "Supervivencia", "descripcion": "+20 vida, +5% velocidad", "rama": "puente", "pos": Vector2i(1, 2), "prereq": ["p_t2", "p_c1"], "stats": {"vida": 20, "velocidad": 5}},
        "p_p2": {"nombre": "Precisión letal", "descripcion": "+8% daño, +5% crítico", "rama": "puente", "pos": Vector2i(1, 2), "prereq": ["p_b2", "p_c2"], "stats": {"dano": 8, "crit": 5}},
        "p_p3": {"nombre": "Leyenda", "descripcion": "+10% daño, +10% crítico, +5% velocidad", "rama": "puente", "pos": Vector2i(1, 3), "prereq": ["p_t4", "p_b4", "p_c4"], "stats": {"dano": 10, "crit": 10, "velocidad": 5}},
    },
    "clerigo": {
        "c_t1": {"nombre": "Fe", "descripcion": "+8% daño", "rama": "luz", "pos": Vector2i(0, 0), "prereq": [], "stats": {"dano": 8}},
        "c_t2": {"nombre": "Orbe luminoso", "descripcion": "+10% daño", "rama": "luz", "pos": Vector2i(0, 1), "prereq": ["c_t1"], "stats": {"dano": 10}},
        "c_t3": {"nombre": "Castigo", "descripcion": "+12% daño", "rama": "luz", "pos": Vector2i(0, 2), "prereq": ["c_t2"], "stats": {"dano": 12}},
        "c_t4": {"nombre": "Columna sagrada", "descripcion": "+15% daño", "rama": "luz", "pos": Vector2i(0, 3), "prereq": ["c_t3"], "stats": {"dano": 15}},
        "c_c1": {"nombre": "Devoción", "descripcion": "+15 maná máximo", "rama": "fe", "pos": Vector2i(1, 0), "prereq": [], "stats": {"recurso_max": 15}},
        "c_c2": {"nombre": "Concentración", "descripcion": "+2 maná/s", "rama": "fe", "pos": Vector2i(1, 1), "prereq": ["c_c1"], "stats": {"recurso_regen": 2}},
        "c_c3": {"nombre": "Plegaria", "descripcion": "-15% recarga de habilidades", "rama": "fe", "pos": Vector2i(1, 2), "prereq": ["c_c2"], "stats": {"skill_cd": 15}},
        "c_c4": {"nombre": "Aura de curación", "descripcion": "+20% curación", "rama": "fe", "pos": Vector2i(1, 3), "prereq": ["c_c3"], "stats": {"cura": 20}},
        "c_b1": {"nombre": "Bendición", "descripcion": "+3 PV/s", "rama": "sanacion", "pos": Vector2i(2, 0), "prereq": [], "stats": {"regen": 3}},
        "c_b2": {"nombre": "Curación", "descripcion": "+20 vida", "rama": "sanacion", "pos": Vector2i(2, 1), "prereq": ["c_b1"], "stats": {"vida": 20}},
        "c_b3": {"nombre": "Redención", "descripcion": "+15 vida, +15% curación", "rama": "sanacion", "pos": Vector2i(2, 2), "prereq": ["c_b2"], "stats": {"vida": 15, "cura": 15}},
        "c_b4": {"nombre": "Paladín", "descripcion": "+20 vida, -8% daño recibido", "rama": "sanacion", "pos": Vector2i(2, 3), "prereq": ["c_b3"], "stats": {"vida": 20, "armadura": 8}},
        "c_p1": {"nombre": "Mártir", "descripcion": "+20 vida, +5% daño", "rama": "puente", "pos": Vector2i(1, 2), "prereq": ["c_t2", "c_c1"], "stats": {"vida": 20, "dano": 5}},
        "c_p2": {"nombre": "Luz interior", "descripcion": "+8% daño, +2 maná/s", "rama": "puente", "pos": Vector2i(1, 2), "prereq": ["c_b1", "c_c2"], "stats": {"dano": 8, "recurso_regen": 2}},
        "c_p3": {"nombre": "Santidad", "descripcion": "+10% daño, -10% daño recibido", "rama": "puente", "pos": Vector2i(1, 3), "prereq": ["c_t4", "c_b4", "c_c4"], "stats": {"dano": 10, "armadura": 10}},
    },
    "druida": {
        "d_t1": {"nombre": "Chispa", "descripcion": "+8% daño", "rama": "elemento", "pos": Vector2i(0, 0), "prereq": [], "stats": {"dano": 8}},
        "d_t2": {"nombre": "Fuego", "descripcion": "+10% daño", "rama": "elemento", "pos": Vector2i(0, 1), "prereq": ["d_t1"], "stats": {"dano": 10}},
        "d_t3": {"nombre": "Hielo", "descripcion": "+10% daño", "rama": "elemento", "pos": Vector2i(0, 2), "prereq": ["d_t2"], "stats": {"dano": 10}},
        "d_t4": {"nombre": "Rayo", "descripcion": "+12% daño, +8% crítico", "rama": "elemento", "pos": Vector2i(0, 3), "prereq": ["d_t3"], "stats": {"dano": 12, "crit": 8}},
        "d_c1": {"nombre": "Foco", "descripcion": "+8% daño", "rama": "naturaleza", "pos": Vector2i(1, 0), "prereq": [], "stats": {"dano": 8}},
        "d_c2": {"nombre": "Carga rápida", "descripcion": "+3 carga/s", "rama": "naturaleza", "pos": Vector2i(1, 1), "prereq": ["d_c1"], "stats": {"recurso_regen": 3}},
        "d_c3": {"nombre": "Flujo", "descripcion": "-15% recarga de habilidades", "rama": "naturaleza", "pos": Vector2i(1, 2), "prereq": ["d_c2"], "stats": {"skill_cd": 15}},
        "d_c4": {"nombre": "Maestría", "descripcion": "+10% daño, +2 carga por golpe", "rama": "naturaleza", "pos": Vector2i(1, 3), "prereq": ["d_c3"], "stats": {"dano": 10, "recurso_ataque": 2}},
        "d_b1": {"nombre": "Piel de corteza", "descripcion": "-5% daño recibido", "rama": "forma", "pos": Vector2i(2, 0), "prereq": [], "stats": {"armadura": 5}},
        "d_b2": {"nombre": "Raíces", "descripcion": "+20 vida", "rama": "forma", "pos": Vector2i(2, 1), "prereq": ["d_b1"], "stats": {"vida": 20}},
        "d_b3": {"nombre": "Regeneración", "descripcion": "+2 PV/s", "rama": "forma", "pos": Vector2i(2, 2), "prereq": ["d_b2"], "stats": {"regen": 2}},
        "d_b4": {"nombre": "Tótem", "descripcion": "+15 vida, +2 PV/s", "rama": "forma", "pos": Vector2i(2, 3), "prereq": ["d_b3"], "stats": {"vida": 15, "regen": 2}},
        "d_p1": {"nombre": "Equilibrio", "descripcion": "+15 vida, +5% daño", "rama": "puente", "pos": Vector2i(1, 2), "prereq": ["d_t2", "d_c1"], "stats": {"vida": 15, "dano": 5}},
        "d_p2": {"nombre": "Elementalista", "descripcion": "+8% daño, +2 carga/s", "rama": "puente", "pos": Vector2i(1, 2), "prereq": ["d_b1", "d_c2"], "stats": {"dano": 8, "recurso_regen": 2}},
        "d_p3": {"nombre": "Avatar", "descripcion": "+12% daño, -10% daño recibido", "rama": "puente", "pos": Vector2i(1, 3), "prereq": ["d_t4", "d_b4", "d_c4"], "stats": {"dano": 12, "armadura": 10}},
    },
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
var nodos: Array[String] = []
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
    El mapa interconectado lo genera RunGenerator en una cuadrícula.
    La progresión del personaje (nivel, XP, puntos, árbol y equipo) persiste."""
    bioma = biome
    partida_actual = {"seed": seed_run, "iniciada": true}
    loot_total = 0
    mochila.clear()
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
    """Suma XP (bonificada por el árbol) y acumula niveles y puntos de árbol.
    La subida de nivel NO abre ningún modal: los puntos se gastan en la
    taberna, entre mazmorras."""
    var mult: float = 1.0 + stats_arbol().get("xp", 0) / 100.0
    xp += int(round(cantidad * mult))
    var necesaria: int = xp_necesaria()
    while xp >= necesaria:
        xp -= necesaria
        nivel += 1
        perk_puntos += 1
        necesaria = xp_necesaria()
    xp_cambio.emit(nivel, xp, necesaria)


func xp_necesaria() -> int:
    return 15 + (nivel - 1) * 10


# --- Árbol de clase -----------------------------------------------------------

func arbol_clase(id_clase: String = "") -> Dictionary:
    """Devuelve el árbol de la clase indicada (por defecto la actual)."""
    return ARBOLES.get(id_clase if id_clase != "" else clase, {})


func arbol_info() -> Dictionary:
    """El árbol de la clase actual con cada nodo anotado con su estado."""
    var arbol: Dictionary = arbol_clase()
    var info: Dictionary = {}
    for id_nodo in arbol:
        info[id_nodo] = arbol[id_nodo].duplicate()
        info[id_nodo]["id"] = id_nodo
        info[id_nodo]["desbloqueado"] = id_nodo in nodos
        info[id_nodo]["disponible"] = _prereq_ok(id_nodo, arbol)
    return info


func nodo_desbloqueado(id: String) -> bool:
    return id in nodos


func stats_arbol() -> Dictionary:
    """Suma las stats de todos los nodos desbloqueados de la clase actual."""
    var total: Dictionary = {}
    var arbol: Dictionary = arbol_clase()
    for id_nodo in nodos:
        var nodo: Dictionary = arbol.get(id_nodo, {})
        for k in nodo.get("stats", {}):
            total[k] = total.get(k, 0) + nodo.stats[k]
    return total


func desbloquear_nodo(id: String) -> bool:
    """Gasta un punto de árbol en un nodo si cumple los prerequisitos."""
    var arbol: Dictionary = arbol_clase()
    var nodo: Dictionary = arbol.get(id, {})
    if nodo.is_empty() or id in nodos or perk_puntos <= 0:
        return false
    if not _prereq_ok(id, arbol):
        return false
    nodos.append(id)
    perk_puntos -= 1
    perk_cambio.emit()
    return true


func nodos_raiz(id_clase: String = "") -> Array[String]:
    var res: Array[String] = []
    var arbol: Dictionary = arbol_clase(id_clase)
    for id_nodo in arbol:
        if arbol[id_nodo].get("prereq", []).is_empty():
            res.append(id_nodo)
    return res


func _prereq_ok(id_nodo: String, arbol: Dictionary) -> bool:
    for p in arbol.get(id_nodo, {}).get("prereq", []):
        if not (p in nodos):
            return false
    return true


# --- Inventario / equipo ------------------------------------------------------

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