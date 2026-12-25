extends "res://tests/duel_a_kit.gd"
## Shared by tests/test_puzzles_*.gd: a campaign puzzle opened as the course opens it, answered with DRAWN strokes through the
## recognizer, the wand, the live projectiles and fields. The art runs headless too, so every state is posed at least once.
const SEEDS := [7181, 17, 512, 4099, 90210]
const ACTORS := {"scribe": "ink_drops", "canal": "ink_drops", "frost": "mirror_shard", "prism": "cloud_ling", "lift": "rune_snake", "seal": "living_atlas",
	"bones": "mana_leech", "sluice": "ink_whale", "eyes": "glyph_moth", "loom": "moth_mother", "pulse": "wandering_echo", "chimes": "alchemy_toad",
	"pipes": "living_bell", "quill": "forgotten_lecturer"}
var last_form := ""


## The real course page of this puzzle, headless, with its art.
func open(activity: String) -> CreatureDirector:
	var Course := preload("res://scripts/ordan/hub/academy_course.gd")
	var room: int = Course.ROOMS[Course.TASKS.find(activity)]
	var id: String = Course.route()[room]
	var d := CreatureDirector.open(self, CreatureDirector.index_of("foldling_crane" if id == "ink_and_paper" else id), true, id == "ink_and_paper",
		AcademySession.saved_look(), activity)
	d.caster.draw_then_aim = true
	d.yard.caster.frame_clock = true
	d.yard.magister.frame_clock = true
	d.mystery.draw_room()
	await frames(12)
	return d


func look(d: CreatureDirector, at: Vector3) -> void:
	var camera := d.yard.magister
	var sight := at - camera.pivot() - Vector3.UP * Tuning.f("camera.height_m")
	var side := Tuning.f("camera.side_m") * (-1.0 if d.wizard.wand_side() == "L" else 1.0)
	var flat := Vector2(sight.x, sight.z).length()
	camera.yaw = atan2(sight.x, sight.z) + asin(clampf(side / maxf(flat, 0.01), -1.0, 1.0))
	camera.pitch = atan2(sight.y, sqrt(maxf(flat * flat - side * side, 0.0001)))
	camera.place(0.0)


## Draw `school` (and `payload` after a comma) ending in `form`, aim at `at`, fire. False: the recognizer read something else.
func cast(d: CreatureDirector, school: String, at: Vector3, form := "bolt", payload := "", size := 0.31, wait := 78) -> bool:
	d.caster.pool.mana = d.caster.pool.max_mana if "max_mana" in d.caster.pool else 100.0
	for s: int in SEEDS:
		look(d, at)
		var extra := {}
		if payload != "":
			extra = {"symbols": [d.glyph(school), d.glyph(payload)], "comma_s": 0.55, "speed": 1.2}
		d.caster._on_released(stroke(d.glyph(school), form, size if payload == "" else 0.23, 0.15 if payload == "" else 0.25, s, extra), at)
		var ev = null
		if d.yard.caster.charged():
			d.caster.fire(d.caster.aim_at())
		await frames(2)
		ev = d.last_cast
		if ev != null and ev.spec.subject == school and ev.spec.payload == payload and ev.spec.form == form:
			await frames(wait)
			return true
		await frames(wait)
	t.check(false, "%s %s %s was recognized" % [school, payload, form])
	return false


## Cast whatever the third hint would show, until the puzzle is done.
func solve(d: CreatureDirector, limit := 14) -> int:
	var n := 0
	while d.mystery.completed < 0.0 and n < limit:
		var step: Dictionary = d.mystery.answer()
		if step.is_empty() or step.has("wait"):
			await frames(40)
			n += 1
			continue
		if step.has("from"):
			await walk(d, step.from)
			step = d.mystery.answer()
			if step.is_empty():
				continue             # a live mantle did it on the way
		n += 1
		await cast(d, step.school, step.at, step.form, step.get("payload", ""))
	return n


func walk(d: CreatureDirector, to: Vector3) -> void:
	var input := d.yard.caster
	input.human = false
	for i in 500:
		var way := (to - d.player()) * Vector3(1, 0, 1)
		if way.length() < 0.2:
			break
		var dir := way.normalized()
		input.move_axis = Vector2(dir.dot(d.yard.magister.flat_right()), dir.dot(d.yard.magister.flat_forward()))
		await get_tree().physics_frame
	input.move_axis = Vector2.ZERO
	await frames(20)


## The puzzle ends the page by itself once the room has shown its payoff.
func ends(d: CreatureDirector) -> void:
	for i in 120:
		if d.finished:
			break
		await frames(12)
	t.check(d.finished and d.victory, d.activity + ": the page is won after the room has shown what happened")


func close(d: CreatureDirector) -> void:
	done(d.yard)
	await frames(2)
