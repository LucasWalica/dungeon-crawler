extends Node2D
## Texto flotante (daño, curaciones, avisos) que sube y se desvanece.
@onready var label: Label = $Label


func configurar(texto: String, color: Color) -> void:
    label.text = texto
    label.add_theme_color_override("font_color", color)
    var tw: Tween = create_tween()
    tw.set_parallel(true)
    tw.tween_property(self, "position:y", position.y - 28.0, 0.7).set_ease(Tween.EASE_OUT)
    tw.tween_property(label, "modulate:a", 0.0, 0.7).set_delay(0.25)
    tw.chain().tween_callback(queue_free)