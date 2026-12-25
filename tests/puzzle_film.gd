extends "res://tests/campaign_hand.gd"
## -- --probe puzzle_film    three campaign puzzles worked out by a hand on the real mouse input: a wrong idea, a hint asked for with H,
## and each room's answer. Prints FILM_CUT with movie frames, so the loading between rooms can be cut away.
## ORDAN_FILM=frost,pulse,quill chooses the rooms.
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
var c: Course
var d: CreatureDirector


func _ready() -> void:
	var rooms := OS.get_environment("ORDAN_FILM") if OS.has_environment("ORDAN_FILM") else "frost,pulse,quill"
	for room in rooms.split(",", false):
		await _enter(room)
		var from := Engine.get_frames_drawn()
		await call("_" + room)
		print("FILM_CUT ", room, " ", from, " ", Engine.get_frames_drawn(), " solved ", d.mystery.completed >= 0.0)
		release_controls()
		c.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().quit()


func _enter(room: String) -> void:
	c = Course.new()
	add_child(c)
	c.prepare(false, false, -1, "story")
	c.beat = Course.TASKS.find(room)
	c._end = Course.ROOMS.size()
	c.open_prepared()
	d = c.trial
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	d.yard.caster.capture_mouse = false
	current_beat = c.beat
	attach(d)
	var until := d.clock + 0.6
	while d.clock < until:
		await get_tree().process_frame


## One drawn cast, and `after` seconds to see what it did. The pool refills by itself while we watch.
func _cast(school: String, at: Variant, after: float) -> void:
	var before := casts
	for i in 4:
		await act(d, {"school": school, "aim": at, "size": 0.31, "delay": 0.1})
		if casts > before:
			break
	await _rest(d, after)


func _frost() -> void:
	var m = d.mystery
	await _rest(d, 3.6)                              # a spark leaves the rod and dies in the gap
	await _cast("lightning", m.ROD, 2.6)             # wrong: a bigger spark dies in the same gap
	await _cast("water", m.TROUGH, 3.4)              # the bridge
	await _cast("lightning", m.ROD, 4.6)


func _pulse() -> void:
	var m = d.mystery
	await _rest(d, 2.4)
	c.press(KEY_H)               # the hub hands the key on in the game; the film opens the course without a hub
	await _rest(d, 3.8)
	await _cast("earth", m.STANDS[(m.real + 2) % 3], 1.9)       # wrong: nothing is there
	await _align(d, m.overview, 60)
	await _rest(d, 1.4)
	await _cast("earth", func() -> Vector3: return m.STANDS[m.real], 1.6)
	await _cast("earth", func() -> Vector3: return m.STANDS[m.real], 1.4)
	await _cast("telekinesis", func() -> Vector3: return m.STANDS[m.real], 4.2)


func _quill() -> void:
	var m = d.mystery
	await _rest(d, 4.2)                              # a line that leaves nothing
	await _cast("fire", m.BOWL, 4.4)                 # soot slides off
	await _cast("water", m.BOWL, 1.0)
	while m.completed < 0.0:
		await _rest(d, 0.2)
	await _rest(d, 3.6)


