class_name ItemFactory
extends RefCounted
## Fábrica de objetos (itemización Fase 2): bases + prefijos + sufijos.
## La rareza se deriva del nº de afijos: común (0), raro (prefijo), épico
## (prefijo + sufijo). Cada objeto lleva un uid único para gestionarlo.

const BASES := {
    "espada": {"slot": "arma", "stats": {"dano": 5}},
    "escudo": {"slot": "escudo", "stats": {"vida": 10, "armadura": 3}},
    "casco": {"slot": "casco", "stats": {"vida": 10, "armadura": 2}},
    "pechera": {"slot": "pechera", "stats": {"vida": 20, "armadura": 5}},
    "pantalones": {"slot": "pantalones", "stats": {"vida": 15, "armadura": 3}},
    "botas": {"slot": "botas", "stats": {"velocidad": 5}},
    "collar": {"slot": "collar", "stats": {"crit": 5}},
}
const PREFIJOS := {
    "filo": {"stats": {"dano": 8}, "nombre": "Filo"},
    "robusto": {"stats": {"vida": 20}, "nombre": "Robusto"},
    "veloz": {"stats": {"velocidad": 10}, "nombre": "Veloz"},
    "reflejos": {"stats": {"dash_cd": 15}, "nombre": "Reflejos"},
    "templado": {"stats": {"armadura": 10}, "nombre": "Templado"},
    "cazador": {"stats": {"crit": 8}, "nombre": "Cazador"},
}
const SUFIJOS := {
    "del_titan": {"stats": {"dano": 12}, "nombre": "del Titán"},
    "del_barbaro": {"stats": {"vida": 25}, "nombre": "del Bárbaro"},
    "del_viento": {"stats": {"velocidad": 10}, "nombre": "del Viento"},
    "de_acero": {"stats": {"armadura": 10}, "nombre": "de Acero"},
    "del_cazador": {"stats": {"crit": 12}, "nombre": "del Cazador"},
}
const NOMBRES_BASE := {
    "espada": "Espada",
    "escudo": "Escudo",
    "casco": "Yelmo",
    "pechera": "Coraza",
    "pantalones": "Grebas",
    "botas": "Botas",
    "collar": "Collar",
}

static var _contador_uid: int = 0


func crear_aleatorio(rareza: String) -> Dictionary:
    var base_id: String = BASES.keys().pick_random()
    var prefijo: String = ""
    var sufijo: String = ""
    if rareza != "comun":
        prefijo = PREFIJOS.keys().pick_random()
        if rareza == "epico":
            sufijo = SUFIJOS.keys().pick_random()
    return crear(base_id, prefijo, sufijo)


func crear(base_id: String, prefijo: String, sufijo: String) -> Dictionary:
    _contador_uid += 1
    var base: Dictionary = BASES[base_id]
    var stats: Dictionary = base.get("stats", {}).duplicate()
    var nombre: String = NOMBRES_BASE[base_id]
    if prefijo != "":
        var p: Dictionary = PREFIJOS[prefijo]
        for k in p.stats:
            stats[k] = stats.get(k, 0) + p.stats[k]
        nombre = "%s %s" % [p.nombre, nombre]
    if sufijo != "":
        var s: Dictionary = SUFIJOS[sufijo]
        for k in s.stats:
            stats[k] = stats.get(k, 0) + s.stats[k]
        nombre = "%s %s" % [nombre, s.nombre]
    var rareza: String = "comun" if prefijo == "" else ("epico" if sufijo != "" else "raro")
    return {
        "uid": _contador_uid,
        "base": base_id,
        "slot": base.slot,
        "nombre": nombre,
        "raridad": rareza,
        "stats": stats,
    }