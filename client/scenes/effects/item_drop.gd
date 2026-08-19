extends Area2D
## Drop de objeto (arma/armadura). Al recogerlo entra en la mochila del
## jugador; si está llena, no se recoge y avisa.

const RADIO_IMAN: float = 80.0
const VELOCIDAD_IMAN: float = 420.0
const COLORES := {
    "comun": Color(0.6, 0.6, 0.6),
    "raro": Color(0.4, 0.6, 1),
    "epico": Color(0.7, 0.4, 1),
}

var item: Dictionary = {}


func configurar(nuevo_item: Dictionary) -> void:
    item = nuevo_item
    $Visual.color = COLORES.get(item.get("raridad", "comun"), Color.WHITE)


func _ready() -> void:
    body_entered.connect(_on_body_entered)
    var tw: Tween = create_tween().set_loops()
    tw.tween_property($Visual, "scale", Vector2(1.25, 1.25), 0.35)
    tw.tween_property($Visual, "scale", Vector2.ONE, 0.35)


func _physics_process(delta: float) -> void:
    var player := get_tree().get_first_node_in_group("player")
    if not player:
        return
    if global_position.distance_to(player.global_position) < RADIO_IMAN:
        global_position = global_position.move_toward(player.global_position, VELOCIDAD_IMAN * delta)


func _on_body_entered(body: Node2D) -> void:
    if not body.is_in_group("player"):
        return
    if item.is_empty():
        return
    if GameManager.anadir_item(item):
        AudioManager.play_sfx("loot")
        CombatFX.numero_dano(item.nombre, global_position, Color(0.85, 0.7, 1))
        queue_free()
    else:
        CombatFX.numero_dano("MOCHILA LLENA", global_position, Color(1, 0.5, 0.3))