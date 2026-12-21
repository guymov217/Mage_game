extends VoxelShape
## Transient, depth-tested cues. One pooled mesh for the whole court. The
## referee's target point and radius stay fixed throughout the wind-up.
const PALETTE := {"alchemy_toad": Color("a4e96d"), "living_bell": Color("ffbd55"), "glyph_moth": Color("c68bff"),
	"mirror_double": Color("7deafa"), "forgotten_lecturer": Color("ffb35a"), "moth_mother": Color("ff82dd")}
const RIM := Color("342544")
const HOT := Color("fff0cc")


func _ready() -> void:
	name = "BeastMarks"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	hide()


func present(arrival: Dictionary, active: Array, clock: float) -> void:
	var cells := []
	if not arrival.is_empty():
		var opening := clampf(1.0 - float(arrival.due) / Tuning.f("open.creature_warning_s"), 0.0, 1.0)
		_portal(cells, arrival.at, PALETTE[arrival.cid], opening)
	for a: Creature in active:
		if not is_instance_valid(a) or not a.alive:
			continue
		var mem := a.memory
		if a.cid == "glyph_moth":
			_wing_dust(cells, a, clock)
		var until := float(mem.get("warn_until", 0.0))
		if until > clock:
			var phase := clampf((clock - float(mem.started)) / maxf(until - float(mem.started), 0.001), 0.0, 1.0)
			_windup(cells, a.cid, mem.aim, mem.radius, phase)
		var elapsed := clock - float(mem.get("impact_time", -100.0))
		if elapsed >= 0 and elapsed < Tuning.f("party.after_s"):
			_burst(cells, a.cid, mem.impact_at, mem.radius, elapsed / Tuning.f("party.after_s"))
	if cells.is_empty():
		hide()
		return
	set_cubes(cells)
	show()


## The moth is only 11 cm deep. A few motes under the wingtips keep
## its direction legible edge-on without changing its collision shape.
static func _wing_dust(cells: Array, a: Creature, clock: float) -> void:
	var frame := a.torso.global_transform
	var hue: Color = PALETTE.glyph_moth
	for side in [-1.0, 1.0]:
		for i in 8:
			var t := fposmod(clock * 1.8 + i / 8.0, 1.0)
			var local := Vector3(float(side) * (0.17 + 0.22 * t), sin(t * TAU + clock * 9.0) * 0.13 - 0.18 * t, -0.42 * t)
			cells.append(cube(frame * local, 0.052 * (1.0 - t), hue, 2.2, 0.0))


static func _radial(turns: float) -> Vector3:
	return Vector3(cos(turns * TAU), 0, sin(turns * TAU))


static func _portal(cells: Array, at: Vector3, hue: Color, opening: float) -> void:
	at.y = 0.07
	# An opening gate grows upward, unlike an attack's flat boundary.
	for i in 48:
		var axis := _radial(i / 48.0 + opening * 0.25)
		var point := at + axis * (1.0 + opening * 0.15)
		cells.append(cube(point, 0.085, HOT if i % 12 == 0 else hue, 1.7, 0.0))
		if i % 4 == 0:
			var rise := fposmod(opening * 3 + (i % 16) / 16.0, 1.0)
			var step := Vector3.UP * (0.5 + opening * 1.7) - axis * 0.35
			for j in 4:
				var height := rise - j * 0.06
				if height > 0.0:
					cells.append(cube(point + step * height, (1.0 - height) * 0.09, hue, 2.3, 0.0))


static func _windup(cells: Array, kind: String, at: Vector3, radius: float, phase: float) -> void:
	var hue: Color = PALETTE[kind]
	at.y = 0.075
	var count_ := clampi(ceili(radius * 23.0), 48, 168)
	var bright := 1.25 + phase * phase
	for i in count_:
		var axis := _radial(i / float(count_))
		var edge := at + axis * radius
		# A dark foot under every bright tick stays legible on lake ice.
		var size_ := 0.115 if i % 4 == 0 else 0.078
		if i % 4 == 0:
			cells.append(cube(edge, size_, RIM, 0.0, 0.0))
			edge.y += size_ * 0.92
		cells.append(cube(edge, size_, HOT if i % 4 == 0 else hue, bright, 0.0))
		if i % 2 != 0:
			continue
		match kind:
			"alchemy_toad", "mirror_double":
				# A second set of prints closes in on the landing spot.
				var inset := radius * lerpf(0.86, 0.1, phase)
				cells.append(cube(at + axis * inset, 0.094, hue, bright, 0.0))
			"living_bell", "forgotten_lecturer":
				# Repeated concentric pulses travel towards the perimeter.
				var ripple := fposmod(phase * 2.0, 1.0)
				var p := at + axis * radius * lerpf(0.12, 1.0, ripple)
				p.y += 0.32 * sin(ripple * PI)
				cells.append(cube(p, 0.085, hue, bright, 0.0))
			"glyph_moth", "moth_mother":
				# Two wings fold from shoulder height to the point of impact.
				var side := -1.0 if i % 4 == 0 else 1.0
				var t := i / float(count_)
				var wing := Vector3(side * sin(t * PI), (1.0 - t) * 1.55, (t - 0.5) * 0.85)
				cells.append(cube(at + wing * (1.0 - phase) * radius, 0.103, hue, bright, 0.0))


static func _burst(cells: Array, kind: String, at: Vector3, radius: float, progress: float) -> void:
	var hue: Color = PALETTE[kind]
	var fade := 1.0 - progress
	var reach := radius * (1.0 - pow(fade, 4))
	if kind != "glyph_moth":
		at.y = 0.07
	var rays := 72 if kind == "living_bell" else 36
	for i in rays:
		var axis := _radial(i / float(rays))
		var h := (i * 7 % 13) / 13.0
		var point := at + axis * reach
		if kind in ["alchemy_toad", "mirror_double"]:
			point.y += (0.38 + h * 0.85) * 4 * progress * fade
		elif kind == "living_bell":
			point.y += (0.25 + h * 0.25) * sin(progress * PI)
		else:
			point.y += progress * (0.6 + 1.5 * h)
			point += Vector3(-axis.z, 0, axis.x) * progress
		cells.append(cube(point, 0.165 * fade, HOT if i % 6 == 0 else hue, 2 * fade, 0.0))
		cells.append(cube(point - axis * 0.19 * fade, 0.08 * fade, hue, 1.3 * fade, 0.0))
