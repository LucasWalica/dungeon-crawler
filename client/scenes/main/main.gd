extends Node2D
## Pantalla de título (menú principal provisional, Fase 1).
## Pulsa Enter o Espacio para entrar a la arena de combate.

func _process(delta: float) -> void:
    if Input.is_action_just_pressed("ui_accept") or Input.is_action_just_pressed("interact"):
        SceneManager.cambiar_a("res://scenes/arena/arena.tscn")