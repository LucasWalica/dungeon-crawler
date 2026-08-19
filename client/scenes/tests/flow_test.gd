extends Node
## Test end-to-end del flujo de lobby (Fase 3).
## Conecta, crea party, lista mazmorras, inicia una y verifica que la run se
## genera con el seed y el bioma del servidor.

func _ready() -> void:
    NetworkManager.error_servidor.connect(func(msg: String):
        print("ERROR SERVIDOR: ", msg)
        get_tree().quit(1))
    NetworkManager.conectado.connect(_on_conectado)
    NetworkManager.party_actualizada.connect(_on_party)
    NetworkManager.dungeons_recibidas.connect(_on_dungeons)
    NetworkManager.dungeon_iniciada.connect(_on_dungeon_iniciada)
    NetworkManager.conectar()
    get_tree().create_timer(12.0).timeout.connect(func():
        print("TEST TIMEOUT (no se completó el flujo)")
        get_tree().quit(1))

func _on_conectado() -> void:
    print("Conectado, creando party...")
    await get_tree().create_timer(0.5).timeout
    NetworkManager.crear_party()

func _on_party(party_id: String, miembros: Array, lider: String) -> void:
    print("Party actualizada: %s miembros=%d" % [party_id, miembros.size()])
    if miembros.size() >= 1 and party_id != "":
        await get_tree().create_timer(0.5).timeout
        NetworkManager.pedir_dungeons()

func _on_dungeons(dungeons: Array) -> void:
    print("Dungeons recibidas: ", dungeons.size())
    assert(dungeons.size() >= 1)
    var d: Dictionary = dungeons[0]
    print("Iniciando: %s (seed=%d, biome=%s)" % [d.label, int(d.seed), d.biome])
    NetworkManager.iniciar_dungeon(int(d.seed))

func _on_dungeon_iniciada(seed: int, biome: String, biome_nombre: String) -> void:
    print("Dungeon iniciada: seed=%d biome=%s" % [seed, biome])
    GameManager.iniciar_run(seed, biome)
    assert(GameManager.run.size() == RunGenerator.GRID.x * RunGenerator.GRID.y, "salas de la cuadrícula")
    assert(GameManager.bioma == biome, "bioma aplicado")
    assert(_todas_alcanzables(), "todas las salas deben ser alcanzables desde el inicio")
    assert(GameManager.run.has(GameManager.jefe) and GameManager.jefe != GameManager.sala_actual, "sala del jefe")
    print("RUN GENERADA OK: %d salas conectadas en %s" % [GameManager.run.size(), GameManager.bioma])
    print("FLOW TEST PASS")
    get_tree().quit(0)


func _todas_alcanzables() -> bool:
    var dist := {}
    dist[GameManager.sala_actual] = true
    var cola: Array[Vector2i] = [GameManager.sala_actual]
    while not cola.is_empty():
        var c: Vector2i = cola.pop_front()
        for v in GameManager.run[c].vecinos:
            if not dist.has(v):
                dist[v] = true
                cola.append(v)
    return dist.size() == GameManager.run.size()