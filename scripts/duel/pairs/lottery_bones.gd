extends "res://scripts/duel/pairs/grave_deck.gd"
## One bone spear gets exactly one contact. A divided Raise can pay
## two independent native actors with separate arm and counter clocks.
var chimes := {}


func step(dt: float) -> void:
	super(dt)
	if retired:
		return
	for c: Node in _live_plays():
		if chimes.has(c.get_instance_id()):
			continue
		var born := _owned(c)
		if born.is_empty():
			continue
		var index := int(c.get_meta(&"grave_index",0))
		var card: Dictionary = ticket.tickets[index]
		chimes[c.get_instance_id()] = {"at":born[0].global_position,"id":card.id,"start":age}
		cue(Die.sound(card.id),born[0].global_position+UP*0.69)
		note("joint_rolls",chimes.size())


func _marks(out: Array) -> void:
	super(out)
	var side := flat_aim().cross(UP)
	var t := 0.0 if quiet else age
	for q: Dictionary in chimes.values():
		var u := clampf((age-float(q.start))/float(cfg.mark_s),0.0,1.0)
		if u>=1.0:
			continue
		var ink := PINK.lerp(Die.color(q.id),smoothstep(0.0,0.57,u))
		for i in 10:
			var theta := t*5.4+i*0.628
			var d := flat_aim()*sin(theta)+side*cos(theta)
			var pt: Vector3 = q.at+d*(0.51-u*0.24)+UP*(u*1.47+0.12*sin(theta))
			Bone.bone(out,pt,pt+UP*0.12,0.064*(1.0-u*0.63),ink)
