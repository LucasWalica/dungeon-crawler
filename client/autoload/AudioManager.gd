extends Node
## Gestor de audio (autoload).
##
## Fase 0: solo esqueleto. Aquí se gestionarán los buses (Master, Música, SFX),
## la música por bioma y los disparadores de efectos en fases posteriores.

var bus_musica: int = 0
var bus_sfx: int = 0


func _ready() -> void:
    # Preparamos los buses de mezcla por si no existen.
    _crear_bus_si_falta("Musica")
    _crear_bus_si_falta("SFX")
    bus_musica = AudioServer.get_bus_index("Musica")
    bus_sfx = AudioServer.get_bus_index("SFX")


func _crear_bus_si_falta(nombre: String) -> void:
    if AudioServer.get_bus_index(nombre) == -1:
        AudioServer.add_bus()
        AudioServer.set_bus_name(AudioServer.bus_count - 1, nombre)