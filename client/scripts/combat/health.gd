class_name Health
extends Node
## Componente de vida reutilizable para entidades (jugador y enemigos).
## Emite señales al cambiar la vida y al morir.

signal changed(actual: int, maximo: int)
signal murio

@export var maximo: int = 100
@export var invulnerable_al_empezar: bool = false

var actual: int = 100
var invulnerable: bool = false


func _ready() -> void:
    actual = maximo
    invulnerable = invulnerable_al_empezar


func recibir_dano(cantidad: int) -> bool:
    """Aplica daño. Devuelve true si el golpe se procesó (no fue bloqueado)."""
    if invulnerable or actual <= 0:
        return false
    actual = maxi(actual - cantidad, 0)
    changed.emit(actual, maximo)
    if actual == 0:
        murio.emit()
    return true


func curar(cantidad: int) -> void:
    actual = mini(actual + cantidad, maximo)
    changed.emit(actual, maximo)


func establecer_invulnerable(estado: bool) -> void:
    invulnerable = estado