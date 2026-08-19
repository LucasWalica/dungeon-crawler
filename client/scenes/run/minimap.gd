extends Control
## Minimapa de la mazmorra: cuadrícula con las salas exploradas (color por
## tipo), sala actual resaltada y posición del jefe una vez descubierta.

const CELDA: float = 14.0
const MARGEN: float = 4.0

var _run: Dictionary = {}
var _pos: Vector2i = Vector2i.ZERO
var _jefe: Vector2i = Vector2i.ZERO


func actualizar(run_data: Dictionary, pos: Vector2i, jefe: Vector2i) -> void:
    _run = run_data
    _pos = pos
    _jefe = jefe
    queue_redraw()


func _draw() -> void:
    var gr: Vector2i = RunGenerator.GRID
    for y in range(gr.y):
        for x in range(gr.x):
            var c := Vector2i(x, y)
            var cfg: Dictionary = _run.get(c, {})
            if cfg.is_empty():
                continue
            var rect := Rect2(MARGEN + x * CELDA, MARGEN + y * CELDA, CELDA - 2, CELDA - 2)
            var col: Color = Color(0.14, 0.14, 0.16)
            if cfg.get("explorada", false):
                col = _color_tipo(cfg.get("tipo", "combat"))
                if cfg.get("limpiada", false):
                    col = col.lightened(0.25)
            draw_rect(rect, col)
            if c == _pos:
                draw_rect(rect.grow(1), Color(1, 0.9, 0.4), false, 1.5)
            if c == _jefe and cfg.get("explorada", false):
                draw_string(get_theme_default_font(), rect.position + Vector2(3, CELDA - 4), "B",
                    HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 0.3, 0.3))


func _color_tipo(tipo: String) -> Color:
    match tipo:
        "start":
            return Color(0.4, 0.9, 0.4)
        "boss":
            return Color(0.9, 0.25, 0.2)
        "elite":
            return Color(0.9, 0.5, 0.2)
        "treasure":
            return Color(0.95, 0.8, 0.3)
        "shop":
            return Color(0.3, 0.6, 0.95)
        "event":
            return Color(0.7, 0.4, 0.9)
        _:
            return Color(0.5, 0.5, 0.55)