extends Node
## Test de dash (i-frames) y giro: invulnerabilidad durante el dash, recarga,
## y el giro daña a todos los enemigos dentro del radio.

const SlimeScene: PackedScene = preload("res://scenes/enemies/slime.tscn")

func _ready() -> void:
    get_tree().create_timer(20.0).timeout.connect(func():
        print("DASH TEST TIMEOUT")
        get_tree().quit(1))
    GameManager.iniciar_run(333)
    var room: Node2D = load("res://scenes/run/room.tscn").instantiate()
    add_child(room)
    await get_tree().process_frame
    await get_tree().process_frame

    var player: CharacterBody2D = room.player
    player.facing = Vector2.RIGHT
    player._empezar_dash()
    await get_tree().process_frame
    assert(not player.dash_disponible, "el dash entra en cooldown")
    assert(player.health.invulnerable, "i-frames durante el dash")
    var hp: int = player.health.actual
    player.tomar_dano(50, player.global_position + Vector2(40, 0))
    await get_tree().process_frame
    assert(player.health.actual == hp, "no debe recibir daño durante el dash")

    await get_tree().create_timer(1.5).timeout
    assert(player.dash_disponible, "el dash debe recargarse")
    assert(not player.health.invulnerable, "vuelve a ser vulnerable tras el dash")

    # Giro: dos slimes alrededor del jugador, fuera del radio (60) para que
    # crucen el borde con movimiento físico (body_entered fiable).
    var s1: CharacterBody2D = SlimeScene.instantiate()
    var s2: CharacterBody2D = SlimeScene.instantiate()
    room.add_child(s1)
    room.add_child(s2)
    s1.global_position = player.global_position + Vector2(65, 0)
    s2.global_position = player.global_position + Vector2(0, -65)
    player._empezar_giro()
    for i in 8:
        await get_tree().physics_frame
    assert(s1.health.actual < s1.health.maximo, "el giro daña al slime 1")
    assert(s2.health.actual < s2.health.maximo, "el giro daña al slime 2")
    print("GIRO MULTI-TARGET OK")

    print("DASH/SPIN TEST PASS")
    get_tree().quit(0)