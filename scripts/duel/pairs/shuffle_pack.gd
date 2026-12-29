extends "res://scripts/duel/pairs/lilac_hunt.gd"
## The three paper images exist only as positions. One other point has
## a hull and a summon slot. The hull survives a trade with its own HP.
const Pup := preload("res://scripts/duel/pairs/shuffle_pup.gd")
const Double := preload("res://scripts/duel/mirage_art.gd")
const Echo := preload("res://scripts/duel/pairs/shadow_twin.gd")
const Cups := preload("res://scripts/duel/pairs/shell_game_art.gd")
var prints := []
var masks := []
var traces := []
var trades := 0
var reveal_at := 0.0
var corner := 0
var recent := []
var trade_end := 0.0


func start() -> void:
	corner = int(cast_id%3)
	super()
	note("fronts",4)


func bolt() -> void:
	var raw := maxf(Tuning.f("combo.min_body_impact"),budget*float(cfg.entry_k))
	var shot := throw_body("illusion",minf(budget,raw),_arrive,Cups.flight,ev.tip,ev.aim_dir,float(cfg.flight_mps))
	if shot==null:
		return
	shot.hits = shot.bounces+1
	shot.can_sever = false
	for i in 3:
		var spin := i*TAU/3.0
		var axis := ev.aim_dir+(across*cos(spin)+UP*sin(spin))*0.083
		traces.append({"at":ev.tip,"d":axis.normalized(),"end":age+float(cfg.trace_s)})


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or sent or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward",false) or p.caster!=source:
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	var d: Vector3 = hit.get("dir",ev.aim_dir)
	var normal: Vector3 = hit.get("normal",-d)
	var land: Vector3 = hit.at+normal*0.26
	if is_instance_valid(f):
		var part: VoxelPart = hit.part
		if not can_bite(f) or not is_instance_valid(part) or part.fighter!=f or part.severed or part.missing or warded(f,d,hit.at,"illusion"):
			return
		var j := maxf(Tuning.f("combo.min_body_impact"),budget*float(cfg.entry_k))
		var h := blow(f,part,hit.at,d,j,"illusion")
		if h==null:
			return
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		eats(h,float(cfg.pit_m)*sqrt(clampf(spec.power,0.43,1.27)))
		pay_off(f,flat_aim(),float(cfg.entry_mps)/maxf(0.1,Tuning.f("knockback.gain_hit")),Cups.shimmer(),"illusion")
		note("pressure",f.get_instance_id())
		note("entry",part)
		land = hit.at-flat_aim()*0.58
	elif not hit.get("floor",false):
		land = hit.at-flat_aim()*0.39+normal*0.186
	var pet := introduce(land,flat_aim(),Tuning.f("combo.beasts.bite_time"))
	if pet!=null and is_instance_valid(f):
		pet.prey = f.get_instance_id()


func introduce(a: Vector3,d: Vector3,life: float,small := false) -> Pet:
	if sent or not a.is_finite() or not is_instance_valid(source) or not source.alive:
		return null
	var foot := ground(a+UP*0.2)
	if not foot.is_finite() or not sees(ev.tip,foot+UP*0.3):
		return null
	var pup := Pup.new()
	var k := Tuning.f("combo.payload_share")
	if not pup.unfold(self,foot,d,life,0,small,float(cfg.hp)*k):
		pup.free()
		return null
	if not pup.fit(0.84 if small else 0.96):
		pup.retire("blocked_floor")
		return null
	pup.track.append(pup.global_position)
	sent = true
	note("appeared",pup.get_instance_id())
	_places(pup,true)
	return pup


func _slots(pet: Pet,i: int) -> Vector3:
	var k := float(cfg.seam_m)
	var a := pet.global_position
	var d := pet.face
	if spec.form=="beam":
		return a-d*k*(i+1)
	if spec.form=="wall":
		return a+flat_aim()*k*float([1,-1,2][i])
	if spec.form=="nova":
		var pivot := feet_point()
		var offset := (a-pivot).slide(UP)
		if offset.length()<0.72:
			offset = d*k
		return pivot+offset.rotated(UP,PI*0.5*(i+1))
	if spec.form=="rune" and not trap.is_empty():
		return trap.at+flat_aim().rotated(UP,i*TAU/3.0)*k
	if spec.form=="imbue" and pet.waiting:
		return feet_point()+flat_aim().rotated(UP,i*TAU/3.0)*1.33
	if spec.form in ["raise","burst"]:
		return a+d.rotated(UP,(i+0.56)*TAU/3.0)*k
	var lateral := d.cross(UP)
	return a+(lateral*float(i-1)-d*(1.27 if i==1 else 0.64))*k


func _places(pet: Pet,initial_: bool) -> void:
	if shown or age<reveal_at:
		return
	for i in 3:
		var goal := _slots(pet,i)
		goal.y = feet_point().y if pet.waiting else pet.global_position.y
		var foot := pet.floor_at(goal,0.72)
		if not foot.is_finite() or not pet.clear_line(pet.global_position+pet.hull.position,foot+pet.hull.position):
			foot = Vector3.INF
		if initial_:
			prints.append(foot)
		else:
			prints[i] = foot


func imbue() -> void:
	super()
	if pets.is_empty() or shown:
		return
	_places(pets[0],false)
	for i in 3:
		var skin := Double.new()
		add_child(skin)
		skin.place(source,source.torso.global_position,spec.duration_s)
		masks.append(skin)
	_follow()
	if not source.has_meta(Echo.KEY) or not is_instance_valid(source.get_meta(Echo.KEY)):
		source.set_meta(Echo.KEY,self)


func _follow() -> void:
	if masks.is_empty():
		return
	if coat<=0.0 or pets.is_empty() or shown:
		_undress()
		return
	var lift := clampf(source.torso.global_position.y-source.ground_level,0.8,1.44)
	for i: int in masks.size():
		var skin: Double = masks[i]
		var at: Vector3 = prints[i]
		skin.visible = at.is_finite()
		if skin.visible:
			skin.global_position = at+UP*lift
			skin.track(coat)


func reflection(f: Fighter,origin: Vector3) -> Vector3:
	if retired or shown or f!=source or coat<=0.0 or Exposed.marked(source):
		return Vector3.INF
	for mask: Double in masks:
		if is_instance_valid(mask) and mask.visible and sees(origin,mask.global_position):
			return mask.global_position
	return Vector3.INF


func _undress() -> void:
	if is_instance_valid(source) and source.has_meta(Echo.KEY) and source.get_meta(Echo.KEY)==self:
		source.remove_meta(Echo.KEY)
	for mask: Double in masks:
		if is_instance_valid(mask):
			mask.hide()
			mask.queue_free()
	masks.clear()


func trade(pet: Pet) -> bool:
	if shown or retired or pet.dead or pet.pair!=self or pet not in pets or prints.size()!=3 or trades>=Tuning.i("combo.illusion_beasts.swaps"):
		return false
	if pet.waiting or not trap.is_empty() or Exposed.marked(source):
		return false
	var origin := pet.global_position
	for j in 3:
		var slot := (corner+j)%3
		var goal: Vector3 = prints[slot]
		if not goal.is_finite() or absf(goal.y-origin.y)>0.17 or origin.distance_to(goal)<0.51 or origin.distance_to(goal)>float(cfg.trade_m):
			continue
		var foot := pet.floor_at(goal)
		if not foot.is_finite() or foot.distance_to(goal)>0.097 or pet.test_move(pet.global_transform,goal-origin):
			continue
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = pet.hull.shape
		q.transform = Transform3D(Basis.IDENTITY,goal+pet.hull.position)
		q.collision_mask = MASK|VoxelPart.LAYER_BODY
		q.exclude = pet.ignored()
		if not get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():
			continue
		pet.global_position = goal
		pet.reset_physics_interpolation()
		prints[slot] = origin
		trades += 1
		reveal_at = age+float(cfg.flash_s)
		pet.ready_at = maxf(pet.ready_at,reveal_at)
		recent = [origin,goal]
		trade_end = reveal_at+0.18
		splash(origin+UP*0.23,UP,11,1.92,0.064,[LILAC,RIM,VIOLET],0.68)
		cue("orb_seat",goal)
		note("swap",{"id":pet.get_instance_id(),"from":origin,"to":goal,"slot":slot})
		return true
	return false


func maintain(dt: float) -> void:
	super(dt)
	# A Ward can absorb the whole shell before contact dispatch.
	for shell: SolidPieces.Piece in thrown:
		if shell.ward_hit and not told.has("ward"):
			note("ward")
	for q: Dictionary in traces.duplicate():
		if age>=float(q.end):
			traces.erase(q)
		else:
			q.at += (q.d as Vector3)*dt*float(cfg.flight_mps)
	if not pets.is_empty() and not shown:
		_places(pets[0],false)
	else:
		prints.clear()
	_follow()


func strike_pet(pet: Pet,q: Dictionary,squeeze := false) -> bool:
	if not super(pet,q,squeeze):
		return false
	if pet.strikes>=int(cfg.teeth_n) and spec.form!="raise":
		pet.until = minf(pet.until,age+0.18)
	return true


func extra() -> bool:
	return not traces.is_empty()


func unmask() -> void:
	super()
	prints.clear()
	traces.clear()
	_undress()


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	super(a,b,width,skin)
	if retired or shown:
		return
	for at: Vector3 in prints:
		if at.is_finite() and shine_near(at+UP*0.33,a,b,width):
			unmask()
			return
	for mask: Double in masks:
		if mask.visible and shine_near(mask.global_position,a,b,width+0.57):
			unmask()
			return
	for trace: Dictionary in traces:
		if shine_near(trace.at,a,b,width):
			unmask()
			return


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired or school in ["light","psychic","size"] or energy>0.0 or from.is_finite():
		return
	for pet: Pet in pets.duplicate():
		var pt := pet.global_position+pet.hull.position
		if pt.distance_to(at)<=r+0.12 and pet.clear_line(pt,at):
			pet.retire("swept")
			unmask()


func leave() -> void:
	_undress()
	prints.clear()
	traces.clear()


func paint(out: Array) -> void:
	super(out)
	var t := age if not quiet else 0.0
	for q: Dictionary in traces:
		var d: Vector3 = q.d
		fox(out,q.at,d.slide(UP).normalized(),0.68,t*12.0,0.0)
	if age<trade_end and recent.size()==2:
		Ink.line(out,recent[0]+UP*0.21,recent[1]+UP*0.21,0.06,LILAC,1.19)
	for pet: Pet in pets:
		if not is_instance_valid(pet) or pet.dead:
			continue
		var stride := 0.0 if quiet else pet.path*6.18
		var snap := clampf(1.0-(age-pet.snap)*6.4,0.0,1.0)
		var k := pet.amount*(0.64 if pet.waiting else 1.0)
		if quiet or age>=reveal_at or int(t*38.0)%2==0:
			fox(out,pet.global_position+pet.hull.position,pet.face,k,stride,snap)
		for foot: Vector3 in prints:
			if foot.is_finite():
				fox(out,foot+pet.hull.position,pet.face,k,stride,snap)
				if not trap.is_empty() or spec.form=="raise":
					_den(out,foot,pet.face,k)
		if spec.form=="beam" and held>=0.0:
			for i in 3:
				Ink.line(out,jet.from,jet.to+across*(i-1)*0.39+UP*0.24,0.044,LILAC)
