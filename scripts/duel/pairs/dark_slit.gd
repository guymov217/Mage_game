extends "res://scripts/duel/pairs/razor.gd"
## Blades + Shadow. The cut spends the ordinary Razor budget.
## What remains in the air has no force. What remains on a body has
## no power over its eyes, movement, armour or subsequent drawing.
const Strip := preload("res://scripts/duel/pairs/dark_slit_plane.gd")
const Vellum := preload("res://scripts/duel/pairs/dark_slit_art.gd")
var slits := []
var ink := []
var _tracks := {}
var _saw_strip: Strip
var _expires := INF
var _closed := false
var _writer: CasterInput
var _stroke: Stroke
var _already_drawing := []
var _sweep_from := Vector3.INF
var _hoop := Vector3.INF
var lash := {}


func start() -> void:
	lasting = true
	add_to_group(&"pair_conceals_trace")
	for hand: Caster in home.room.hands():
		if is_instance_valid(hand) and is_instance_valid(hand.input) and hand.input.drawing:
			_already_drawing.append(hand.input.stroke)
	super()


func release_look() -> Dictionary:
	return {"chunks": Vellum.DARK, "sparks": [], "light": Color.BLACK, "n": 9}


func _impact_colors() -> Array:
	return Vellum.DARK


func _flash() -> Dictionary:
	# The directional mark below is the entire stain.
	return {"kind":"plaster", "colors":Vellum.DARK, "fill":0.0, "emit":0.0, "size":0.015,
		"climb_s":0.11, "burn_s":0.17, "linger_s":0.24, "top":0.62}


func _drawing() -> Callable:
	return Vellum.flight


func glows() -> Array:
	return []


func busy() -> bool:
	return super() or not slits.is_empty() or not ink.is_empty() or not lash.is_empty()


func _hang(a: Vector3, b: Vector3, across: Vector3, old: Strip = null) -> Strip:
	if retired or _closed or a.distance_squared_to(b) < 0.001:
		return null
	var panel := old
	if panel == null:
		panel = Strip.new()
		slits.append(panel)
		if not is_finite(_expires):
			var power := spec.power * Tuning.f("combo.payload_share")
			_expires = age + Tuning.f("combo.dark_slit_s") * clampf(0.4 + power, 0.73, 1.0)
		if not told.has("slit"):
			note("slit", a)
	panel.set_line(self, a, b, across, by_size("half_m"))
	return panel


func _close(why: String) -> void:
	if _closed:
		return
	_closed = true
	_writer = null
	_stroke = null
	_saw_strip = null
	_tracks.clear()
	for panel: Strip in slits:
		if not retired:
			for side: float in [-1.0, 1.0]:
				var at := panel.origin + panel.axes.x * panel.extent.x * side
				fling(at, panel.across * side * 0.83 + UP * 0.4, 0.061, Vellum.HEM, 0.08, 0.34)
		panel.clear()
	slits.clear()
	note(why)


func obscures(a: Vector3, b: Vector3) -> bool:
	if retired or _closed or not a.is_finite() or not b.is_finite():
		return false
	for panel: Strip in slits:
		if panel.crosses(a, b):
			return true
	return false


func _sign(author: Wizard) -> Vector3:
	var hand: Caster = home.room.hand(author.slot)
	if is_instance_valid(hand) and hand.wizard == author and is_instance_valid(hand.input):
		var tr := hand.input.trace
		if is_instance_valid(tr) and tr.is_inside_tree() and not tr.released:
			return tr.global_position
	return author.tip()


func hides_trace(viewer: Wizard, author: Wizard) -> bool:
	if retired or _closed or slits.is_empty() or viewer == author or not is_instance_valid(viewer) or not is_instance_valid(author):
		return false
	if not is_instance_valid(viewer.f) or not is_instance_valid(viewer.f.head) or not is_instance_valid(author.f):
		return false
	# Only the next new stroke spends a slit. Do not hide a concurrent
	# drawing behind someone else's stroke, or one already in progress.
	var hand: Caster = home.room.hand(author.slot)
	if not is_instance_valid(hand) or hand.wizard != author or not is_instance_valid(hand.input):
		return false
	var ci := hand.input
	if not ci.drawing or ci.stroke == null or ci.stroke == ev.stroke or ci.stroke in _already_drawing:
		return false
	if _stroke != null and (ci != _writer or ci.stroke != _stroke):
		return false
	return obscures(viewer.f.head.global_position, _sign(author))


## Perception queries are pure. Only a real pen moving behind this
## finite sheet reserves the one use. A sidestep restores sight at once.
func _watch_pen() -> void:
	if _stroke != null:
		if not is_instance_valid(_writer) or not _writer.drawing or _writer.stroke != _stroke:
			_close("spent")
		return
	for hand: Caster in home.room.hands():
		if not is_instance_valid(hand) or not is_instance_valid(hand.input) or not is_instance_valid(hand.wizard):
			continue
		var ci := hand.input
		if not ci.drawing or ci.stroke == null or ci.stroke == ev.stroke or ci.stroke in _already_drawing:
			continue
		var at := _sign(hand.wizard)
		for f: Fighter in Growth.bodies():
			if f == hand.wizard.f or not f.alive or not home.can_hit(f) or not is_instance_valid(f.torso):
				continue
			var eye := f.head.global_position if is_instance_valid(f.head) else f.torso.global_position + UP * 0.37
			if obscures(eye, at) and sees(eye, at):
				_writer = ci
				_stroke = ci.stroke
				note("hidden", hand.wizard)
				return


func _send(at: Vector3, way: Vector3, k: float, turn := 0.0, speed := -1.0) -> void:
	var before := thrown.size()
	super(at, way, k, turn, speed)
	if thrown.size() == before:
		return
	var p: SolidPieces.Piece = thrown.back()
	p.hits = p.bounces + 1
	if spec.form == "burst":
		p.set_meta(&"ice_orbit_share", k)
	_tracks[p] = {"a": at, "dir": way.normalized(), "turn": turn, "panel": null}
	for child in get_children():
		if child is Carrier and child.piece == p:
			child.material_override = Vellum.ripple()


func burst() -> void:
	for i in range(-1, 2):
		var d := (ev.aim_dir + UP * i * tan(deg_to_rad(float(cfg.burst_deg)))).normalized()
		_send(ev.tip, d, 1.0 / 3.0, i * 0.29)
	cue("stone_whistle", ev.tip)


func _trail(p: SolidPieces.Piece, at: Vector3) -> void:
	if not _tracks.has(p) or _closed:
		return
	var entry: Dictionary = _tracks[p]
	if at.distance_squared_to(entry.a) < 0.001:
		return
	var direction: Vector3 = (entry.a as Vector3).direction_to(at)
	entry.panel = _hang(entry.a, at, Art.edge(direction, float(entry.turn)), entry.panel)


func _edge_reached(p: SolidPieces.Piece, at: Vector3) -> void:
	if p.ward_hit:
		_close("ward")
	else:
		_trail(p, at)
	_tracks.erase(p)


func _meets(p: SolidPieces.Piece, hit: Dictionary, k: float, turn: float) -> void:
	if not retired:
		super(p, hit, k, turn)


func _slice(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float, turn := 0.0) -> void:
	if retired or not is_instance_valid(f) or DuelDodge.passing(f) or (not f is Creature and friend(f)):
		return
	super(f, p, at, way, k, turn)
	if spec.form == "rune" and not trap.is_empty() and struck.has(f.get_instance_id()):
		var mid: Vector3 = trap.at + UP * float(cfg.low_m)
		var span := flat_aim().cross(UP) * minf(1.42, float(trap.r))
		_hang(mid - span, mid + span, UP)


func _on_body(h: HitEvent, part: VoxelPart) -> void:
	if retired or not is_instance_valid(part) or h.get_meta(&"pair", "") != "blades+shadow":
		return
	if ink.any(func(s): return s.p == part):
		return
	var line := Lips.open(part, h, cfg, true)
	line.end = age + float(cfg.stain_s)
	ink.append(line)
	note("stain", part)


func _on_beast(p: VoxelPart, h: HitEvent) -> void:
	_on_body(h, p)


func wall() -> void:
	super()
	if posts.size() < 2:
		return
	for i in int(cfg.rows):
		var level := UP * (0.19 + float(cfg.slat_m) * i)
		_hang(posts.front() + level, posts.back() + level, UP)


func nova() -> void:
	super()
	_hoop = fan
	_hoop.y = source.head.global_position.y if is_instance_valid(source.head) else fan.y + 0.58


func _ring() -> void:
	super()
	if fan.is_finite() or not _hoop.is_finite():
		return
	var n := 16
	var d := flat_aim() * spec.radius_m
	for i in n:
		var a := _hoop + d.rotated(UP, i * TAU / n)
		var b := _hoop + d.rotated(UP, (i + 1) * TAU / n)
		if sees(_hoop, a) and sees(_hoop, b):
			_hang(a, b, UP)
	_hoop = Vector3.INF


func _hunt() -> void:
	var foot := hunt
	hunt = Vector3.INF
	var above := foot + UP * float(cfg.rise_m)
	var cap := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(foot + UP * 0.07, above, MASK))
	if not cap.is_empty():
		above = cap.position
		_prop(SolidPieces.breakable_of(cap.collider), above, UP, 0.65)
	_hang(foot, above, flat_aim().cross(UP))
	var mid := foot.lerp(above, 0.52)
	var target: Fighter
	var nearest := INF
	var part: VoxelPart
	for hit: Array in near(mid, float(cfg.hunt_m)):
		if float(hit[1]) < nearest and not DuelDodge.passing(hit[0]):
			target = hit[0]
			part = hit[2]
			nearest = hit[1]
	if is_instance_valid(target) and is_instance_valid(part):
		# The dark stroke stays at its planted spot after the edge lashes out.
		var push := (part.global_position - mid).slide(UP).normalized()
		lash = {"a": mid, "b": part.global_position, "born": age}
		_slice(target, part, part.global_position, (UP + push * 0.55).normalized(), 0.9)
		note("rising", target)
	cue("stone_whistle", mid)


func _snag(h: HitEvent, sleeve: VoxelPart) -> void:
	if retired or coat <= 0.0 or not is_instance_valid(sleeve):
		return
	var from := sleeve.global_position
	var right := flat_aim().cross(UP)
	_hang(from - right * float(cfg.guard_m) * 0.5, from + right * float(cfg.guard_m) * 0.5, UP)
	super(h, sleeve)


func _swing() -> void:
	if _closed or not is_instance_valid(ev.caster):
		return
	var hand: Caster = home.room.hand(source.slot)
	if not is_instance_valid(hand) or not is_instance_valid(hand.input) or not hand.input.drawing:
		_sweep_from = Vector3.INF
		return
	var at := ev.caster.tip()
	if not _sweep_from.is_finite():
		_sweep_from = at
	elif _sweep_from.distance_to(at) >= float(cfg.cut_m):
		if slits.size() >= 4:
			var oldest: Strip = slits.pop_front()
			oldest.clear()
		_hang(_sweep_from, at, UP)
		_sweep_from = at


func felt(school: String, at: Vector3, r: float, energy: float, away: Vector3) -> void:
	if retired:
		return
	super(school, at, r, energy, away)
	if school == "light":
		lit_segment(at, at, r, null)


func lit_segment(a: Vector3, b: Vector3, width: float, _skin: Fighter) -> void:
	if retired or _closed:
		return
	for panel: Strip in slits:
		if panel.crosses(a, b, width):
			cue("prism_split", panel.origin)
			_close("lit")
			return


func work(dt: float) -> void:
	if retired:
		return
	super(dt)
	for p: SolidPieces.Piece in _tracks.keys():
		if p.ward_hit:
			_close("ward")
			break
		if not p.in_flight():
			_tracks.erase(p)
			continue
		var e: Dictionary = _tracks[p]
		# SolidPieces advances after us. At an Earth contact the velocity
		# already points away, but the last sweep still leads into the bend.
		var d := p.prev.direction_to(p.pos)
		if not d.is_zero_approx() and d.dot(e.dir) < 0.94:
			e.a = p.prev
			e.dir = d
			e.panel = null
		_trail(p, p.pos)
	if not saw.is_empty() and not _closed:
		_saw_strip = _hang(saw.from, saw.to, Art.edge(saw.dir, 0.0), _saw_strip)
	if coat > 0.0:
		_swing()
	if not lash.is_empty() and age >= float(lash.born) + 0.23:
		lash.clear()
	for stain: Dictionary in ink.duplicate():
		if not Lips.live(stain) or age >= float(stain.end):
			ink.erase(stain)
	if not slits.is_empty():
		if age >= _expires:
			_close("frayed")
		else:
			var u := smoothstep(0.0, float(cfg.fray_s), _expires - age)
			if u < 1.0:
				for panel: Strip in slits:
					panel.fray(u)
			_watch_pen()


func retire() -> void:
	super()
	_close("withdrawn")
	held = -1.0
	coat = 0.0
	posts.clear()
	trap.clear()
	lash.clear()
	ink.clear()
	stuck.clear()
	saw.clear()
	hunt = Vector3.INF
	fan = Vector3.INF
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func paint(out: Array) -> void:
	Vellum.paint(self, out)
