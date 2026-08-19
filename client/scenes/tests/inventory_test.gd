extends Node
## Test de inventario: añadir objetos, equipar (stats), extraer a fragmentos y
## pausa/despausa. Regresión del bug: Esc cierra el inventario aunque el árbol
## esté pausado (Room usa PROCESS_MODE_ALWAYS).

func _ready() -> void:
    get_tree().create_timer(20.0).timeout.connect(func():
        print("INVENTORY TEST TIMEOUT")
        get_tree().quit(1))
    GameManager.iniciar_run(555)
    var room: Node2D = load("res://scenes/run/room.tscn").instantiate()
    add_child(room)
    await get_tree().process_frame
    await get_tree().process_frame

    assert(room.process_mode == Node.PROCESS_MODE_ALWAYS, "Room debe procesar siempre (bug de Esc)")

    GameManager.anadir_item({"uid": 1, "nombre": "Espada", "raridad": "raro", "slot": "arma", "stats": {"dano": 5}})
    GameManager.anadir_item({"uid": 2, "nombre": "Casco", "raridad": "comun", "slot": "casco", "stats": {"vida": 10}})
    room._actualizar_hud_mochila()
    assert(room.hud_mochila.text == "Bolsa: 2/12", "HUD de mochila actualizado")

    await _pulsar(room, "inventory")
    assert(get_tree().paused, "abrir el inventario debe pausar")
    assert(room.inv_layer.visible, "el inventario debe ser visible")
    assert(room.inv_items.get_child_count() == 2, "dos objetos listados")

    room._equipar_item(1)
    assert(GameManager.equipadas["arma"].get("uid") == 1, "el arma debe equiparse")
    assert(GameManager.mochila.size() == 1, "la mochila debe quedarse con el casco")
    assert(GameManager.stats_equipadas().dano == 5, "las stats del arma deben aplicarse")

    room._extraer_todo()
    assert(GameManager.fragmentos >= 1, "se deben obtener fragmentos")
    assert(GameManager.mochila.is_empty(), "la mochila debe quedar vacía tras extraer")
    await get_tree().process_frame
    assert(room.inv_items.get_child_count() == 0, "la lista debe refrescarse")

    # Cerrar con Esc: aunque el árbol esté pausado, Room procesa siempre.
    await _pulsar(room, "ui_cancel")
    assert(not get_tree().paused, "Esc debe cerrar el inventario y despausar (bug corregido)")
    assert(not room.inv_layer.visible, "el inventario debe cerrarse")

    # El mismo flujo con el panel de estado (Tab): abrir y cerrar.
    await _pulsar(room, "status")
    assert(room.status_layer.visible, "Tab abre el panel de personaje")
    await _pulsar(room, "status")
    assert(not room.status_layer.visible, "Tab cierra el panel de personaje")

    print("INVENTORY OK: equipar, extraer, pausa y cierre por teclado")
    print("INVENTORY TEST PASS")
    get_tree().quit(0)


func _pulsar(room: Node, accion: String) -> void:
    Input.action_press(accion)
    await get_tree().process_frame
    await get_tree().process_frame
    Input.action_release(accion)
    await get_tree().process_frame
    await get_tree().process_frame