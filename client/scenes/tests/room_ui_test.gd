extends Node
## Test de los paneles de estado del personaje y del rival objetivo en la sala.

const RoomScene: PackedScene = preload("res://scenes/run/room.tscn")

func _ready() -> void:
    GameManager.iniciar_run(12345)
    var room: Node2D = RoomScene.instantiate()
    add_child(room)
    await get_tree().process_frame
    await get_tree().process_frame

    # Panel del personaje.
    room._refrescar_estado()
    assert(room.status_text.text.length() > 10, "el panel de estado debe mostrar stats")
    print("STATUS PANEL OK: %s" % room.status_clase.text)

    # Panel del rival con un objetivo ficticio.
    var dummy := CharacterBody2D.new()
    dummy.set_script(load("res://scenes/tests/dummy_enemy.gd"))
    add_child(dummy)
    dummy.global_position = Vector2(100, 0)
    dummy.health.recibir_dano(20)
    room._on_objetivo_cambio(dummy)
    await get_tree().process_frame
    room._actualizar_panel_objetivo(0.0)
    assert(room.target_name.visible and room.target_hp.value == 30, "el panel del rival debe mostrarse con su vida")
    print("TARGET PANEL OK: %s (%d/%d)" % [room.target_name.text, room.target_hp.value, room.target_hp.max_value])

    room._toggle_estado()
    assert(room.status_layer.visible, "el panel debe alternarse con la acción status")
    room._toggle_estado()

    print("ROOM UI TEST PASS")
    get_tree().quit(0)