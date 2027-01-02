extends Courtyard
## Layout is deterministic even when a player joins again with a different
## camera. All blockable paths and interactive objects exist on the server.
var theme: String
var bounds: Rect2
var _radius: float
const Springs = preload("res://scripts/ordan/maps/college_springs.gd")
var springs: Springs


func build(headless_: bool) -> void:
	_stage_duel(headless_)
	name = theme.to_pascal_case()
	var side := Tuning.f("relics.open_side_m") if open_arena else float(Tuning.arr("relics.side_m")[group_size - 2])
	_radius = Tuning.f("relics.open_spawn_m") if open_arena else float(Tuning.arr("relics.ring_m")[group_size - 2])
	bounds = Rect2(-Vector2.ONE * side * 0.5, Vector2.ONE * side)
	floor_body = FloorLayer.build(self, bounds.grow(1.0), 0.0, false)
	structure = Structure.attach(self, not headless)
	ward = AcademyWard.build(self, {"x0": bounds.position.x, "x1": bounds.end.x,
		"z0": bounds.position.y, "z1": bounds.end.y, "floor_y": 0.0}, not headless)
	relics = load("res://scripts/ordan/maps/arena_relics.gd").new()
	relics.name = "Relics"
	add_child(relics)
	relics.setup(self, theme)
	_spawns()
	if group_size > 2:
		party_spawns(group_size)
	if trial_room and theme == "greenhouse":
		_teaching_beds()
	else:
		_duel_cover()
	structure.finalize()
	cam = Camera3D.new()
	add_child(cam)
	cam.position = Vector3(-8, 5, 9)
	cam.look_at(Vector3.UP)
	cam.current = true
	if not headless:
		var art := "market_views" if theme == "bell_market" else "garden_views"
		var scene: Variant = load("res://scripts/ordan/maps/%s.gd" % art).new()
		add_child(scene)
		scene.dress(self, bounds, theme)
	else:
		# Bell Market shares the alchemy sky, even though its paving differs.
		var room := 0 if theme == "bell_market" else ["alchemy_lab", "greenhouse", "graveyard"].find(theme)
		if room >= 0:
			add_child(preload("res://scripts/ordan/maps/garden_views.gd").make_moon(room))
	sound = SoundDirector.attach(self)


## The introductory encounter uses breakable stone beds, without referee-
## controlled traps. Keep the saplings, creatures and starting camera clear.
func _teaching_beds() -> void:
	for side: float in [-1.0, 1.0]:
		for x: float in [-5.0, 0.0, 5.0]:
			_wall(Vector3(x, 0, side * 7.5), 0.0 if side < 0.0 else PI)
		_wall(Vector3(8.5, 0, side * 5.0), side * 0.65)


func _duel_cover() -> void:
	if theme == "bell_market":
		_market()
		return
	for i in spawns.size():
		var axis: Vector3 = spawns[i].position.normalized()
		_lane(axis)
	# Always leave a clean axis for the opening move in singles. Four
	# corners flank the duel, and a larger second circuit divides the FFA.
	if group_size == 2 or open_arena:
		for i in 4:
			var angle := PI * (0.25 + i * 0.5)
			_inner(Vector3(cos(angle), 0, sin(angle)))
	# Fly the college's colours over the approaches, halfway between lanes.
	# Never block the opening shot or occupy a spawn pad.
	var seats := spawns.size()
	var a: Vector3 = spawns[0].position
	var start := atan2(a.z, a.x) + PI / seats
	var distance := 7.1 if open_arena else clampf(_radius * 0.48, 3.9, 5.1)
	for i in seats:
		var angle := start + TAU * i / seats
		var n := Vector3(cos(angle), 0, sin(angle))
		relics.hang(n * distance, atan2(-n.x, -n.z), theme)
	if not trial_room:
		springs = Springs.new()
		springs.name = "RinseSprings"
		add_child(springs)
		springs.setup(self, theme)


func party_spawns(count: int) -> void:
	super.party_spawns(count)
	for marker: Marker3D in spawns:
		marker.position = marker.position.normalized() * _radius


func safe_return(point: Vector3) -> bool:
	return (springs == null or springs.safe(point)) and relics.safe(point) and super.safe_return(point)


func _wall(at: Vector3, yaw: float) -> void:
	var wall := Breakable.make(self, "ac_low_wall", "stone", at, yaw, _box(Vector3(3.1, 0.92, 0.6)),
		Vector3.UP * 0.46, [], {}, not headless, Tuning.f("cover.wall_hp_mul"))
	wall.solid_rubble = true
	low_walls.append(wall)
	Breakable.warm(wall.model, true)
	if not headless:
		load("res://scripts/ordan/maps/relic_models.gd").accent(wall, theme)


func _lane(n: Vector3) -> void:
	var t := Vector3(-n.z, 0, n.x)
	var yaw := atan2(n.x, n.z)
	var edge := n * (_radius - 2.8)
	var flank := edge + t * 2.7
	var far := n * (_radius + 0.5) - t * 3.8
	match theme:
		"alchemy_lab":
			_wall(edge - t * 2.6, yaw + 0.28)
			relics.place("flask", flank, yaw)
			relics.place("oil", far, yaw)
			add_wood_screen(n * (_radius + 0.8) + t * 3.5, yaw + PI * 0.35)
			if group_size > 2:
				relics.place("acid", n * (_radius - 4.85) + t * 0.95, yaw)
		"greenhouse":
			_wall(far, yaw - 0.35)
			relics.place("seed", flank, yaw - 0.25)
			relics.place("glass", n * (_radius - 1.4) + t * 2.0, yaw)
			add_wood_screen(edge - t * 2.25, yaw + 0.7)
		"graveyard":
			_wall(far, yaw)
			relics.place("tomb", flank, yaw + 0.28)
			relics.place("tomb", edge - t * 2.1, yaw - 0.35)
			add_wood_screen(n * (_radius + 0.4) + t * 3.8, yaw + PI / 2.0)


## A clear spoke for every starting pad. The doors to the next two
## spokes are offset, so the long lane and the covered route cross.
## All sectors turn together, including the adjacent seats of a team.
func _market() -> void:
	var half_step := PI / spawns.size()
	var belfry := 7.85 if open_arena else maxf(4.65, _radius * 0.45)
	var gallery := 15.64 if open_arena else maxf(8.0, _radius + 1.1)
	for marker: Marker3D in spawns:
		var n := marker.position.normalized()
		var t := Vector3(-n.z, 0, n.x)
		var side := n * cos(half_step) + t * sin(half_step)
		var yaw := atan2(n.x, n.z)
		var gate := atan2(side.x, side.z)
		# One chime at the head of each cross street. No spawn is
		# inside the warning radius, even when all are armed together.
		relics.place("bell", side * belfry, gate)
		relics.hang(side * gallery, gate, theme)
		add_wood_screen(n * (_radius - 1.9) + t * 2.85, yaw + 0.55)
		relics.place("seed", n * (_radius - 0.3) - t * 2.46, yaw - 0.42)
		if open_arena:
			# A second, lower circuit lets a returning player cross the
			# exposed stretch in two dashes. The centre remains open.
			_wall(n * 12.25 - t * 2.7, yaw - 0.44)
			relics.place("flask", n * 12.9 + t * 2.45, yaw)
		else:
			_wall(n * (_radius + 2.75) - t * 3.1, yaw - 0.42)
			relics.place("flask", side * (gallery + 2.95), gate)


func _inner(n: Vector3) -> void:
	var yaw := atan2(n.x, n.z)
	var at := n * (8.5 if open_arena else 9.7)
	match theme:
		"alchemy_lab":
			relics.place("acid", at, yaw)
			_wall(n * 5.5, yaw)
		"greenhouse":
			relics.place("seed", at, yaw)
			relics.place("glass", n * (5.8 if open_arena else 8.9), yaw)
			if open_arena:
				_wall(n * 6.4, yaw + PI / 2.0)      # (clear of all that comes down round the old cactus, off the middle as it stands)
		"graveyard":
			relics.place("tomb", at, yaw)
			_wall(n * 5.5, yaw + 0.5)
	if open_arena:
		add_wood_screen(n * 11.5, yaw + PI * 0.25)
