extends Node
## Travel must use the same bookmarks as the room it covers. The
## illustration may never own controls, advance combat or hold a pause.
const Travel = preload("res://scripts/ordan/hub/travel_screen.gd")
const Course = preload("res://scripts/ordan/hub/academy_course.gd")
const Queue = preload("res://scripts/duel/league/queue_view.gd")
var t


func test_itinerary() -> void:
	var c := Course.new()
	c.mode = "story"
	var expected := ["lamp","library","library","library","seed","greenhouse","greenhouse",
		"dial","observatory","jar","storm","lift","snake","seal","orbit","atlas",
		"bones","leech","sluice","eater","whale","eyes","moth","loom","mother","pulse","echo","chimes","toad","double","pipes","bell","quill","lecturer"]
	t.eq(expected.size(),Course.ROOMS.size(),"every story beat has a travel card")
	for i in expected.size():
		c.beat = i
		t.eq(c.destination(),expected[i],"illustration for story room %d" % i)
		t.check(Travel.PAGES.has(c.destination()),"localised caption for every stop")
	c.mode = ""
	for i in Course.route().size():
		c.index = i
		var id := c.destination()
		var art: String = Travel.ART.get(id,id)
		t.check(Travel.Landscape.PROFILES.has(art),"backdrop at trial %d" % i)
	c.prepare(true,false,-1,"visitors")
	t.eq(c.destination(),"greenhouse","visitors start in the garden")
	t.eq(Travel.for_match({"coop":true}),"coop","wave defence")
	t.eq(Travel.for_match({"school_lab":true}),"practice","school lab")
	t.eq(Travel.for_match({}),"duel","offline match")
	c.free()


func test_real_time_and_separate_pages() -> void:
	var old := Travel.new()
	await old.enter(self,"academy")
	t.check(old.page.mouse_filter == Control.MOUSE_FILTER_IGNORE,"no click interception")
	t.check(old.layer>118 and old.page.size.x>0,"above the league UI")
	var paused := get_tree().paused
	get_tree().paused = true
	var newer := Travel.new()
	await newer.enter(self,"library")
	old.leave(0.0)
	for i in 4:
		await get_tree().process_frame
	get_tree().paused = paused
	t.check(not is_instance_valid(old),"an old transition can finish during pause")
	t.check(is_instance_valid(newer) and newer.place=="library","no cross-fade frees a newer card")
	newer.leave(0.0)
	for i in 3:
		await get_tree().process_frame
	t.check(not is_instance_valid(newer),"no invisible overlay remains")


func test_network_status_releases_the_renderer() -> void:
	var root := Control.new()
	add_child(root)
	var art := Queue.status_background(root)
	t.check(not art.visible and not art.is_processing(),"dormant outside the status page")
	art.show()
	await get_tree().process_frame
	t.check(art.is_processing() and art.mouse_filter==Control.MOUSE_FILTER_IGNORE,"leave button stays reachable")
	art.hide()
	t.check(not art.is_processing(),"no drawing timer while playing")
	root.queue_free()
	await get_tree().process_frame
