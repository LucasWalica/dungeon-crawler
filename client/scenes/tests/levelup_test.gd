extends Node
## Test de subida de nivel: mata enemigos uno a uno (el modal de perks se abre
## entre muertes), verifica la pausa/despausa y que la sala se limpia. Después
## simula una subida masiva (XP de jefe) con varias peticiones de perks.

func _ready() -> void:
    get_tree().create_timer(25.0).timeout.connect(func():
        print("LEVELUP TEST TIMEOUT")
        get_tree().quit(1))
    GameManager.iniciar_run(4242, "bosque")
    var room: Node2D = load("res://scenes/run/room.tscn").instantiate()
    add_child(room)
    await get_tree().process_frame
    await get_tree().process_frame
    room.player.health.invulnerable = true

    var celda: Vector2i = Vector2i.ZERO
    var mejor: int = -1
    for pos in GameManager.run:
        if GameManager.run[pos].tipo == "combat" and int(GameManager.run[pos].profundidad) > mejor:
            mejor = int(GameManager.run[pos].profundidad)
            celda = pos
    room.player.global_position = Vector2(celda) * 900.0
    await get_tree().process_frame
    await get_tree().process_frame

    var enemigos: Array = room.get_node("Enemies").get_children().duplicate()
    assert(enemigos.size() >= 4, "la sala de combate debe estar poblada (>=4), hay %d" % enemigos.size())
    print("SALA POBLADA: %d enemigos en combate (prof %d)" % [enemigos.size(), mejor])

    # Muertes espaciadas: el modal se abre en medio del combate.
    for i in range(enemigos.size()):
        var e = enemigos[i]
        if not is_instance_valid(e):
            continue
        e.recibir_dano(99999, e.global_position + Vector2(40, 0))
        await get_tree().create_timer(0.55).timeout
        while GameManager.perk_puntos > 0:
            assert(room.perk_layer.visible, "el modal de perks debe estar abierto al subir de nivel")
            assert(get_tree().paused, "el árbol debe pausarse con el modal abierto")
            room._seleccionar_perk(0)
            await get_tree().process_frame
    assert(room._restantes.get(celda, 0) == 0, "la sala debe quedar despejada")
    assert(GameManager.run[celda].limpiada, "la sala debe marcarse limpiada")
    assert(not get_tree().paused, "el juego debe despausar al agotar los perks")
    assert(not room.perk_layer.visible, "el modal debe cerrarse")
    print("SUBIDA DE NIVEL ESPACIADA OK (nivel %d)" % GameManager.nivel)

    # Subida masiva (XP de jefe, 150): varios niveles seguidos.
    GameManager.xp = 0
    var nivel_antes: int = GameManager.nivel
    GameManager.anadir_xp(150)
    await get_tree().process_frame
    assert(GameManager.nivel - nivel_antes >= 2, "150 XP deben subir varios niveles")
    assert(room.perk_layer.visible and get_tree().paused, "la subida masiva abre el modal")
    var elecciones: int = 0
    while GameManager.perk_puntos > 0:
        room._seleccionar_perk(0)
        elecciones += 1
        await get_tree().process_frame
    assert(not get_tree().paused, "despausa tras elegir todos los perks")
    assert(elecciones >= 2, "se deben poder elegir todos los perks acumulados (%d)" % elecciones)
    print("SUBIDA MASIVA OK (%d niveles, %d perks)" % [GameManager.nivel - nivel_antes, elecciones])

    print("LEVELUP TEST PASS")
    get_tree().quit(0)