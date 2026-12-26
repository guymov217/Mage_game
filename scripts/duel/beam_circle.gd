extends RefCounted
## Measure a loop from relative motion. No reliance on the cursor's
## screen position or the first tangent. A zigzag loses winding.
var path := 0.0
var winding := 0.0
var tangent := Vector2.ZERO
var offset := Vector2.ZERO
var part := Vector2.ZERO
var start := -1.0
var steps := 0


func reset() -> void:
	path = 0.0
	winding = 0.0
	tangent = Vector2.ZERO
	offset = Vector2.ZERO
	part = Vector2.ZERO
	start = -1.0
	steps = 0


func feed(delta: Vector2, time: float, height: float) -> bool:
	if not delta.is_finite() or delta.length() > 0.40 * height or height < 1.0:
		reset()
		return false
	if start >= 0.0 and time-start > 1.35:
		reset()
	part += delta/height
	if part.length() < 0.006:
		return false
	var d := part
	part = Vector2.ZERO
	if not tangent.is_zero_approx():
		var angle := tangent.angle_to(d)
		if absf(angle) > 1.85:
			reset()
		else:
			winding += angle
	if start < 0.0:
		start = time
	tangent = d
	path += d.length()
	offset += d
	steps += 1
	if steps >= 9 and time-start >= 0.15 and path >= 0.22 and offset.length() < path*0.22 and absf(winding) >= TAU-0.60:
		reset()
		return true
	return false
