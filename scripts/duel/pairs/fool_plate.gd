extends "res://scripts/duel/pairs/false_lens.gd"
## Four gold glints cross the room. The one real impact lends a brittle
## face to one surviving patch, or to the real blade on an Imbue grab.
const Brass := preload("res://scripts/duel/pairs/pyrite_patch.gd")
const EDGE_KEY := &"ord_fool_edge"
var patina := Brass.new()
var receipts := {}
var edge := {}


func start() -> void:
	spare = Brass.GLASS
	ink = Brass.BRASS
	patina.bind(self)
	super()


func _contact(p: SolidPieces.Piece,hit: Dictionary,k: float) -> void:
	if p.caster==source:
		super(p,hit,k)


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,amount: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var h := super(f,p,at,d,amount,school,kind,heat)
	if h!=null:
		var first := Brass.Forge.pick(f,p,h.point,float(cfg.plate_m)*f.S,false)
		receipts[f.get_instance_id()] = {"p":p,"lp":p.to_local(h.point),"first":first}
	return h


func deliver(f: Fighter,p: VoxelPart) -> void:
	var id := f.get_instance_id()
	if not receipts.has(id) or receipts[id].p!=p or p.fighter!=f or retired:
		return
	var q: Dictionary = receipts[id]
	receipts.erase(id)
	if spec.form=="imbue" and not f is Creature and _gild_blade(f):
		return
	patina.attach(f,p,p.to_global(q.lp),false,q.first)


func _gild_blade(f: Fighter) -> bool:
	if not edge.is_empty() or not is_instance_valid(source.torso):
		return false
	var grip: Vector3 = source.torso.global_position
	var best := float(cfg.grab_m)
	var nearest: Weapon
	var ci := -1
	for w: Weapon in f.weapons.values():
		if not is_instance_valid(w) or w.holder!=f or w.is_shield or w.has_meta(EDGE_KEY):
			continue
		var pts := w.voxel_places()
		for i: int in w.vox.size():
			if w.alive[i] and w.vox[i][4]=="edge" and w.vox[i][3] in ["steel","iron","bronze"]:
				var pt := w.to_global(pts[i]*w.vs)
				var gap := grip.distance_to(pt)
				if gap<best and sees(grip,pt):
					best = gap
					nearest = w
					ci = i
	if ci<0:
		return false
	var places := nearest.voxel_places()
	var cells := {}
	for i: int in nearest.vox.size():
		if not nearest.alive[i] or nearest.vox[i][4]!="edge" or nearest.vox[i][3] not in ["steel","iron","bronze"]:
			continue
		if places[ci].distance_to(places[i])*nearest.vs<=float(cfg.plate_m)*Tuning.f("combo.payload_share"):
			cells[i] = true
	edge = {"w":nearest,"f":f,"cells":cells,"i":ci,"until":age+float(cfg.wear_s)}
	nearest.set_meta(EDGE_KEY,edge)
	note("edge",nearest)
	return true


func _release_blade() -> void:
	if not edge.is_empty() and is_instance_valid(edge.w) and edge.w.has_meta(EDGE_KEY) and is_same(edge.w.get_meta(EDGE_KEY),edge):
		edge.w.remove_meta(EDGE_KEY)
	edge = {}


func advance(dt: float) -> void:
	if coat>0.0 and reply.is_empty() and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		var f := source.grabbed_by as Fighter
		if _allowed(f) and (f is Creature or not friend(f)):
			reply = coat_grab(f,source.torso.global_position)
			coat = 0.0
			note("shed",source.torso)
	super(dt)
	patina.tick()
	if not edge.is_empty() and (age>=float(edge.until) or not is_instance_valid(edge.f) or not edge.f.alive or not is_instance_valid(edge.w) or edge.w.holder!=edge.f or not edge.w.has_meta(EDGE_KEY) or not is_same(edge.w.get_meta(EDGE_KEY),edge) or not edge.w.alive[edge.i]):
		_release_blade()


func _expose() -> void:
	super()
	for q: Dictionary in patina.claims:
		q.decoys.clear()


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	super(a,b,width,skin)
	if opened or retired:
		return
	for q: Dictionary in patina.claims:
		if skin==q.f:
			_expose()
			return
		for item: Dictionary in [q]+q.decoys:
			if is_instance_valid(item.p) and _crosses(a,b,item.p.to_global(item.lp),width+0.19):
				_expose()
				return


func unmake(at: Vector3,r: float) -> void:
	if retired:
		return
	patina.revert(at,r)
	if not edge.is_empty() and is_instance_valid(edge.w):
		var w: Weapon = edge.w
		var contact := w.to_global(w.voxel_places()[edge.i]*w.vs)
		if at.distance_to(contact)<=r and sees(at,contact):
			_release_blade()
			note("undone",at)


func active() -> bool:
	return super() or not patina.claims.is_empty() or not edge.is_empty()


func clear_objects() -> void:
	receipts.clear()
	_release_blade()
	patina.clear()
	super()


func _orb(out: Array,a: Vector3,d: Vector3,scale_: float) -> void:
	var side := d.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var t := 0.0 if quiet else age*4.33
	out.append(VoxelShape.cube(a,0.236*scale_,Brass.BRASS,0.92))
	for j in 4:
		var v := side.rotated(d,PI*0.5*j+t)
		var b := a+v*0.161*scale_
		out.append(VoxelShape.cube(b,0.116*scale_,Brass.EDGE,1.04))
		Etch.line(out,b,b-d*0.31*scale_,0.052*scale_,Brass.GLASS,1.1)
		out.append(VoxelShape.cube(a+v*0.077*scale_-d*0.47*scale_,0.049*scale_,Brass.BRASS,1.16))


func picture(out: Array,t: float) -> void:
	super(out,t)
	patina.paint(out)
	if not edge.is_empty() and is_instance_valid(edge.w):
		var w: Weapon = edge.w
		var pts := w.voxel_places()
		for i: int in edge.cells:
			if w.alive[i]:
				out.append(VoxelShape.cube(w.to_global(pts[i]*w.vs),w.vs*1.3,Brass.EDGE if i%2 else Brass.BRASS,0.94))
