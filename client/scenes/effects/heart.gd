extends Area2D
## Corazón: recogible de curación. Cura al jugador y pulsa al flotar.

const CURACION: int = 25

func _ready() -> void:
    body_entered.connect(_on_body_entered)
    var tw: Tween = create_tween().set_loops()
    tw.tween_property($Visual, "scale", Vector2(1.25, 1.25), 0.3)
    tw.tween_property($Visual, "scale", Vector2.ONE, 0.3)


func _on_body_entered(body: Node2D) -> void:
    if body.is_in_group("player") and body.has_node("Health"):
        body.Health.curar(CURACION)
        CombatFX.numero_dano("+%d" % CURACION, global_position, Color(0.4, 1, 0.5))
        AudioManager.play_sfx("heart")
        queue_free()