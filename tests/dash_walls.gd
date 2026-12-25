extends Node
## Dashes into every kind of wall of every map, straight and at a slant, and into its corners: does he come out again?
##   MAPS   "courtyard,library,..." (default: all: the duel maps, then the story's rooms, which are the same halls set for a creature)
##   CASES  dashes per map, default 36
## Run: --headless --single-threaded-scene --path . --fixed-fps 120 -- --probe dash_walls
## One line per map: cases, `in` (his chest or head ended inside something solid), `stuck` (he then walks away from the wall, and
## when that fails to either side, a second each, and does not get half a metre), `through` (he is outside the bound of the map).
const Arenas := preload("res://scripts/duel/duel_arenas.gd")
const DUEL := ["courtyard","library","lake","alchemy_lab","greenhouse","graveyard","bell_market","great_hall"]
const STORY := ["library","greenhouse","observatory","atlas_hall","ink_vault","moth_hall","mirror_hall","lecture_hall"]
const FAR := 2.3


func _ready() -> void:
	var asked := OS.get_environment("MAPS")
	var cases := int(OS.get_environment("CASES")) if OS.get_environment("CASES") != "" else 36
	for id: String in DUEL:
		if asked == "" or id in asked.split(","):
			await sweep(id,false,cases)
	for id: String in STORY:
		if asked == "" or "story_"+id in asked.split(","):
			await sweep(id,true,cases)
	get_tree().quit()


static func hall(id: String, story: bool) -> Courtyard:
	var c: Courtyard
	if id in ["observatory","atlas_hall","ink_vault","moth_hall","mirror_hall","lecture_hall","great_hall"]:
		c = load("res://scripts/ordan/maps/%s.gd" % id).new()
	else:
		c = Arenas.make(id)
	c.trial_room = story
	return c


func sweep(id: String, story: bool, cases: int) -> Dictionary:
	var c := hall(id,story)
	add_child(c)
	c.build(true)
	var at: Vector3 = c.spawns[0].position
	c.wizards.append(Wizard.spawn(c,at,c.spawns[1].position,Color.WHITE,0,"ice","Wizard A","adept",{}))
	c.play()
	c.caster.frame_clock = true
	c.caster.capture_mouse = false
	var w: Wizard = c.wizards[0]
	var dodge := DuelDodge.attach(w,c.caster)
	await _steps(60)
	var out := {"map":("story_" if story else "")+id,"cases":0,"in":0,"stuck":0,"through":0,"bad":[]}
	for mark: Dictionary in _marks(c,w,cases):
		w.f.teleport((mark.from as Vector3)+Vector3.UP)
		await _steps(24)
		for i in 60:
			if w.f.state == "stand":
				break
			await _steps(4)
		if not w.f.alive or w.f.state != "stand":
			continue
		out.cases += 1
		for i in 2:
			dodge.charges = 2
			dodge.refill.clear()
			dodge.dodge(mark.way)
			await _steps(42)
		var inside := _solid(c,w,w.f.torso.global_position) or _solid(c,w,w.f.head.global_position)
		var p := w.f.torso.global_position
		var gone: bool = p.x < c.ward.x0 or p.x > c.ward.x1 or p.z < c.ward.z0 or p.z > c.ward.z1
		var before := w.f.torso.global_position
		var off := 0.0
		for turn: float in [0.0,1.0,-1.0]:   # (straight away from it, and when something else stands there, to either side)
			var walk: Vector3 = (mark.normal as Vector3).rotated(Vector3.UP,turn)
			c.caster.cam.yaw = atan2(walk.x,walk.z)
			c.caster.keys.w = true
			await _steps(120)
			c.caster.keys.w = false
			off = maxf(off,(w.f.torso.global_position-before).slide(Vector3.UP).length())
			if off > 0.5:
				break
		var stuck := off < 0.5
		out["in"] += int(inside)
		out.stuck += int(stuck)
		out.through += int(gone)
		if inside or stuck or gone:
			out.bad.append("%s%s%s %s slant %d at %s off %.2f %s" % ["i" if inside else "","s" if stuck else "","t" if gone else "",mark.what,mark.slant,(mark.from as Vector3).snappedf(0.1),off,w.f.state])
	print("DASH_WALLS ",JSON.stringify(out))
	c.queue_free()
	await _steps(4)
	return out


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## Places near something solid, each with a way to dash: one of every kind (what it is, how slanted, a corner) before a second.
func _marks(c: Courtyard, w: Wizard, most: int) -> Array:
	var kinds := {}
	var step := 1.1
	for ix in range(int(c.ward.x0/step),int(c.ward.x1/step)+1):
		for iz in range(int(c.ward.z0/step),int(c.ward.z1/step)+1):
			var from := Vector3(ix*step,0.0,iz*step)
			if not c.safe_return(from):
				continue
			for i in 16:
				var way := Vector3.FORWARD.rotated(Vector3.UP,TAU*i/16.0+0.05)
				var hit := _ray(c,w,from+Vector3.UP*1.0,from+way*FAR+Vector3.UP*1.0)
				if hit.is_empty() or absf(hit.normal.y) > 0.3:
					continue
				var normal: Vector3 = (hit.normal as Vector3).slide(Vector3.UP).normalized()
				var slant := roundi(rad_to_deg(acos(clampf(-way.dot(normal),-1.0,1.0)))/20.0)*20
				var along := normal.cross(Vector3.UP)
				var spot: Vector3 = (hit.position as Vector3)+normal*0.4
				var corner := false
				for side: float in [-1.0,1.0]:
					var other := _ray(c,w,spot,spot+along*side*1.3)
					if not other.is_empty() and other.normal.dot(normal) < 0.5:
						corner = true
						normal = (normal+(other.normal as Vector3).slide(Vector3.UP)).normalized()
						break
				var what := String(hit.collider.name).rstrip("0123456789@_")
				var kind := "%s %d %s" % [what,slant,corner]
				(kinds.get_or_add(kind,[]) as Array).append({"from":from,"way":way,"normal":normal,"slant":slant,"what":what+(" corner" if corner else "")})
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var out := []
	var keys := kinds.keys()
	keys.sort()
	while out.size() < most and not keys.is_empty():
		for key in keys.duplicate():
			var list: Array = kinds[key]
			if list.is_empty():
				keys.erase(key)
			elif out.size() < most:
				out.append(list.pop_at(dice.randi_range(0,list.size()-1)))
	return out


func _ray(c: Courtyard, w: Wizard, a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a,b,VoxelPart.LAYER_WORLD,w.f.parts.filter(func(p) -> bool: return is_instance_valid(p)).map(func(p) -> RID: return p.get_rid()))
	return c.get_world_3d().direct_space_state.intersect_ray(q)


func _solid(c: Courtyard, w: Wizard, at: Vector3) -> bool:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = at
	q.collision_mask = VoxelPart.LAYER_WORLD
	q.exclude = w.f.parts.filter(func(p) -> bool: return is_instance_valid(p)).map(func(p) -> RID: return p.get_rid())
	return not c.get_world_3d().direct_space_state.intersect_point(q,1).is_empty()
