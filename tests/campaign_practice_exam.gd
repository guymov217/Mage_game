extends "res://tests/campaign_input_end.gd"
## The same moving-target estimate as the original traversal. Switch
## opener, tempo and stroke style. All clicks now pass through the viewport.


func rector(h: Node, s: AcademySession) -> bool:
	var m := s.scene as DuelMatch
	if m == null or not m.rector or m.networked:
		return false
	var before: int = h.casts
	m.round_ended.connect(func(info: Dictionary): print("CAMPAIGN_ROUND ",JSON.stringify(info)))
	var bowed := 0
	var shots := 0
	var until := Engine.get_physics_frames()+335*Engine.physics_ticks_per_second
	while not h.stopped and is_instance_valid(m) and Engine.get_physics_frames() < until:
		await h.get_tree().physics_frame
		if m.phase == "match_over":
			print("CAMPAIGN_EXAM ",JSON.stringify({"score":m.score,"casts":h.casts-before,
				"winner":m.winner,"graduated":Board.graduated()}))
			return m.winner == 0 and Board.graduated()
		if m._building or m.court == null:
			continue
		var ci: CasterInput = m.inputs[0]
		if m.phase == "bow" and bowed != m.round_i:
			if not h.controls(ci):
				return false
			bowed = m.round_i
			shots = 0
			h.exam_input(ci,bowed)
			h._button(h.draw_button(),true)
			h._button(h.draw_button(),false)
			if not m.bowed[0]:
				return false
		if m.phase not in ["fight","final_test"]:
			continue
		if ci.caster.pool.mana < 16.0 and m.phase == "fight":
			h._point(ci,aim(m))
			continue
		if ci.wand_hand() < 0 or not ci.can_begin(ci.wand_hand()):
			continue
		await _attack(h,m,shots)
		shots += 1
	return false


func _attack(h: Node, m: DuelMatch, i: int) -> void:
	var ci: CasterInput = m.inputs[0]
	var right: bool = h.style.swap
	var order := ["M","triangle","square","M","triangle"] if right else ["square","triangle","M","triangle","M"]
	var symbol: String = order[i%order.size()]
	var opts: Dictionary = h.varied({"size":0.34,"noise":0.10,"speed":1.90})
	var path: Stroke = h.stroke(symbol,"bolt",opts.size,opts.noise,5823,{"speed":opts.speed})
	for tick in (13 if right else 17):
		if m.phase not in ["fight","final_test"]:
			return
		h._point(ci,aim(m))
		await h.get_tree().physics_frame
	h.exam_gesture(symbol,aim(m),m.clock)
	await h.send_path(ci,path)
	for tick in (18 if right else 23):
		if m.phase not in ["fight","final_test"]:
			return
		h._point(ci,aim(m))
		await h.get_tree().physics_frame
	if m.phase in ["fight","final_test"] and ci.charged():
		h._button(h.draw_button(),true)
		h._button(h.draw_button(),false)
	await h.frames(28 if right else 32)
