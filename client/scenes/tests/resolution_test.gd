extends Node
## Test de resolución 1920x1080: el viewport es 1920x1080 y todos los elementos
## de la UI (HUD de la mazmorra y paneles de la taberna) quedan dentro de pantalla.

func _ready() -> void:
    get_tree().create_timer(20.0).timeout.connect(func():
        print("RESOLUTION TEST TIMEOUT")
        get_tree().quit(1))
    var vp: Vector2 = get_viewport().get_visible_rect().size
    assert(vp == Vector2(1920, 1080), "viewport debe ser 1920x1080, era %s" % vp)
    print("VIEWPORT OK: %s" % vp)

    GameManager.iniciar_run(999)
    var room: Node2D = load("res://scenes/run/room.tscn").instantiate()
    add_child(room)
    await get_tree().process_frame
    await get_tree().process_frame

    for node in room.get_node("HUD").get_children():
        if node is Control:
            var rect: Rect2 = node.get_global_rect()
            assert(rect.position.x >= 0.0 and rect.end.x <= 1920.0,
                "HUD %s fuera de pantalla en X: %s" % [node.name, rect])
            assert(rect.position.y >= 0.0 and rect.end.y <= 1080.0,
                "HUD %s fuera de pantalla en Y: %s" % [node.name, rect])
    for layer in [room.get_node("StatusLayer"), room.get_node("PerkLayer"), room.get_node("InventoryLayer")]:
        layer.show()
        await get_tree().process_frame
        for node in layer.get_children():
            if node is Control:
                var r: Rect2 = node.get_global_rect()
                assert(r.end.x <= 1920.0 and r.end.y <= 1080.0 and r.position.x >= 0.0 and r.position.y >= 0.0,
                    "panel %s/%s fuera de pantalla: %s" % [layer.name, node.name, r])
        layer.hide()
    print("HUD + PANELES DENTRO DE 1920x1080 OK")

    var taberna: Node2D = load("res://scenes/taberna/taberna.tscn").instantiate()
    add_child(taberna)
    await get_tree().process_frame
    await get_tree().process_frame
    for path in ["UI/Root/PartyPanel", "UI/Root/BoardPanel", "UI/Root/TopBar", "UI/Root/Toast", "UI/Root/HintLabel"]:
        var c: Control = taberna.get_node(path)
        var r: Rect2 = c.get_global_rect()
        assert(r.position.x >= 0.0 and r.end.x <= 1920.0 and r.position.y >= 0.0 and r.end.y <= 1080.0,
            "taberna %s fuera de pantalla: %s" % [path, r])
    print("TABERNA DENTRO DE 1920x1080 OK")

    print("RESOLUTION TEST PASS")
    get_tree().quit(0)