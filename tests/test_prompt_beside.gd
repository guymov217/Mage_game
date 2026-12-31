extends Node
## The prompt ([E], a name, what he offers) stands beside the person or thing it belongs to, never on the player's own back
## (docs/tech/academy_guidance.md, "The prompt").
const NameSpot := preload("res://scripts/ordan/name_spot.gd")
const VIEW := Vector2(960, 540)
var t


## Someone seen anywhere round the player's body, a saying over him, short and long words.
func test_it_is_always_clear_of_the_player_and_near_its_owner() -> void:
	var me := Rect2(415, 270, 130, 270)
	var card := Rect2(280, 0, 400, 60)
	for size: Vector2 in [Vector2(90, 24), Vector2(230, 40), Vector2(330, 40)]:
		for x in range(200, 761, 20):
			for y in [180, 240, 300]:
				var man := Rect2(x - 25, y, 50, 90)
				var said := Rect2(man.position + Vector2(-150, -70), Vector2(190, 55))
				var blocked: Array[Rect2] = [me, said, card]
				var spot := HubUI.beside(man, size, VIEW, blocked, 8.0)
				var box := Rect2(spot.at, size)
				var what := "%s at %d, %d" % [size, x, y]
				t.check(not box.intersects(me) and not box.intersects(said) and not box.intersects(card), "clear of everything: " + what)
				t.check(Rect2(Vector2.ZERO, VIEW).encloses(box), "on the screen: " + what)
				t.check(box.grow(170.0).intersects(man), "near its owner: " + what)


func test_it_does_not_hop_when_both_sides_are_as_good() -> void:
	var blocked: Array[Rect2] = [Rect2(415, 270, 130, 270)]
	var side := -1
	var hops := 0
	for i in 60:
		var spot := HubUI.beside(Rect2(455 + 6 * (i % 2), 240, 50, 90), Vector2(200, 24), VIEW, blocked, 8.0, side)
		hops += int(side >= 0 and spot.side != side)
		side = spot.side
	t.eq(hops, 0, "one side while he sways")


## In the running academy: up to the porter, who stands behind the player's own hat, the words are beside them both.
func test_the_porter_is_asked_beside_him() -> void:
	var kept := {}
	for key in ["settings", "hub_place", "first_lesson_done"]:
		kept[key] = Save.get_value(key, {} if key == "settings" else ("" if key == "hub_place" else false))
	Save.set_value("settings", {"arrive": "court"})
	Save.set_value("first_lesson_done", true)
	var s := AcademySession.start(self, true)
	for i in 30:
		await get_tree().physics_frame
	var hub := s.scene as AcademyHub
	var spot: HubSpot = s.guide.porter.spot
	var goal := Vector2(spot.global_position.x, -spot.global_position.z)
	hub.walk_path([hub.player_plan(), goal + (hub.player_plan() - goal).normalized() * 1.2])
	for i in 840:
		if not hub.walking():
			break
		await get_tree().physics_frame
	var seen := 0
	for turn in [0.0, -8.0, 8.0]:
		for i in 60:
			var d := spot.global_position - hub.magister.global_position
			hub.magister.yaw = atan2(d.x, d.z) + deg_to_rad(turn)
			hub.magister.pitch = atan2(d.y, Vector2(d.x, d.z).length())
			hub.magister.place(0.0)
			await get_tree().process_frame
		if s.focus != spot or s.ui.prompt == null:
			continue
		seen += 1
		await get_tree().process_frame
		var pad: Vector2 = s.ui._plate_pad()
		var box: Rect2 = Rect2(s.ui.prompt.global_position - pad, s.ui.prompt.size + 2.0 * pad)
		var me := NameSpot.body_box(hub.magister, hub.wizard)
		var man := spot.screen_box(hub.magister)
		t.check(not box.intersects(me), "clear of the player's back, turned %d: %s, %s" % [turn, box, me])
		t.check(box.grow(s.ui.vsize().x * 0.2).intersects(man), "beside the porter: %s, %s" % [box, man])
	t.check(seen > 0, "the porter has a prompt")
	# Somebody comes and stands where the words are: they give way to him.
	if s.focus == spot and s.ui.prompt != null:
		var life: Node3D = s.guide.porter.get_parent()
		var other := AcademyPerson.make("nera")
		life.add_child(other)
		other.solid()
		var cam := hub.magister
		var words: Rect2 = s.ui.prompt.get_global_rect()
		var deep := -(cam.global_basis.inverse() * (spot.global_position - cam.global_position)).z + 1.0
		var at := cam.project_position(words.get_center(), deep)
		other.global_position = Vector3(at.x, HubKit.at(0, 0).y, at.z)
		for i in 60:
			await get_tree().process_frame
		var him := other.screen_box(cam)
		var box := s.ui.prompt.get_global_rect() if s.ui.prompt != null else Rect2()
		t.check(him.has_area() and box.has_area() and not box.intersects(him), "clear of somebody else: %s, %s" % [box, him])
	s.queue_free()
	for i in 3:
		await get_tree().process_frame
	for key in kept:
		Save.set_value(key, kept[key])
