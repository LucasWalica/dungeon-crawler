extends Node2D
## Pantalla de título (menú principal provisional, Fase 1).
## Pulsa Enter o Espacio para arrancar una run nueva.

func _process(delta: float) -> void:
    if Input.is_action_just_pressed("ui_accept") or Input.is_action_just_pressed("interact"):
        GameManager.iniciar_run(randi())
        SceneManager.cambiar_a("res://scenes/run/room.tscn")