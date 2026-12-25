extends RefCounted
## The Forgotten Lecturer's fight is a year of school in five parts (docs/tech/boss_fights.md; numbers in living_bosses.json
## forgotten_lecturer.acts):
##   LECTURE   one glyph, one seat: go there and answer.
##   MOVE      two glyphs in a row, and in the middle of the lesson he gives him another seat.
##   MEMORY    two glyphs at once, and he rubs them out again: answer both, each from its own seat, by heart.
##   REPEAT    what he answered before is asked once more, faster, from seat to seat.
##   FINAL     the examination: one of two glyphs, and the other one comes for him.
## He asks only what the chapters up to his hall have shown.
const Ground := preload("res://scripts/creatures/boss_ground.gd")
enum {LECTURE,MOVE,MEMORY,REPEAT,FINAL}
const PHASE := ["lecture","seminar","examination","seminar","examination"]


static func cfg() -> Dictionary:
	return Ground.cfg("forgotten_lecturer").acts


## (Tests of his body hold his will, or set memory.plain: then he keeps his three plain lessons.)
static func on(a: Creature) -> bool:
	return not a.memory.hard and is_finite(a.next_attack) and a.memory.has("beat") and not a.memory.get("plain",false)


static func act(a: Creature) -> int:
	var parts: Array = cfg().parts
	return int(parts[clampi(int(a.memory.stage),0,parts.size()-1)])


## The schools the rooms up to this one have shown him.
static func known(a: Creature) -> Array:
	var out := []
	for row: Dictionary in a.director.encounters():
		for school: String in row.get("hints",[]):
			if not school in out:
				out.append(school)
		if row.id == a.cid:
			break
	return out


static func ask(a: Creature, pool: Array) -> Array:
	if not on(a):
		return pool
	var ok := known(a)
	return pool.filter(func(q: Variant) -> bool: return q in ok if q is String else q[0] in ok and q[1] in ok)


## What was asked before and is asked again now ({}: something new).
static func again(a: Creature) -> Dictionary:
	if not on(a) or act(a) != REPEAT or a.memory.asked.is_empty():
		return {}
	var first: int = (cfg().parts as Array).find(REPEAT)
	var list: Array = a.memory.asked
	return list[clampi((int(a.memory.stage)-first)*2,0,list.size()-1)]


static func learnt(a: Creature) -> void:
	if on(a) and act(a) in [LECTURE,MOVE]:
		a.memory.asked.append({"subject":a.memory.subject,"payload":a.memory.payload})


static func pace(a: Creature) -> float:
	return float((cfg().time_k as Array)[act(a)]) if on(a) else 1.0


## Whether the board is bare again: he has seen it, now he has to know it.
static func wiped(a: Creature) -> bool:
	return on(a) and act(a) == MEMORY and a.memory.move == "lesson" and a.age-float(a.memory.start) > float(cfg().show_s)


## How much of a glyph stands on the board (it is written faster when it will not stay).
static func written(a: Creature, f: float) -> float:
	return clampf((a.age-float(a.memory.start))/float(cfg().write_s),0.0,1.0) if on(a) and act(a) == MEMORY and a.memory.move == "lesson" else f
