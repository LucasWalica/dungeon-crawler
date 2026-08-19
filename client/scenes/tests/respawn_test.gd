extends Node
## Test de muerte y respawn del jugador: al morir se oculta, se cura y vuelve
## a la sala actual con la colisión restaurada.

func _ready() -> void:
    get_tree().create_timer(20.0).timeout.connect(func():
        print("RESPAWN TEST TIMEOUT")
        get_tree().quit(1))
    GameManager.iniciar_run(111)
    var room: Node2D = load("res://scenes/run/room.tscn").instantiate()
    add_child(room)
    await get_tree().process_frame
    await get_tree().process_frame

    var vida_max: int = room.player.health.maximo
    room.player.tomar_dano(9999, room.player.global_position + Vector2(50, 0))
    await get_tree().process_frame
    await get_tree().process_frame
    assert(room.player.estado == "muerto", "el jugador debe quedar muerto")
    assert(not room.player.visible, "el jugador debe ocultarse al morir")
    assert(room.player.get_collision_layer() == 0, "sin colisión al morir")

    await get_tree().create_timer(2.0).timeout
    assert(room.player.visible, "el jugador debe reaparecer")
    assert(room.player.health.actual == vida_max, "vida restaurada al máximo")
    assert(room.player.estado == "idle", "estado idle tras reaparecer")
    assert(room.player.get_collision_layer() == 1, "colisión restaurada")
    assert(room.player.get_collision_mask() == 4, "máscara restaurada")
    print("RESPAWN OK: vida %d/%d" % [room.player.health.actual, vida_max])

    print("RESPAWN TEST PASS")
    get_tree().quit(0)