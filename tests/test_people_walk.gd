extends Node
## The academy's people on their feet (docs/tech/academy_people.md, "Walking" and "Moving"): never through a wall, never through
## each other or the player, never sliding, and never a statue. Guy, 25 December: "the NPCs walk through walls and their animations are not
## good enough". What is only drawn (a tree, a banner) is measured by the people_walls probe, which needs a screen.
const Life := preload("res://scripts/ordan/hub/academy_life.gd")
const Person := preload("res://scripts/ordan/hub/academy_person.gd")
const Walk := preload("res://scripts/ordan/hub/hub_walk.gd")
const WalkTo := preload("res://scripts/ordan/hub/people_walk.gd")
const DT := 1.0 / 30.0
var t


func _life() -> Life:
	var life := Life.new()
	add_child(life)
	life.set_process(false)
	return life


func test_nobody_leaves_the_floor_or_walks_into_another() -> void:
	var life := _life()
	await get_tree().process_frame
	var walk: RefCounted = Walk.open()
	var walkers: Dictionary = life._walkers
	t.check(walkers.size() >= 14, "%d of them walk" % walkers.size())
	var gone := {}
	var rests := {}
	for step in int(150.0 / DT):
		for i: int in walkers:
			var w: RefCounted = walkers[i]
			var was: Vector2 = w.at
			w.tick(DT, life._round_him(i, Vector3.INF))
			var went := was.distance_to(w.at)
			gone[i] = float(gone.get(i, 0.0)) + went
			rests[i] = int(rests.get(i, 0)) + int(w.resting > 0.0)
			if went > 1.7 * DT:
				t.check(false, "walker %d jumped %.2f m" % [i, went])
			for off: Vector2 in [Vector2.ZERO, Vector2(0.2, 0), Vector2(-0.2, 0), Vector2(0, 0.2), Vector2(0, -0.2)]:
				if not walk.floor_at(walk.cell(w.at + off)):
					t.check(false, "walker %d is off the floor at %s" % [i, w.at])
					return
			for j: int in walkers:
				if j > i and w.at.distance_to(walkers[j].at) < 0.42:
					t.check(false, "walkers %d and %d in one place, at %s" % [i, j, w.at])
					return
	for i: int in walkers:
		t.check(gone[i] > 25.0, "walker %d goes about: %.0f m in 150 s" % [i, gone[i]])
		t.check(rests[i] > 60, "walker %d stands a while at the ends" % i)
	life.queue_free()


func test_the_visitors_track_is_floor_all_the_way() -> void:
	var life := _life()
	await get_tree().process_frame
	var walk: RefCounted = Walk.open()
	for i in 840:
		var p: Vector3 = life._steam.position_at(i * 0.1)
		t.check(walk.floor_at(walk.cell(Vector2(p.x, -p.z))), "floor under the visitor at %s" % p)
	life.queue_free()


## He stops before the player, waits, and turns back; then he goes on with his day.
func test_a_walker_never_walks_through_the_player() -> void:
	var w: RefCounted = WalkTo.between(Walk.open(), Vector2(-2.5, 3.1), Vector2(-2.5, 11.6), 0.4)
	var player := Vector2(-2.3, 7.4)
	var near := INF
	for step in int(80.0 / DT):
		w.tick(DT, [player] as Array[Vector2])
		near = minf(near, w.at.distance_to(player))
	t.check(near > 0.6, "he keeps his distance: %.2f m" % near)
	var from: Vector2 = w.at
	var far := 0.0
	for step in int(40.0 / DT):
		w.tick(DT, [] as Array[Vector2])
		far = maxf(far, w.at.distance_to(from))
	t.check(far > 3.0, "the way free again, he goes on: %.1f m" % far)


## A foot on the floor stays where it is while he walks over it: the stride is as long as the way he makes.
func test_feet_do_not_slide() -> void:
	for speed: float in [0.6, 0.95, 1.25]:
		var p := Person.make("senior")
		add_child(p)
		p.set_process(false)
		var held := NAN
		var slid := 0.0
		var steps := 0
		var before := 1.0
		for i in 240:
			p.position.z += speed * DT
			p.motion.tick(DT)
			if i < 60:
				continue
			var g: Vector4 = p.get_instance_shader_parameter(&"gait")
			var f := g.x
			var foot := p.position.z + (1.0 - 2.0 * f / Person.Motion.STANCE) * g.z * g.y
			if f < Person.Motion.STANCE and before < f and not is_nan(held):
				slid = maxf(slid, absf(foot - held))
			elif f < before:
				steps += 1
			held = foot if f < Person.Motion.STANCE else NAN
			before = f
		t.check(slid < 0.012, "at %.2f m/s the planted foot moves %.3f m a frame" % [speed, slid])
		t.check(steps >= 3, "%d strides" % steps)
		p.queue_free()


func test_everyone_at_rest_still_moves() -> void:
	var p := Person.make("nera")
	add_child(p)
	p.set_process(false)
	var seen := {}
	var arms := {}
	for i in int(60.0 / DT):
		p.motion.tick(DT)
		if p.motion.habit != "":
			seen[p.motion.habit] = true
		var q: Vector4 = p.get_instance_shader_parameter(&"arm_turn")
		arms[q.snapped(Vector4.ONE * 0.1)] = true
	t.check(seen.size() >= 4, "habits in a minute: %s" % [seen.keys()])
	t.check(arms.size() > 12, "the arm goes through %d poses" % arms.size())
	Person.Motion.still = true
	for i in 90:
		p.motion.tick(DT)
	t.eq(p.motion.habit, "", "reduced motion: no habits")
	Person.Motion.still = false
	p.queue_free()


## Guy, 25 December: "the player cannot pass through the NPCs either, they are not transparent".
func test_the_player_cannot_walk_through_them() -> void:
	var s := AcademySession.start(self, true)
	for i in 60:
		await get_tree().physics_frame
	var hub := s.scene as AcademyHub
	# The headless hub omits its visual population. Build the same people
	# here and pause only the walk update, leaving child collisions active.
	var life := Life.new()
	life.name = "evening_classes"
	hub.add_child(life)
	life.set_process(false)
	# He walks straight at one of them for four seconds.
	var one: Person = life._people[life._desk_start][0]
	one.global_position = HubKit.at(hub.player_plan().x, hub.player_plan().y + 2.6)
	for i in 3:
		await get_tree().physics_frame
	var line := Vector2(one.global_position.x, -one.global_position.z)
	var forward := hub.player_plan().direction_to(line)
	var near := INF
	var far_side := -INF
	for i in 480:
		far_side = maxf(far_side, (hub.player_plan() - line).dot(forward))
		var to := Vector2(one.global_position.x, -one.global_position.z) - hub.player_plan()
		near = minf(near, to.length())
		hub.magister.yaw = atan2(to.x, -to.y)
		hub.caster.keys.w = true
		await get_tree().physics_frame
	hub.caster.keys.w = false
	t.check(near > 0.32, "he is stopped in front of them: %.2f m" % near)
	t.check(near < 1.2, "and it was not something else that stopped him: %.2f m" % near)
	t.check(hub.wizard.f.torso.global_position.y > 0.8, "still on his feet: %.2f" % hub.wizard.f.torso.global_position.y)
	t.check(far_side < 0.0, "he never crossed the reader's line during contact")
	# Keep the exact lane and the same forward movement. Only this
	# person's presence changes, so a wall or rail cannot pass the test.
	one.here(false)
	one.hide()
	for i in 3:
		await get_tree().physics_frame
	var crossed := false
	for i in 180:
		hub.magister.yaw = atan2(forward.x, -forward.y)
		hub.caster.keys.w = true
		await get_tree().physics_frame
		if (hub.player_plan() - line).dot(forward) > 0.38:
			crossed = true
			break
	hub.caster.keys.w = false
	t.check(crossed, "the same forward key crosses the empty lane")
	s.queue_free()
	await get_tree().process_frame
