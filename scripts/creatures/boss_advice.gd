extends RefCounted
## The answer page is paused. Choose one action from the current fight.
## The mark moves with its target and is not part of the lesson key.
const Clue := preload("res://scripts/creatures/boss_clue.gd")
const Ground := preload("res://scripts/creatures/boss_ground.gd")
const Teacher := preload("res://scripts/creatures/lecturer_boss.gd")
const Mother := preload("res://scripts/creatures/moth_boss.gd")
const Double := preload("res://scripts/creatures/mirror_boss.gd")


static func current(d) -> Dictionary:
	if not d.guide.asking or d.finished or d.activity != "" or d.mystery or d.challenge or d.get_meta(&"story_beat", -1) < 0:
		return {}
	for a: Creature in d.active:
		if not a.alive or not is_finite(a.next_attack) or a.memory.get("hard",false) or a.memory.get("plain",false):
			continue
		if a.memory.has("lecture") and Teacher.Acts.on(a):
			return _chalk(a)
		if a.memory.has("double") and Double.Acts.on(a):
			return _glass(a)
		if a.memory.has("mother"):
			return _lamp(a)
	return {}


static func _answer(line: String, at: Vector3, school := "", payload := "") -> Dictionary:
	var plan := {"goal":Loc.t(line)}
	if school == "":
		plan.release = true
	else:
		plan.school = school
		plan.bolt = true
		if payload != "":
			plan.payload = payload
			plan.combo = true
	return {"plan":plan, "at":at}


static func _chalk(a: Creature) -> Dictionary:
	var m := a.memory
	if m.move != "lesson":
		return {}
	if a.telegraph <= 0.0 or a.age < float(m.pause_until) or m.get("retry_exam",false):
		return _answer("Watch the chalk. Wait for a glyph.",Teacher.aim(a))
	if not Teacher.seated(a,a.director.player()):
		return _answer("Step inside the chalk circle.",m.seat + Vector3.UP * 0.08)
	if Teacher.Acts.act(a) == Teacher.Acts.MEMORY:
		if not m.claimed.is_empty():
			return _answer("Fire the other glyph now!",Teacher.aim(a),m.lesson)
		return _answer("Cast the glyphs separately. Watch for the next circle.",Teacher.aim(a),m.lesson)
	if m.phase == "seminar" and m.payload != "":
		return _answer("Copy both glyphs in order and fire at the teacher.",Teacher.aim(a),m.subject,m.payload)
	if m.phase == "examination":
		return _answer("Fire one glyph at the teacher. Dodge the other.",Teacher.aim(a),m.lesson)
	return _answer("Copy the glyph and fire at the teacher before time runs out.",Teacher.aim(a),m.subject)


static func _glass(a: Creature) -> Dictionary:
	var m := a.memory
	var act := Double.Acts.act(a)
	var at := Double.aim(a)
	if Double.stuck(a):
		var worn := Double.Acts.worn(a) if Double.Acts.wears(a) else []
		var options := []
		for school: String in ["fire","water","earth","air","ice","lightning","blades","arcane"]:
			if school not in worn:
				options.append(school)
		var pick := Clue.known(a.director,options)
		if pick == "":
			return _answer("Watch the colours on its shoulders.",at)
		if act == Double.Acts.TWINS:
			return _answer("Strike the double that casts a shadow.",at,pick)
		return _answer("Strike while its staff is stuck.",at,pick)
	if act == Double.Acts.PANES:
		var pane := _nearest(m.panes,a.director.player())
		if pane.is_finite():
			return _answer("Lead its blade through the glass and step aside.",pane)
	return _answer("Step clear of the last swing.",at)


static func _nearest(items: Array, from: Vector3) -> Vector3:
	var at := Vector3.INF
	for item: Node3D in items:
		if is_instance_valid(item) and not item.is_queued_for_deletion() and item.global_position.distance_squared_to(from) < at.distance_squared_to(from):
			at = item.global_position
	return at


static func _lamp(a: Creature) -> Dictionary:
	var m := a.memory
	var centre := Mother.aim(a)
	if m.biter != "":
		return _answer("Release now. The moth will bite!",centre)
	if a.age < m.guard_until:
		return _answer("Keep your strokes short.",centre)
	var h: Dictionary = m.orbit.get("h",{})
	if h.is_empty():
		h = Ground.of(a).find("lamp_glare")
	if not h.is_empty() and h.phase != "gone":
		var here: Vector3 = Ground._flat(a.director.player())
		var spot := Vector3.INF
		for screen: Node3D in m.screens:
			if is_instance_valid(screen) and not screen.is_queued_for_deletion():
				var next := Mother.shade_spot(a,h,screen)
				if next.distance_squared_to(here) < spot.distance_squared_to(here):
					spot = next
		if spot.is_finite():
			return _answer("Stay in the shadow as the light moves.",spot + Vector3.UP * 0.08)
	var act := Mother.Acts.act(a)
	if act == Mother.Acts.CANDLES:
		var wick := _nearest(Mother.Acts.lit(a),a.director.player())
		if wick.is_finite():
			return _answer("Douse a burning candle.",wick,"water")
	elif Mother.low(a):
		if act == Mother.Acts.GLASS:
			return _answer("Hit the cooling glass with an Earth Bolt.",centre,"earth")
		return _answer("Water Bolt through the opening!",centre,"water")
	return _answer("Watch for the lamp to dip.",centre)
