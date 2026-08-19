extends CharacterBody2D
## Control del personaje del jugador (prototipo Fase 1).
## Movimiento 8 direcciones, dash con i-frames, ataque melee frontal,
## knockback y estados de dolor/muerte.

signal hp_cambio(actual: int, maximo: int)
signal murio
signal dash_cambio(disponible: bool)

const VELOCIDAD: float = 240.0
const VELOCIDAD_DASH: float = 760.0
const DURACION_DASH: float = 0.18
const COOLDOWN_DASH: float = 1.1
const DURACION_ATAQUE: float = 0.25
const DURACION_DOLOR: float = 0.25
const I_FRAMES_TRAS_DANO: float = 0.6
const DANO_ATAQUE: int = 12

@onready var sprite: Sprite2D = $Sprite
@onready var hitbox_ataque: Area2D = $AttackHitbox
@onready var health: Health = $Health

var facing: Vector2 = Vector2.DOWN
var estado: String = "idle"
var dash_disponible: bool = true
var _knockback: Vector2 = Vector2.ZERO
var _golpeados: Array = []


func _ready() -> void:
    add_to_group("player")
    health.changed.connect(func(a: int, m: int): hp_cambio.emit(a, m))
    health.murio.connect(_on_murio)
    hitbox_ataque.body_entered.connect(_on_attack_hit)


func _physics_process(delta: float) -> void:
    match estado:
        "idle":
            _procesar_idle(delta)
        "dash":
            _procesar_dash(delta)
        "ataque":
            _procesar_ataque(delta)
        "dolor":
            _procesar_dolor(delta)
        "muerto":
            velocity = Vector2.ZERO
            move_and_slide()


func _procesar_idle(delta: float) -> void:
    var dir: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
    if dir != Vector2.ZERO:
        facing = dir
    velocity = dir * VELOCIDAD
    move_and_slide()

    if Input.is_action_just_pressed("dash") and dash_disponible:
        _empezar_dash()
    elif Input.is_action_just_pressed("attack1"):
        _empezar_ataque()


func _empezar_dash() -> void:
    estado = "dash"
    dash_disponible = false
    dash_cambio.emit(false)
    health.establecer_invulnerable(true)
    get_tree().create_timer(COOLDOWN_DASH).timeout.connect(func():
        dash_disponible = true
        dash_cambio.emit(true))
    get_tree().create_timer(DURACION_DASH).timeout.connect(_terminar_dash)


func _terminar_dash() -> void:
    if estado == "dash":
        estado = "idle"
    # Pequeña gracia tras el dash antes de volver a ser vulnerable.
    get_tree().create_timer(0.12).timeout.connect(func():
        if is_instance_valid(self):
            health.establecer_invulnerable(false))


func _procesar_dash(delta: float) -> void:
    velocity = facing * VELOCIDAD_DASH
    move_and_slide()


func _empezar_ataque() -> void:
    if estado != "idle":
        return
    estado = "ataque"
    _golpeados.clear()
    hitbox_ataque.monitoring = true
    hitbox_ataque.position = facing * 26
    velocity = facing * 140
    CombatFX.hit_stop(0.05)
    get_tree().create_timer(DURACION_ATAQUE).timeout.connect(func():
        hitbox_ataque.monitoring = false
        hitbox_ataque.position = Vector2.ZERO
        if estado == "ataque":
            estado = "idle")


func _procesar_ataque(delta: float) -> void:
    move_and_slide()


func _on_attack_hit(body: Node2D) -> void:
    if body in _golpeados:
        return
    _golpeados.append(body)
    if body.has_method("recibir_dano"):
        body.recibir_dano(DANO_ATAQUE, global_position)


func tomar_dano(cantidad: int, desde: Vector2) -> void:
    """Recibe daño externo (enemigos, trampas). Gestiona estados y i-frames."""
    if estado in ["dash", "dolor", "muerto"]:
        return
    if not health.recibir_dano(cantidad):
        return
    estado = "dolor"
    _knockback = (global_position - desde).normalized() * 320
    health.establecer_invulnerable(true)
    sprite.modulate = Color(2, 0.5, 0.5)
    CombatFX.shake(0.6, 0.2)
    CombatFX.numero_dano(str(cantidad), global_position, Color(1, 0.4, 0.3))
    get_tree().create_timer(0.1).timeout.connect(func():
        if is_instance_valid(self):
            sprite.modulate = Color.WHITE)
    get_tree().create_timer(DURACION_DOLOR).timeout.connect(func():
        if estado == "dolor":
            estado = "idle")
    get_tree().create_timer(I_FRAMES_TRAS_DANO).timeout.connect(func():
        if is_instance_valid(self):
            health.establecer_invulnerable(false))


func _procesar_dolor(delta: float) -> void:
    velocity = _knockback
    move_and_slide()
    _knockback = _knockback.move_toward(Vector2.ZERO, 700 * delta)


func _on_murio() -> void:
    if estado == "muerto":
        return
    estado = "muerto"
    set_collision_layer(0)
    set_collision_mask(0)
    murio.emit()