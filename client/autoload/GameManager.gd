extends Node
## Gestor global del estado del juego (autoload).
##
## Fase 0: solo esqueleto. Aquí vivirá a partir de la Fase 2 el estado de la
## run (reliquias, mochila, progreso), que se comunica con el backend vía
## NetworkManager.

signal run_iniciada
signal run_terminada(resultado)

var partida_actual: Dictionary = {}


func iniciar_run(seed_run: int) -> void:
    """Arranca una nueva run con una semilla concreta (la manda el servidor)."""
    partida_actual = {"seed": seed_run, "iniciada": true}
    run_iniciada.emit()


func terminar_run(resultado: Dictionary) -> void:
    """Cierra la run actual y emite el resultado para que la UI lo muestre."""
    partida_actual = {}
    run_terminada.emit(resultado)