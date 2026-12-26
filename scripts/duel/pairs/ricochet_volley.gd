extends "res://scripts/duel/pairs/pair_forms.gd"
## Earth then Telekinesis. The rock lands BEFORE the hand closes. It lifts
## fragments of the collision and launches at the place its victim WAS.
const Art := preload("res://scripts/duel/pairs/ricochet_art.gd")
const Rubble := preload("res://scripts/duel/pairs/ricochet_rubble.gd")
var grip := {}                      # impact point, frozen aim and warm-up
var held_stones: Array[Dictionary] = []
var wall_blocks: Array[Dictionary] = []
var post := Vector3.INF
var ray := {}
var spent := 0.0                    # total N s reserved for swept bodies
var _rock: SolidPieces.Piece
var _closed := false
var _released := 0


func release_look() -> Dictionary:
	return {"chunks":Art.STONE,"sparks":[Art.LILAC,Art.RIM],"light":Art.LILAC,"n":14}


func busy() -> bool:
	return not grip.is_empty() or not wall_blocks.is_empty() or post.is_finite() or age < 0.42


func bolt() -> void:
	var J := budget*float(cfg.rock_k)
	_rock = throw_body("earth",J,_break,Art.rock)
	if _rock != null:
		_rock.kind = "blunt"
		_rock.can_sever = false
		spent += J
	cue("rock_roll",ev.tip)


func _break(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	cue("rock_knock",hit.at)
	var normal: Vector3 = hit.get("normal",UP)
	splash(hit.at,normal,17,3.1,0.094,Art.STONE)
	if p.ward_hit:
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	var at: Vector3 = hit.at + normal*0.21
	if is_instance_valid(f):
		if not _strike_one(f,hit.part,hit.at,hit.dir):
			return
	else:
		f = _nearest(at,float(cfg.post_m))
	var aim := skin_at(f,at) if f != null else at+flat_aim()*float(cfg.post_m)
	_prime(at,aim,2)


## A material impact, with one small crater over the physical rock's share.
## The following hits are the chunks' own swept contacts. No extra stun.
func _strike_one(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3) -> bool:
	if not is_instance_valid(part) or not home.can_hit(f) or friend(f) or DuelDodge.passing(f):
		return false
	if warded(f,way,at,"earth"):
		return false
	if not struck.has(f.get_instance_id()):
		eats(blow(f,part,at,way,budget*float(cfg.crush_k),"earth","blunt"),float(cfg.bite_m))
		var out := way.slide(UP)
		pay_off(f,out.normalized() if out.length() > 0.05 else flat_aim(),float(cfg.recoil_mps),
			{"kind":"plaster","colors":Art.STONE,"fill":0.16,"size":0.072,"climb_s":0.16,"burn_s":0.26,"linger_s":1.5,"top":0.92},"earth")
		note("struck",f)
	return true


func _nearest(at: Vector3, reach: float) -> Fighter:
	var nearest: Fighter
	for f: Fighter in others():
		if friend(f):
			continue
		var d := skin_at(f,at).distance_to(at)
		if d <= reach:
			reach = d
			nearest = f
	return nearest


func burst() -> void:
	_fan(false)


func nova() -> void:
	_fan(true)


## A burst breaks a low wedge. A nova raises a crown all around him.
func _fan(round_: bool) -> void:
	var origin := source.torso.global_position
	var reach := float(cfg.blast_m)
	var aim := origin+flat_aim()*reach
	var nearest := INF
	for q: Array in near(origin,reach):
		var f: Fighter = q[0]
		var at := skin_at(f,origin)
		var way := origin.direction_to(at)
		if not round_ and way.slide(UP).normalized().dot(flat_aim()) < cos(deg_to_rad(float(cfg.fan_deg))):
			continue
		if _strike_one(f,q[2],at-way*0.20,way) and float(q[1]) < nearest:
			nearest = float(q[1])
			aim = at
	var foot := feet_point()+UP*0.22
	_prime(foot,aim,4 if round_ else 3)
	splash(foot,UP,19,3.2,0.11,Art.STONE)
	cue("chunk_rise",foot)


func beam() -> void:
	super()
	cue("rock_roll",ev.tip)


## The held chisel breaks off the first surface it drills. Letting go
## before the lift is complete releases the stones.
func _drill() -> void:
	if _closed or ray.is_empty() or ray.hit.is_empty() or held < float(cfg.catch_s):
		return
	if ray.hit.get("ward",false):
		_closed = true
		warded(ray.hit.fighter,ray.dir,ray.to,"earth")
		return
	var at: Vector3 = ray.to-ray.dir*0.22
	var f: Fighter = ray.hit.get("fighter")
	if f != null:
		if not _strike_one(f,ray.hit.get("part",f.torso),ray.to,ray.dir):
			return
	else:
		var b := SolidPieces.breakable_of(ray.hit.get("collider"))
		if b != null and not b.broken:
			b.struck(ray.to,budget*float(cfg.rock_k),ray.dir)
		f = _nearest(at,float(cfg.post_m))
	_prime(at,skin_at(f,at) if f != null else ev.lock_point,3)


func wall() -> void:
	lasting = true
	var width := 2.0*float(cfg.wall_half_m)/float(int(cfg.wall_n)-1)
	for at: Vector3 in row(int(cfg.wall_n),float(cfg.wall_half_m)):
		var body := StaticBody3D.new()
		body.collision_layer = VoxelPart.LAYER_WORLD
		body.collision_mask = 0
		var shape := BoxShape3D.new()
		shape.size = Vector3(width,float(cfg.wall_height_m),0.38)
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
		add_child(body)
		body.global_transform = Transform3D(Basis.looking_at(flat_aim(),UP),at+UP*shape.size.y*0.5)
		wall_blocks.append({"body":body,"at":body.global_position,"size":shape.size})
	if not wall_blocks.is_empty():
		cue("chunk_rise",wall_blocks[0].at)


func _crumble() -> void:
	for block: Dictionary in wall_blocks:
		block.body.collision_layer = 0
		block.body.queue_free()
	wall_blocks.clear()


func _counter(block: Dictionary, aim: Vector3) -> void:
	var at: Vector3 = block.at
	var sites: Array[Vector3] = []
	for b: Dictionary in wall_blocks:
		sites.append(b.at)
	_crumble()
	if not retired:
		_prime(at,aim,sites.size())
		grip["sites"] = sites
		note("counter",aim)


func felt(school: String, at: Vector3, _r: float, energy: float, from: Vector3) -> void:
	if school == "arcane" or energy < 1.0 or wall_blocks.is_empty():
		return
	for b: Dictionary in wall_blocks:
		var local: Vector3 = b.body.to_local(at)
		if (local.abs()-b.size*0.5).max(Vector3.ZERO).length() > 0.26:
			continue
		var way := at.direction_to(from) if from.is_finite() and from.distance_to(at) > 0.01 else flat_aim()
		var aim := at+way*float(cfg.post_m)
		for f: Fighter in others():
			var pos := skin_at(f,at)
			if not friend(f) and at.direction_to(pos).dot(way) > 0.68:
				aim = pos
				break
		_counter(b,aim)
		return


func raise() -> void:
	post = spot_ahead()
	if post.is_finite():
		lasting = true
		cue("chunk_rise",post)


func rune() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		set_trap(foot,minf(float(cfg.rune_m),spec.radius_m))
		cue("rock_roll",foot)


func imbue() -> void:
	set_coat(func(h: HitEvent, part: VoxelPart) -> void:
		if retired or _closed or h.velocity.is_zero_approx():
			return
		var way := -h.velocity.normalized()
		var at := part.global_position+way*0.54
		if not sees(part.global_position,at):
			return
		var aim := at+way*float(cfg.post_m)
		for f: Fighter in others():
			if f.slot == h.caster_id and not friend(f):
				aim = skin_at(f,at)
				break
		coat = 0.0
		note("shed")
		_prime(at,aim,3))
	cue("rock_roll",ev.tip)


func _prime(at: Vector3, aim: Vector3, fragments: int) -> void:
	if _closed or retired:
		return
	_closed = true
	grip = {"at":at,"aim":aim,"t":0.0,"n":fragments,"ready":false,"sites":[]}
	note("impact",at)
	note("fixed_aim",aim)


## Wait for the rock's own destruction step before querying fresh rubble.
func _catch() -> void:
	var at: Vector3 = grip.at
	var aim: Vector3 = grip.aim
	var dir := (aim-at).slide(UP).normalized()
	if dir.is_zero_approx():
		dir = flat_aim()
	var side := dir.cross(UP)
	var n := int(grip.n)
	var items: Array[Dictionary] = []
	for i in n:
		var start: Vector3 = grip.sites[i] if i < grip.sites.size() else at
		items.append({"from":start,"weight":1.0})
	var extra := Rubble.gather(self,at,float(cfg.grip_m),int(cfg.pieces)-n)
	items.append_array(extra)
	var total := 0.0
	for i in items.size():
		var item: Dictionary = items[i]
		var origin: Vector3 = item.from
		var to := aim
		var s := 1.0 if i % 2 == 0 else -1.0
		var rise := float(cfg.lift_m)*(0.78+0.18*(i%3))
		var out := side*s*float(cfg.offset_m)*(1.0 if i < 2 else 0.55)
		if spec.form == "nova" and i < n:
			var turn := dir.rotated(UP,TAU*i/n)
			out = turn*0.94
			to = aim if i == 0 else at+turn*float(cfg.blast_m)+UP*0.79
		elif spec.form == "burst" and i < n:
			var turn := dir.rotated(UP,deg_to_rad(float(cfg.fan_deg))*0.68*(i-1))
			out = turn*0.84
			to = aim if i == 1 else at+turn*float(cfg.blast_m)+UP*0.79
		elif spec.form == "wall" and i < n:
			out = dir*0.34
			rise *= 0.61
		elif spec.form == "raise" and i < n:
			rise *= 0.53
		elif i >= n:
			out *= 0.32
		var stop := origin+out+UP*rise
		if not Rubble.clear(self,origin,stop):
			stop = origin+UP*rise*0.55
		if not Rubble.clear(self,origin,stop) or stop.distance_to(to) < 0.10:
			Rubble.finish(item,false)
			continue
		item["high"] = stop
		item["at"] = origin
		item["to"] = to
		item["i"] = held_stones.size()
		held_stones.append(item)
		total += float(item.weight)
	if held_stones.is_empty():
		_drop()
		return
	grip.ready = true
	grip["mass"] = maxf(total,float(cfg.pieces)*0.82)
	note("caught",held_stones.size())
	cue("hand_close",at)


## A warm hand opens once. No homing and no second attempt if a new
## wall appeared on the lift path. The moving body tests the final path.
func _lift(dt: float) -> void:
	grip.t += dt
	var elapsed := float(grip.t)-float(cfg.catch_s)
	if elapsed < 0.0:
		return
	if not grip.ready:
		_catch()
	if grip.is_empty():
		return
	var warm := float(cfg.warm_s)
	var u := smoothstep(0.0,warm,elapsed)
	for item: Dictionary in held_stones.duplicate():
		var at := (item.from as Vector3).lerp(item.high,u)
		if not Rubble.clear(self,item.at,at) or not Rubble.clear(self,item.from,at):
			Rubble.finish(item,false)
			held_stones.erase(item)
			continue
		item.at = at
		if elapsed < warm+int(item.i)*float(cfg.delay_s):
			continue
		held_stones.erase(item)
		var J := budget*float(cfg.volley_k)*float(item.weight)/float(grip.mass)
		var dir := at.direction_to(item.to)
		var p := throw_body("earth",J,_clatter,Art.chunk.bind(float(item.weight)),at,dir,float(cfg.chunk_mps))
		Rubble.finish(item,p != null)
		if p == null:
			continue
		p.kind = "blunt"
		p.can_sever = false
		p.set_meta(&"ricochet",true)
		spent += J
		_released += 1
		note("flung",_released)
		cue("hand_out",at)
	if held_stones.is_empty():
		grip = {}


func _clatter(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	splash(hit.at,hit.get("normal",UP),8,2.25,0.066,Art.STONE)
	cue("rock_knock",hit.at)
	if p.ward_hit:
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	if f != null and _strike_one(f,hit.part,hit.at,hit.dir):
		note("second",f)
	else:
		note("stone_stop",hit.at)


func _drop() -> void:
	for item: Dictionary in held_stones:
		Rubble.finish(item,false)
	held_stones.clear()
	grip = {}


func _exit_tree() -> void:
	_drop()
	super()


## A boot touching the slab or a shoulder breaking the parapet takes
## the initial crack. A bystander further away can still dodge the volley.
func _crack_near(f: Fighter, at: Vector3) -> void:
	var part := brushes(f,at,float(cfg.wall_near_m))
	if part == null:
		return
	var aim := skin_at(f,at)
	if not sees(at,aim):
		return
	var dir := at.direction_to(aim)
	if dir.is_zero_approx():
		dir = flat_aim()
	_strike_one(f,part,part.global_position-dir*0.18,dir)


func _watch() -> void:
	if age < float(cfg.arm_s):
		return
	if not trap.is_empty():
		var victim := sprung()
		if victim != null:
			var at: Vector3 = trap.at+UP*0.15
			var aim := skin_at(victim,at)
			if sees(at,aim):
				_crack_near(victim,at)
				_prime(at,aim,3)
				splash(at,UP,17,3.0,0.11,Art.STONE)
				trap = {}
	elif post.is_finite():
		var at := post+UP
		var f := _nearest(at,float(cfg.post_m))
		if f != null and sees(at,skin_at(f,at)):
			_crack_near(f,at)
			_prime(at,skin_at(f,at),4)
			for i in 4:
				grip.sites.append(post+UP*(0.5+i)*float(cfg.tall_m)/4.0)
			cue("stone_burst",at)
			post = Vector3.INF
	elif not wall_blocks.is_empty():
		for b: Dictionary in wall_blocks:
			var f := _nearest(b.at,float(cfg.wall_near_m))
			if f != null:
				_counter(b,skin_at(f,b.at))
				_crack_near(f,b.at)
				return


func work(dt: float) -> void:
	if retired or not is_instance_valid(source) or not source.alive:
		_drop()
		_crumble()
		post = Vector3.INF
		trap = {}
		held = -1.0
		coat = 0.0
		return
	ray = stream(dt)
	if age > spec.duration_s:
		_crumble()
		post = Vector3.INF
	_watch()
	if spec.form == "beam":
		if ray.is_empty():
			_drop()
		else:
			_drill()
	if not grip.is_empty():
		_lift(dt)


func gust(at: Vector3, r: float) -> void:
	if _rock != null and _rock.in_flight() and _rock.pos.distance_to(at) < r+_rock.radius and not told.has("deflected"):
		_rock.vel = _rock.vel.rotated(UP,1.15)*0.74
		note("deflected",_rock.pos)


func arcane(at: Vector3, r: float) -> void:
	if grip.is_empty():
		return
	var nearby := (grip.at as Vector3).distance_to(at) < r+0.21
	for item: Dictionary in held_stones:
		nearby = nearby or (item.at as Vector3).distance_to(at) < r+0.21
	if nearby:
		_drop()
		note("cancelled",at)
		cue("hand_out",at)
		splash(at,UP,13,2.5,0.067,[Art.LILAC,Art.RIM])


func hazard(at: Vector3) -> Vector3:
	if not grip.is_empty() and near_flat(grip.aim,at,0.73):
		return grip.aim
	if not trap.is_empty() and near_flat(trap.at,at,trap.r):
		return trap.at
	if post.is_finite() and near_flat(post,at,float(cfg.post_m)):
		return post
	for b: Dictionary in wall_blocks:
		if near_flat(b.at,at,float(cfg.wall_near_m)):
			return b.at
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self,out)


func glows() -> Array:
	if not held_stones.is_empty():
		return [{"at":held_stones[0].at,"c":Art.LILAC,"e":1.5,"r":2.4}]
	return []
