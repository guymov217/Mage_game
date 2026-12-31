extends "res://tests/guide_walk.gd"
## Guy's orders for the lobby, looked at in the running academy with real keys and mouse moves (docs/tech/academy_guidance.md):
##   godot --path . -- --probe lobby_walk
##   STAGE=task   the first lesson is done, so somebody waits: from the arrival, straight into the porter who stands there (he
##                keeps pushing), round him, and by the compass to the one who asks; E, and what is offered
##   STAGE=quiet  the story is over and the diploma signed: nothing to be led to, so no compass
##   FILM=1       with --write-movie: every picture drawn, the 3D at SCALE3D (0.75)
##   STAGE=crowd  no pictures needed: every one of the people is walked into in turn
## Prints LOBBY lines (JSON); quits 1 when something was not as ordered.
const PUSH_S := 1.2
var _ok := true


func _start() -> void:
	if film:   # a software renderer: the HUD stays at full size, and every physics step of a slow picture is taken
		get_viewport().scaling_3d_scale = float(OS.get_environment("SCALE3D")) if OS.get_environment("SCALE3D") != "" else 0.75
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
		Engine.max_physics_steps_per_frame = 16
	Save.set_value("first_lesson_done", true)
	if stage == "quiet":
		for i in Course.BOOK.size():
			Save.set_value(Course.BOOK[i], Course.pages(i))
		Save.set_value(preload("res://scripts/ordan/hub/exam_board.gd").STAMP, "seal")
	campaign = AcademySession.start(self, DisplayServer.get_name() == "headless", "hub")
	campaign.boot = "boot"
	_own()
	match stage:
		"quiet": await _quiet()
		"crowd": await _crowd()
		_: await _task()
	release_controls()
	print("DONE lobby_walk ", stage, " ", "ok" if _ok else "FAILED")
	get_tree().quit(0 if _ok else 1)


func _say(what: String, good: bool, data := {}) -> void:
	_ok = _ok and good
	print("LOBBY ", JSON.stringify({"what": what, "ok": good, "t": snappedf(_clock, 0.1)}.merged(data)))


func _task() -> void:
	await _pause(0.4 if film else 1.4)
	var hub := campaign.scene as AcademyHub
	_say("a compass while there is a task", campaign.class_guide.visible and campaign.guide.led, {"step": campaign.guide.step.get("id", "")})
	await _shot("compass")
	var life := _people(hub)
	var porter: AcademyPerson = campaign.guide.porter._body   # (a headless academy has only his voice)
	await _into(porter if porter != null else life._people[0][0])
	var there := await follow_compass(String(campaign.guide.step.id))
	_say("the compass leads to the one who asks", there)
	await _pause(1.2)
	await _shot("the_one_who_asks")
	_say("what he offers stands beside him", _beside())
	hit_key(KEY_E)
	await _pause(1.4)
	var offer := campaign.overlay as Offer
	_say("one answer there", offer != null and offer.buttons.size() == 2 and offer.buttons.has(3), {"buttons": offer.buttons.keys() if offer != null else []})
	await _shot("offer")
	await _pause(1.2)


## Everybody in the court (a headless academy leaves its scenery out: bring them in).
func _people(hub: AcademyHub) -> Node:
	var life: Node = hub.get_node_or_null("evening_classes")
	if life == null:
		life = preload("res://scripts/ordan/hub/academy_life.gd").new()
		life.name = "evening_classes"
		hub.add_child(life)
	return life


## The prompt is by the person it belongs to and clear of the player's own back.
func _beside() -> bool:
	var hub := campaign.scene as AcademyHub
	if campaign.ui.prompt == null or campaign.focus == null:
		return false
	var box: Rect2 = campaign.ui.prompt.get_global_rect()
	for p: AcademyPerson in get_tree().get_nodes_in_group(&"academy_people"):
		if AcademySession._plan_gap(p, campaign.focus) > 0.7 and p.screen_box(hub.magister).size.y > 60.0 and p.screen_box(hub.magister).intersects(box):
			return false
	return not box.intersects(preload("res://scripts/ordan/name_spot.gd").body_box(hub.magister, hub.wizard)) \
		and box.grow(campaign.ui.vsize().x * 0.12).intersects(campaign.focus.screen_box(hub.magister))


func _gap(p: Node3D) -> float:
	var hub := campaign.scene as AcademyHub
	return Vector2(p.global_position.x, -p.global_position.z).distance_to(hub.player_plan())


## Straight at somebody who stands, and on against him for PUSH_S: he is as solid as a wall. The walk is half to the right of the
## look (W and D), so that the camera behind the player sees past him to the one he walks into.
func _into(p: AcademyPerson, film_it := true) -> void:
	var near := INF
	var touching := 0.0
	var began := _clock
	while touching < PUSH_S and _clock - began < 12.0:
		var gap := _gap(p)
		# (his walk is aimed, not the camera beside him: else he goes round and round the man)
		var hub := campaign.scene as AcademyHub
		var way := p.global_position - hub.player_pos()
		way.y = 0.0
		var off := _turn_to(hub.magister.global_position + way.normalized().rotated(Vector3.UP, PI * 0.25) * 3.0 + Vector3.DOWN * 0.35)
		_key(KEY_W, off < 0.5)
		_key(KEY_D, off < 0.5)
		near = minf(near, gap)
		if gap < 0.75:
			touching += 1.0 / Engine.physics_ticks_per_second
			if film_it and touching > 0.8:
				film_it = false
				_say("the porter's words stand beside him", _beside())
				await _shot("against_a_person")
		await get_tree().physics_frame
	_key(KEY_W, false)
	_key(KEY_D, false)
	_say("stopped by a person", touching >= PUSH_S and near > 0.3, {"who": p.name, "nearest_m": snappedf(near, 0.01), "pushed_s": snappedf(touching, 0.1)})


func _quiet() -> void:
	await _pause(1.6)
	var hub := campaign.scene as AcademyHub
	var drawn: bool = is_instance_valid(campaign.class_guide) and campaign.class_guide.visible
	_say("no compass without a task", not drawn and not campaign.guide.led, {"step": campaign.guide.step.get("id", "")})
	_say("no path laid in the world", hub.find_children("*", "MeshInstance3D", true, false).filter(func(n: Node) -> bool: return n.get_script() == preload("res://scripts/ordan/hub/campus_path.gd")).is_empty())
	await _shot("no_compass")


## Each of them set down in front of him in turn, the same body they always have.
func _crowd() -> void:
	await _pause(0.75)
	var hub := campaign.scene as AcademyHub
	var life := _people(hub)
	life.set_process(false)
	var through := 0
	for i in life._people.size():
		var p: AcademyPerson = life._people[i][0]
		p.here(true)
		var home := p.global_position
		var ahead := hub.magister.global_basis.z * -1.0
		ahead.y = 0.0
		var start := hub.player_pos()
		var floor_y := HubKit.at(0, 0).y
		p.global_position = Vector3(start.x, floor_y, start.z) + ahead.normalized() * 1.6
		await get_tree().physics_frame
		var line := Vector2(p.global_position.x, -p.global_position.z)
		var way := hub.player_plan().direction_to(line)
		var near := INF
		var past := -INF
		_key(KEY_W, true)
		for k in 200:
			await get_tree().physics_frame
			near = minf(near, hub.player_plan().distance_to(line))
			past = maxf(past, (hub.player_plan() - line).dot(way))
		_key(KEY_W, false)
		# A body slid along is not a body walked through: he must come within reach and never be on its axis.
		if near < 0.3:
			through += 1
			_say("walked through", false, {"i": i, "near": snappedf(near, 0.01), "past": snappedf(past, 0.01)})
		p.global_position = home
		# Back to the middle, so that he never runs out of floor.
		_key(KEY_S, true)
		for k in 400:
			await get_tree().physics_frame
			if hub.player_plan().distance_to(Vector2(start.x, -start.z)) < 0.25 or (hub.player_plan() - Vector2(start.x, -start.z)).dot(way) < 0.0:
				break
		_key(KEY_S, false)
		await frames(30)
	_say("nobody can be walked through", through == 0, {"people": life._people.size()})
