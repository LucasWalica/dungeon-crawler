class_name RunGenerator
extends RefCounted
## Genera un mapa de mazmorra interconectado a partir de una seed (Fase 2).
##
## En vez de una secuencia lineal, la run es una cuadrícula de salas unidas
## por pasajes abiertos (árbol de expansión + algunos bucles). El servidor
## manda la seed y el bioma; aquí se deriva todo de forma determinista:
## tipos de sala según la distancia al inicio (combate/élite/tienda/tesoro/
## evento), jefe en la sala más lejana y composición de enemigos escalada.

const GRID := Vector2i(5, 5)
const ROOM_SIZE: float = 900.0
const MITAD: float = ROOM_SIZE / 2.0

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

## Direcciones cardinales para vecinos.
const DIRS: Array[Vector2i] = [
    Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
]

var salas: Dictionary = {}   # Vector2i -> config de sala
var inicio: Vector2i = Vector2i(2, 2)
var jefe: Vector2i = Vector2i(2, 2)


func generar(seed_run: int, bioma: String = "cripta") -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_run
    salas.clear()
    inicio = Vector2i(GRID.x / 2, GRID.y / 2)

    var adyacencia: Dictionary = _generar_grafo(rng)
    var dist: Dictionary = _bfs(inicio, adyacencia)
    jefe = _celda_mas_lejana(dist)

    # Tipos: 2 élites y 1 tienda entre las salas más profundas (sin el jefe).
    var profundas: Array = dist.keys().filter(func(c: Vector2i) -> bool:
        return c != inicio and c != jefe and dist[c] >= 2)
    profundas.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
        return dist[a] > dist[b])

    var tipos := {}
    for i in range(mini(2, profundas.size())):
        tipos[profundas[i]] = "elite"
    if profundas.size() > 2:
        tipos[profundas[2]] = "shop"

    var elites_puestos: int = mini(2, profundas.size())
    var shop_puesta: bool = profundas.size() > 2

    for celda in dist.keys():
        var tipo: String = "combat"
        var cofre: bool = false
        if celda == inicio:
            tipo = "start"
            cofre = true
        elif celda == jefe:
            tipo = "boss"
        elif tipos.get(celda, "") == "elite":
            tipo = "elite"
        elif tipos.get(celda, "") == "shop":
            tipo = "shop"
        else:
            var r: float = rng.randf()
            if r < 0.22:
                tipo = "treasure"
                cofre = true
            elif r < 0.38:
                tipo = "event"
                cofre = true
            elif r < 0.55:
                cofre = true
        salas[celda] = {
            "pos": celda,
            "tipo": tipo,
            "profundidad": dist[celda] + 1,
            "bioma": bioma,
            "bioma_nombre": BIOMAS.get(bioma, BIOMAS["cripta"]).get("nombre", "Cripta"),
            "vecinos": adyacencia[celda],
            "enemigos": _composicion(tipo, dist[celda] + 1, rng, bioma),
            "cofre": cofre,
            "limpiada": false,
            "explorada": false,
        }

    # Sanidad: si faltó la tienda por falta de salas profundas, forzamos una.
    if not shop_puesta:
        for celda in dist.keys():
            if celda != inicio and celda != jefe and salas[celda].tipo != "elite":
                salas[celda].tipo = "shop"
                salas[celda].enemigos = _composicion("shop", dist[celda] + 1, rng, bioma)
                break


## Árbol de expansión aleatorio desde el inicio + bucles extra para exploración.
func _generar_grafo(rng: RandomNumberGenerator) -> Dictionary:
    var adyacencia: Dictionary = {}
    for x in range(GRID.x):
        for y in range(GRID.y):
            adyacencia[Vector2i(x, y)] = []
    var en_arbol := {}
    en_arbol[inicio] = true
    var pila: Array[Vector2i] = [inicio]
    while not pila.is_empty():
        var celda: Vector2i = pila.back()
        var vecinos: Array[Vector2i] = _vecinos(celda)
        _mezclar(vecinos, rng)
        var movido: bool = false
        for v in vecinos:
            if not en_arbol.has(v):
                en_arbol[v] = true
                adyacencia[celda].append(v)
                adyacencia[v].append(celda)
                pila.append(v)
                movido = true
                break
        if not movido:
            pila.pop_back()
    # Bucles: algunos pasajes extra entre salas ya conectadas.
    for celda in adyacencia.keys():
        if rng.randf() < 0.3:
            for v in _vecinos(celda):
                if v != celda and adyacencia.has(v) and not (v in adyacencia[celda]):
                    adyacencia[celda].append(v)
                    adyacencia[v].append(celda)
                    break
    return adyacencia


func _vecinos(celda: Vector2i) -> Array[Vector2i]:
    var res: Array[Vector2i] = []
    for d in DIRS:
        var v: Vector2i = celda + d
        if v.x >= 0 and v.x < GRID.x and v.y >= 0 and v.y < GRID.y:
            res.append(v)
    return res


func _bfs(origen: Vector2i, adyacencia: Dictionary) -> Dictionary:
    var dist := {}
    dist[origen] = 0
    var cola: Array[Vector2i] = [origen]
    while not cola.is_empty():
        var c: Vector2i = cola.pop_front()
        for v in adyacencia[c]:
            if not dist.has(v):
                dist[v] = dist[c] + 1
                cola.append(v)
    return dist


func _celda_mas_lejana(dist: Dictionary) -> Vector2i:
    var mejor: Vector2i = inicio
    var mejor_dist: int = -1
    for c in dist.keys():
        if dist[c] > mejor_dist:
            mejor_dist = dist[c]
            mejor = c
    return mejor


func _mezclar(arr: Array, rng: RandomNumberGenerator) -> void:
    for i in range(arr.size() - 1, 0, -1):
        var j: int = rng.randi_range(0, i)
        var tmp = arr[i]
        arr[i] = arr[j]
        arr[j] = tmp


func _composicion(tipo: String, profundidad: int, rng: RandomNumberGenerator, bioma: String) -> Array:
    var lista: Array = []
    match tipo:
        "start":
            pass
        "combat":
            # Salas bien pobladas: 4 enemigos en las primeras y hasta ~9 en las
            # profundas, mezclando cuerpo a cuerpo, arqueros y un bruto.
            var total: int = clampi(4 + profundidad / 2, 4, 9)
            var slimes: int = total
            var archers: int = 0
            var brutos: int = 0
            if profundidad >= 2:
                archers = clampi(int(total / 3.0), 1, 3)
                slimes = maxi(total - archers, 1)
            var prob_bruto: float = 0.5 if bioma == "cripta" else 0.35
            if profundidad >= 4 and rng.randf() < prob_bruto:
                brutos = 1
                slimes = maxi(slimes - 1, 1)
            lista.append({"tipo": "slime", "cantidad": slimes})
            if archers > 0:
                lista.append({"tipo": "archer", "cantidad": archers})
            if brutos > 0:
                lista.append({"tipo": "brute", "cantidad": brutos})
        "elite":
            lista.append({"tipo": "brute", "cantidad": 2})
            lista.append({"tipo": "archer", "cantidad": 2})
            lista.append({"tipo": "slime", "cantidad": 2})
        "treasure":
            lista.append({"tipo": "slime", "cantidad": 2})
        "event":
            lista.append({"tipo": "slime", "cantidad": 3})
        "shop":
            lista.append({"tipo": "slime", "cantidad": 1})
        "boss":
            lista.append({"tipo": "boss", "cantidad": 1})
    return lista