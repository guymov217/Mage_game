extends RefCounted
## Instrumented play. These policies read live targets and clocks and feed
## strokes to real input. No puzzle writes, early round exits or stat changes.
const Early := preload("res://tests/campaign_input_early.gd")
const Board := preload("res://scripts/ordan/hub/exam_board.gd")


func next(beat:int, d:CreatureDirector, _n:int, _elapsed:float) -> Dictionary:
	if d.mystery:
		return Early.puzzle(d) if d.caster.pool.mana >= 29.0 else {"wait":0.18}
	if d.active.is_empty():
		return {"wait":0.12}
	var a:=d.active[0]
	var m:=a.memory
	match beat:
		26:
			var frozen := a.age<float(m.get("frozen_until",-1.0))
			return {"school":"earth" if frozen else "ice","aim":a.pos,"delay":0.4,"size":0.27}
		31:
			if d.course and not d.course.roll.is_empty():
				# (off its beam: it lies open when it hums)
				if d.course.roll.phase == "rock" and int(d.course.roll.left) > 1 and d.caster.pool.mana > 60.0:
					return {"school":"earth","aim":func() -> Vector3: return a.part_target("shell") if is_instance_valid(a) and a.alive else Vector3.INF,"delay":0.2,"size":0.27}
				if d.course.roll.phase != "hum" and not (d.course.roll.phase == "clang" and int(d.course.roll.left) <= 1):
					return {"wait":0.08}
				return {"school":"earth","aim":func() -> Vector3: return a.part_target("shell") if is_instance_valid(a) and a.alive else Vector3.INF,"delay":0.3,"size":0.27,
					"release_when":func() -> bool: return d.course.roll.get("phase","") == "hum"}
			var ball := func() -> Vector3: return a.brain.call("striker")
			if a.age<float(m.get("clapper_frozen_until",-1.0)):
				return {"school":"earth","aim":ball,"delay":0.4,"size":0.27}
			if m.get("bell_wave",false) or (m.state=="ring_tell" and a.telegraph>0.0):
				return {"wait":0.12}
			if _n>=12:   # original lesson is still a valid fallback
				return {"school":"ice","aim":ball,"delay":0.4,"size":0.27}
			if int(m.clapper_cuts)>0:
				return {"school":"blades","aim":ball,"delay":0.45,"size":0.27}
			return {"school":"telekinesis","aim":func(): return a.part_target("shell"),"delay":0.45,"size":0.25}
		28:
			if d.course and not d.course.bout.is_empty() and d.course.bout.phase != "winded" and not (d.course.bout.phase in ["leap","sit"] and int(d.course.bout.left) <= 1):
				return {"wait":0.08}
			if d.course and not d.course.bout.is_empty():
				return {"school":"earth","aim":func() -> Vector3: return a.pos() if is_instance_valid(a) and a.alive else Vector3.INF,"delay":0.3,"size":0.27,
					"release_when":func() -> bool: return not d.course.bout.is_empty() and d.course.bout.phase == "winded"}
			return {"school":"earth","aim":func(): return a.part_target("head") if a.active_part("head") else a.pos(),"delay":0.34}
		29:
			return _double(d,a)
		33:
			if m.move in ["last_chalk","last_flight"]:
				# Move once across the locked shot, then hold position.
				var side: Vector3 = m.origin.direction_to(m.target).cross(Vector3.UP).normalized()
				var offset := absf((d.player()-m.target).dot(side))
				return {"move":Vector2.RIGHT if offset<1.5 else Vector2.ZERO,"wait":0.14}
			if m.move!="lesson":
				return {"guard":d.caster.pool.mana>48.0, "wait":0.08}
			return {"school":m.subject,"payload":m.payload, "size":0.25,"delay":0.18,
					"aim":func(): return d.Boss.Lecturer.aim(a)}
	return {"error":"Unexpected last chapter room "+str(beat)}


func _double(d: CreatureDirector, a: Creature) -> Dictionary:
	var m:=a.memory
	var index:int=m.fresh.size()
	var ci:=d.yard.caster
	# Widen the stroke under a real hand tremor. The practice profiles
	# still supply their own input noise, speed, sensitivity and scale.
	var size:=0.33 if ci.tremor_frac+ci.trial_tremor>0.0 else 0.25
	var preview: bool=d.Boss.Prism.in_window(a)
	if preview and m.order==m.snapshot and m.answer!="" and not m.known.has(m.answer):
		# Planning a stroke is not firing it. If a grace period or a
		# rejected drawing prevented release, keep this same opportunity.
		return {"school":m.answer,"aim":func(): return d.Boss.Prism.aim(a),"size":size,"delay":0.10}
	if preview or index>=3 or m.move=="reflection":
		# Ward and step sideways across the locked reflection. Stay near
		# the centre even if several attempts hit the same plane.
		var side:=1.0 if int(m.stage)%2==0 else -1.0
		var step:=Vector2.RIGHT*side if d.player().z*side<2.1 else Vector2.ZERO
		return {"wait":0.14 if preview else 0.08,"guard":true,"move":step}
	if d.caster.pool.mana < 17.0*(4-index):
		return {"wait":0.14}
	var phrase := [["fire","earth","ice"],["water","earth","fire"],["ice","earth","water"]]
	var school: String=phrase[mini(m.stage,2)][index]
	if index:
		var prohibited:String=m.counters.get(m.fresh[0].school,"")
		if school==prohibited:
			school="air" if prohibited=="earth" else "earth"
	return {"school":school,"aim":Vector3(3.3,1.95,6.4),"size":size,"delay":0.16}


## Use the same controller drawing samples as a local player. Estimate the
## lead from observed motion. Never stop the opponent or modify the clock.
func rector(h: Node,s:AcademySession) -> bool:
	if not s.scene is DuelMatch or not s.scene.rector:
		return false
	var m:=s.scene as DuelMatch
	var shots:=0
	var before: int=h.casts
	m.round_ended.connect(func(info: Dictionary):
		print("CAMPAIGN_ROUND ",JSON.stringify(info))
	)
	var bowed:=0
	var until:=Engine.get_physics_frames()+Engine.physics_ticks_per_second*335
	while is_instance_valid(m) and Engine.get_physics_frames()<until:
		await h.get_tree().physics_frame
		if m.phase=="match_over":
			print("CAMPAIGN_EXAM ",JSON.stringify({"score":m.score,"casts":h.casts-before,
				"winner":m.winner,"graduated":Board.graduated()}))
			return m.winner==0 and Board.graduated()
		if m._building or m.court==null:
			continue
		if m.phase=="bow" and bowed!=m.round_i:
			bowed=m.round_i
			var ci:CasterInput=m.inputs[0]
			h.exam_input(ci,m.round_i)
			ci.press(ci.wand_hand())
			ci.unpress(ci.wand_hand())
			shots=0
		if m.phase=="fight" or m.phase=="final_test":
			var wand: CasterInput=m.inputs[0]
			# Let the pool refill before another stroke. No free mana, and
			# ordinary repeat costs can still put the player into debt.
			if wand.caster.pool.mana<16.0 and m.phase=="fight":
				BotAim.turn(wand,aim(m),Vector2.ZERO,310.0,1.0/120.0)
				continue
			if wand.wand_hand()<0 or not wand.can_begin(wand.wand_hand()):
				continue
			await _attack(h,m,shots)
			shots+=1
	return false


func aim(m: DuelMatch) -> Vector3:
	var f := m.wizard(1).f
	var body: RigidBody3D=f.torso
	var pos: Vector3=body.global_position+Vector3.UP*0.33
	var lead:=pos.distance_to(m.wizard(0).f.torso.global_position)/32.0
	var v:=body.linear_velocity
	v.y=0.0
	return pos+v.limit_length(5.0)*lead

func _attack(h: Node, m: DuelMatch, i: int) -> void:
	var ci: CasterInput=m.inputs[0]
	var symbol:String=["triangle","M","square","triangle","M"][i%5]
	var st:Stroke=h.stroke(symbol,"bolt",0.34,0.0,5823,{"speed":1.9})
	for t in 15:
		if m.phase not in ["fight","final_test"]:return
		BotAim.turn(ci,aim(m),Vector2.ZERO,390.0,1.0/120.0)
		await h.get_tree().physics_frame
	h.exam_gesture(symbol,aim(m),m.clock)
	ci.press(ci.wand_hand())
	var n:=1
	var ts:=0.0
	while n<st.size() or ts<st.released_at:
		if m.phase not in ["fight","final_test"]:return
		ts+=1.0/120.0
		while n<st.size() and st.times[n]<=ts:
			ci.look(st.points[n]-st.points[n-1])
			n+=1
		await h.get_tree().physics_frame
	ci.unpress(ci.wand_hand())
	for t in 22:
		if m.phase not in ["fight","final_test"]:return
		BotAim.turn(ci,aim(m),Vector2.ZERO,330.0,1.0/120)
		await h.get_tree().physics_frame
	if m.phase not in ["fight","final_test"]:return
	var ok:=ci.charged()
	if ok:
		ci.press(ci.wand_hand())
		ci.unpress(ci.wand_hand())
	for tick in 30:
		await h.get_tree().physics_frame
