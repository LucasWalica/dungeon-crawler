extends Node
## Gestor de red (autoload).
##
## Conecta con el backend Django vía WebSocket (/ws/lobby/) para el lobby
## (parties y tablón de mazmorras). El combate en sí se hará más adelante con
## un servidor Godot autoritativo (ENet/UDP).

signal conectado
signal desconectado
signal error_servidor(mensaje: String)
signal party_actualizada(party_id: String, miembros: Array, lider: String)
signal parties_recibidas(parties: Array, player_party: String)
signal dungeons_recibidas(dungeons: Array)
signal dungeon_iniciada(seed: int, biome: String, biome_nombre: String)

var backend_url: String = "ws://127.0.0.1:8000/ws/lobby/"
var nombre_local: String = "Jugador"
var party_id_actual: String = ""

var _socket: WebSocketPeer
var _conectado: bool = false
var _intentando: bool = false


func conectar() -> void:
    """Abre el websocket contra el backend. No hace nada si ya está conectado."""
    if _conectado or _intentando:
        return
    if not _socket:
        _socket = WebSocketPeer.new()
    _intentando = true
    var err: Error = _socket.connect_to_url(backend_url)
    if err != OK:
        error_servidor.emit("No se pudo conectar al backend (%s)" % error_string(err))
        _intentando = false


func desconectar() -> void:
    if _socket:
        _socket.close()
    _conectado = false
    _intentando = false

func esta_conectado() -> bool:
    return _conectado


func _process(_delta: float) -> void:
    if not _socket:
        return
    _socket.poll()
    var estado: int = _socket.get_ready_state()
    if estado == WebSocketPeer.STATE_OPEN and not _conectado:
        _conectado = true
        _intentando = false
        conectado.emit()
    elif estado == WebSocketPeer.STATE_CLOSED and _conectado:
        _conectado = false
        desconectado.emit()
        _socket = null
    elif estado == WebSocketPeer.STATE_CLOSED and _intentando:
        # Fallo de conexión (no llegó a abrirse).
        _intentando = false
        _socket = null
        error_servidor.emit("No hay conexión con el servidor de lobby")
    if _conectado:
        while _socket.get_available_packet_count() > 0:
            var texto: String = _socket.get_packet().get_string_from_utf8()
            _procesar_mensaje(texto)


func _enviar(mensaje: Dictionary) -> void:
    if not _conectado or not _socket:
        return
    _socket.send_text(JSON.stringify(mensaje))


func _procesar_mensaje(texto: String) -> void:
    var datos: Variant = JSON.parse_string(texto)
    if typeof(datos) != TYPE_DICTIONARY:
        return
    var tipo: String = datos.get("type", "")
    match tipo:
        "welcome":
            party_id_actual = ""
        "party.updated":
            party_id_actual = datos.get("party_id", "")
            party_actualizada.emit(
                datos.get("party_id", ""), datos.get("members", []), datos.get("leader", ""))
        "parties.list":
            parties_recibidas.emit(datos.get("parties", []), datos.get("player_party", ""))
        "dungeons.list":
            dungeons_recibidas.emit(datos.get("dungeons", []))
        "dungeon.started":
            dungeon_iniciada.emit(
                int(datos.get("seed", 0)), datos.get("biome", "cripta"), datos.get("biome_name", ""))
        "error":
            error_servidor.emit(datos.get("message", "Error del servidor"))


# --- API pública ---------------------------------------------------------------

func crear_party() -> void:
    _enviar({"type": "party.create", "name": nombre_local})


func unirse_party(codigo: String) -> void:
    _enviar({"type": "party.join", "party_id": codigo, "name": nombre_local})


func dejar_party() -> void:
    _enviar({"type": "party.leave"})
    party_id_actual = ""


func pedir_parties() -> void:
    _enviar({"type": "parties.list"})


func pedir_dungeons() -> void:
    _enviar({"type": "dungeons.list"})


func iniciar_dungeon(seed: int) -> void:
    _enviar({"type": "dungeon.start", "seed": seed})