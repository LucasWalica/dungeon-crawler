extends Area2D
## Recogible de oro (placeholder). Incrementa el contador de la run.

func _ready() -> void:
    body_entered.connect(_on_body_entered)
    # Pequeña animación de giro para darle vida al recogible.
    var tw: Tween = create_tween().set_loops()
    tw.tween_property($Sprite, "rotation", TAU, 2.0)


func _on_body_entered(body: Node2D) -> void:
    if body.is_in_group("player"):
        GameManager.anadir_loot(1)
        CombatFX.numero_dano("+1", global_position, Color(1, 0.8, 0.2))
        AudioManager.play_sfx("loot")
        queue_free()