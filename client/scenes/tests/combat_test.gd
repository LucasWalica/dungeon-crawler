extends Node
## Test de combate completo: golpe melee con hitbox, giro, limpieza de una
## sala de combate (XP + recompensa) y apertura automática del modal de perks.

const SlimeScene: PackedScene = preload("res://scenes/enemies/slime.tscn")

func _ready() -> void:
    get_tree().create_timer(20.0).timeout.connect(func():
        print("COMBAT TEST TIMEOUT")
        get_tree().quit(1))
    GameManager.iniciar_run(4242, "cripta")
    var room: Node2D = load("res://scenes/run/room.tscn").instantiate()
    add_child(room)
    await get_tree().process_frame
    await get_tree().process_frame
    room.player.health.invulnerable = true

    # --- Golpe melee (hitbox del combo) ---
    var slime: CharacterBody2D = SlimeScene.instantiate()
    room.add_child(slime)
    slime.global_position = room.player.global_position + Vector2(120, 0)
    slime.escalar(1)
    var hp_inicial: int = slime.health.maximo
    room.player.facing = Vector2.RIGHT
    room.player._paso_combo = 0
    room.player._empezar_ataque()
    # El slime se mueve hacia el jugador (como en combate real): entra en la hitbox.
    await get_tree().physics_frame
    slime.global_position = room.player.global_position + Vector2(40, 0)
    await get_tree().physics_frame
    await get_tree().physics_frame
    assert(slime.health.actual < hp_inicial, "el golpe debe hacer daño (era %d/%d)" % [slime.health.actual, hp_inicial])
    print("MELEE HIT OK: %d/%d" % [slime.health.actual, hp_inicial])
    # Dejamos terminar la animación de ataque antes del siguiente test.
    slime.queue_free()
    await get_tree().create_timer(0.3).timeout

    # --- Giro: daña a varios enemigos a la vez ---
    # Se colocan FUERA del radio (60) y persiguen al jugador, cruzando el borde
    # con movimiento físico: body_entered dispara de forma fiable.
    var s1: CharacterBody2D = SlimeScene.instantiate()
    var s2: CharacterBody2D = SlimeScene.instantiate()
    room.add_child(s1)
    room.add_child(s2)
    s1.global_position = room.player.global_position + Vector2(65, 0)
    s2.global_position = room.player.global_position + Vector2(-65, 0)
    room.player._empezar_giro()
    for i in 8:
        await get_tree().physics_frame
    assert(s1.health.actual < s1.health.maximo, "el giro daña al enemigo 1 (%d/%d)" % [s1.health.actual, s1.health.maximo])
    assert(s2.health.actual < s2.health.maximo, "el giro daña al enemigo 2 (%d/%d)" % [s2.health.actual, s2.health.maximo])
    print("GIRO HIT OK: %d/%d y %d/%d" % [s1.health.actual, s1.health.maximo, s2.health.actual, s2.health.maximo])

    # --- Limpiar una sala de combate ---
    var celda: Vector2i = Vector2i.ZERO
    for pos in GameManager.run:
        if GameManager.run[pos].tipo == "combat":
            celda = pos
            break
    room.player.global_position = Vector2(celda) * 900.0
    await get_tree().process_frame
    await get_tree().process_frame
    assert(GameManager.sala_actual == celda, "debe entrar en la sala de combate")
    var total: int = room._restantes.get(celda, 0)
    assert(total >= 1, "la sala de combate debe tener enemigos (%d)" % total)
    print("SALA DE COMBATE EXPLORADA: %d enemigos" % total)

    for enemigo in room.get_node("Enemies").get_children():
        enemigo.recibir_dano(99999, enemigo.global_position + Vector2(40, 0))
    await get_tree().create_timer(1.2).timeout
    assert(room._restantes.get(celda, -1) == 0, "la sala debe quedar despejada")
    assert(GameManager.run[celda].limpiada, "la sala debe marcarse como limpiada")
    print("SALA DESPEJADA OK")

    # Si subir de nivel abrió el modal de perks, elegimos todos los pendientes.
    while GameManager.perk_puntos > 0:
        assert(room.perk_layer.visible, "el modal de perks debe estar abierto al subir de nivel")
        room._seleccionar_perk(0)
        await get_tree().process_frame
    assert(not get_tree().paused, "al agotar los puntos el juego debe despausar")
    print("PERK MODAL OK (pausa/despausa)")

    print("COMBAT TEST PASS")
    get_tree().quit(0)