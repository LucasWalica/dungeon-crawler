extends CharacterBody2D
## Slime enemigo del prototipo (Fase 1).
## Persigue al jugador dentro del radio de aggro y hace daño por contacto
## con cooldown. Sufre knockback y suelta oro al morir.

signal muerto(posicion: Vector2)

const LootScene: PackedScene = preload("res://scenes/effects/loot.tscn")

const VELOCIDAD: float = 130.0
const RADIO_AGGRO: float = 340.0
const RANGO_ATAQUE: float = 34.0
const DANO: int = 10
const COOLDOWN_ATAQUE: float = 0.9
const DURACION_DOLOR: float = 0.2

var jugador: CharacterBody2D
var _cooldown_ataque: float = 0.0
var _dolor_restante: float = 0.0
var _knockback: Vector2 = Vector2.ZERO
var _muerto: bool = false

@onready var sprite: Sprite2D = $Sprite
@onready var health: Health = $Health


func _ready() -> void:
    add_to_group("enemies")
    health.murio.connect(_on_murio)


func _physics_process(delta: float) -> void:
    if _muerto:
        return
    if _cooldown_ataque > 0.0:
        _cooldown_ataque -= delta
    if _dolor_restante > 0.0:
        _procesar_dolor(delta)
        return
    if not jugador or not is_instance_valid(jugador):
        velocity = Vector2.ZERO
        move_and_slide()
        return

    var distancia: float = global_position.distance_to(jugador.global_position)
    if distancia < RADIO_AGGRO:
        var dir: Vector2 = (jugador.global_position - global_position).normalized()
        velocity = dir * VELOCIDAD + _knockback
        move_and_slide()
        _knockback = _knockback.move_toward(Vector2.ZERO, 700 * delta)
        if distancia <= RANGO_ATAQUE and _cooldown_ataque <= 0.0:
            _atacar()
    else:
        velocity = Vector2.ZERO
        move_and_slide()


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