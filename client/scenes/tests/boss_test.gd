extends Node
## Test del boss por bioma (Fase 3, mazmorra interconectada).
## La sala del jefe se explora al entrar: se instancia la mazmorra con bioma
## "bosque" y se verifica patrón treant, 500 HP, fase 2 e invocación.

func _ready() -> void:
    GameManager.iniciar_run(12345, "bosque")
    GameManager.sala_actual = GameManager.jefe
    var room: Node = load("res://scenes/run/room.tscn").instantiate()
    add_child(room)
    await get_tree().process_frame
    await get_tree().process_frame
    await get_tree().process_frame

    # El jugador no debe morir durante la prueba: si muere, la escena pausa el
    # árbol y el tween de muerte del boss (PauseBound) se congela.
    room.player.health.invulnerable = true

    var boss: Node = null
    for n in room.get_node("Enemies").get_children():
        if n.get("patron") != null:
            boss = n
    assert(boss != null, "debe haber un boss")
    assert(boss.patron == "treant", "bioma bosque -> treant, era %s" % boss.patron)
    assert(boss.health.maximo == 500, "treant 500 HP, era %d" % boss.health.maximo)
    print("BOSS OK: %s con %d HP en %s" % [boss.patron, boss.health.maximo, GameManager.bioma])

    # Bajamos al 50%: debería activar fase 2 e invocar esbirros (treant).
    boss.recibir_dano(boss.health.actual - boss.health.maximo / 2 + 1, boss.global_position + Vector2(50, 0))
    await get_tree().process_frame
    await get_tree().process_frame
    assert(boss._fase2, "fase 2 activada")
    var esbirros: int = 0
    for n in get_children():
        if n.get("patron") == null and n.has_method("escalar") and n is CharacterBody2D:
            esbirros += 1
    print("ESBIRROS INVOCADOS:", esbirros)
    assert(esbirros == 3, "treant invoca 3 esbirros, eran %d" % esbirros)

    # Muerte total del jefe: debe limpiar la sala y marcar la run completa.
    boss.recibir_dano(99999, boss.global_position + Vector2(50, 0))
    await get_tree().create_timer(1.0).timeout
    assert(room._boss_muerto, "al morir el jefe la run debe marcarse completa")
    assert(room.end_label.visible, "debe mostrarse el banner de run completa")
    assert(room._restantes.get(GameManager.jefe, 1) == 0, "la sala del jefe debe quedar despejada")
    print("BOSS DEATH OK: run completa")
    print("BOSS TEST PASS")
    get_tree().quit(0)