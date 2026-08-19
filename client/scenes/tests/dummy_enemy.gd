extends CharacterBody2D
## Enemigo ficticio para tests de apuntado.

var health: Node

func _ready() -> void:
    add_to_group("enemies")
    var h := Node.new()
    h.name = "Health"
    h.set_script(load("res://scripts/combat/health.gd"))
    h.maximo = 50
    add_child(h)
    health = h


func recibir_dano(cantidad: int, desde: Vector2) -> void:
    health.recibir_dano(cantidad)