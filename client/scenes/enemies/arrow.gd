extends CharacterBody2D
## Proyectil del arquero. Daña al jugador y se destruye al chocar con algo
## o tras agotar su vida. Atraviesa a otros enemigos.

const VELOCIDAD: float = 420.0
const VIDA: float = 2.5

var direccion: Vector2 = Vector2.RIGHT
var dano: int = 8


func _ready() -> void:
    rotation = direccion.angle()
    get_tree().create_timer(VIDA).timeout.connect(queue_free)


func _physics_process(delta: float) -> void:
    velocity = direccion * VELOCIDAD
    move_and_slide()
    if get_slide_collision_count() > 0:
        var cuerpo := get_slide_collision(0).get_collider()
        if cuerpo.is_in_group("player") and cuerpo.has_method("tomar_dano"):
            cuerpo.tomar_dano(dano, global_position)
            CombatFX.numero_dano(str(dano), global_position, Color(1, 0.6, 0.4))
        queue_free()