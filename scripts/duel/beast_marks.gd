extends VoxelShape
## Transient, depth-tested cues. One pooled mesh for the whole court. The
## referee's target point and radius stay fixed throughout the wind-up.
const Storm := preload("res://scripts/duel/coop_storm.gd")
const Tome := preload("res://scripts/duel/coop_tome.gd")
const PALETTE := {"alchemy_toad": Color("a4e96d"), "living_bell": Color("ffbd55"), "glyph_moth": Color("c68bff"),
	"mirror_double": Color("7deafa"), "forgotten_lecturer": Color("ffb35a"), "moth_mother": Color("ff82dd"), "devouring_cloud": Storm.TINT, "open_tome": Tome.GOLD}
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
			if a.cid == Tome.ID:
				Tome.outline(cells, mem, phase)
			else:
				_windup(cells, a.cid, mem.aim, mem.radius, phase, int(mem.get("phase", 1)))
		var elapsed := clock - float(mem.get("impact_time", -100.0))
		if elapsed >= 0 and elapsed < Tuning.f("party.after_s"):
			if a.cid == Tome.ID:
				Tome.burst(cells, mem, elapsed / Tuning.f("party.after_s"))
			else:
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
	# Four twisting columns draw a gate upward. No horizontal hazard rim.
	for arm in 4:
		for i in 18:
			var lift := i / 17.0
			var axis := _radial(arm * 0.25 + lift * 0.12 + opening * 0.22)
			var point := at + axis * (1.0 - 0.58 * lift * lift)
			point.y += lift * (0.45 + opening * 2.05)
			var spark := fposmod(2.0 * opening - lift, 1.0) < 0.12
			cells.append(cube(point, 0.092 + 0.056 * opening, HOT if spark else hue, 1.7, 0.0))


static func _windup(cells: Array, kind: String, at: Vector3, radius: float, phase: float, stage := 1) -> void:
	var hue: Color = PALETTE[kind]
	at.y = 0.075
	var bright := 1.25 + phase * phase
	# Dark-backed bearings stay at the exact threat radius, including on the
	# white lake. Short inward teeth grow brighter as commitment approaches.
	var teeth := clampi(ceili(radius * 2.2) * 4, 16, 72)
	for i in teeth:
		var axis := _radial(i / float(teeth))
		var edge := at + axis * radius
		var major := i % 4 == 0
		if major:
			cells.append(cube(edge, 0.15, RIM, 0.0, 0.0))
			edge.y += 0.125
		cells.append(cube(edge, 0.126 if major else 0.087, HOT if major else hue, bright, 0.0))
		if i % 2 == 0:
			cells.append(cube(edge - axis * 0.135, 0.064 + 0.045 * phase, hue, bright, 0.0))
	if kind == Storm.ID:
		# Three broken lightning forks converge on the locked spot. After
		# the phase change they give way to arrows pointing out and down.
		for j in 3:
			var outward := _radial(j / 3.0)
			var wing := outward.cross(Vector3.UP)
			for i in 16:
				var u := float(i) / 15.0
				var point := at + outward * radius * (0.13 + u * 0.63)
				if stage == 1:
					point += wing * radius * 0.13 * sin(u * TAU * 1.5)
					point.y += (1.0 - phase) * 0.4 * (1.0 - u)
				else:
					point.y += (1.0 - u) * (0.73 - 0.51 * phase)
				cells.append(cube(point, 0.154, Storm.EDGE, 0.34, 0.0))
				cells.append(cube(point + Vector3.UP * 0.105, 0.11, HOT if i % 4 == 0 else hue, bright, 0.0))
			if stage == 2:
				for side: float in [-1.0, 1.0]:
					for i in 5:
						var tip := at + outward * radius * 0.76
						var barb := (wing * side - outward + Vector3.UP) * (i * 0.094)
						cells.append(cube(tip + barb, 0.168, HOT, bright, 0.0))
		return
	if kind == "living_bell":
		# Broken sound fronts climb outward from the bell in eight sectors.
		var pulse := fposmod(phase * 2.0, 1.0)
		for i in 96:
			if i % 12 > 8:
				continue
			var crest := sin(PI * (i % 12) / 8.0)
			var dir := _radial(i / 96.0)
			var p := at + dir * radius * (0.14 + 0.68 * pulse + crest * 0.09)
			p.y += sin(PI * pulse) * (0.15 + 0.55 * crest)
			cells.append(cube(p, 0.135, HOT if i % 12 == 4 else hue, bright, 0.0))
			if i % 3 == 1:
				cells.append(cube(p - dir * radius * 0.085, 0.089, hue, bright, 0.0))
		return
	for side in [-1.0, 1.0]:
		var hand := Vector3.RIGHT * float(side)
		match kind:
			"alchemy_toad":
				# Two webbed prints. Three toes splay from each landing pad.
				var pad := at + hand * radius * lerpf(0.49, 0.28, phase)
				pad.z += radius * 0.17
				cells.append(cube(pad, 0.23, HOT, bright, 0.0))
				for toe in range(-1, 2):
					var way := Vector3(0.24 * toe, 0, -0.51 + 0.08 * absf(toe))
					for j in range(1, 7):
						var p := pad + way * radius * (j / 6.0)
						cells.append(cube(p, 0.18 if j == 6 else 0.105, HOT if j == 6 else hue, bright, 0.0))
			"mirror_double":
				# Two cut-glass halves slide towards a common seam.
				for i in 17:
					var z := (i - 8) / 8.0
					var cut := 0.30 * (1.0 - absf(z))
					var mid := at + Vector3.BACK * radius * z * 0.56
					var edge := mid + hand * radius * (0.38 - 0.30 * phase + cut)
					cells.append(cube(edge, 0.115, HOT if i % 8 == 0 else hue, bright, 0.0))
					if i % 2 != 0:
						cells.append(cube(edge - hand * radius * cut, 0.077, hue, bright, 0.0))
			"forgotten_lecturer":
				# A spellbook opens. Lines of script lift from its pages.
				for j in 8:
					var u := j / 7.0
					var page := at + hand * radius * (0.04 + u * 0.62)
					page.y += sin(PI * u) * (0.15 + 0.16 * phase)
					var end := Vector3.BACK * radius * (0.36 - 0.08 * u)
					cells.append(cube(page + end, 0.15, hue, bright, 0.0))
					cells.append(cube(page - end, 0.15, hue, bright, 0.0))
					cells.append(cube(page + Vector3.UP * (0.50 * phase), 0.095, HOT, bright, 0.0))
					cells.append(cube(at + hand * radius * 0.66 + end * (2.0 * u - 1.0), 0.13, hue, bright, 0.0))
			"glyph_moth", "moth_mother":
				# A diving moth folds a single pair. The queen keeps a second
				# smaller pair beating in the opposite direction.
				var queen := kind == "moth_mother"
				var flutter := 0.5 + 0.5 * sin(phase * TAU * 2.0)
				for wing in (2 if queen else 1):
					for i in 17:
						var u := i / 16.0
						var spread := sin(u * PI) * (0.74 if wing == 0 else 0.47)
						var lift := flutter if wing == 0 else 1.0 - flutter
						var p := at + hand * radius * spread * (1.0 - 0.28 * phase)
						p.y += spread * (0.32 + lift) * (1.0 - phase)
						p.z += radius * (u - 0.55) * (1.0 if not queen else (-0.73 if wing == 0 else 0.63))
						cells.append(cube(p, 0.14 if queen else 0.107, HOT if i % 8 == 0 else hue, bright, 0.0))


static func _burst(cells: Array, kind: String, at: Vector3, radius: float, progress: float) -> void:
	var hue: Color = PALETTE[kind]
	var fade := 1.0 - progress
	var reach := radius * (1.0 - pow(fade, 4))
	if kind != "glyph_moth":
		at.y = 0.07
	var rays := 72 if kind == "living_bell" else 36
	for i in rays:
		var u := i / float(rays)
		var h := (i * 7 % 13) / 13.0
		var axis := _radial(u)
		var point := at + axis * reach
		var trail := -axis * 0.19
		match kind:
			"alchemy_toad":
				# Heavy earth splash, with short and long ballistic droplets.
				point = at + axis * reach * (0.49 + h * 0.51)
				point.y += (0.38 + h * 0.85) * 4.0 * progress * fade
				trail.y = 0.32 * (progress - 0.5)
			"mirror_double":
				var side := -1.0 if i % 2 else 1.0
				point = at + Vector3(side * 0.58, 0, 0.72 * sin(u * TAU)) * reach
				point.y += (0.4 + h * 1.8) * 4.0 * progress * fade
				trail = Vector3(-side * 0.12, -0.23, 0)
			"living_bell":
				point.y += (0.38 + 0.2 * sin(u * TAU * 8.0)) * sin(progress * PI)
				trail = -axis * 0.58
			"devouring_cloud":
				# Branched discharges skate across the ice and throw up spray.
				var fork := _radial(floorf(i / 6.0) / 6.0)
				point = at + fork * reach * (0.12 + 0.16 * (i % 6))
				point += fork.cross(Vector3.UP) * 0.21 * sin(i * 2.2)
				point.y += (0.22 + h * 1.6) * 4.0 * progress * fade
				trail = Vector3.DOWN * 0.19
			"forgotten_lecturer":
				# Loose pages spiral up in the wake of the book slam.
				point = at + _radial(u + 0.42 * progress) * reach * (0.28 + h * 0.72)
				point.y += (0.7 + 1.9 * h) * progress
				trail = Vector3(-axis.z, 0.35, axis.x) * 0.19
			"glyph_moth", "moth_mother":
				var queen := kind == "moth_mother"
				var petal := absf(sin(u * TAU * (2 if queen else 1)))
				point = at + axis * reach * (0.35 + 0.65 * petal)
				point.y += progress * (0.5 + (2.3 if queen else 1.1) * h)
				trail = Vector3(-axis.z, -0.65, axis.x) * 0.19
		cells.append(cube(point, 0.165 * fade, HOT if i % 6 == 0 else hue, 2 * fade, 0.0))
		cells.append(cube(point + trail * fade, 0.08 * fade, hue, 1.3 * fade, 0.0))
