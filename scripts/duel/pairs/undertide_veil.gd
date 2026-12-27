extends CanvasLayer
## A local, click-through veil with a clear centre and two quiet caustic
## seams. A thin blue film affects the view, never the cursor or the HUD.
class Wash extends Control:
	var alpha := 0.0

	func _draw() -> void:
		var tint := Color("09506a")
		tint.a = alpha * 0.63
		draw_rect(Rect2(Vector2.ZERO, size), tint)
		for i in 2:
			var rim := PackedVector2Array()
			var side := float(i)
			rim.append(Vector2(side * size.x, 0))
			for j in 24:
				var u := float(j) / 23.0
				var w := 0.23 + 0.065 * sin(u * 10.0 + side * 3.2) + 0.13 * absf(u - 0.5)
				rim.append(Vector2(absf(side - w) * size.x, u * size.y))
			rim.append(Vector2(side * size.x, size.y))
			tint.a = alpha
			draw_colored_polygon(rim, tint)
			draw_polyline(rim, Color(0.49, 0.94, 0.92, alpha), 3.0, true)


var wash := Wash.new()


func _ready() -> void:
	layer = -1
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wash)
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func show_water(alpha: float) -> void:
	wash.alpha = alpha
	wash.queue_redraw()
