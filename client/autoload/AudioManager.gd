extends Node
## Gestor de audio (autoload).
## Prepara los buses de mezcla y reproduce SFX placeholder con un pool de
## voces para que no se corten entre sí.

const SFX_PATH := {
    "attack_swing": "res://assets/audio/sfx/attack_swing.wav",
    "hit_enemy": "res://assets/audio/sfx/hit_enemy.wav",
    "hit_player": "res://assets/audio/sfx/hit_player.wav",
    "dash": "res://assets/audio/sfx/dash.wav",
    "loot": "res://assets/audio/sfx/loot.wav",
    "heart": "res://assets/audio/sfx/heart.wav",
    "enemy_death": "res://assets/audio/sfx/enemy_death.wav",
}

const NUM_VOCES: int = 8

var bus_musica: int = 0
var bus_sfx: int = 0
var _streams: Dictionary = {}
var _voces: Array[AudioStreamPlayer] = []
var _indice: int = 0


func _ready() -> void:
    # Preparamos los buses de mezcla por si no existen.
    _crear_bus_si_falta("Musica")
    _crear_bus_si_falta("SFX")
    bus_musica = AudioServer.get_bus_index("Musica")
    bus_sfx = AudioServer.get_bus_index("SFX")

    for clave in SFX_PATH:
        var audio: AudioStreamWAV = load(SFX_PATH[clave])
        if audio:
            _streams[clave] = audio
    for i in range(NUM_VOCES):
        var voz := AudioStreamPlayer.new()
        voz.bus = "SFX"
        add_child(voz)
        _voces.append(voz)


func play_sfx(clave: String) -> void:
    if not _streams.has(clave):
        return
    var voz := _voces[_indice]
    _indice = (_indice + 1) % NUM_VOCES
    voz.stream = _streams[clave]
    voz.play()


func _crear_bus_si_falta(nombre: String) -> void:
    if AudioServer.get_bus_index(nombre) == -1:
        AudioServer.add_bus()
        AudioServer.set_bus_name(AudioServer.bus_count - 1, nombre)