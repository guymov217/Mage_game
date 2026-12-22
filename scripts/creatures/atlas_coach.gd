extends RefCounted
## A presentation-only observer for chapter four's second room. This follows
## the same first surviving stone and the same head/jaw rule as Ordinary.
## No changes to the creature, its clock, the player's aim or the projectiles.
const Ordinary := preload("res://scripts/creatures/creature_ai.gd")
const INK := Color("0a1129ef")
const GOLD := Color("ffe0a1")
const FROST := Color("8aedff")
const STORY_BEAT := 12
var d: CreatureDirector
var target: Creature
var point := Vector3.INF
var counter := ""
var phase := ""
var misses := 0
var _ice_until := -1.0
var _offered := false
var _bad_forms := 0
var _correct_until := -1.0
var _corrected := false
var _last: CastEvent
var _open_left := 0.0
var _ice_seen := false
var _exposed := false
var _look_at := -1.0
var _section := ""
var _icon := ""
var _path := PackedVector2Array()


static func eligible(w: CreatureDirector) -> bool:
	return is_instance_valid(w) and not w.finished and w.activity == "" and not w.mystery and not w.challenge \
		and is_instance_valid(w.yard) and w.yard.trial_room and w.yard.name == "AtlasHall" \
		and w.get_meta("story_beat", -1) == STORY_BEAT and w.has_meta("course_step") \
		and w.room == CreatureDirector.index_of("rune_snake")


static func attach(w: CreatureDirector) -> RefCounted:
	if not eligible(w):
		return null
	var cue := new()
	cue.d = w
	w.projectiles.bolt_observer = cue._resolved
	return cue


func _live(a: Creature) -> bool:
	if not is_instance_valid(a) or not a.alive or not d.active.has(a) or a.cid != "rune_snake":
		return false
	var m := a.memory
	var first := int(m.get("first", -1))
	return first >= 0 and first < Ordinary.LINKS.size() and a.active_part("stone_" + Ordinary.LINKS[first]) \
		and a.active_part(String(m.get("head", "")))


static func _head(a: Creature, part: String) -> bool:
	var name := String(a.memory.head)
	return part == name or (name == "head" and part == "jaw")


static func frozen(a: Creature) -> float:
	# The brain clock can pause during stagger. Director time or a guessed
	# two seconds from cast would show false openings, including on misses.
	var brain := a.brain as RuneSnakeBrain
	if brain == null or not brain.until("frozen"):
		return 0.0
	return maxf(0.0, float(brain.statuses.frozen) - brain.clock)


func _resolved(shot: Dictionary) -> void:
	# Called once, after the final collision or exhaustion of range. Copies,
	# hostile fire, Echoes and non-Bolt endings never increment this count.
	if not eligible(d) or shot.enemy or d.active.is_empty():
		return
	var ev: CastEvent = d.projectiles.event_for(shot.id)
	if ev == null or ev.caster != d.wizard or ev.result == null or ev.result.echo:
		return
	var s := ev.spec
	if s == null or s != shot.spec or s.backfire or s.quality != RecognitionResult.Quality.CLEAN \
			or s.form != "bolt" or s.copies != 1 or not s.payload.is_empty():
		return
	# CreatureDirector.impact sets this id synchronously on the actual
	# struck actor. No second trace or assumed travel time to infer a hit.
	for a: Creature in d.fallen:
		if is_instance_valid(a) and a.last_spell_id == shot.id:
			misses = 0
			_ice_until = -1.0
			return
	for a: Creature in d.active:
		if not _live(a) or a.last_spell_id != shot.id:
			continue
		if s.subject == "ice" or _head(a, a.last_part):
			misses = 0
			_ice_until = -1.0
			return
		break
	misses += 1
	if misses >= 2 and not _offered:
		_ice_until = d.clock + 7.0
		_offered = true


func _observe_ending() -> void:
	var ev := d.last_unavailable if d.last_unavailable != null else d.last_cast
	if ev == null or ev == _last:
		return
	_last = ev
	if ev.caster != d.wizard or ev.spec == null or ev.spec.backfire or ev.result == null or ev.result.echo:
		return
	var s := ev.spec
	if s.form in ["mark", "tether", "orbit"] and s.subject in [counter, "ice"] and s.payload.is_empty():
		_bad_forms += 1
		if _bad_forms >= 2 and not _corrected:
			_corrected = true
			_correct_until = d.clock + 4.5
	else:
		_bad_forms = 0
		_correct_until = -1.0


func _charged() -> String:
	var charge := d.caster.charge
	return charge.school if charge != null and charge.form == "bolt" else ""


func _choose() -> Creature:
	var held := _charged()
	var best: Creature
	var score := -INF
	for a: Creature in d.active:
		if not _live(a):
			continue
		# A charged answer takes priority. Otherwise prefer a real Ice
		# opening. Keep the current target stable while two halves move.
		var rank := 2.0 if target == a else 0.0
		if frozen(a) > 0.0:
			rank += 4.0
		if held == Ordinary._counter(int(a.memory.first)):
			rank += 8.0
		if rank > score:
			score = rank
			best = a
	return best


func update() -> void:
	var next: Creature = _choose() if eligible(d) else null
	if next == null:
		target = null
		point = Vector3.INF
		phase = ""
		return
	var answer := Ordinary._counter(int(next.memory.first))
	if target != next or counter != answer:
		_look_at = -1.0
		_section = next.memory.head
		_correct_until = -1.0
		_bad_forms = 0
	target = next
	counter = answer
	_observe_ending()
	_open_left = frozen(target)
	if _open_left > 0.0:
		phase = "opening"
		_ice_until = -1.0
		_ice_seen = true
	elif d.clock < _correct_until:
		phase = "ending"
	elif d.clock < _ice_until and not _ice_seen and counter != "ice" and _charged() != counter and target.brain is RuneSnakeBrain:
		phase = "ice"
	elif d.active.size() > 1:
		phase = "split"
	else:
		phase = "answer"
	# Test the intended line of fire at most 10 times a second. Between
	# tests the marker follows the actual posed part, including recoil.
	if not _head(target, _section) or not target.active_part(_section):
		_section = target.memory.head
		_look_at = -1.0
	point = target.part_target(_section)
	if phase in ["opening", "split", "ice"] and d.clock >= _look_at:
		_look_at = d.clock + 0.1
		_exposed = _clear(point)
		if not _exposed and target.memory.head == "head" and target.active_part("jaw"):
			var other := "jaw" if _section == "head" else "head"
			var alternative := target.part_target(other)
			if _clear(alternative):
				_section = other
				point = alternative
				_exposed = true


func _clear(at: Vector3) -> bool:
	var hit: Dictionary = d.projectiles.raycast(d.hand(), at)
	return hit.get("actor") == target and _head(target, hit.get("part", ""))


func lesson(normal: String) -> Dictionary:
	if phase.is_empty() or not _live(target):
		return {}
	var goal := normal
	match phase:
		"ice": goal = Loc.t("Try a small Ice Bolt at the head to interrupt its attacks.")
		"opening": goal = Loc.t("Frozen! Hit the marked head with the Bolt shown.")
		"ending": goal = Loc.t("For a Bolt, finish with one straight flick up and left. Skip the hook.")
		"split": goal = Loc.t("Each head has its own counter. Use the Bolt shown on the marked head.")
	return {"school":"ice" if phase == "ice" else counter, "bolt":true, "goal":goal}


func draw_head(ui: Control, size: Vector2, school: String) -> bool:
	# Replace the usual pointer. Leave the actual aiming point empty,
	# reuse the same glyph as the teaching card, and avoid a second banner.
	if not _live(target) or not _exposed or phase not in ["opening", "split", "ice"] or school.is_empty():
		return false
	var camera := d.yard.magister
	if camera.is_position_behind(point):
		return false
	var at := camera.unproject_position(point)
	if not Rect2(Vector2(40, 100), size - Vector2(80, 218)).has_point(at):
		return false
	if school != _icon:
		_icon = school
		_path = GlyphShapes.build(d.glyph(school))
		if _path.size() < 2:
			return false
		var box := Rect2(_path[0], Vector2.ZERO)
		for p in _path:
			box = box.expand(p)
		for i in _path.size():
			_path[i] = (_path[i] - box.get_center()) * (20.0 / maxf(0.001, maxf(box.size.x, box.size.y)))
	if _path.size() < 2:
		return false
	var color := FROST if phase == "opening" else GOLD
	for side in [-1.0, 1.0]:
		var tip := at + Vector2(14.0 * side, 0.0)
		var bracket := PackedVector2Array([tip + Vector2(side * 6.0, -6), tip, tip + Vector2(side * 6.0, 6)])
		ui.draw_polyline(bracket, INK, 5.5, true)
		ui.draw_polyline(bracket, color, 2.5, true)
	var center := at + Vector2.UP * 37.0
	ui.draw_circle(center, 17.0, INK)
	if phase == "opening":
		var span := SmallABrain.num("snake.frozen_s", 2.0)
		var left := clampf(_open_left / maxf(span, 0.01), 0.0, 1.0)
		ui.draw_arc(center, 16.0, -PI / 2, -PI / 2 + TAU * left, 32, color, 2.4, true)
	ui.draw_polyline(Transform2D(0.0, center) * _path, color, 2.4, true)
	return true
