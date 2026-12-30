extends "res://scripts/duel/pairs/shin_roots.gd"
## Keep the metal shell. The living patch leases only the impact cells.
## A stripped fitting or one carried away by fire cannot be re-created.
const Forge := preload("res://scripts/duel/pairs/forge_contact.gd")
const Cover := preload("res://scripts/duel/pairs/fold_cover.gd")
const LACE := &"ord_timber_lace"
const HONEY := Color("ffb45e")
var boots := []
var stand: Cover


const BlossomArt := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _bloom_contacts := []


func _bloom_landed(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	BlossomArt.bloom_contact(h,f,p,res,self,_bloom_contacts)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_bloom_landed)
	stand = Cover.new(self)
	super()


func record(q: Dictionary) -> void:
	q["cell"] = Forge.pick(q.f,q.p,q.p.to_global(q.lp),float(cfg.plate_m)*q.f.S)


func bind_root(q: Dictionary) -> void:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	var cell: Dictionary = q.cell
	if not Forge.attached(cell) or p.has_meta(LACE):
		return
	var r := Tuning.f("combo.bark_boots.patch_m")*f.S
	if not cell.ad.on[cell.ci]:
		var other := Forge.pick(f,p,p.to_global(cell.lp),r)
		if other.is_empty() or not is_same(other.ad,cell.ad):
			return
		cell = other
	if not Forge.take(self,cell):
		return
	var cells := {}
	for item: Array in f._armor_near(p,cell.lp,r):
		if is_same(item[0],cell.ad) and not cell.ad.get("anvil",{}).has(item[1]) and cell.ad.on[item[1]]:
			cells[int(item[1])] = cell.ad.pts[item[1]]
			if cells.size()>=int(cfg.cell_n):
				break
	if cells.is_empty():
		Forge.release(self,cell)
		return
	cell.ad["timber_cells"] = cells
	p.set_meta(LACE,self)
	f._armor_dirty = true
	f.armor_changed()
	boots.append({"cell":cell,"cells":cells,"end":age+float(cfg.wood_s),"burn":INF})
	note("wooden",p)
	cue("root_snap",p.global_position)


func _fixed(q: Dictionary) -> bool:
	var c: Dictionary = q.cell
	return Forge.live(self,c) and valid(c.f) and c.p.get_meta(LACE,null)==self and is_same(c.ad.get("timber_cells",{}),q.cells)


func _loosen(q: Dictionary,all_cells: bool) -> void:
	var c: Dictionary = q.cell
	var pegs: Array = q.get("pegs",[])
	for peg: Dictionary in pegs.duplicate():
		var piece: SolidPieces.Piece = peg.piece
		if not is_instance_valid(piece) or piece.state!=SolidPieces.LODGED or piece.part!=c.p or piece.id!=peg.id:
			pegs.erase(peg)
		elif all_cells or not c.ad.on[peg.ci]:
			# Ordinary flesh lodges were never registered here. A blade
			# supported only by the wooden patch falls out as spent matter.
			if is_instance_valid(court) and is_instance_valid(court.solid) and court.solid.is_inside_tree():
				court.solid._fall_out(piece,true)
			pegs.erase(peg)


func _strip(q: Dictionary) -> void:
	_loosen(q,true)
	boots.erase(q)
	var c: Dictionary = q.cell
	if is_same(c.ad.get("timber_cells",{}),q.cells):
		c.ad.erase("timber_cells")
	if is_instance_valid(c.p) and c.p.has_meta(LACE) and c.p.get_meta(LACE)==self:
		c.p.remove_meta(LACE)
	Forge.release(self,c)
	if is_instance_valid(c.f):
		c.f._armor_dirty = true
		c.f.armor_changed()


func caught(p: VoxelPart,at: Vector3,piece: SolidPieces.Piece=null) -> bool:
	if retired or not is_instance_valid(p) or not valid(p.fighter) or p.stone or p.freeze:
		return false
	for q: Dictionary in boots:
		var c: Dictionary = q.cell
		if c.p!=p or not _fixed(q):
			continue
		var near: Array = c.f._armor_near(p,p.to_local(at),float(cfg.catch_m)*c.f.S)
		if not near.is_empty() and is_same(near[0][0],c.ad) and q.cells.has(near[0][1]):
			if piece!=null:
				if not q.has("pegs"):
					q["pegs"] = []
				q.pegs.append({"id":piece.id,"piece":piece,"ci":near[0][1]})
			note("caught",at)
			return true
	return false


func _lift(q: Dictionary) -> void:
	super(q)
	var road: PackedVector3Array = q.road
	if spec.form=="beam":
		for i in range(road.size()-1,0,-5):
			_board(road[i],q.d,0.018)
	else:
		_board(road[-1],q.d,0.018)
		if spec.form=="burst":
			for k: float in [-1.0,1.0]:
				_board(road[-1]+UP.cross(q.d)*float(k)*0.63,q.d,0.018)
		elif spec.form=="raise":
			_board(road[-1]+q.d*0.64,q.d,1.52)


func wall() -> void:
	super()
	if posts.size()>=2:
		_board(posts.front(),flat_aim(),0.98)
		_board(posts.back(),flat_aim(),0.98)


func glacier_cover() -> bool:
	return stand!=null and stand.active()


func _board(site: Vector3,d: Vector3,height: float) -> void:
	if stand._taken() or stand.serial>=int(cfg.plank_n):
		return
	var ray := PhysicsRayQueryParameters3D.create(site+UP*0.15,site-UP*0.21,MASK)
	var loc := get_world_3d().direct_space_state.intersect_ray(ray)
	if loc.is_empty() or loc.normal.y<0.9 or (loc.collider is Breakable and loc.collider.kind=="wood"):
		return
	var at: Vector3 = loc.position
	if not sees(at+UP*0.09,site+UP*0.12):
		return
	var shape := BoxShape3D.new()
	var yaw := atan2(d.x,d.z)
	shape.size = Vector3(0.55,height,0.78 if height<0.1 else 0.24)
	var center := UP*(height*0.5+0.007)
	var test := PhysicsShapeQueryParameters3D.new()
	test.shape = shape
	test.transform = Transform3D(Basis(UP,yaw),at+center)
	test.collision_mask = MASK
	if height>0.1:
		test.collision_mask |= VoxelPart.LAYER_BODY|VoxelPart.LAYER_CORPSE
	if not get_world_3d().direct_space_state.intersect_shape(test,1).is_empty():
		return
	if stand.slot==null:
		stand.slot = SpellFx.new()
		stand.slot.name = "TimberBoards"
		add_child(stand.slot)
		var list := court.get_node_or_null("DuelSpells") as DuelSpells
		if list!=null:
			list._track_wall(ev.slot,stand.slot)
	if stand._taken():
		return
	var b := Breakable.make(self,"","wood",at,yaw,shape,center,[],{},false,float(cfg.block_hp))
	b.has_chunk_model = false
	stand.serial += 1
	b.pid = 276000000+posmod(cast_id,1000000)*16+stand.serial
	b.local_box = AABB(center-shape.size*0.5,shape.size)
	stand.blocks.append({"b":b,"pid":b.pid,"at":at,"size":shape.size,"d":d,"until":age+float(cfg.wood_s),"burn":INF})
	note("boards",at)


func _brush(q: Dictionary,at: Vector3,r: float) -> bool:
	if not _fixed(q):
		return false
	var where: Vector3 = q.cell.p.to_global(q.cell.lp)
	return where.distance_to(at)<r+0.15 and sees(at,where)


func unmake(at: Vector3,r: float) -> void:
	for q: Dictionary in boots.duplicate():
		if _brush(q,at,r):
			_strip(q)
			note("restored",at)
	for b: Dictionary in stand.blocks.duplicate():
		var panel: Breakable = b.b
		if not is_instance_valid(panel) or panel.broken:
			continue
		var local := panel.to_local(at).clamp(panel.local_box.position,panel.local_box.end)
		var closest := panel.to_global(local)
		if closest.distance_to(at)>r+0.015:
			continue
		var ray := PhysicsRayQueryParameters3D.create(at,closest,MASK,[panel.get_rid()])
		if at.is_equal_approx(closest) or get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			stand.dismiss(b)


func flame(at: Vector3,r: float) -> void:
	super(at,r)
	for q: Dictionary in boots:
		if _brush(q,at,r):
			q.burn = minf(q.burn,age+float(cfg.scorch_s))
			note("kindled",q.cell.p)
	for q: Dictionary in stand.blocks:
		if not is_instance_valid(q.b) or q.b.broken:
			continue
		var p: Vector3 = q.b.to_global(q.b.local_box.get_center())
		if p.distance_to(at)>r+0.39:
			continue
		var ray := PhysicsRayQueryParameters3D.create(at,p,MASK,[q.b.get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			q.burn = minf(q.burn,age+float(cfg.scorch_s))


func advance(dt: float) -> void:
	super(dt)
	stand.step()
	for q: Dictionary in stand.blocks.duplicate():
		if age>=float(q.burn):
			stand.dismiss(q)
			if spec.form=="beam":
				flame(q.at+UP*0.075,0.55)
	for q: Dictionary in boots.duplicate():
		if not _fixed(q) or age>=q.end:
			_strip(q)
		elif age>=q.burn:
			var c: Dictionary = q.cell
			_strip(q)
			for ci: int in q.cells:
				if c.ad.on[ci]:
					c.f._knock_plate(c.p,c.ad,ci,UP,0.0,false)
			note("charred",c.p)
		else:
			_loosen(q,false)


func moving() -> bool:
	return super() or not boots.is_empty() or (stand!=null and stand.active())


func release_all() -> void:
	for q: Dictionary in boots.duplicate():
		_strip(q)
	if stand!=null:
		stand.close()
	super()


func paint(out: Array) -> void:
	BlossomArt.bloom(self,out,_bloom_contacts,2,Color("ce863c"),Color("fff6a9"))
	super(out)
	if retired or stand==null:
		return
	for q: Dictionary in boots:
		if not _fixed(q):
			continue
		var c: Dictionary = q.cell
		for ci: int in q.cells:
			if c.ad.on[ci]:
				var a: Vector3 = c.p.to_global(q.cells[ci])
				out.append(VoxelShape.cube(a,0.054,HONEY if q.burn<INF else Leaf.BARK[ci%4],0.65 if q.burn<INF else 0.0))
		Ink.line(out,c.p.to_global(c.lp),c.p.global_position+UP*0.16,0.038,Leaf.LEAVES[1])
	for q: Dictionary in stand.blocks:
		var d: Vector3 = q.d
		var r := d.cross(UP)
		for k in 4:
			var p: Vector3 = q.at+r*(k-1.5)*0.138
			var col: Color = HONEY if q.burn<INF else Leaf.BARK[(q.pid+k)%4]
			if q.size.y<0.1:
				Ink.line(out,p+UP*0.017-d*0.38,p+UP*0.017+d*0.38,0.131,col)
			else:
				Ink.line(out,p,p+UP*q.size.y,0.15,col)
				Ink.line(out,p+UP*q.size.y,p+UP*(q.size.y+0.1)+d*(0.1 if k%2 else -0.1),0.066,Leaf.LEAVES[k])


# The breakable side panels remain the real cover. The unblocked
# roots show amber grain and short forked shoots, never a solid fence.
func _paint_posts(out: Array) -> void:
	if spec.form!="wall":
		super(out)
		return
	var side := flat_aim().cross(UP)
	var front := flat_aim()
	for foot: Vector3 in posts:
		for j: int in 3:
			var k := float(j-1)
			var start_at := foot+UP*(0.36+0.23*j)+front*(0.09+0.07*j)
			var tip := start_at+side*k*0.34+UP*0.36
			Ink.line(out,start_at,tip,0.104,Leaf.BARK[1+j])
			Ink.line(out,tip,tip+side*0.13+UP*0.09,0.087,HONEY,0.92)
			out.append(VoxelShape.cube(tip,0.143,Leaf.LEAVES[j+1],0.48))
