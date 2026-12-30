extends "res://scripts/duel/pairs/plate_arc.gd"
## The next caster must actually land on an inlet before any route may
## win against a nearer conductor. Broken links never bridge the gap.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Leaf := preload("res://scripts/duel/pairs/gold_inlay.gd")
const AMBER := Color("ff9c13")
const RIVET := &"ord_gold_rivet"
var leaves := []
var path_no := 0
var offset := 0
var receipts := {}
var current_hit: HitEvent


const InlayTrace := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _inlay_edges := []


func _inlay_strike(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	InlayTrace.inlay_contact(h,f,p,res,self,_inlay_edges)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_inlay_strike)
	super()


func eligible(f: Fighter) -> bool:
	return Garden.opponent(self,f) and super(f)


# The ordinary seek fallback uses the wearer's torso. Preserve a deliberate
# direct line into an active fitting before bending an arc away from it.
# This read never applies a hit. The normal Ward and ground trace still runs.
func preferred(a: Vector3,b: Vector3) -> Dictionary:
	var presses := []
	for fitting: Node in home._alive():
		if not fitting.retired and fitting.has_method(&"gilt_fitting"):
			presses.append(fitting)
	if presses.is_empty() or a.is_equal_approx(b):
		return {}
	var ray := PhysicsRayQueryParameters3D.create(a,b,SolidPieces.mask(),Wire._exclude(self,{}))
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var body := hit.get("collider") as VoxelPart
	if not is_instance_valid(body) or not is_instance_valid(body.fighter) or not eligible(body.fighter):
		return {}
	var part: VoxelPart = body.host_part(int(hit.get("shape",-1)))
	for fitting: Node in presses:
		if fitting.gilt_fitting(body.fighter,part,hit.position):
			return {"at":hit.position,"kind":"body","f":body.fighter}
	return {}


func conduct_order(q: Dictionary) -> void:
	path_no += 1
	offset = 0
	super(q)


func route(q: Dictionary,previous := {},target := {},exact := false) -> Dictionary:
	current_hit = null
	var hit := super(q,previous,target,exact)
	if not hit.is_empty():
		inlay(hit)
	current_hit = null
	return hit


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,J: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	current_hit = super(f,p,at,d,J,school,kind,heat)
	return current_hit


func _received(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or not receipts.has(h):
		return
	var q: Dictionary = receipts[h]
	receipts.erase(h)
	if not is_instance_valid(f) or not is_instance_valid(p) or f!=q.f or p!=q.p or res.is_empty() or res.get("clot",false) or res.get("stone",false) or res.get("cocoon",false) or (res.get("blocked",false) and not res.get("armor",false)):
		_off(q)
	else:
		# The queued hit may already have removed the last marked cell.
		# Never publish a dead inlet whose next counter would aim at infinity.
		if not _valid(q):
			_off(q)
			return
		q.confirmed = true
		if not q.cell.is_empty():
			q.cell.ad["leaf_gold"] = q.live
		note("leaf",q.p.to_global(q.lp))


func inlay(hit: Dictionary) -> void:
	if leaves.size()>=int(cfg.patch_n):
		return
	var gold := {}
	var at: Vector3 = hit.at
	var r := float(cfg.patch_m)*Tuning.f("combo.payload_share")
	if is_instance_valid(hit.f) and eligible(hit.f):
		var f: Fighter = hit.f
		var p: VoxelPart = hit.part
		if not is_instance_valid(p) or p.fighter!=f:
			return
		for old: Dictionary in leaves:
			if old.get("p")!=p or not _valid(old):
				continue
			if spec.form=="beam" and not old.cell.is_empty():
				for row: Array in f._armor_near(p,p.to_local(at),r*f.S):
					if is_same(row[0],old.cell.ad) and not old.cell.ad.get("anvil",{}).has(row[1]):
						old.live[int(row[1])] = old.cell.ad.pts[row[1]]
				old.end = age+float(cfg.track_s)
			if Leaf.covers(old,p,at,float(cfg.trace_m)*f.S):
				offset += 1
				return
		var cell := Leaf.Plate.pick(f,p,at,r*f.S)
		gold = Leaf.bind(self,f,p,at,cell,false,r*f.S)
	elif is_instance_valid(hit.prop) and hit.prop.kind in Wire.Pulse.METALS and not hit.prop.broken and not hit.prop.has_meta(RIVET):
		var b: Breakable = hit.prop
		b.set_meta(RIVET,get_instance_id())
		gold = {"prop":b,"lp":b.to_local(at),"normal":hit.normal}
	if gold.is_empty():
		return
	gold["line"] = path_no
	gold["index"] = offset
	offset += 1
	gold["end"] = age+float(cfg.track_s)
	gold["born"] = age
	gold["hot"] = age+0.19
	gold["confirmed"] = gold.has("prop")
	leaves.append(gold)
	if not gold.confirmed:
		if current_hit==null:
			_off(gold)
			return
		receipts[current_hit] = gold
		if not court.hits.landed.is_connected(_received):
			court.hits.landed.connect(_received)
	else:
		note("leaf",at)
	cue("brand_clang",at)


func _valid(q: Dictionary) -> bool:
	if retired or age>=float(q.end) or not is_instance_valid(source) or not source.alive:
		return false
	if q.has("prop"):
		return is_instance_valid(q.prop) and not q.prop.broken and q.prop.is_inside_tree() and q.prop.get_meta(RIVET,0)==get_instance_id() and q.prop.kind in Wire.Pulse.METALS
	return Leaf.valid(self,q) and Garden.still_opposed(source,q.f) and Leaf.spot(q).is_finite()


func _spot(q: Dictionary) -> Vector3:
	return q.prop.to_global(q.lp) if q.has("prop") else Leaf.spot(q)


func _touches(q: Dictionary,hit: Dictionary) -> bool:
	if not q.confirmed or not _valid(q):
		return false
	if q.has("prop"):
		return hit.get("prop")==q.prop and _spot(q).distance_to(hit.at)<=float(cfg.patch_m)*Tuning.f("combo.payload_share")
	return hit.get("f")==q.f and Leaf.covers(q,hit.get("part"),hit.at,float(cfg.trace_m)*q.f.S)


func gilt_next(c: Node,previous: Dictionary,options: Array,limit: float) -> Dictionary:
	if c==self or c.home!=home or c.retired or c.spec.subject!="lightning" or c.cast_id==cast_id:
		return {}
	for i in range(leaves.size()-1):
		var here: Dictionary = leaves[i]
		if not _touches(here,previous) or (here.has("f") and not Garden.opponent(c,here.f)):
			continue
		var next: Dictionary = leaves[i+1]
		if next.line!=here.line or int(next.index)!=int(here.index)+1 or not next.confirmed or not _valid(next):
			continue
		if next.has("f") and (not Garden.opponent(c,next.f) or c.struck.has(next.f.get_instance_id())):
			continue
		var at := _spot(next)
		if at.distance_to(previous.at)>minf(limit,Tuning.f("lightning.chain_range_m")):
			continue
		# Occlusion invalidates a preferred inlet. Leave any ordinary
		# visible candidates in contention instead of taking the chain away.
		var ray := PhysicsRayQueryParameters3D.create(previous.at,at,c.MASK,Wire._exclude(c,previous))
		var obstruction: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(ray)
		if not obstruction.is_empty() and (not next.has("prop") or SolidPieces.breakable_of(obstruction.collider)!=next.prop):
			continue
		for site: Dictionary in options:
			if not ((next.has("prop") and site.get("prop")==next.prop) or (next.has("f") and site.get("f")==next.f)):
				continue
			var chosen := site.duplicate()
			chosen.at = at
			chosen["gilt"] = self
			chosen["inlet"] = i+1
			return chosen
	return {}


func gilt_gain(c: Node,hit: Dictionary,chosen: Dictionary) -> float:
	var i := int(chosen.get("inlet",-1))
	if c==self or c.home!=home or i<1 or i>=leaves.size() or not _touches(leaves[i],hit):
		return 1.0
	leaves[i].hot = age+0.27
	leaves[i-1].hot = age+0.27
	c.note("retraced",hit.at)
	note("followed",hit.at)
	return float(cfg.link_gain)


func _off(q: Dictionary) -> void:
	leaves.erase(q)
	for h: HitEvent in receipts.keys():
		if is_same(receipts[h],q):
			receipts.erase(h)
	if q.has("prop"):
		if is_instance_valid(q.prop) and q.prop.get_meta(RIVET,0)==get_instance_id():
			q.prop.remove_meta(RIVET)
	else:
		Leaf.release(self,q)


func unmake(at: Vector3,r: float) -> void:
	for q: Dictionary in leaves.duplicate():
		if not _valid(q) or at.distance_to(_spot(q))<=r+0.08:
			_off(q)
			note("undone",at)


func tick_images(_dt: float) -> void:
	for q: Dictionary in leaves.duplicate():
		if not _valid(q) or (not q.confirmed and age-float(q.born)>0.24):
			_off(q)


func lingering() -> bool:
	return not leaves.is_empty()


func end_images() -> void:
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_received):
		court.hits.landed.disconnect(_received)
	for q: Dictionary in leaves.duplicate():
		_off(q)


func _exit_tree() -> void:
	end_images()
	super()


func paint(out: Array) -> void:
	var inlay_path: Dictionary = jet if held>=0.0 else {}
	InlayTrace.filigree(self,out,_inlay_edges,inlay_path,Color("d7b139"),Color("b9feff"),2)
	super(out)
	var last := {}
	for q: Dictionary in leaves:
		if not _valid(q) or not q.confirmed:
			continue
		var at := _spot(q)
		var heat := age<float(q.hot)
		var tint := WHITE if heat else AMBER
		if not last.is_empty() and q.line==last.line and int(q.index)==int(last.index)+1:
			var pre := _spot(last)
			if pre.distance_to(at)<=Tuning.f("lightning.chain_range_m") and sees(pre,at):
				for j in range(1,13):
					var t := j/13.0
					var p := pre.lerp(at,t)+UP*sin(t*PI)*0.135
					out.append(VoxelShape.cube(p,0.058 if heat else 0.035,GOLD if j%3==0 else tint,0.79))
		last = q
		if q.has("prop"):
			var n: Vector3 = q.normal
			var wing := n.cross(UP if absf(n.y)<0.81 else Vector3.RIGHT).normalized()
			for i in 6:
				var side := wing.rotated(n,i*TAU/6.0)
				Ink.line(out,at+n*0.019,at+n*0.021+side*0.115,0.064,tint,0.61)
		else:
			var shown := 0
			for i: int in q.live:
				if not Leaf.attached(q,i):
					continue
				var lp: Vector3 = q.live[i]
				var a: Vector3 = q.p.to_global(lp+lp.normalized()*0.026)
				out.append(VoxelShape.cube(a,0.052,GOLD if i%3 else tint,0.82))
				shown += 1
				if shown>=33:
					break
		for i in 3:
			var side := Vector3.RIGHT.rotated(UP,TAU*i/3.0)
			Ink.line(out,at+side*0.07,at+UP*(0.23 if heat else 0.14),0.042,tint,1.18)
