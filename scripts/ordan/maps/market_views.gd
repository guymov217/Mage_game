extends "res://scripts/ordan/maps/garden_views.gd"
## The market square at night. The four facades, window lights and high
## moving carillons live entirely beyond the ward. Decorations in combat
## space are always attached to the real breakable fixtures instead.
const Models := preload("res://scripts/ordan/maps/relic_models.gd")
const SLATE := Color("31304c")
const BERRY := Color("a53858")
const HONEY := Color("ffd083")
const SEA := Color("328488")
const CANVAS := Color("dfbe91")
var _court: Courtyard
var _pendulums: Array[Node3D] = []
var _seconds := 0.0
var _fronts: Array[Dictionary] = []


func dress(court: Courtyard, bounds: Rect2, _id: String) -> void:
	_court = court
	_light(0)
	_paving(court, bounds, 3)
	_streets(bounds, false)


## Scenery only. Static tower bells are outside the ward. The gallery
## receives no state for the interactive bells, signs, seeds or flasks.
func gallery(bounds: Rect2) -> void:
	set_process(false)
	var env := _light(0)
	# The wide camera looks through much more air than a player's camera.
	env.fog_density *= 0.24
	# There is no horizon beyond the cutaway edges of the model.
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("152540")
	env.sky = null
	_flagstones(bounds, 3)
	_streets(bounds, true)


func _streets(bounds: Rect2, cutaway: bool) -> void:
	for side in 4:
		var first := get_child_count()
		_rng.seed = 7351 + side % 2
		var axis := Basis(Vector3.UP, side * PI * 0.5)
		var half := bounds.size.x * 0.5
		_frame = Transform3D(axis, axis * Vector3.BACK * half)
		var dye := BERRY if side % 2 == 0 else SEA
		_frontage(half, dye)
		_tower(dye)
		_flush(side)
		if cutaway:
			var parts: Array[Node3D] = []
			for i in range(first, get_child_count()):
				var node := get_child(i) as Node3D
				if node != null and not node is Light3D:
					parts.append(node)
			_fronts.append({"parts":parts, "outward":axis.z, "edge":half - 0.35})


## Hide only scenery between the lens and the square. Keep the street
## lighting, the opposing elevations and all reported cover in place.
func sightline(camera: Vector3) -> void:
	for front: Dictionary in _fronts:
		var show_front: bool = camera.dot(front.outward) < front.edge
		for part: Node3D in front.parts:
			part.visible = show_front


func _process(dt: float) -> void:
	# Four pivots, independent of combat and the number of players.
	if not is_instance_valid(_court):
		return
	var still := is_instance_valid(_court.hud) and _court.hud.reduce_motion
	if not still:
		_seconds = fmod(_seconds + dt, 40.0)
	for i in _pendulums.size():
		_pendulums[i].rotation.z = 0.0 if still else 0.205 * sin(_seconds * TAU / 5.0 + PI * 0.5 * (i % 2))


func _frontage(half: float, dye: Color) -> void:
	_block(Vector3(0, 3.6, 3.34), Vector3(2.0 * half + 6.5, 7.2, 0.6), SLATE)
	var count := maxi(2, roundi((half - 2.0) / 4.7))
	var pitch := (half - 2.2) / count
	for side: float in [-1.0, 1.0]:
		for j in count:
			var x := side * (3.12 + (j + 0.5) * pitch)
			var hue := dye if j % 2 == 0 else Color("7a5481")
			_stall(x, pitch, hue, j)
	# Wires drape from the tower to the corners. Amber and blue
	# lanterns sit high above the silhouettes and stay out of aiming lanes.
	for side: float in [-1.0, 1.0]:
		var last := Vector3(2.95 * side, 7.93, 0.66)
		var links := count * 4
		for j in range(1, links + 1):
			var u := float(j) / links
			var next := Vector3(side * lerpf(2.95, half, u), 7.93 - 6.1 * u * (1.0 - u), 0.66)
			_strut(last, next, 0.036, IRON)
			if j % 2:
				var p := next + Vector3.DOWN * 0.32
				var shade := HONEY if j % 4 == 1 else Color("9bd8cd")
				_block(p, Vector3(0.29, 0.42, 0.29), shade, Surface.LAMP, Basis(Vector3.BACK, PI * 0.25))
				_block(p + Vector3.UP * 0.27, Vector3(0.34, 0.08, 0.34), GOLD, Surface.COPPER)
				_block(p + Vector3.DOWN * 0.34, Vector3(0.084, 0.18, 0.084), GOLD)
			last = next


func _stall(x: float, pitch: float, dye: Color, index: int) -> void:
	var peak := 7.25 + 0.42 * (index % 3)
	_block(Vector3(x, peak * 0.5, 2.77), Vector3(pitch - 0.04, peak, 0.69), Color("614358"))
	_block(Vector3(x, 4.2, 2.11), Vector3(pitch, 0.27, 1.15), OAK)
	_block(Vector3(x, peak, 2.18), Vector3(pitch, 0.27, 1.42), SLATE)
	for s: float in [-1.0, 1.0]:
		_block(Vector3(x + s * pitch * 0.47, peak * 0.5, 2.05), Vector3(0.18, peak, 0.49), IRON)
		_strut(Vector3(x + s * pitch * 0.44, 4.41, 1.99), Vector3(x, peak - 0.2, 1.99), 0.136, OAK)
		var w := Vector3(x + pitch * 0.22 * s, 5.48, 1.75)
		_block(w, Vector3(0.92, 1.72, 0.16), IRON)
		for j in 3:
			var pane := w + Vector3(0, 0.50 * (j - 1), -0.09)
			var glow := Color("d59961") if (index + j) % 3 else Color("ac796c")
			_block(pane, Vector3(0.745, 0.422, 0.08), glow, Surface.LAMP)
		_block(w + Vector3.FORWARD * 0.16, Vector3(0.06, 1.67, 0.037), OAK)
	# Stepped gables and the occasional distant chimney.
	for k in 7:
		var width := pitch * (1.0 - k * 0.132)
		var at := Vector3(x, peak + 0.19 + k * 0.33, 2.95)
		_block(at, Vector3(width, 0.345, 2.8), SLATE.lightened(0.05 * (k % 2)))
		_block(at + Vector3.FORWARD * 1.44, Vector3(width, 0.068, 0.09), COPPER, Surface.COPPER)
	if index % 2 == 0:
		_block(Vector3(x + 1.2, peak + 1.4, 3.84), Vector3(0.58, 3.0, 0.62), IRON)
		_block(Vector3(x + 1.2, peak + 2.88, 3.84), Vector3(0.84, 0.18, 0.94), DUSK)
	# The stalls alternate apothecaries with florists. Dark shelving at
	# eye height gives the brighter fabrics and moving wizards room.
	if index % 2:
		_planter(Vector3(x, 0, 1.32), pitch - 1.0, Color("fca4ac"))
	else:
		_bench(x, pitch)
	for s: float in [-1.0, 1.0]:
		_block(Vector3(x + s * pitch * 0.454, 1.77, 0.35), Vector3(0.16, 3.54, 0.19), OAK)
		_strut(Vector3(x + s * pitch * 0.454, 2.77, 0.35), Vector3(x + s * pitch * 0.325, 3.32, 0.35), 0.09, COPPER)
	var strip := (pitch - 0.13) / 9.0
	for i in 9:
		var px := x + strip * (i - 4)
		var tint := dye if i % 2 == 0 else CANVAS
		_block(Vector3(px, 3.87, 1.28), Vector3(strip, 0.132, 2.36), tint, Surface.MASONRY, Basis(Vector3.RIGHT, -0.37))
		_block(Vector3(px, 3.29, 0.19), Vector3(strip, 0.33, 0.14), tint)
		_block(Vector3(px, 3.08, 0.19), Vector3(strip * 0.73, 0.105, 0.135), tint)
		_block(Vector3(px, 3.02, 0.19), Vector3(strip * 0.47, 0.069, 0.135), GOLD, Surface.COPPER)
	_ivy(x + 0.44 * pitch, 1.68, 7.08, 9)


func _tower(dye: Color) -> void:
	_block(Vector3(0, 2.89, 2.29), Vector3(5.95, 5.78, 2.41), SLATE)
	_door(0.93, DUSK, Color("ffc378"))
	for s: float in [-1.0, 1.0]:
		_lamp(Vector3(2.57 * s, 2.93, 0.78), HONEY)
		_block(Vector3(s * 2.42, 8.08, 1.70), Vector3(0.68, 5.16, 2.1), DUSK)
		for y: float in [5.8, 6.17, 9.85, 10.34]:
			_block(Vector3(s * 2.42, y, 1.65), Vector3(0.94, 0.165, 2.4), COPPER, Surface.COPPER)
		for j in 5:
			var a := Vector3(s * (2.04 - j * 0.253), 9.14 + j * 0.241, 1.56)
			_block(a, Vector3(0.405, 0.66, 1.79), DUSK)
		_block(Vector3(s * 2.43, 8.0, 0.51), Vector3(0.64, 2.92, 0.093), dye)
		_block(Vector3(s * 2.43, 7.89, 0.44), Vector3(0.368, 0.368, 0.056), HONEY, Surface.LAMP, Basis(Vector3.BACK, PI * 0.25))
	_block(Vector3(0, 8.43, 4.15), Vector3(5.48, 5.28, 0.27), Color("615269"))
	for i in range(-4, 5):
		_block(Vector3(i * 0.49, 8.26, 3.97), Vector3(0.22, 4.35, 0.12), Color("da8552"), Surface.LAMP)
	for y: float in [5.42, 10.5]:
		_block(Vector3(0, y, 1.97), Vector3(6.02, 0.39, 3.62), SLATE)
		_block(Vector3(0, y + 0.21, 1.97), Vector3(6.14, 0.087, 3.71), GOLD, Surface.COPPER)
	# Parent the swing beneath a fixed yoke so tilted bells never move
	# the facade or block a ray. A tiny crosspiece bridges the pivot.
	var mount := Node3D.new()
	add_child(mount)
	mount.transform = _frame * Transform3D(Basis.IDENTITY, Vector3(0, 9.73, 1.95))
	var arm := Node3D.new()
	mount.add_child(arm)
	_pendulums.append(arm)
	var bell := Models.dress(arm, "tower_bell")
	bell.scale = Vector3.ONE * 2.18
	bell.position.y = -3.85
	_block(Vector3(0, 10.04, 1.95), Vector3(1.11, 0.71, 0.43), GOLD, Surface.COPPER)
	for j in 13:
		var span := 0.32 + 5.64 * pow(1.0 - j / 13.0, 1.64)
		var y := 10.94 + j * 0.355
		_block(Vector3(0, y, 2.4), Vector3(span, 0.36, span * 0.73), PATINA if j % 3 else SLATE)
	_block(Vector3(0, 15.76, 2.4), Vector3(0.15, 1.43, 0.15), GOLD, Surface.COPPER)
	_block(Vector3(0, 16.55, 2.4), Vector3.ONE * 0.39, HONEY, Surface.LAMP, Basis(Vector3.BACK, PI * 0.25))
