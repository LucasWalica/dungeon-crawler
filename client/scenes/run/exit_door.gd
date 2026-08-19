extends Area2D
## Puerta de salida de la sala. Al tocarla, avanza a la siguiente sala de
## la run (o termina la run si era la sala del jefe).

func _ready() -> void:
    body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
    if not body.is_in_group("player"):
        return
    if GameManager.siguiente_sala():
        AudioManager.play_sfx("loot")
        SceneManager.cambiar_a("res://scenes/run/room.tscn")