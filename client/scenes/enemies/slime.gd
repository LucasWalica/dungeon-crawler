extends CharacterBody2D
## Slime enemigo del prototipo (Fase 1).
## Sistema de visión: solo persigue y ataca si detecta al jugador
## (radio + cono de visión + línea de vista contra las paredes).
## En idle escanea girando; si pierde de vista al jugador, lo busca un
## tiempo corto (memoria) antes de volver a la calma.

signal muerto(posicion: Vector2)

const LootScene: PackedScene = preload("res://scenes/effects/loot.tscn")

const VELOCIDAD: float = 130.0
const RADIO_VISION: float = 280.0
const MEDIO_FOV: float = 50.0            # grados a cada lado de facing
const RADIO_DETECCION_CERCANA: float = 55.0
const RANGO_ATAQUE: float = 34.0
const DANO: int = 10
const COOLDOWN_ATAQUE: float = 0.9
const DURACION_DOLOR: float = 0.2
const TIEMPO_MEMORIA: float = 2.0        # sigue tras perderla de vista
const VELOCIDAD_ESCANEO: float = 1.2     # rad/s girando en idle

var jugador: CharacterBody2D
var facing: Vector2 = Vector2.RIGHT
var estado: String = "idle"
var _cooldown_ataque: float = 0.0
var _dolor_restante: float = 0.0
var _memoria_restante: float = 0.0
var _knockback: Vector2 = Vector2.ZERO
var _muerto: bool = false

@onready var sprite: Sprite2D = $Sprite
@onready var health: Health = $Health


func _ready() -> void:
    add_to_group("enemies")
    health.murio.connect(_on_murio)
    facing = Vector2.RIGHT.rotated(randf_range(0.0, TAU))


func _physics_process(delta: float) -> void:
    if _muerto:
        return
    if _cooldown_ataque > 0.0:
        _cooldown_ataque -= delta
    if _dolor_restante > 0.0:
        _procesar_dolor(delta)
        return

    var ve_jugador: bool = _detectar_jugador()
    match estado:
        "idle":
            _procesar_idle(delta, ve_jugador)
        "perseguir":
            _procesar_perseguir(delta, ve_jugador)


func _detectar_jugador() -> bool:
    if not jugador or not is_instance_valid(jugador):
        return false
    var dir: Vector2 = jugador.global_position - global_position
    var dist: float = dir.length()
    if dist > RADIO_VISION:
        return false
    # Cuerpo a cuerpo: siempre te nota, esté donde esté.
    if dist <= RADIO_DETECCION_CERCANA:
        return true
    # Cono de visión frontal.
    if abs(facing.angle_to(dir.normalized())) > deg_to_rad(MEDIO_FOV):
        return false
    return _tiene_linea_vista(jugador)


func _tiene_linea_vista(objetivo: Node2D) -> bool:
    var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
    var params := PhysicsRayQueryParameters2D.create(
        global_position, objetivo.global_position, 4, [get_rid()])
    return space.intersect_ray(params).is_empty()


func _procesar_idle(delta: float, ve_jugador: bool) -> void:
    facing = facing.rotated(VELOCIDAD_ESCANEO * delta)
    velocity = Vector2.ZERO
    move_and_slide()
    if ve_jugador:
        estado = "perseguir"
        _memoria_restante = TIEMPO_MEMORIA


func _procesar_perseguir(delta: float, ve_jugador: bool) -> void:
    if ve_jugador:
        _memoria_restante = TIEMPO_MEMORIA
    else:
        _memoria_restante -= delta
        if _memoria_restante <= 0.0:
            estado = "idle"
            velocity = Vector2.ZERO
            move_and_slide()
            return

    facing = (jugador.global_position - global_position).normalized()
    var distancia: float = global_position.distance_to(jugador.global_position)
    velocity = facing * VELOCIDAD + _knockback
    move_and_slide()
    _knockback = _knockback.move_toward(Vector2.ZERO, 700 * delta)
    if distancia <= RANGO_ATAQUE and _cooldown_ataque <= 0.0:
        _atacar()


func _atacar() -> void:
    _cooldown_ataque = COOLDOWN_ATAQUE
    if jugador.has_method("tomar_dano"):
        jugador.tomar_dano(DANO, global_position)
    CombatFX.shake(0.3, 0.15)


func recibir_dano(cantidad: int, desde: Vector2) -> void:
    if _muerto:
        return
    if not health.recibir_dano(cantidad):
        return
    _dolor_restante = DURACION_DOLOR
    _knockback = (global_position - desde).normalized() * 340
    sprite.modulate = Color(2, 0.5, 0.5)
    CombatFX.numero_dano(str(cantidad), global_position, Color(1, 0.85, 0.4))
    get_tree().create_timer(0.1).timeout.connect(func():
        if is_instance_valid(self):
            sprite.modulate = Color.WHITE)


func _procesar_dolor(delta: float) -> void:
    _dolor_restante -= delta
    velocity = _knockback
    move_and_slide()
    _knockback = _knockback.move_toward(Vector2.ZERO, 700 * delta)


func _on_murio() -> void:
    if _muerto:
        return
    _muerto = true
    set_collision_layer(0)
    set_collision_mask(0)
    var tw: Tween = create_tween()
    tw.tween_property(sprite, "modulate:a", 0.0, 0.4)
    tw.tween_callback(func():
        muerto.emit(global_position)
        _soltar_loot()
        queue_free())


func _soltar_loot() -> void:
    var loot: Area2D = LootScene.instantiate()
    get_tree().current_scene.add_child(loot)
    loot.global_position = global_position