extends RefCounted
## The course of an ordinary fight of the story (docs/bestiary/living_fights.md): what happens after the first good answer.
## Eight stages have one, each its own file in this folder, named after its creature. A course holds a fall that is not the
## last one and turns it into the next part of the fight; the creature's own brain and its own answers stay as they are.
## Only the campaign's page plays it: never the Master's room, a practice, a lesson or a test that sets the meta `plain`.
## Numbers: data/creatures/living_fights.json, a row per creature (`beat` is its page).
const Ground := preload("res://scripts/creatures/boss_ground.gd")
const Beats := preload("res://scripts/creatures/boss_beats.gd")
const Life := preload("res://scripts/creatures/boss_life.gd")
const U := Vector3.UP
var d                        # the director
var row: Dictionary
var part := 0                # which part of the fight this is
var since := 0.0             # d.clock when this part began
var rng := RandomNumberGenerator.new()


static func open(d_) -> RefCounted:
	if d_.activity != "" or d_.difficulty == "hard" or d_.has_meta("plain") or d_.mystery or d_.active.is_empty():
		return null
	var id: String = d_.active[0].cid
	var fights: Dictionary = Ground.cfg("fights")
	if not fights.has(id) or int(d_.get_meta("story_beat",-1)) != int(fights[id]):
		return null
	var out: RefCounted = load("res://scripts/creatures/courses/%s.gd" % id).new()
	out.d = d_
	out.row = Ground.cfg(id)
	out.rng.seed = hash([id,"course"])
	out.since = d_.clock
	out.begin()
	return out


## Seconds since this part began.
func now() -> float:
	return d.clock-since


func turn(to: int) -> void:
	part = to
	since = d.clock
	for a: Creature in d.active:
		a.memory.act = to


func num(key: String) -> float:
	return float(row[key])


# ------------------------------------------------------------------------------------------------ what a course answers

func begin() -> void:
	pass


## Once a step, before the creatures: the director calls this one.
func step(dt: float) -> void:
	tick(dt)
	var least := float(Ground.cfg("fight_rules").under_m)
	for a: Creature in d.active:
		if a.alive and a.pos().y < least:
			# Pressed through the boards by whatever stood on it: it comes up again. Nothing ever falls out of the hall.
			slip(a,keep(flat(a.pos()))+U*float(Ground.cfg("fight_rules").up_m),INF,dt)


func tick(_dt: float) -> void:
	pass


## True: the course moves this body itself, its brain waits.
func drives(_a: Creature, _dt: float) -> bool:
	return false


## It would fall now. True: it does not, the fight goes on.
func falls(_a: Creature) -> bool:
	return false


## A spell met it. True: the course has answered, the creature's own rule does not.
func took(_a: Creature, _school: String, _payload: String, _form: String, _at: Vector3) -> bool:
	return false


## True: a blow only chips it now (its body and its push answer as ever).
func guards(_a: Creature) -> bool:
	return false


## A spell of his has left the wand.
func sent(_ev: CastEvent) -> void:
	pass


# ------------------------------------------------------------------------------------------------ common to all

static func flat(p: Vector3) -> Vector3:
	return Vector3(p.x,0.0,p.z)


func him() -> Vector3:
	return flat(d.player())


## A place on the floor inside the hall.
func keep(p: Vector3, edge := -1.0) -> Vector3:
	var e := edge if edge > 0.0 else float(Ground.cfg("fight_rules").edge_m)
	return Vector3(clampf(p.x,-e,e),p.y,clampf(p.z,-e,e))


## A strip whose blow is a body running along it. It is open for h.near seconds, then the body starts; the strip strikes when
## the body reaches him, wherever along it he stands. Ask every step.
func sweep(h: Dictionary, mps: float) -> void:
	if not h.has("near"):
		h.near = float(h.tell)
	if h.phase == "tell":
		var ahead := clampf((him()-(h.at as Vector3)).dot(h.dir),0.0,float(h.r1))
		h.tell = maxf(float(h.age)+0.001,float(h.near)+maxf(0.0,ahead-0.5)/mps)


## Moves its body straight to that place, through whatever stands between (paper between two shelves, a root in the ground).
func slip(a: Creature, to: Vector3, mps: float, dt: float) -> void:
	var pose := a.torso.global_transform
	pose.origin += (to-a.pos()).limit_length(minf(mps*dt,1000.0))
	a.set_pose(pose)
	for p: VoxelPart in a.parts:
		if is_instance_valid(p):
			p.linear_velocity = Vector3.ZERO


func sound(name_: String, at: Vector3, db := 0.0) -> void:
	if SoundDirector.current != null and name_ != "":
		SoundDirector.current.play(name_,at,"",db)


## The blow is the strip's or the disc's: the body that comes with it does not grind him as well.
func ghost(a: Creature) -> void:
	a.memory.ghost = true
	for mine: VoxelPart in a.parts:
		for his: VoxelPart in d.wizard.f.parts:
			if is_instance_valid(mine) and is_instance_valid(his):
				mine.add_collision_exception_with(his)


## Its whole body again (it grew back out of sight, or was made anew): the model's own cells, no wound.
func whole(a: Creature) -> void:
	a._worn.clear()
	a._tired.clear()
	a.change_model(a.model_id)
	if a.memory.get("ghost",false):
		ghost(a)
