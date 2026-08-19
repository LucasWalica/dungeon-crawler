extends Node
## Gestor global del estado del juego (autoload).
##
## Fase 0: solo esqueleto. Aquí vivirá a partir de la Fase 2 el estado de la
## run (reliquias, mochila, progreso), que se comunica con el backend vía
## NetworkManager.

signal run_iniciada
signal run_terminada(resultado)
signal loot_cambiado(total: int)

var partida_actual: Dictionary = {}
var loot_total: int = 0


func iniciar_run(seed_run: int) -> void:
    """Arranca una nueva run con una semilla concreta (la manda el servidor)."""
    partida_actual = {"seed": seed_run, "iniciada": true}
    run_iniciada.emit()


func terminar_run(resultado: Dictionary) -> void:
    """Cierra la run actual y emite el resultado para que la UI lo muestre."""
    partida_actual = {}
    run_terminada.emit(resultado)


func anadir_loot(cantidad: int) -> void:
    """Suma oro a la run actual y notifica a la UI."""
    loot_total += cantidad
    loot_cambiado.emit(loot_total)