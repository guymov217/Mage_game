extends Node
## The destruction test room's probe (docs/tech/destruction.md sections 13.4 and 17): main.gd -- --probe destruction_room.
## Every blow is spell-like and goes through the real hit path: a HitEvent with a radius (a bolt's burst) handed to
## StructureHits.area, whose blows wait in HitQueue's Breakable lane and land through Breakable.struck. No node is ever
## deleted by the probe; the support graph, the budgets and the effects do the rest. Deterministic (seeded, timed in
## physics steps). DR_SCENE picks what it does:
##   perf      headless, --fixed-fps 120: tick cost (wall time between physics frames) intact, through the breach, through
##             every other break, and after (the rubble fixed and merged); mean and p99 per phase; the budgets' peaks.
##   overview  the intact room, lit: a still (SHOT_DIR/break_room_overview.png).
##   breach    load-bearing wall L knocked through at its foot: the arch over its opening creaks and collapses (movie).
##   all       a montage of the other breaks: a column felled in two strong hits and the lintel after it, the stair's
##             balustrade, the statue, the fountain (its water spills), a floor crater, the gallery's floor broken through,
##             the outer wall blasted open onto the corridor behind it (movie).
##   after     every break done, the rubble lying (heaps): a wizard crouched behind it, seen as his foe would (still).
##   ward      the academy ward: a wizard on the earth bank beside it, a block thrown at it, a bolt bursting on it (still).
##   ward_concepts  the academy ward's look (WARD_STYLE=0|1|2, ward.style): four stills ward_c<style>_{wide,close,hit,
##             oblique}: the ward line across the room with a wizard 1 m from it, a wizard touching it, a bolt's ripple
##             at its peak, a view along the plane. Run with --fixed-fps 60 (the ripple's clock is the frame's).
## SHOT_DIR=dir for the stills. Prints the measured numbers.

var room: DestructionRoom
var scene := OS.get_environment("DR_SCENE")
var shot_dir := OS.get_environment("SHOT_DIR")
var drawn := DisplayServer.get_name() != "headless"
var tick := 0
var t := 0.0
var cam: Camera3D
var plan: Array = []          # [t, name, Callable] in time order
var cams: Array = []          # [t_from, pos, look, fov]
var done := {}
var bolts: Array = []         # {mesh, from, to, t0, t1, P, r}
var samples := {}             # phase -> Array of µs
var phase := "intact"
var t_prev := 0
var log_t := 0.0
var end_t := 12.0
var stills: Array = []        # [t, name]

const HZ := 120.0


func _ready() -> void:
	seed(11)
	room = DestructionRoom.new()
	add_child(room)
	var t0 := Time.get_ticks_usec()
	room.build(not drawn)
	var build_ms := (Time.get_ticks_usec() - t0) / 1000.0
	# The ward's looks need only the two wizards beside it (and the memory). (The movies of the breaks need no duelists
	# either: two whole wizard bodies are a third of the drawn probe's memory, and the software renderer's runs were
	# killed for memory on a shared machine.)
	if not scene.begins_with("ward_") and not (drawn and scene in ["breach", "all"]):
		room.spawn_duelists()
	cam = room.cam
	print("BUILD ms=%.0f mem_mb=%.0f nodes=%d batches=%d floating=%d" % [build_ms, OS.get_static_memory_usage() / 1048576.0, room.structure.size(), room.structure.draw.batches if room.structure.draw != null else 0, room.structure.graph.floating().size()])
	match scene:
		"perf":
			end_t = 34.0
			_plan_breach(5.0)
			_plan_all(8.0, false)
		"overview":
			end_t = 1.0
			stills.append([0.6, "break_room_overview"])
			_cam(0.0, Vector3(4.6, 6.4, 8.6), Vector3(-1.2, 1.0, -1.8), 62.0)
		"breach":
			end_t = 9.0
			_plan_breach(1.2)
			_cam(0.0, Vector3(0.6, 1.9, 3.2), Vector3(-3.5, 1.7, -1.5), 60.0)
		"all":
			end_t = 10.6
			_plan_all(0.6, true)
		"after":
			end_t = 26.0
			_plan_breach(1.0)
			_plan_all(3.0, false)
			stills.append([25.5, "break_room_after"])
			_cam(0.0, Vector3(0.3, 1.55, 3.6), Vector3(-0.6, 0.6, -2.6), 64.0)
			plan.append([20.0, "hider", _hider])
		"ward_concepts":
			_plan_ward_concepts()
		"ward":
			end_t = 2.4
			_plan_ward(0.8)
			stills.append([1.62, "break_room_ward"])
			_cam(0.0, Vector3(5.6, 3.7, -1.6), Vector3(9.3, 4.4, -0.6), 66.0)
	# A movie made in pieces (DR_FROM, DR_TO, seconds): the run is the same every time (seeded, the physics
	# deterministic), so each piece runs from the start without drawing until DR_FROM and stops at DR_TO; the pieces'
	# frames are joined afterwards (the software renderer on a shared machine could not finish a whole movie in one go).
	if OS.get_environment("DR_TO") != "":
		end_t = minf(end_t, float(OS.get_environment("DR_TO")))
	plan.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	cams.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	t_prev = Time.get_ticks_usec()


func _cam(at_t: float, pos: Vector3, look: Vector3, fov: float) -> void:
	cams.append([at_t, pos, look, fov])


# ------------------------------------------------------------------------------------------------ the blows

## A bolt flying from `from` to `to` (drawn: a glowing mote), bursting there: a HitEvent of power `P` N s and radius `r`.
func _bolt(at_t: float, from: Vector3, to: Vector3, P: float, r: float, label: String) -> void:
	var fly := from.distance_to(to) / 22.0
	plan.append([at_t - fly, label + "_fly", func() -> void:
		var mi: MeshInstance3D = null
		if drawn:
			mi = MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.09
			sm.height = 0.18
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color(1.0, 0.86, 0.55)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.7, 0.35)
			m.emission_energy_multiplier = 4.0
			sm.material = m
			mi.mesh = sm
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.72, 0.4)
			l.light_energy = 2.0
			l.omni_range = 3.0
			mi.add_child(l)
			room.add_child(mi)
			mi.global_position = from
		bolts.append({"mi": mi, "from": from, "to": to, "t0": t, "t1": t + fly})])
	plan.append([at_t, label, func() -> void: _blast(to, P, r, (to - from).normalized())])


func _blast(at: Vector3, P: float, r: float, dir: Vector3) -> void:
	var ev := HitEvent.new()
	ev.kind = "blunt"
	ev.school = "earth"
	ev.spell_name = "probe_bolt"
	ev.point = at
	ev.velocity = dir
	ev.mass_kg = P
	ev.radius_m = r
	var got := StructureHits.area(ev, room.get_viewport().world_3d if room.get_viewport() != null else null)
	if drawn and Fx.current != null:
		Fx.current.burst("blastfire", at, 18, -dir, 0.6)
		Fx.current.flash(at, Color(1.0, 0.75, 0.45), 5.0, 4.0)
		Sfx.play("boom", at, 0.5)
	print("BLAST t=%.2f at=%s P=%.0f r=%.2f reached=%d" % [t, at, P, r, got.size()])


## The blocks of `tag` whose world boxes' centres fall in `box`, by id.
func _pick(tag: String, box: AABB) -> Array:
	var out := []
	for n in room.ids(tag):
		var b := room.block(n)
		if b != null and box.has_point((b.global_transform * b.local_box).get_center()):
			out.append(n)
	return out


func _face(n: int, side: Vector3) -> Vector3:
	var b := room.block(n)
	var bx := b.global_transform * b.local_box
	return bx.get_center() + Vector3(side.x * bx.size.x * 0.5, side.y * bx.size.y * 0.5, side.z * bx.size.z * 0.5)


## Wall L knocked through at its foot between the window and the arch (the arch's west springer's pier): three bolts,
## the pier's lowest courses go, the pier above creaks and falls, the arch ring loses its springer and comes down.
func _plan_breach(t0: float) -> void:
	var src := Vector3(1.0, 1.3, 2.6)
	var pier := _pick("wall_L", AABB(Vector3(-3.8, -0.1, -2.3), Vector3(0.6, 1.2, 1.1)))
	var k := 0
	for n in pier:
		var at := _face(n, Vector3(1, 0, 0)) + Vector3(0.12, 0, 0)
		_bolt(t0 + 0.9 * k, src, at, 230.0, 0.75, "breach%d" % k)
		k += 1
	plan.append([t0 - 0.01, "phase_breach", func() -> void: phase = "breach"])
	print("PLAN breach pier=%s" % [pier])


## The other breaks, one after another (montage: each with its camera, the blow 0.35 s after the cut).
func _plan_all(t0: float, cut: bool) -> void:
	var T := t0
	# (The montage holds each beat a little shorter than the full run: one movie of about ten seconds.)
	var k := 0.8 if cut else 1.0
	var src := Vector3(1.2, 1.4, 4.2)
	# Columns: C1's second drum struck twice (two strong hits, the cover rule); the lintel and frieze follow.
	var c1: Array = room.ids("C1")
	var drum2: int = c1[2]
	if cut:
		_cam(T - 0.35, Vector3(4.6, 1.8, 2.4), Vector3(0.9, 1.9, -3.0), 60.0)
	var strong := Tuning.f("cover.strong_hit_J")
	_bolt(T, src, _face(drum2, Vector3(0, 0, 1)) + Vector3(0.05, 0, 0.02), strong, 0.3, "column1")
	_bolt(T + 0.45, src, _face(drum2, Vector3(0, 0, 1)) + Vector3(-0.05, 0.05, 0.02), strong, 0.3, "column2")
	plan.append([T - 0.01, "phase_all", func() -> void: phase = "all"])
	T += 2.3 * k
	# The stair's balustrade: three balusters under one rail segment snap, the rail falls.
	var bal: Array = room.ids("balusters")
	if cut:
		_cam(T - 0.35, Vector3(2.4, 1.3, 3.4), Vector3(4.6, 0.8, 1.6), 58.0)
	for j in 3:
		_bolt(T + 0.22 * j, src, _face(int(bal[j]), Vector3(-1, 0, 0)) + Vector3(-0.04, 0, 0), 60.0, 0.22, "baluster%d" % j)
	T += 1.5 * k
	# The statue: its plinth's die broken, the statue goes over whole and breaks where it lands.
	var die: Array = room.ids("plinth_die")
	if cut:
		_cam(T - 0.35, Vector3(-2.6, 1.5, 5.2), Vector3(-5.5, 1.0, 2.6), 58.0)
	_bolt(T, Vector3(-2.0, 1.2, 4.6), _face(int(die[0]), Vector3(1, 0, 0)) + Vector3(0.05, 0, 0), 130.0, 0.5, "statue")
	T += 1.7 * k
	# The fountain: a basin segment cracked; the water spills into a pool.
	if cut:
		_cam(T - 0.35, Vector3(1.6, 1.6, 5.0), Vector3(1.25, 0.3, 2.4), 56.0)
	_bolt(T, Vector3(1.0, 1.0, 5.0), Vector3(1.25, 0.35, 3.35), 110.0, 0.45, "fountain")
	T += 1.4 * k
	# The floor: a big blast (4 strong hits) on the tiles: a crater one tile deep over the bedrock.
	if cut:
		_cam(T - 0.35, Vector3(-3.4, 2.4, 6.2), Vector3(-2.0, 0.0, 2.3), 58.0)
	_bolt(T, Vector3(-1.0, 1.8, 4.8), Vector3(-2.2, 0.05, 2.0), strong * 4.0, 1.6, "floor")
	T += 1.4 * k
	# The gallery: a bolt bursting on its boards breaks through the wooden floor; the bench and the lantern fall.
	if cut:
		_cam(T - 0.35, Vector3(-1.4, 2.0, 0.9), Vector3(-5.2, 2.6, -3.6), 62.0)
	_bolt(T, Vector3(-1.5, 3.6, 0.8), Vector3(-5.0, 3.05, -3.3), 140.0, 1.2, "gallery")
	T += 1.5 * k
	# The outer wall: a heavy blast opens it onto the corridor behind (its floor, its cross wall, its ceiling slabs).
	if cut:
		_cam(T - 0.35, Vector3(1.8, 1.7, 0.6), Vector3(1.4, 1.6, -5.5), 66.0)
	_bolt(T, Vector3(1.6, 1.6, 0.0), Vector3(1.4, 1.3, -4.9), 320.0, 1.5, "outer")
	plan.append([T + 1.6, "phase_settle", func() -> void: phase = "settle"])
	print("PLAN all ends t=%.1f" % (T + 1.6))
	if not cut:
		plan.append([T + 14.0, "phase_after", func() -> void: phase = "after"])


func _plan_ward(t0: float) -> void:
	plan.append([0.05, "wizard_c", func() -> void:
		var w := Wizard.spawn(room, Vector3(8.55, 2.8, -0.4), Vector3(9.3, 2.8, -0.4), Color(0.29, 0.31, 0.39), 2, "earth", "Wizard C", "scholar")
		room.wizards.append(w)
		room.ward.wizards = room.wizards])
	plan.append([t0, "throw", func() -> void:
		# A chunk of the room's stone thrown at the ward (as telekinesis would): a rubble body like any other.
		var p := Breakable.Piece.new()
		p.collision_layer = Breakable.LAYER_RUBBLE
		p.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
		p.mass = 40.0
		p.continuous_cd = true
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.35, 0.3, 0.3)
		cs.shape = bs
		p.add_child(cs)
		var mi := MasonryDraw.whole_mesh("ms_ashlar_stone_50x50x50_v0")
		if mi != null:
			mi.scale = Vector3(0.6, 0.6, 0.6)
			p.add_child(mi)
		room.add_child(p)
		p.global_position = Vector3(6.2, 4.6, -1.2)
		p.linear_velocity = Vector3(11.0, 1.2, 0.4)
		Debris.count(p)])
	_bolt(t0 + 0.55, Vector3(5.8, 3.8, -1.0), Vector3(9.15, 4.9, 0.4), 160.0, 0.9, "ward_bolt")


func _plan_ward_concepts() -> void:
	var looks := [0, 1, 2]
	if OS.get_environment("WARD_STYLE") != "":
		looks = [int(OS.get_environment("WARD_STYLE"))]
	end_t = 3.2
	plan.append([0.05, "wizards_cd", func() -> void:
		var c := Wizard.spawn(room, Vector3(8.95, 2.8, -0.4), Vector3(9.6, 2.8, -0.4), Color(0.29, 0.31, 0.39), 2, "earth", "Wizard C", "scholar")
		var d := Wizard.spawn(room, Vector3(8.3, 2.8, 3.4), Vector3(8.3, 2.8, -3.0), Color(0.36, 0.27, 0.24), 3, "fire", "Wizard D", "adept")
		room.wizards.append(c)
		room.wizards.append(d)
		room.ward.wizards = room.wizards])
	# One build, every look: the style switches a few frames before each still; each look gets its own bolt.
	var shots := [["wide", 0.45, 0.1, Vector3(1.8, 5.3, 1.2), Vector3(9.3, 3.7, 0.9), 74.0],
		["close", 0.8, 0.1, Vector3(5.6, 3.7, -1.6), Vector3(9.3, 4.4, -0.6), 66.0],
		["hit", 1.32, 0.5, Vector3(5.9, 3.9, -0.9), Vector3(9.3, 4.5, 1.1), 66.0],
		["oblique", 2.9, 0.1, Vector3(8.55, 4.4, 6.2), Vector3(9.3, 3.9, -3.0), 70.0]]
	for sh: Array in shots:
		var t0 := float(sh[1])
		_cam(t0 - 0.08, sh[3], sh[4], float(sh[5]))
		for i in looks.size():
			var st: int = looks[i]
			var at := t0 + float(sh[2]) * i
			plan.append([at - (0.2 if sh[0] == "hit" else 0.05), "look_%d" % st, func() -> void: room.ward.set_style(st)])
			if sh[0] == "hit":
				_bolt(at - 0.12, Vector3(5.4, 3.9, 0.2), Vector3(9.3, 4.7, 1.3), 160.0, 0.9, "ward_bolt_%d" % st)
			stills.append([at, "ward_c%d_%s" % [st, sh[0]]])


## A wizard crouched behind the fallen column's rubble, his foe's view.
func _hider() -> void:
	var w := Wizard.spawn(room, Vector3(-0.2, 0.0, -1.6), Vector3(0.3, 0.0, 3.6), Color(0.29, 0.31, 0.39), 2, "earth", "Wizard C", "scholar")
	room.wizards.append(w)
	done["hider"] = w


# ------------------------------------------------------------------------------------------------ the clock

func _physics_process(dt: float) -> void:
	var now := Time.get_ticks_usec()
	var us := now - t_prev
	t_prev = now
	tick += 1
	t += dt
	if tick > 60:
		if not samples.has(phase):
			samples[phase] = []
		(samples[phase] as Array).append(us)
	while not plan.is_empty() and t >= float(plan[0][0]):
		var e: Array = plan.pop_front()
		(e[2] as Callable).call()
	for b: Dictionary in bolts.duplicate():
		var k := clampf((t - float(b.t0)) / maxf(float(b.t1) - float(b.t0), 0.001), 0.0, 1.0)
		if b.mi != null and is_instance_valid(b.mi):
			(b.mi as Node3D).global_position = (b.from as Vector3).lerp(b.to, k)
		if k >= 1.0:
			if b.mi != null and is_instance_valid(b.mi):
				(b.mi as Node).queue_free()
			bolts.erase(b)
	if done.has("hider") and is_instance_valid(done.hider):
		var w: Wizard = done.hider
		if not w._stance.is_empty():
			w._stance["crouch"] = 1.0
	if t - log_t >= 1.0:
		log_t = t
		var s := room.structure
		var c := s.counts()
		print("T %.0f phase=%s creak=%d queued=%d falling=%d gone=%d wakes_max=%d bursts_max=%d live=%d live_peak=%d pieces=%d heaps=%d merged=%d sunk=%d props_wait=%d" % [t, phase, c.creak, c.queued, c.falling, c.gone, s.wakes_max, s.bursts_max, s.debris.live.size(), s.debris.live_peak, Breakable.pieces.size(), s.debris.heaps.size(), s.debris.merged_n, s.debris.sunk_n, room.hits.props_waiting()])
	if t >= end_t:
		_report()
		Physique.forced = ""
		get_tree().quit(0)


func _process(_dt: float) -> void:
	if OS.get_environment("DR_DEBUG") != "" and Engine.get_process_frames() < 40:
		print("FRAME %d t=%.2f usec=%d mem_mb=%.0f prims=%d draws=%d" % [Engine.get_process_frames(), t, Time.get_ticks_usec(), OS.get_static_memory_usage() / 1048576.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	# A scene that only takes stills (no movie) draws nothing until just before its first still: drawing every frame
	# of a long fall on the software renderer took minutes a frame's worth for nothing.
	if drawn and OS.get_environment("DR_FROM") != "":
		RenderingServer.render_loop_enabled = t >= float(OS.get_environment("DR_FROM")) - 0.1
	elif drawn and OS.get_environment("DR_MOVIE") == "" and not stills.is_empty():
		var first := 1e9
		for s: Array in stills:
			first = minf(first, float(s[0]))
		RenderingServer.render_loop_enabled = t >= first - (0.04 if scene == "ward_concepts" else 0.25)
	elif drawn and not RenderingServer.render_loop_enabled:
		RenderingServer.render_loop_enabled = true
	while cams.size() > 0 and t >= float(cams[0][0]):
		var c: Array = cams.pop_front()
		cam.position = c[1]
		cam.look_at(c[2])
		cam.fov = float(c[3])
	for s: Array in stills.duplicate():
		if t >= float(s[0]):
			stills.erase(s)
			_still(String(s[1]))


func _still(nm: String) -> void:
	if shot_dir == "" or not drawn:
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(shot_dir.path_join(nm + ".png"))
	print("SAVED ", nm)


func _report() -> void:
	var s := room.structure
	for ph in ["intact", "breach", "all", "settle", "after"]:
		if not samples.has(ph):
			continue
		var a: Array = (samples[ph] as Array).duplicate()
		a.sort()
		var sum := 0.0
		for x in a:
			sum += float(x)
		var n := a.size()
		print("TICK phase=%s n=%d mean_ms=%.2f p50_ms=%.2f p99_ms=%.2f max_ms=%.2f" % [ph, n, sum / n / 1000.0, float(a[n / 2]) / 1000.0, float(a[mini(n - 1, int(n * 0.99))]) / 1000.0, float(a[n - 1]) / 1000.0])
	var c := s.counts()
	print("SCRIPT structure_max_ms=%.2f hits_lane_max_ms=%.2f" % [s.max_us / 1000.0, room.hits.props_max_us / 1000.0])
	print("STRUCT nodes=%d gone=%d falls=%d wakes_total=%d wakes_max=%d bursts_max=%d live_peak=%d pieces=%d heaps=%d merged=%d sunk=%d events=%d spilled=%s ward_touches=%d" % [s.size(), c.gone + c.falling, s.falls_total, s.wakes_total, s.wakes_max, s.bursts_max, s.debris.live_peak, Breakable.pieces.size(), s.debris.heaps.size(), s.debris.merged_n, s.debris.sunk_n, s.events.size(), room.spilled, room.ward.touches])
	var tags := {}
	for e: Array in s.events:
		if String(e[1]) in ["fall", "stack", "lost"]:
			var tag := "?"
			for k in (room.asset.elements as Dictionary):
				if room.ids(k).has(int(e[2])):
					tag = k
					break
			tags[tag] = int(tags.get(tag, 0)) + 1
	print("LOST_BY_ELEMENT ", tags)
