extends MeshInstance2D
## A ribbon of the open book. Its node stands where it leaves the leaf; it runs to the left.
const Look := preload("res://scripts/ordan/book/book_look.gd")
var key := ""
var full := Vector2(150, 54)
var _mat: ShaderMaterial
var _thread: MeshInstance2D
var _tween: Tween


func _init(cells: Vector2i, colour: Color, schools: Array, tails := 1, phase := 0.0) -> void:
	full = Vector2(cells) * Look.CELL
	mesh = Look.grid()
	_mat = Look.silk(cells, colour, tails, phase)
	material = _mat
	if not schools.is_empty():          # (its signs: light thread, as crisp as print, that bends with it)
		_thread = Look.line(Look.threads(schools, full, full.y * 0.62, 5.6, tails > 1))
		for key in ["cloth", "phase", "sway"]:
			_thread.material.set_shader_parameter(key, _mat.get_shader_parameter(key))
		_thread.material.set_shader_parameter("bent", true)
		add_child(_thread)


func put(parameter: String, value: Variant) -> void:
	_mat.set_shader_parameter(parameter, value)
	if _thread != null:
		(_thread.material as ShaderMaterial).set_shader_parameter(parameter, value)


## It hangs from the book's edge: free after `held` units, and its tail bends down.
func hang(held: float, droop := 0.30) -> MeshInstance2D:
	put("free_at", held)
	put("droop", droop)
	return self


## It lies flat on the page.
func lie() -> MeshInstance2D:
	put("free_at", full.x * 2.0)
	put("tucked", 0.0)
	return self


func light(k: float) -> void:
	put("lit", k)


## Out of the slit (or back into it). With reduced motion it is simply there.
func draw_out(out := true, then := Callable()) -> void:
	if _tween != null:
		_tween.kill()
	if Look.still() or not is_inside_tree():
		put("slide", 0.0 if out else full.x + 20.0)
		put("swing", 0.0)
		if then.is_valid():
			then.call()
		return
	_tween = create_tween()
	if out:
		_come(0.0)
		_tween.tween_method(_come, 0.0, 2.6, 2.6)
	else:
		_tween.tween_method(_go, 0.0, 1.0, 0.24)
	if then.is_valid():
		_tween.tween_callback(then)


func _come(t: float) -> void:
	put("slide", full.x * (1.0 - _ease(t / 0.55)))
	put("swing", 0.62 * exp(-maxf(0.0, t - 0.30) * 2.0) * sin(t * 7.4) * smoothstep(0.0, 0.25, t))


func _go(t: float) -> void:
	put("slide", (full.x + 20.0) * t * t)


static func _ease(u: float) -> float:          # (quick out, a little too far, back)
	var v := clampf(u, 0.0, 1.0) - 1.0
	return 1.0 + 2.2 * v * v * v + 1.2 * v * v
