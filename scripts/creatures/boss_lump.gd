extends Node3D
## What a boss's blow knocks out of him lies on the floor, and he can fetch it back (docs/tech/boss_fights.md, "Getting back
## what was lost"). One lump is made of the very voxels that blow took: it is thrown on past him, glows where it lies for some
## seconds, and goes back into the hole it came from when he walks over it. Numbers: living_bosses.json rules.lump.
## One of these belongs to one wizard: nobody else can lift his pieces. BossGround steps it on the fight's own clock.
const Ground := preload("res://scripts/creatures/boss_ground.gd")
var d
var owner_f: Fighter
var list: Array[Dictionary] = []   # {at, from, age, parts: {part: {hp, cells, tints}}, art, phase: fly|lie|home|dust}
var fetched := 0
var _open := {}        # what the blow of this moment has taken so far
var _open_s := 0.0
var _hp := {}          # part -> its hp when last looked at
var _n := 0
signal thrown(lump: Dictionary)
signal got(lump: Dictionary)


static func cfg() -> Dictionary:
	return Ground.cfg("rules").lump


func begin(director, f: Fighter) -> void:
	d = director
	owner_f = f
	for part: VoxelPart in f.parts:
		_hp[part] = part.hp
	f.voxels_lost.connect(_took)


func _took(f: Fighter, i: int, indices: Array, voxels: Array) -> void:
	if i < 0 or i >= f.parts.size():
		return
	var row := _row(f.parts[i])
	row.cells.append_array(indices)
	for v in voxels:
		if row.tints.size() < int(cfg().cubes) and v is Dictionary and v.has("color"):
			row.tints.append(v.color)


func _row(part: VoxelPart) -> Dictionary:
	if _open.is_empty():
		_open_s = float(cfg().gather_s)
	if not _open.has(part):
		_open[part] = {"hp":0.0,"cells":[],"tints":[]}
	return _open[part]


func step(dt: float) -> void:
	if not is_instance_valid(owner_f):
		return
	for part in _hp.keys():
		if not is_instance_valid(part):
			_hp.erase(part)
			continue
		if part.hp < _hp[part]-0.01:
			_row(part).hp += _hp[part]-part.hp
		_hp[part] = part.hp
	if not _open.is_empty():
		_open_s -= dt
		if _open_s <= 0.0:
			_throw()
			_open = {}
	for lump: Dictionary in list.duplicate():
		_lie(lump,dt)


## Where it may lie: on open floor he can walk to in a straight line, inside the hall, out of what the boss has taken away
## (`a.memory.taken`: a Callable that says whether a place is flooded, burning or under a page).
func _free(p: Vector3, at: Vector3) -> bool:
	var row := cfg()
	if absf(at.x) > float(row.edge_m[0]) or absf(at.z) > float(row.edge_m[1]):
		return false
	for h: float in [0.35,1.0]:
		var from := Vector3(p.x,h,p.z)
		var to := Vector3(at.x,h,at.z)
		if not d.projectiles._ray(from,to+from.direction_to(to)*0.45).is_empty():
			return false
	var floor_: Dictionary = d.projectiles._ray(at+Vector3.UP*0.6,at+Vector3.DOWN*0.4)
	if floor_.is_empty() or absf(floor_.position.y) > 0.25:
		return false
	for a: Creature in d.active:
		if a.memory.has("taken") and (a.memory.taken as Callable).call(at):
			return false
	return true


func _throw() -> void:
	var row := cfg()
	var f := owner_f
	var sum := 0.0
	for part in _open:
		sum += float(_open[part].hp)
	if sum < float(row.least_hp) or not f.alive or d.finished:
		return
	while list.size() >= int(row.most):
		_drop(list[0])
	var p: Vector3 = f.torso.global_position
	var out := f.torso.linear_velocity.slide(Vector3.UP)
	if out.length() < 0.4 and not d.active.is_empty():
		out = (p-d.active[0].pos()).slide(Vector3.UP)
	out = out.normalized() if out.length() > 0.05 else Vector3.LEFT
	# On past him and to one side. Where there is no room it falls nearer, at the worst at his feet.
	_n += 1
	var turn := 1.0 if _n%2 == 0 else -1.0
	var best := Ground._flat(p)
	for far: float in [1.0,0.7,0.45]:
		for i in 12:
			var at := Ground._flat(p)+out.rotated(Vector3.UP,turn*(0.5+[0,-1,1,-2,2,-3,3,-4,4,-5,5,6][i]*TAU/12.0))*float(row.throw_m)*far
			if best == Ground._flat(p) and _free(p,at):
				best = at
	var lump := {"at":best,"from":p+Vector3.UP*0.2,"age":0.0,"parts":_open,"phase":"fly","hp":sum}
	list.append(lump)
	_draw(lump)
	thrown.emit(lump)


func _lie(lump: Dictionary, dt: float) -> void:
	var row := cfg()
	lump.age += dt
	match String(lump.phase):
		"fly":
			var u := clampf(lump.age/float(row.fly_s),0.0,1.0)
			_place(lump,(lump.from as Vector3).lerp(lump.at+Vector3.UP*0.17,u)+Vector3.UP*sin(u*PI)*0.9)
			if u >= 1.0:
				lump.phase = "lie"
				lump.age = 0.0
				_sound("world.rubble",lump.at)
		"lie":
			var left: float = float(row.lie_s)-lump.age
			if d.finished or left <= 0.0:
				lump.phase = "dust"
				lump.age = 0.0
			elif owner_f.alive and Ground._flat(owner_f.torso.global_position).distance_to(lump.at) <= float(row.reach_m):
				_give(lump)
				lump.phase = "home"
				lump.age = 0.0
			elif lump.get("art") != null:
				# It beats like a pulse, and faster when it is about to crumble.
				var beat := 0.5+0.5*sin(lump.age*(5.0 if left > 3.0 else 14.0))
				lump.art.scale = Vector3.ONE*(1.0+0.1*beat)
				lump.art.light.visible = left > 3.0 or beat > 0.4
		"home":
			var u := clampf(lump.age/0.22,0.0,1.0)
			_place(lump,(lump.at as Vector3).lerp(owner_f.torso.global_position,u))
			if u >= 1.0:
				_drop(lump)
		"dust":
			if lump.get("art") != null:
				lump.art.scale = Vector3.ONE*maxf(0.01,1.0-lump.age/0.4)
			if lump.age >= 0.4:
				_drop(lump)


## The voxels go back into the holes they came from, and with them most of what the blow took. Never more than was lost.
func _give(lump: Dictionary) -> void:
	var f := owner_f
	var share := minf(1.0,float(cfg().share))
	for part in lump.parts:
		if not is_instance_valid(part) or part.severed or not part in f.parts:
			continue
		var gone: Dictionary = lump.parts[part]
		var back := []
		for i in gone.cells:
			if i >= 0 and i < part.alive.size() and part.alive[i] == 0:
				back.append(i)
		if not back.is_empty():
			part.restore_voxels(back)
			if part == f.torso or part == f.head:
				for i in back:
					var o: int = part.organ[i]
					if f.organ_lost.has(o):
						f.organ_lost[o] = maxi(0,int(f.organ_lost[o])-1)
		part.hp = minf(100.0,part.hp+float(gone.hp)*share)
		_hp[part] = part.hp
	fetched += 1
	d.flash(f.torso.global_position,Color(cfg().glow),0.8)
	_sound("world.wood_hit",f.torso.global_position)
	got.emit(lump)


func _sound(ev: String, at: Vector3) -> void:
	if SoundDirector.current != null:
		SoundDirector.current.play(ev,at)


func _place(lump: Dictionary, at: Vector3) -> void:
	if lump.get("art") != null:
		lump.art.global_position = at
		lump.art.rotation.y = lump.age*7.0 if lump.phase == "fly" else lump.art.rotation.y


func _drop(lump: Dictionary) -> void:
	if lump.get("art") != null:
		lump.art.queue_free()
	list.erase(lump)


## Cloth on the outside, flesh inside, a splinter of bone through it: the colours of the voxels the blow really took come
## first. A warm light comes out between them, and a few motes rise, so it is found from across the hall.
func _draw(lump: Dictionary) -> void:
	if d.yard.headless:
		return
	var took := []
	for part in lump.parts:
		took.append_array(lump.parts[part].tints)
	var row := cfg()
	var rng := RandomNumberGenerator.new()
	rng.seed = _n
	var cubes := []
	for i in int(row.cubes):
		var way := Vector3(rng.randf_range(-1,1),rng.randf_range(-0.6,0.6),rng.randf_range(-1,1)).normalized()
		var skin := i%3 != 0
		var tint: Color = took[i*took.size()/int(row.cubes)] if not took.is_empty() and skin else Color(row.cloth if skin else row.flesh)
		cubes.append([way*(0.17 if skin else 0.08)*Vector3(1.25,0.8,0.95),0.085 if skin else 0.1,tint,0.0,0.15])
	for i in 5:
		cubes.append([Vector3(-0.16+0.08*i,0.05+0.03*i,0.02*i),0.055,Color(row.bone),0.0,0.15])
	for i in 6:
		cubes.append([Vector3(rng.randf_range(-0.09,0.09),(0.0 if i < 3 else 0.12+0.11*(i-2)),rng.randf_range(-0.09,0.09)),0.075 if i < 3 else 0.03,Color(row.glow),0.9,0.0])
	var art := VoxelShape.new()
	add_child(art)
	art.set_cubes(cubes)
	art.global_position = lump.from
	lump.art = art
