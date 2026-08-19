extends Node
## Test de los 3 patrones de boss: cada uno debe cargar, preparar sus stats
## y ejecutar su ataque sin errores.

var _pendiente: Array[String] = ["lich", "treant", "forjador"]

func _ready() -> void:
    _probar_siguiente()

func _probar_siguiente() -> void:
    if _pendiente.is_empty():
        print("ALL BOSS PATTERNS PASS")
        get_tree().quit(0)
        return
    var patron: String = _pendiente.pop_front()
    var boss_scene: PackedScene = load("res://scenes/enemies/boss.tscn")
    var boss: CharacterBody2D = boss_scene.instantiate()
    boss.patron = patron
    add_child(boss)
    var dummy := CharacterBody2D.new()
    dummy.set_script(load("res://scenes/tests/dummy_player.gd"))
    dummy.add_to_group("player")
    add_child(dummy)
    dummy.global_position = boss.global_position + Vector2(200, 0)
    boss.jugador = dummy
    await get_tree().process_frame
    await get_tree().process_frame
    # Forzamos un ataque según el patrón.
    if patron == "forjador":
        boss._iniciar_ataque()
        boss._carga_restante = 0.0
        boss._embestida_restante = 0.01
    else:
        boss._cooldown_ataque = 0.0
        boss._ejecutar_ataque()
    await get_tree().process_frame
    await get_tree().process_frame
    # Forzamos una habilidad del patrón (auto-buff / hechizo de área).
    boss._lanzar_habilidad()
    await get_tree().process_frame
    # Garantizamos también la habilidad de buff propia del patrón.
    match patron:
        "lich":
            boss._habilidad_furia()
        "treant":
            boss._habilidad_regen()
        "forjador":
            boss._habilidad_armadura()
    await get_tree().process_frame
    var buffs: Array[String] = []
    for b in boss.buffs_resumen():
        buffs.append(b.nombre)
    print("Boss %s OK (dano=%d, alcance=%.0f, buffs=[%s])" % [patron, boss.dano, boss.rango_ataque, ", ".join(buffs)])
    assert(not buffs.is_empty(), "el boss debe haberse buffado con su habilidad (patron=%s)" % patron)
    boss.queue_free()
    dummy.queue_free()
    await get_tree().process_frame
    _probar_siguiente()