extends "res://tests/pot_input.gd"
## The Heart of the Pot, played by somebody's hands (docs/tech/heart_input_he.md). A fresh process for each fight:
##   SEED=1..12 SECONDS=180 POLICY=hints --fixed-fps 120 -- --probe heart_person
## pot_input.gd draws nearly like a plotter and aims at the exact centre of the mark. This one draws like StrokeSynth's typical player
## (noise 1), of any size, turns at a hand's speed, aims beside the mark, sees everything a fifth of a second late, reads
## the words before he acts on them, and steps off a glowing floor only when he has seen it, late, and not every time.
##   WALK_READ=1      (for a film) he walks on after the arrow while he reads; the tables are without it
##   POLICY=hints     does what the strip, its Tab page, the arrow and the gold ring say, and nothing else
##   POLICY=strict    the same, and never steps off a danger either
##   POLICY=notab     never opens the Tab page: he waits until the strip itself names the spell
##   POLICY=firebolt  reads nothing: a Fire Bolt at whatever glows (the ring), walks when the arrow says so
##   POLICY=fireheart reads nothing: a Fire Bolt at the heart in its jar, always, from wherever he stands
const Ground := preload("res://scripts/creatures/boss_ground.gd")
const SEE_S := 0.18
const TURN_DEG := 280.0
var policy := "hints"
var human := 1.0            # NOISE: 1 = a typical player's line
var aim_deg := 1.1          # AIM_DEG: standard deviation of where he lets go, each way
var care := 0.75            # how many of the dangers he sees he steps out of
var off := Vector2.ZERO
var ring_seen: Array[Vector3] = []
var read := {}
var spotted := {}
var legs_until := -1.0
var legs_way := Vector3.ZERO
var blows := []
var shots := []
var open_shots := []
var misread := 0
var _hud_was := {}
var _hud_at := -1.0
var stage_s := {}
var _ground_known := false
var flown := {}
var goals := {}
var _chest := 100.0


func _ready() -> void:
	var p := OS.get_environment("POLICY")
	policy = p if p != "" else "hints"
	human = _number("NOISE",1.0)
	aim_deg = _number("AIM_DEG",1.1)
	care = 0.0 if policy == "strict" else _number("CARE",0.75)
	super()


# ---------------------------------------------------------------------------------------------------------- his eyes

func _watch(d: CreatureDirector) -> void:
	var over := stopped
	super(d)
	if start_tick < 0 or over:
		return
	if not is_instance_valid(d) or d.active.is_empty():
		_report(d)
		return
	var a: Creature = d.active[0]
	if not _ground_known:
		_ground_known = true
		Ground.of(a).struck.connect(func(h: Dictionary, landed: bool) -> void:
			blows.append([_seconds(),h.name,landed])
			_say("PERSON_BLOW",{"t":_seconds(),"by":h.name,"landed":landed,"blood":snappedf(d.wizard.f.blood,0.1),
				"torso":snappedf(d.wizard.f.torso.hp,0.1),"head":snappedf(d.wizard.f.head.hp,0.1),"warded":d.warded()}))
		d.caster.cast.connect(_sent.bind(d))
		d.wizard.f.died.connect(func(_f, why: String) -> void: _say("PERSON_DIED",{"t":_seconds(),"of":why}))
	if stopped:
		_report(d)
		return
	if get_tree().paused:
		return
	if d.wizard.f.torso.hp < _chest-4.0:
		_say("PERSON_HURT",{"t":_seconds(),"torso":snappedf(d.wizard.f.torso.hp,0.1),"lost":snappedf(_chest-d.wizard.f.torso.hp,0.1),
			"state":str(d.wizard.f.state),"mps":snappedf(d.wizard.f.torso.linear_velocity.length(),0.1),"feet":_xyz(d.player()),
			"its":[a.memory.get("phase_move",""),snappedf(float(a.memory.get("wave_end",0.0))-a.age,0.01)],
			"flying":d.projectiles._shots.filter(func(x: Dictionary) -> bool: return x.enemy).size()})
	_chest = d.wizard.f.torso.hp
	ring_seen.append(d.clue.focus())
	if ring_seen.size() > ceili(SEE_S*Engine.physics_ticks_per_second):
		ring_seen.pop_front()
	_note_words()
	var s: Dictionary = d.clue.step
	var id := String(s.get("id",""))
	stage_s[id] = float(stage_s.get(id,0.0))+1.0/Engine.physics_ticks_per_second
	for live: Dictionary in d.projectiles._shots:
		if not live.enemy:
			var note: Array = flown.get_or_add(int(live.id),[Vector3.ZERO,INF,Vector3.ZERO])
			var at_: Vector3 = d.clue.focus()
			note[0] = live.pos
			if at_.is_finite() and (live.pos as Vector3).distance_to(at_) < note[1]:
				note[1] = (live.pos as Vector3).distance_to(at_)
				note[2] = live.pos
	for shot: Dictionary in open_shots.duplicate():
		if s.get("done",[]) != shot.done or d.clue.refusals > shot.refusals or d.clock-float(shot.clock) > 1.6:
			shot.counted = s.get("done",[]) != shot.done
			shot.refused = d.clue.refusals > shot.refusals
			open_shots.erase(shot)
			shots.append(shot)
			var out := shot.duplicate()
			out.erase("done")
			var way: Array = flown.get(int(shot.n),[])
			if not way.is_empty():
				out.ended = _xyz(way[0])
				out.nearest_m = snappedf(way[1],0.01)
				out.nearest = _xyz(way[2])
			_say("PERSON_SHOT",out)
	_legs(d,a)


## How long each line of the strip was before his eyes (not while he draws, when it is away): those replaced under 0.8 s.
var _line := ""
var _line_s := 0.0
var lines := 0
var brief := []
func _note_words() -> void:
	var now := String(_hud().get("goal",""))
	if now == "":
		return
	if now != _line:
		if _line != "":
			lines += 1
			if _line_s < 0.78:
				brief.append([snappedf(_seconds(),0.1),snappedf(_line_s,0.01),_line,now])
		_line = now
		_line_s = 0.0
	_line_s += 1.0/Engine.physics_ticks_per_second


static func _what(body) -> String:
	if not is_instance_valid(body):
		return ""
	return str(body.name)+("" if not body is Breakable else ":"+str(body.kind))+(" of a creature" if body is VoxelPart else "")


func _say(tag: String, row: Dictionary) -> void:
	print(tag," ",JSON.stringify(row))


## What the ring asked for as the spell left, and what stands first in its way.
func _sent(ev: CastEvent, d: CreatureDirector) -> void:
	if ev.spec == null or stopped:
		return
	var at: Vector3 = d.clue.focus()
	var hand := d.hand()
	var hit: Dictionary = d.projectiles.raycast(hand,ev.lock_point+hand.direction_to(ev.lock_point)*0.6)
	var body = hit.get("collider")
	# (the spell is as wide as a fist: the same way again with its own body)
	var r: float = ev.spec.radius_m*float(d.projectiles._cfg.bolt_core)
	var reach := (at.distance_to(hand)+0.3) if at.is_finite() else 12.0
	var fat: Dictionary = d.projectiles._sweep(hand,hand.direction_to(ev.lock_point)*reach,r,d.projectiles._parts(d.wizard.f),false)
	var wrong := asked != "" and ev.spec.subject != asked
	misread += int(wrong)
	var row := {"t":_seconds(),"clock":d.clock,"step":d.clue.step.get("id",""),"school":ev.spec.subject,"payload":ev.spec.payload,"form":ev.spec.form,
		"asked":asked,"misread":wrong,"auto":ev.auto_fired,"lob":ev.spec.arc,"n":d.projectiles._spell_id+1,"gap":snappedf(d.player().distance_to(at),0.1) if at.is_finite() else -1.0,
		"beside_m":snappedf(Geometry3D.get_closest_point_to_segment_uncapped(at,hand,ev.lock_point).distance_to(at),0.01) if at.is_finite() else -1.0,
		"meets":_what(body),"part":hit.get("part",""),"wide":_what(fat.get("collider")),"r":snappedf(r,0.01),"ring":_xyz(at),"lock":_xyz(ev.lock_point),"feet":_xyz(d.player()),"refusals":d.clue.refusals,
		"done":d.clue.step.get("done",[]).duplicate(true)}
	open_shots.append(row)


var _reported := false
func _report(d) -> void:
	if _reported or not stopped:
		return
	_reported = true
	var row := {"policy":policy,"noise":human,"aim_deg":aim_deg,"care":care,"shots":shots.size(),
		"counted":shots.filter(func(s) -> bool: return s.counted).size(),"misread":misread,
		"blows":blows.filter(func(b) -> bool: return b[2]).size(),"stage_s":stage_s,"goals":goals,"lines":lines,"brief":brief}
	if is_instance_valid(d):
		var f = d.wizard.f
		row.merge({"blood":snappedf(f.blood,0.1),"torso":snappedf(f.torso.hp,0.1),"head":snappedf(f.head.hp,0.1),"state":f.state,"wand":d.yard.caster.wand_hand(),
			"refusals":d.clue.refusals,"threads":d.clue.threads,"mana":snappedf(d.caster.pool.mana,0.1)})
		if not d.active.is_empty():
			row.hearts = d.active[0].memory.get("heart_hits",0)
	_say("PERSON_END",row)


# ---------------------------------------------------------------------------------------------------------- his hands

## A wrist, not a servo: quick at first, slower near the mark, and it comes to rest beside it.
func _point(ci: CasterInput, at: Vector3) -> bool:
	if ci.drawing or ci.cam.frozen or ci.held_from("turn") or not at.is_finite():
		return false
	var cam := ci.cam
	var to := at-cam.global_position
	var pitch := clampf(atan2(to.y,Vector2(to.x,to.z).length())+off.y,deg_to_rad(Tuning.f("camera.pitch_min_deg")),
		deg_to_rad(Tuning.f("camera.pitch_max_deg")))
	var left := Vector2(wrapf(atan2(to.x,to.z)+off.x-cam.yaw,-PI,PI),pitch-cam.pitch)
	var tick := 1.0/Engine.physics_ticks_per_second
	var step := (left*(1.0-exp(-tick*11.0))).limit_length(deg_to_rad(TURN_DEG)*tick)
	if left.length() < 0.004:
		step = left
	_motion(-step/deg_to_rad(Tuning.f("camera.sensitivity_deg_per_px")))
	return left.length() < 0.006


## He does not let go before his eye is on it, but he does not wait for ever either (the spell leaves by itself at 1.5 s).
func _align(d: CreatureDirector, raw: Variant, limit: int) -> void:
	await super(d,raw,maxi(limit,90))


func _new_aim() -> void:
	off = Vector2(dice.randfn(0.0,1.0),dice.randfn(0.0,1.0)).limit_length(2.5)*deg_to_rad(aim_deg)


func _ring(d: CreatureDirector) -> Vector3:
	return ring_seen[0] if not ring_seen.is_empty() else d.clue.focus()


# ---------------------------------------------------------------------------------------------------------- his legs

## The floor under him glows: he has seen it only if it is in his picture (or at its edge), and he needs a moment.
func _legs(d: CreatureDirector, a: Creature) -> void:
	var now := d.clock
	if legs_until > 0.0:
		if now >= legs_until or d.finished:
			legs_until = -1.0
			super._move(Vector2.ZERO)
		else:
			_keys_to(d,legs_way)
		return
	if care <= 0.0:
		return
	var g = a.memory.get("ground")
	if not is_instance_valid(g):
		return
	var p := d.player()
	for h: Dictionary in g.list:
		if not h.phase in ["tell","live"] or float(h.J) <= 0.0 or not Ground.inside(h,p,0.25,Ground.eta(h)):
			continue
		if not g.in_picture(h) and not g.unseen(h):
			continue
		if not spotted.has(h.id):
			spotted[h.id] = [now+dice.randf_range(0.3,0.55)+(0.15 if d.drawing() else 0.0),dice.randf() < care]
		var note: Array = spotted[h.id]
		if not note[1] or now < note[0]:
			continue
		var best := INF
		for i in 8:
			var way := (d.yard.magister.flat_forward()).rotated(Vector3.UP,TAU*i/8.0)
			for k in range(1,14):
				var at := p+way*0.25*k
				if maxf(absf(at.x),absf(at.z)) > 9.4:
					break
				if not Ground.inside(h,at,0.3,Ground.eta(h)):
					if k < best:
						best = k
						legs_way = way
					break
		if is_finite(best):
			legs_until = now+0.25*best/1.9+0.12
			evasions += 1
			# (what he once heeded he goes on heeding: the arrow does not lead him back into it)
			spotted[h.id] = [legs_until+dice.randf_range(0.1,0.25),Ground.eta(h) > 0.5]
			if Ground.eta(h) < 0.5 and dice.randf() < 0.6:
				_keys_to(d,legs_way)
				hit_key(KEY_SHIFT)
				dashes += 1
		return


func _keys_to(d: CreatureDirector, way: Vector3) -> void:
	var cam := d.yard.magister
	super._move(Vector2(way.dot(cam.flat_right()),way.dot(cam.flat_forward())))


## While he jumps out of a danger his legs are not free for anything else.
func _move(axis: Vector2) -> void:
	if legs_until <= 0.0:
		super(axis)


# ---------------------------------------------------------------------------------------------------------- his head

var asked := ""


func _reads(text: String) -> void:
	goals[text] = int(goals.get(text,0))+1
	var secs := dice.randf_range(0.2,0.35)
	if not read.has(text):
		read[text] = true
		secs = 0.3+TrialGuide.words(text)/3.6
	var until := secs*Engine.physics_ticks_per_second
	for i in ceili(until):
		if stopped:
			return
		var strip := _hud() if OS.get_environment("WALK_READ") == "1" else {}   # (the film: he reads on his way, not standing)
		if not strip.get("move",Vector2.ZERO).is_zero_approx() and i%12 == 0:
			var cam: Node3D = view.d.yard.magister
			_keys_to(view.d,cam.flat_right()*strip.move.x-cam.flat_forward()*strip.move.y)
		await get_tree().physics_frame
	if OS.get_environment("WALK_READ") == "1" and legs_until <= 0.0:
		_move(Vector2.ZERO)


func _play(d: CreatureDirector) -> void:
	if policy == "fireheart":
		await _shoot(d,"fire",func() -> Vector3: return d.active[0].part_target("heart") if not d.active.is_empty() else Vector3.INF)
		return
	var strip := _hud()
	if strip.is_empty():
		await _rest(d,0.08)
		return
	var goal: String = strip.goal
	var arrow: Vector2 = strip.get("move",Vector2.ZERO)
	if goal != advice_goal:
		advice_goal = goal
		advice = notebook.get(goal,{})
		retry_after = 0.0
		tried = 0
		_say("POT_HINT",{"t":_seconds(),"goal":goal,"glyph":strip.get("school",""),"mark":_xyz(d.clue.focus()),"feet":_xyz(d.player())})
		if policy != "firebolt":
			await _reads(goal)
			return
	if not arrow.is_zero_approx():
		var cam := d.yard.magister
		var dir := cam.flat_right()*arrow.x-cam.flat_forward()*arrow.y
		if strip.get("hop",false) and _seconds() >= next_hop:
			hops += 1
			next_hop = _seconds()+1.1
			_keys_to(d,dir)
			hit_key(KEY_SPACE)
		await _walk(d,dir,false,0.2)
		return
	if policy == "firebolt":
		await _shoot(d,"fire",_ring.bind(d))
		return
	if strip.has("school"):
		advice = {"goal":goal,"school":strip.school,"bolt":strip.get("bolt",true)}
		notebook[goal] = advice
	elif strip.get("ask",false):
		if advice.is_empty():
			if policy == "notab" or _seconds() < retry_after:
				await _rest(d,0.1)
			else:
				await _read_tab(d,goal)
			return
	else:
		await _rest(d,0.08)
		return
	var bolt: bool = advice.get("bolt",true)
	await _shoot(d,advice.school,_ring.bind(d),"bolt" if bolt else "burst")


## The same words, the same place: he tries again. After three in vain he tries it from a step nearer or beside.
func _shoot(d: CreatureDirector, school: String, at: Callable, form := "bolt") -> void:
	var reserve := 16.0 if school != "fire" else 12.0
	if d.caster.pool.mana < reserve or not (at.call() as Vector3).is_finite():
		await _rest(d,0.12)
		return
	if tried >= 3:
		tried = 0
		var to := _flat(at.call()-d.player())
		var way := to.normalized() if to.length() > 4.0 else to.normalized().rotated(Vector3.UP,PI*0.5*side)
		side = -side
		await _walk(d,way,false,0.7)
		return
	_new_aim()
	asked = school
	var drawn := gestures
	var before := casts
	await act(d,{"school":school,"form":form,"aim":at,"size":dice.randf_range(0.16,0.30),"speed":dice.randf_range(1.0,1.7),
		"noise":human,"delay":dice.randf_range(0.3,0.6),"seed":dice.randi(),"mana":reserve})
	if gestures > drawn:
		tried += 1
		if before == casts:
			_say("PERSON_NO_SPELL",{"t":_seconds(),"asked":school,"read":d.caster.last_reading.get("school",""),"mana":snappedf(d.caster.pool.mana,0.1),"state":str(d.wizard.f.state)})
