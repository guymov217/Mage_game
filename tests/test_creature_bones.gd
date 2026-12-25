extends "res://tests/duel_a_kit.gd"
## A body with bones bends as one (CreatureBones): at rest it is the model itself, bent it is struck and touched where it is seen,
## and in a fight hardly any of it stays stiff.


func _open(id: String) -> Creature:
	for i in CreatureDirector.encounters().size():
		if CreatureDirector.encounters()[i].id == id:
			var d := CreatureDirector.open(self,i,true)
			for k in 10:
				await get_tree().physics_frame
			return d.active[0]
	return null


## Its own motion at its strongest: a blow in the middle, hard on the heels of a swing.
class Stand extends Creature:
	func _ready() -> void:
		pass
	func _physics_process(_dt: float) -> void:
		pass
	func follow_bones(_most := 0) -> void:
		pass


func test_every_skeleton_rests_as_its_model_and_bends_without_a_tear() -> void:
	for file: String in DirAccess.get_files_at(CreatureBones.DIR):
		if file.get_extension() != "json":
			continue
		var id := file.get_basename()
		var v = Creature.Art.new()
		add_child(v)
		var size: Array = JSON.parse_string(FileAccess.get_file_as_string("res://art/creatures/catalog.json")).filter(func(r): return r.id == id)[0].size_m
		v.load_art(id,Vector3(size[0],size[1],size[2]))
		var b: CreatureBones = v.bones
		t.check(b != null and b.ids.size() <= 32,"%s has bones, no more than the shader holds" % id)
		b.settle()
		var off := 0.0
		for k: Vector3i in v.cells:
			off = maxf(off,b.cell(k).distance_to(v._center(k)))
		t.check(off < 0.001,"%s at rest is its own model (%.4f m off)" % [id,off])
		# Its own motion, through a wind-up and into the blow, hurt and unhurt.
		var gap := 0.0
		var worst := ""
		var who := Stand.new()
		who.extent = v._extent
		who.torso = VoxelPart.new()
		add_child(who.torso)
		who.cid = id
		who.cfg = {"windup":1.0}
		who.memory = {"mode":"breach","stage":0}
		for beat in 5:
			who.telegraph = [0.0,0.9,0.1,0.0,0.0][beat]
			who.memory.stage = 2 if beat == 4 else 0
			who.memory.dazed_until = 1.0 if beat == 4 else -1.0
			for f in 24:
				v.motion.step(who,v,1.0/60.0)
				if beat == 3 and f == 5:
					break
			var at := {}
			var layer := {}
			for k: Vector3i in v.cells:
				at[k] = b.cell(k)
				layer[k] = b.layer_of(k)
			for k: Vector3i in at:
				for n: Vector3i in [Vector3i.RIGHT,Vector3i.UP,Vector3i.BACK]:
					if at.has(k+n) and layer[k] == layer[k+n]:
						var apart := absf((at[k] as Vector3).distance_to(at[k+n])/v.voxel_m-1.0)
						if apart > gap:
							gap = apart
							worst = "beat %d, %s of %s, bone %s by %s" % [beat,k,v.part_name_at(k),b.ids[b.bone_of(k)],b.ids[b.bone_of(k+n)]]
		who.torso.queue_free()
		who.free()
		t.check(gap < 1.5,"%s bends without tearing (%.2f of a cell, %s)" % [id,gap,worst])
		v.queue_free()


func test_a_bent_body_is_struck_where_it_is_seen() -> void:
	var a: Creature = await _open("ink_whale")
	var b: CreatureBones = a.visual.bones
	a.director.set_physics_process(false)
	b.rest()
	for id: String in ["back","loin","tail","stock"]:
		b.rot[b.index(id)].x = 0.35
	b.settle()
	a.follow_bones()
	var key := Vector3i(-1,-1,-1)
	for k: Vector3i in a.visual.cells:
		if b.ids[b.bone_of(k)] == "stock":
			key = k
			break
	var seen := a.cell_world(key)
	var rest: Vector3 = a.torso.to_global(a.visual._center(key))
	t.check(seen.distance_to(rest) > 0.5,"the tail is carried far from its rest (%.2f m)" % seen.distance_to(rest))
	t.check(a.cell_world(a._nearest(seen)).distance_to(seen) < a.visual.voxel_m,"what stands there is found there")
	var near := INF
	for cs: CollisionShape3D in a.torso.boxes:
		var p: Vector3 = cs.global_transform.affine_inverse()*seen
		var h: Vector3 = (cs.shape as BoxShape3D).size*0.5
		near = minf(near,(p.abs()-h).max(Vector3.ZERO).length())
	t.check(near < 0.45,"and its collider is there (%.2f m away)" % near)
	a.director.yard.queue_free()


## Spells meet the body where it has bent to: the quick sweep against one that asks every single cell.
func test_a_sweep_finds_the_first_cell_of_the_bent_body() -> void:
	var Trace := preload("res://scripts/creatures/creature_trace.gd")
	for id: String in ["ink_whale","pot_heart","moth_mother","mirror_double"]:
		var a: Creature = await _open(id)
		if a == null:
			t.check(false,"%s opens" % id)
			continue
		var b: CreatureBones = a.visual.bones
		a.director.set_physics_process(false)
		for i in b.rot.size():
			b.rot[i] = Vector3(0.22,-0.18,0.15)*(1.0 if i%2 else -0.7)
		b.settle()
		a.follow_bones()
		var frames := a._frames()
		var spots := []
		for k: Vector3i in a.visual.cells:
			# (A spell goes between floating specks.)
			if (a.visual._parts[a.visual._ids[a.visual._slots[k]]] as Node3D).visible and not a._section(k) in Trace.AIRY:
				spots.append([k,a.cell_world(k,frames)])
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var unit: float = a.visual.voxel_m*a.visual.global_basis.get_scale().x
		var wrong := 0
		var struck := 0
		var took := 0
		for n in 24:
			var goal: Vector3 = spots[rng.randi()%spots.size()][1]
			var from := goal+Vector3(rng.randf_range(-1,1),rng.randf_range(-0.4,1),rng.randf_range(-1,1)).normalized()*9.0
			var way := (goal-from)*1.3
			var r := 0.0 if n%2 else 0.12
			var t0 := Time.get_ticks_usec()
			var hit := Trace.actor(a,from,way,r)
			took += Time.get_ticks_usec()-t0
			# The earliest any cell could be met lies between its ball inside the cube and its ball round it.
			var soon := INF
			var sure := INF
			for s: Array in spots:
				soon = minf(soon,CreatureBones._enter(from,way,s[1],r+unit*0.9,1.0))
				sure = minf(sure,CreatureBones._enter(from,way,s[1],r+unit*0.45,1.0))
			if sure > 1.0:
				continue
			struck += 1
			if hit.is_empty() or hit.fraction < soon-0.001 or hit.fraction > sure+0.001 or (hit.position as Vector3).distance_to(a.cell_world(hit.cell,frames)) > unit:
				wrong += 1
		t.check(struck >= 20 and wrong == 0,"%s: every sweep meets the first cell in its way (%d struck, %d wrong)" % [id,struck,wrong])
		print("SWEEP ",id," cells ",spots.size()," us each ",took/24)
		a.director.yard.queue_free()
		await get_tree().physics_frame


func test_the_whale_moves_all_of_its_body() -> void:
	var a: Creature = await _open("ink_whale")
	var picks: Array = []
	var keys: Array = a.visual.cells.keys()
	for n in 60:
		var k: Vector3i = keys[(n*2+1)*keys.size()/120]
		if not a.visual.part_name_at(k) in ["ink_pool","splash"]:
			picks.append(k)
	var lo: Array = picks.map(func(k): return a.visual.bones.cell(k))
	var hi := lo.duplicate()
	for f in 480:
		await get_tree().physics_frame
		if f%8 == 0:
			for i in picks.size():
				var p: Vector3 = a.visual.bones.cell(picks[i])
				lo[i] = (lo[i] as Vector3).min(p)
				hi[i] = (hi[i] as Vector3).max(p)
	var still := 0
	for i in picks.size():
		if (hi[i] as Vector3).distance_to(lo[i]) < 0.15:
			still += 1
	t.check(still <= picks.size()/20,"in four seconds nearly all of it has moved (%d of %d have not)" % [still,picks.size()])
	a.director.yard.queue_free()
