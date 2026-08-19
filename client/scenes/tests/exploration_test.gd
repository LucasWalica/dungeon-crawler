extends Node
## Test de exploración del mapa interconectado: niebla, detección de sala por
## posición, spawn de enemigos al entrar y actualización del minimapa.

func _ready() -> void:
    get_tree().create_timer(20.0).timeout.connect(func():
        print("EXPLORATION TEST TIMEOUT")
        get_tree().quit(1))
    GameManager.iniciar_run(777, "bosque")
    var room: Node2D = load("res://scenes/run/room.tscn").instantiate()
    add_child(room)
    await get_tree().process_frame
    await get_tree().process_frame
    room.player.health.invulnerable = true

    var inicio: Vector2i = GameManager.sala_actual
    assert(GameManager.run[inicio].explorada, "el inicio debe estar explorado")
    assert(not room._covers_por_sala[inicio].visible, "la niebla del inicio debe estar quitada")

    var vecino: Vector2i = GameManager.run[inicio].vecinos[0]
    assert(not GameManager.run[vecino].explorada, "el vecino no debe estar explorado")
    assert(room._covers_por_sala[vecino].visible, "la niebla del vecino debe taparlo")

    room.player.global_position = Vector2(vecino) * 900.0
    await get_tree().process_frame
    await get_tree().process_frame
    assert(GameManager.sala_actual == vecino, "debe entrar en la sala vecina (%s)" % vecino)
    assert(GameManager.run[vecino].explorada, "el vecino debe quedar explorado")
    assert(not room._covers_por_sala[vecino].visible, "la niebla del vecino debe quitarse al entrar")
    if GameManager.run[vecino].get("enemigos", []).size() > 0:
        assert(room._restantes.get(vecino, 0) > 0, "deben spawnear los enemigos de la sala")

    # Las demás salas siguen con niebla.
    var otras_con_niebla: int = 0
    for pos in GameManager.run:
        if not GameManager.run[pos].explorada and room._covers_por_sala[pos].visible:
            otras_con_niebla += 1
    assert(otras_con_niebla == GameManager.run.size() - 2, "el resto de salas con niebla (%d)" % otras_con_niebla)
    print("EXPLORACION OK: niebla, detección de sala y spawn")

    print("EXPLORATION TEST PASS")
    get_tree().quit(0)