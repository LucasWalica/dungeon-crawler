extends Node
## Test de perks (afinidad por clase, XP bonificada) y del selector de objetivo
## del jugador (elige el enemigo más cercano al frente).

const PlayerScene: PackedScene = preload("res://scenes/characters/player.tscn")
const EnemyScript: Script = preload("res://scenes/tests/dummy_enemy.gd")

func _ready() -> void:
    GameManager.clase = "ladron"

    # 1) Los perks ofrecidos siempre incluyen un perk afín a la clase.
    for i in range(60):
        var opciones: Array[String] = GameManager.perks_disponibles()
        var afin: bool = false
        for o in opciones:
            if o in GameManager.PERKS_CLASE["ladron"]:
                afin = true
        assert(afin, "perks_disponibles debe incluir un perk de clase (opciones=%s)" % str(opciones))

    # 2) El perk Sabio multiplica la XP (125 XP con 1 Sabio: 4 subidas de nivel).
    GameManager.ganar_perk("xp")
    var nivel_base: int = GameManager.nivel
    GameManager.anadir_xp(100)
    assert(GameManager.nivel - nivel_base == 4 and GameManager.xp == 5,
        "con 1 Sabio, 100 XP deben equivaler a 125 (4 niveles, remanente 5), nivel=%d xp=%d" % [GameManager.nivel, GameManager.xp])

    # 3) El jugador calcula su resumen de stats y apunta al enemigo frontal.
    var player: CharacterBody2D = PlayerScene.instantiate()
    add_child(player)
    player.global_position = Vector2.ZERO
    player.facing = Vector2.RIGHT

    var enemigo_centro := CharacterBody2D.new()
    enemigo_centro.set_script(EnemyScript)
    enemigo_centro.global_position = Vector2(200, 0)
    add_child(enemigo_centro)

    var enemigo_lateral := CharacterBody2D.new()
    enemigo_lateral.set_script(EnemyScript)
    enemigo_lateral.global_position = Vector2(300, 260)
    add_child(enemigo_lateral)

    await get_tree().process_frame
    await get_tree().process_frame

    var s: Dictionary = player.stats_resumen()
    assert(s.has("vida_max") and s.has("dano_golpe") and s.has("crit"), "stats_resumen debe incluir vida/daño/crit")

    player._actualizar_objetivo()
    assert(player.objetivo == enemigo_centro, "debe apuntar al enemigo más frontal (centro), no al lateral")
    print("OBJETIVO OK: %s" % player.objetivo.global_position)

    # 4) El objetivo se limpia al morir el enemigo.
    enemigo_centro.health.recibir_dano(999)
    player._actualizar_objetivo()
    assert(player.objetivo != enemigo_centro, "no debe apuntar a un enemigo muerto")

    print("PERK/TARGET TEST PASS")
    get_tree().quit(0)