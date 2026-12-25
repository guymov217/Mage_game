extends Node
## What a creature's own motion costs the processor, in microseconds a physics step (median of 240), next to its whole animation.
## Run: --headless --single-threaded-scene --path . --fixed-fps 120 -- --probe creature_cost
func _ready() -> void:
	CreatureDirector.encounters()
	for id: String in preload("res://scripts/creatures/creature_rig.gd").BENT:
		if not CreatureDirector._profiles.has(id):
			continue
		var a := Creature.new()
		add_child(a)
		a.setup(null,id,0,CreatureDirector._profiles[id],Vector3(0,20,0),"")
		a.memory = {"mode":"breach","dazed_until":-1.0}
		for part: VoxelPart in a.parts:
			part.gravity_scale = 0.0
		await get_tree().physics_frame
		var all: Array = []
		var own: Array = []
		var fit: Array = []
		for k in 240:
			a.age += 1.0/120.0
			var t0 := Time.get_ticks_usec()
			a.visual.animate(a,1.0/120.0)
			var t1 := Time.get_ticks_usec()
			a.visual.motion.step(a,a.visual,1.0/120.0)
			var t2 := Time.get_ticks_usec()
			a.follow_bones()
			fit.append(Time.get_ticks_usec()-t2)
			all.append(t1-t0)
			own.append(t2-t1)
		all.sort(); own.sort(); fit.sort()
		print("COST %-20s animate %5d us   motion %5d us (worst tenth %5d)   all colliders at once %5d us, boxes %s" % [id,all[120],own[120],own[216],fit[120],a.bodies.values().map(func(b): return b.boxes.size())])
		a.queue_free()
		await get_tree().physics_frame
	get_tree().quit()
