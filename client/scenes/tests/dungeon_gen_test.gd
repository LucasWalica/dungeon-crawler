extends Node
## Test del generador de mazmorra interconectada.
## Verifica para varias seeds: tamaño de cuadrícula, conectividad total,
## simetría de vecinos, presencia del jefe y cofres en las salas adecuadas.

func _ready() -> void:
    for seed_run in range(1, 15):
        GameManager.iniciar_run(seed_run, ["cripta", "bosque", "abismo"][seed_run % 3])
        assert(GameManager.run.size() == RunGenerator.GRID.x * RunGenerator.GRID.y,
            "seed %d: tamaño de cuadrícula" % seed_run)
        assert(_todas_alcanzables(), "seed %d: conectividad total" % seed_run)
        assert(_vecinos_validos(), "seed %d: vecinos simétricos y válidos" % seed_run)
        assert(GameManager.jefe != GameManager.sala_actual and GameManager.run[GameManager.jefe].tipo == "boss",
            "seed %d: sala del jefe" % seed_run)

        var elites: int = 0
        var tiendas: int = 0
        var cofres: int = 0
        for pos in GameManager.run:
            var cfg: Dictionary = GameManager.run[pos]
            if cfg.tipo == "elite":
                elites += 1
            elif cfg.tipo == "shop":
                tiendas += 1
            if cfg.cofre:
                cofres += 1
        assert(elites >= 1 and elites <= 2, "seed %d: élites (%d)" % [seed_run, elites])
        assert(tiendas >= 1, "seed %d: tienda (%d)" % [seed_run, tiendas])
        assert(cofres >= 2, "seed %d: cofres (%d)" % [seed_run, cofres])
        assert(GameManager.run[GameManager.sala_actual].tipo == "start", "seed %d: sala inicial" % seed_run)

    print("DUNGEON GEN TEST PASS")
    get_tree().quit(0)


func _todas_alcanzables() -> bool:
    var visto := {}
    visto[GameManager.sala_actual] = true
    var cola: Array[Vector2i] = [GameManager.sala_actual]
    while not cola.is_empty():
        var c: Vector2i = cola.pop_front()
        for v in GameManager.run[c].vecinos:
            if not visto.has(v):
                visto[v] = true
                cola.append(v)
    return visto.size() == GameManager.run.size()


func _vecinos_validos() -> bool:
    for pos in GameManager.run:
        var cfg: Dictionary = GameManager.run[pos]
        for v in cfg.vecinos:
            if not GameManager.run.has(v):
                return false
            if not (pos in GameManager.run[v].vecinos):
                return false
    return true