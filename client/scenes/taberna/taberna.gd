extends Node2D
## Taberna (lobby) (Fase 3).
## Conecta con el backend vía WebSocket, gestiona la party (crear/unirse/dejar),
## permite elegir clase y ofrece el tablón de mazmorras para iniciar la run de
## la party. UI con tema propio (paneles oscuros y acento dorado).

const ANCHO_MUNDO: float = 1600.0
const ALTO_MUNDO: float = 900.0

const COLOR_ORO: Color = Color(0.9, 0.65, 0.25)
const COLOR_OK: Color = Color(0.5, 0.9, 0.5)
const COLOR_ERROR: Color = Color(1, 0.45, 0.35)

@onready var player: CharacterBody2D = $Player
@onready var player_spawn: Marker2D = $PlayerSpawn
@onready var root_ui: Control = $UI/Root
@onready var conn_label: Label = $UI/Root/TopBar/HB/ConnLabel
@onready var clase_label: Label = $UI/Root/TopBar/HB/ClaseLabel
@onready var party_title: Label = $UI/Root/PartyPanel/V/PartyTitle
@onready var party_members: Label = $UI/Root/PartyPanel/V/Members
@onready var name_input: LineEdit = $UI/Root/PartyPanel/V/NameInput
@onready var join_input: LineEdit = $UI/Root/PartyPanel/V/H2/JoinInput
@onready var clase_grid: GridContainer = $UI/Root/PartyPanel/V/ClaseGrid
@onready var party_list: VBoxContainer = $UI/Root/PartyPanel/V/PartyList
@onready var board_list: VBoxContainer = $UI/Root/BoardPanel/V/Scroll/BoardList
@onready var toast_label: Label = $UI/Root/Toast
@onready var hint_label: Label = $UI/Root/HintLabel
@onready var board_trigger: Area2D = $BoardTrigger

var _cerca_tablon: bool = false


func _ready() -> void:
    root_ui.theme = _construir_tema()

    var cam: Camera2D = $Player/Camera
    cam.limit_left = -int(ANCHO_MUNDO / 2)
    cam.limit_top = -int(ALTO_MUNDO / 2)
    cam.limit_right = int(ANCHO_MUNDO / 2)
    cam.limit_bottom = int(ALTO_MUNDO / 2)
    player.global_position = player_spawn.global_position

    # Red
    NetworkManager.nombre_local = name_input.text
    NetworkManager.conectar()
    NetworkManager.conectado.connect(_on_conectado)
    NetworkManager.desconectado.connect(_on_desconectado)
    NetworkManager.error_servidor.connect(_on_error)
    NetworkManager.party_actualizada.connect(_on_party_actualizada)
    NetworkManager.parties_recibidas.connect(_on_parties_recibidas)
    NetworkManager.dungeons_recibidas.connect(_on_dungeons_recibidas)
    NetworkManager.dungeon_iniciada.connect(_on_dungeon_iniciada)

    name_input.text_changed.connect(func(nuevo: String):
        NetworkManager.nombre_local = nuevo)

    _construir_clases()
    GameManager.clase_cambio.connect(_actualizar_clase)
    _actualizar_clase()

    $UI/Root/PartyPanel/V/H1/CrearButton.pressed.connect(_crear_party)
    $UI/Root/PartyPanel/V/H1/SalirButton.pressed.connect(_salir_party)
    $UI/Root/PartyPanel/V/H2/UnirseButton.pressed.connect(_unirse_por_input)
    join_input.text_submitted.connect(func(_t): _unirse_por_input())

    board_trigger.body_entered.connect(func(body: Node2D):
        if body == player:
            _cerca_tablon = true
            hint_label.text = "Pulsa E para releer el tablón"
    )
    board_trigger.body_exited.connect(func(body: Node2D):
        if body == player:
            _cerca_tablon = false
            hint_label.text = "")

    if NetworkManager.esta_conectado():
        _on_conectado()
    else:
        _toast("Conectando al servidor...", Color(0.8, 0.8, 0.8))


func _process(_delta: float) -> void:
    if Input.is_action_just_pressed("interact") and _cerca_tablon:
        NetworkManager.pedir_dungeons()
        _toast("Tablón actualizado. Elige una mazmorra a la derecha.")


# --- Tema visual --------------------------------------------------------------

func _construir_tema() -> Theme:
    var t := Theme.new()
    t.default_font_size = 16

    # Paneles.
    var st_panel := StyleBoxFlat.new()
    st_panel.bg_color = Color(0.12, 0.1, 0.14, 0.96)
    st_panel.border_color = Color(0.35, 0.25, 0.13)
    st_panel.set_border_width_all(2)
    st_panel.set_corner_radius_all(10)
    st_panel.content_margin_left = 16
    st_panel.content_margin_right = 16
    st_panel.content_margin_top = 14
    st_panel.content_margin_bottom = 14
    t.set_stylebox("panel", "PanelContainer", st_panel)

    # Botones.
    var st_btn := StyleBoxFlat.new()
    st_btn.bg_color = Color(0.22, 0.17, 0.13)
    st_btn.border_color = Color(0.42, 0.32, 0.16)
    st_btn.set_border_width_all(1)
    st_btn.set_corner_radius_all(6)
    st_btn.content_margin_left = 12
    st_btn.content_margin_right = 12
    st_btn.content_margin_top = 6
    st_btn.content_margin_bottom = 6
    t.set_stylebox("normal", "Button", st_btn)
    var st_btn_hover: StyleBoxFlat = st_btn.duplicate()
    st_btn_hover.bg_color = Color(0.32, 0.24, 0.15)
    st_btn_hover.border_color = COLOR_ORO
    t.set_stylebox("hover", "Button", st_btn_hover)
    var st_btn_pressed: StyleBoxFlat = st_btn.duplicate()
    st_btn_pressed.bg_color = Color(0.42, 0.3, 0.16)
    t.set_stylebox("pressed", "Button", st_btn_pressed)
    var st_btn_focus: StyleBoxFlat = st_btn.duplicate()
    st_btn_focus.border_color = COLOR_ORO
    t.set_stylebox("focus", "Button", st_btn_focus)
    var st_btn_disabled: StyleBoxFlat = st_btn.duplicate()
    st_btn_disabled.bg_color = Color(0.15, 0.14, 0.15)
    st_btn_disabled.border_color = Color(0.25, 0.23, 0.24)
    t.set_stylebox("disabled", "Button", st_btn_disabled)
    t.set_color("font_color", "Button", Color(0.95, 0.92, 0.85))
    t.set_color("font_hover_color", "Button", Color.WHITE)
    t.set_color("font_pressed_color", "Button", Color.WHITE)
    t.set_color("font_disabled_color", "Button", Color(0.42, 0.42, 0.45))

    # Campos de texto.
    var st_le := StyleBoxFlat.new()
    st_le.bg_color = Color(0.07, 0.07, 0.1)
    st_le.border_color = Color(0.32, 0.28, 0.2)
    st_le.set_border_width_all(1)
    st_le.set_corner_radius_all(6)
    st_le.content_margin_left = 10
    st_le.content_margin_right = 10
    st_le.content_margin_top = 6
    st_le.content_margin_bottom = 6
    t.set_stylebox("normal", "LineEdit", st_le)
    t.set_stylebox("focus", "LineEdit", st_le)
    t.set_color("font_color", "LineEdit", Color(0.95, 0.92, 0.85))
    t.set_color("font_placeholder_color", "LineEdit", Color(0.5, 0.48, 0.45))
    t.set_color("caret_color", "LineEdit", COLOR_ORO)

    # Etiquetas y separadores.
    t.set_color("font_color", "Label", Color(0.92, 0.9, 0.84))
    t.set_color("font_color", "HSeparator", Color(0.3, 0.24, 0.15))
    var st_scroll: StyleBoxFlat = StyleBoxFlat.new()
    st_scroll.bg_color = Color(0.08, 0.07, 0.1, 0.6)
    st_scroll.set_corner_radius_all(8)
    t.set_stylebox("panel", "ScrollContainer", st_scroll)
    return t


# --- Clases -------------------------------------------------------------------

func _construir_clases() -> void:
    """Botonera 2x2 con las 4 clases jugables."""
    for id in GameManager.CLASES:
        var info: Dictionary = GameManager.CLASES[id]
        var b := Button.new()
        b.text = "%s\n%s" % [info.nombre, info.descripcion]
        b.custom_minimum_size = Vector2(170, 0)
        b.add_theme_font_size_override("font_size", 13)
        b.pressed.connect(GameManager.set_clase.bind(id))
        b.set_meta("clase", id)
        clase_grid.add_child(b)
        # Resaltamos la clase elegida con su color.
        if id == GameManager.clase:
            b.modulate = info.color


func _actualizar_clase() -> void:
    var info: Dictionary = GameManager.CLASES[GameManager.clase]
    clase_label.text = "Clase: %s" % info.nombre
    clase_label.add_theme_color_override("font_color", info.color)
    for b in clase_grid.get_children():
        if b is Button:
            b.modulate = info.color if b.get_meta("clase") == GameManager.clase else Color.WHITE


# --- Red ----------------------------------------------------------------------

func _on_conectado() -> void:
    conn_label.text = "● Conectado"
    conn_label.add_theme_color_override("font_color", COLOR_OK)
    NetworkManager.pedir_parties()
    NetworkManager.pedir_dungeons()


func _on_desconectado() -> void:
    conn_label.text = "● Sin conexión"
    conn_label.add_theme_color_override("font_color", COLOR_ERROR)
    _toast("Se perdió la conexión con el servidor", COLOR_ERROR)


func _on_error(mensaje: String) -> void:
    _toast(mensaje, COLOR_ERROR)


func _on_party_actualizada(party_id: String, miembros: Array, lider: String) -> void:
    if party_id == "":
        party_title.text = "Party: ninguna"
        party_members.text = ""
        return
    party_title.text = "Party: %s" % party_id
    party_title.add_theme_color_override("font_color", COLOR_ORO)
    var filas: Array[String] = []
    for m in miembros:
        var marca: String = " (líder)" if m.get("leader", false) else ""
        filas.append("● %s%s" % [m.get("name", "?"), marca])
    party_members.text = "\n".join(filas)
    _actualizar_botones_party()


func _on_parties_recibidas(parties: Array, player_party: String) -> void:
    for hijo in party_list.get_children():
        hijo.queue_free()
    if player_party != "":
        var lbl := Label.new()
        lbl.text = "Estás en una party."
        lbl.modulate = Color(0.7, 0.68, 0.62)
        party_list.add_child(lbl)
        return
    if parties.is_empty():
        var lbl := Label.new()
        lbl.text = "No hay parties abiertas."
        lbl.modulate = Color(0.7, 0.68, 0.62)
        party_list.add_child(lbl)
        return
    for p in parties:
        var fila := HBoxContainer.new()
        fila.add_theme_constant_override("separation", 8)
        var lbl := Label.new()
        lbl.text = "%s   %d/4" % [p.get("party_id", "?"), p.get("members", 0)]
        lbl.custom_minimum_size = Vector2(150, 0)
        var btn := Button.new()
        btn.text = "Unirse"
        btn.pressed.connect(NetworkManager.unirse_party.bind(p.get("party_id", "")))
        fila.add_child(lbl)
        fila.add_child(btn)
        party_list.add_child(fila)


func _on_dungeons_recibidas(dungeons: Array) -> void:
    for hijo in board_list.get_children():
        hijo.queue_free()
    if dungeons.is_empty():
        var lbl := Label.new()
        lbl.text = "No hay mazmorras disponibles."
        lbl.modulate = Color(0.7, 0.68, 0.62)
        board_list.add_child(lbl)
        return
    for d in dungeons:
        board_list.add_child(_tarjeta_mazmorra(d))


func _on_dungeon_iniciada(seed: int, biome: String, biome_nombre: String) -> void:
    _toast("Entrando a la mazmorra: %s..." % biome_nombre, COLOR_OK)
    GameManager.iniciar_run(seed, biome)
    SceneManager.cambiar_a("res://scenes/run/room.tscn")


# --- Acciones -----------------------------------------------------------------

func _crear_party() -> void:
    NetworkManager.crear_party()
    _toast("Creando party...")


func _salir_party() -> void:
    NetworkManager.dejar_party()
    party_title.text = "Party: ninguna"
    party_members.text = ""
    _actualizar_botones_party()


func _unirse_por_input() -> void:
    var codigo: String = join_input.text.strip_edges().to_upper()
    if codigo == "":
        return
    NetworkManager.unirse_party(codigo)
    _toast("Uniéndote a %s..." % codigo)


func _actualizar_botones_party() -> void:
    var en_party: bool = NetworkManager.party_id_actual != ""
    $UI/Root/PartyPanel/V/H1/CrearButton.disabled = en_party
    $UI/Root/PartyPanel/V/H1/SalirButton.disabled = not en_party
    $UI/Root/PartyPanel/V/H2/UnirseButton.disabled = en_party
    $UI/Root/PartyPanel/V/H2/JoinInput.editable = not en_party
    for card in board_list.get_children():
        var btn: Button = card.get_node_or_null("H/Iniciar")
        if btn:
            btn.disabled = not en_party


func _tarjeta_mazmorra(d: Dictionary) -> PanelContainer:
    """Tarjeta del tablón: nombre, bioma, salas y botón Iniciar."""
    var card := PanelContainer.new()
    card.add_theme_stylebox_override("panel", StyleBoxFlat.new())
    var st := StyleBoxFlat.new()
    st.bg_color = Color(0.09, 0.08, 0.11, 0.9)
    st.border_color = Color(0.3, 0.24, 0.15)
    st.set_border_width_all(1)
    st.set_corner_radius_all(8)
    st.content_margin_left = 12
    st.content_margin_right = 12
    st.content_margin_top = 10
    st.content_margin_bottom = 10
    card.add_theme_stylebox_override("panel", st)

    var h := HBoxContainer.new()
    h.add_theme_constant_override("separation", 12)
    card.add_child(h)

    var v := VBoxContainer.new()
    v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    h.add_child(v)

    var nombre := Label.new()
    nombre.text = d.get("label", "Mazmorra")
    nombre.add_theme_font_size_override("font_size", 17)
    nombre.add_theme_color_override("font_color", Color(0.95, 0.85, 0.65))
    v.add_child(nombre)

    var detalle := Label.new()
    detalle.text = "Bioma: %s   ·   %d salas" % [d.get("biome_name", "?"), d.get("rooms", 0)]
    detalle.add_theme_font_size_override("font_size", 13)
    detalle.add_theme_color_override("font_color", Color(0.65, 0.63, 0.57))
    v.add_child(detalle)

    var btn := Button.new()
    btn.name = "Iniciar"
    btn.text = "Iniciar"
    btn.custom_minimum_size = Vector2(110, 0)
    btn.pressed.connect(NetworkManager.iniciar_dungeon.bind(int(d.get("seed", 0))))
    h.add_child(btn)
    return card


# --- Toasts -------------------------------------------------------------------

func _toast(mensaje: String, color: Color = Color(0.95, 0.92, 0.85)) -> void:
    toast_label.text = mensaje
    toast_label.add_theme_color_override("font_color", color)
    toast_label.show()
    toast_label.modulate = Color.WHITE
    var tw: Tween = create_tween()
    tw.tween_interval(2.0)
    tw.tween_property(toast_label, "modulate:a", 0.0, 0.6)
    tw.tween_callback(toast_label.hide)