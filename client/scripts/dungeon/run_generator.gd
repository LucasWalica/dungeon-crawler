class_name RunGenerator
extends RefCounted
## Genera el grafo de salas de una run a partir de una seed (Fase 2).
## El servidor manda la seed y el bioma; aquí se deriva todo de forma
## determinista: tipos de sala (60% combate / 25% evento-tienda / 15% élite),
## boss garantizado al final y composición de enemigos escalada por profundidad.

const TOTAL_SALAS: int = 14

## Paletas por bioma (id -> colores de suelo, pared y pilares).
const BIOMAS := {
    "cripta": {
        "nombre": "Cripta",
        "suelo": Color(0.16, 0.16, 0.2),
        "pared": Color(0.24, 0.24, 0.29),
        "pilar": Color(0.3, 0.28, 0.32),
    },
    "bosque": {
        "nombre": "Bosque sombrío",
        "suelo": Color(0.1, 0.22, 0.14),
        "pared": Color(0.16, 0.3, 0.2),
        "pilar": Color(0.28, 0.24, 0.16),
    },
    "abismo": {
        "nombre": "Abismo de fuego",
        "suelo": Color(0.22, 0.12, 0.1),
        "pared": Color(0.3, 0.16, 0.13),
        "pilar": Color(0.4, 0.22, 0.14),
    },
}

var salas: Array[Dictionary] = []


func generar(seed_run: int, bioma: String = "cripta") -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_run
    salas.clear()
    for i in range(TOTAL_SALAS):
        var profundidad: int = i + 1
        var tipo: String = _tipo_sala(profundidad, rng)
        salas.append({
            "id": i,
            "tipo": tipo,
            "profundidad": profundidad,
            "bioma": bioma,
            "bioma_nombre": BIOMAS.get(bioma, BIOMAS["cripta"]).get("nombre", "Cripta"),
            "enemigos": _composicion(tipo, profundidad, rng, bioma),
        })
    # Jefe garantizado en la última sala.
    salas[TOTAL_SALAS - 1]["tipo"] = "boss"
    salas[TOTAL_SALAS - 1]["enemigos"] = [{"tipo": "boss", "cantidad": 1}]
    # Estructura asegurada: 2 élites y 1 tienda en posiciones fijas.
    salas[4]["tipo"] = "elite"
    salas[4]["enemigos"] = _composicion("elite", 5, rng, bioma)
    salas[9]["tipo"] = "elite"
    salas[9]["enemigos"] = _composicion("elite", 10, rng, bioma)
    salas[6]["tipo"] = "shop"
    salas[6]["enemigos"] = _composicion("shop", 7, rng, bioma)


func _tipo_sala(profundidad: int, rng: RandomNumberGenerator) -> String:
    if profundidad == 1:
        return "combat"
    var r: float = rng.randf()
    if r < 0.7:
        return "combat"
    elif r < 0.87:
        return "event" if rng.randf() < 0.5 else "shop"
    else:
        return "elite"


func _composicion(tipo: String, profundidad: int, rng: RandomNumberGenerator, bioma: String) -> Array:
    var lista: Array = []
    match tipo:
        "combat":
            var n: int = clampi(2 + profundidad / 2, 3, 8)
            lista.append({"tipo": "slime", "cantidad": maxi(n / 2, 1)})
            if profundidad >= 2:
                lista.append({"tipo": "archer", "cantidad": maxi(n / 3, 1)})
            # El bioma modula la aparición de bruto (más en la cripta).
            var prob_bruto: float = 0.5 if bioma == "cripta" else 0.35
            if profundidad >= 5 and rng.randf() < prob_bruto:
                lista.append({"tipo": "brute", "cantidad": 1})
        "elite":
            lista.append({"tipo": "brute", "cantidad": 2})
            lista.append({"tipo": "archer", "cantidad": 2})
        "event":
            # Sala de evento: pocos enemigos (aquí irán cofres/recompensas).
            lista.append({"tipo": "slime", "cantidad": 2})
        "shop":
            lista.append({"tipo": "slime", "cantidad": 1})
        "boss":
            lista.append({"tipo": "boss", "cantidad": 1})
    return lista