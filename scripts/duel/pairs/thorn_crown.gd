extends "res://scripts/duel/pairs/scar_dart.gd"
## The original ferrous wand travels on a bounded arc. The hand can
## risk an early recovery. Waiting for the emergency recall is safe.
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
const Magnet := preload("res://scripts/duel/pairs/iron_field.gd")
const Recall := preload("res://scripts/duel/pairs/iron_skid.gd")
const TAG := &"ord_thorn_crown"
const STEEL := Color("bccfda")
const RUBY := Color("c1264c")
var crowns := {}
var spent := {}
var pile := Vector3.INF
var heap := []
var piled_until := -1.0


func release_look() -> Dictionary:
	return {"chunks":[INK[0],RUBY,STEEL],"sparks":[STEEL,INK[2]],"light":INK[2],"n":13}


func _arrow(t: float,speed: float) -> Array:
	var out := super(t,speed)
	for i in 5:
		var v := Vector3.RIGHT.rotated(Vector3.BACK,i*TAU/5.0)
		Ink.line(out,v*0.12,v*0.19+Vector3.BACK*0.16,0.043,STEEL,0.64)
	return out


func _goal(f: Fighter,w: Weapon) -> Vector3:
	var origin := w.global_position
	var iron := Magnet.attractor(self,f,origin)
	if not iron.is_finite():
		note("no_iron",origin)
		return Vector3.INF
	var step := (iron-origin).slide(UP).limit_length(Tuning.f("combo.disarm_max_m"))
	for scale_: float in [1.0,0.78,0.47]:
		var foot := ground(origin+step*scale_)
		var end := foot+UP*0.098
		if foot.is_finite() and (foot-origin).slide(UP).length()>=0.19 and sees(origin,end) and sees(origin+UP*0.18,end+UP*0.18):
			return end
	return Vector3.INF


func _shut(f: Fighter,_p: VoxelPart,_at: Vector3) -> void:
	if not eligible(f) or f is Creature or Knockback.guarded(f) or f.state!="stand" or is_instance_valid(f.grabbed_by) or Tuning.i("combo.zone_control_hits")<1:
		return
	var id := f.get_instance_id()
	if checked.has(id):
		return
	checked[id] = true
	var h: Caster = home.room.hand(f.slot)
	if not is_instance_valid(h) or not is_instance_valid(h.wizard) or h.wizard.f!=f:
		return
	if not Iron.iron(self,f):
		note("wood",id)
		return
	var side := h.wizard.wand_side()
	var w := h.wizard.held_wand()
	if not is_instance_valid(w) or w.holder!=f or w.freeze or w.has_meta(TAG) or f.fixed_hand[side] or not CastBody.hand_there(h.wizard,side):
		return
	var goal := _goal(f,w)
	if not goal.is_finite() or not RuneTrap.claim_control(f,float(cfg.recover_s)):
		return
	var saved := {"layer":w.collision_layer,"mask":w.collision_mask}
	if f.release(side)!=w:
		return
	w.set_meta(TAG,self)
	w.freeze = true
	w.collision_layer = 0
	w.collision_mask = 0
	w.linear_velocity = Vector3.ZERO
	w.angular_velocity = Vector3.ZERO
	crowns[id] = {"id":id,"w":w,"side":side,"saved":saved,"f":f,"start":w.global_transform,"goal":goal,"born":age,
		"armed":age+float(cfg.fall_s)+float(cfg.warning_s),"end":age+float(cfg.fall_s)+Tuning.f("combo.blood_metal.crown_s"),
		"recall":age+float(cfg.recover_s)}
	note("disarmed",id)
	note("distance",(goal-w.global_position).slide(UP).length())
	cue("brand_clang",w.global_position)


func _free_wand(q: Dictionary) -> void:
	crowns.erase(q.id)
	if not is_instance_valid(q.w) or not q.w.has_meta(TAG) or q.w.get_meta(TAG)!=self:
		return
	q.w.remove_meta(TAG)
	if is_instance_valid(q.w.holder):
		if q.w.collision_layer==0 and q.w.collision_mask==0:
			q.w.collision_layer = q.saved.layer
			q.w.collision_mask = q.saved.mask
		q.w.freeze = false
		return
	Recall.retrieve(q)
	note("returned_wand",q.id)


func reached(f: Fighter,side: String,w: Weapon,hand: Vector3) -> void:
	if not eligible(f) or f is Creature or not crowns.has(f.get_instance_id()):
		return
	var q: Dictionary = crowns[f.get_instance_id()]
	if q.w!=w or q.side!=side or not w.has_meta(TAG) or w.get_meta(TAG)!=self or age<float(q.armed) or age>=float(q.end) or spent.has(q.id):
		return
	var p: VoxelPart = f.arm[side].fore
	var a: Vector3 = q.goal
	var gap := hand-a
	if gap.slide(UP).length()>float(cfg.thorn_m) or absf(gap.y)>float(cfg.high_m) or not sees(a,hand):
		return
	if not is_instance_valid(p) or p.severed or p.missing or p.freeze or p.fighter!=f:
		return
	var h := blow(f,p,hand,UP,budget*float(cfg.cut_k),"metal","cut")
	if h!=null:
		spent[q.id] = true
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		h.set_meta(&"depth_k",0.074)
		SpellHits.set_edge(h,flat_aim().cross(UP)*0.057)
		note("pricked",p.part_name)
		cue("root_snap",hand)


func _move(q: Dictionary) -> void:
	if not is_instance_valid(q.f) or not is_instance_valid(q.w) or is_instance_valid(q.w.holder) or not q.w.freeze or not eligible(q.f) or age>=float(q.recall):
		_free_wand(q)
		return
	var w: Weapon = q.w
	if not w.has_meta(TAG) or w.get_meta(TAG)!=self:
		_free_wand(q)
		return
	var u := clampf((age-float(q.born))/float(cfg.fall_s),0.0,1.0)
	var initial: Transform3D = q.start
	var destination: Vector3 = q.goal
	var at := initial.origin.lerp(destination,u)+UP*(4.0*u*(1.0-u)*0.17)
	if not at.is_equal_approx(w.global_position) and not sees(w.global_position,at):
		_free_wand(q)
		return
	var floor_pose := Basis(Vector3.RIGHT,PI*0.5)
	w.global_transform = Transform3D(initial.basis.orthonormalized().slerp(floor_pose,u),at)
	if u<1.0:
		return
	if spec.form=="beam" and not jet.is_empty() and jet.hit.get("fighter")==q.f and age<float(q.end):
		q.end = minf(float(q.recall),age+Tuning.f("combo.blood_metal.crown_s"))
	var f: Fighter = q.f
	var p: VoxelPart = f.arm[q.side].fore
	if age>=float(q.armed) and is_instance_valid(p) and not p.missing and not p.severed and not p.hanging:
		var hand := f.hand_world(q.side)
		if (hand-at).slide(UP).length()<float(cfg.thorn_m) and absf(hand.y-at.y)<float(cfg.high_m) and sees(at,hand):
			if f.pick_up(q.side,w,true):
				note("grabbed",q.id)
				_free_wand(q)


func nova() -> void:
	super()
	pile = ground(source.torso.global_position+flat_aim()*1.02)
	if not pile.is_finite() or not sees(source.torso.global_position,pile+UP*0.11):
		pile = Vector3.INF
		return
	for p: SolidPieces.Piece in court.solid.live():
		if p.state not in [SolidPieces.REST,SolidPieces.LOOSE] or p.energy or p.has_meta(&"catcher_hold") or p.has_meta(&"water_globe"):
			continue
		if p.school!="metal" and not p.mat.begins_with("metal"):
			continue
		if p.pos.distance_to(pile)<=float(cfg.nova_m) and sees(p.pos,pile+UP*0.15):
			heap.append(p)
	if not heap.is_empty():
		piled_until = age+Tuning.f("combo.blood_metal.crown_s")
		note("heap",heap.size())


func work(dt: float) -> void:
	super(dt)
	for q: Dictionary in crowns.values():
		_move(q)
	if age>=piled_until:
		heap.clear()
		return
	for p: SolidPieces.Piece in heap:
		if p.state not in [SolidPieces.REST,SolidPieces.LOOSE] or p.has_meta(&"catcher_hold") or p.has_meta(&"water_globe"):
			continue
		var delta := pile+UP*0.09-p.pos
		if delta.length()>0.18 and sees(p.pos,pile+UP*0.09):
			p.state = SolidPieces.LOOSE
			p.ground = false
			p.vel = p.vel.move_toward(delta.normalized()*float(cfg.heap_mps),float(cfg.heap_mps2)*dt)


func spark(at: Vector3,r: float) -> void:
	for q: Dictionary in crowns.values():
		if is_instance_valid(q.w) and q.w.global_position.distance_to(at)<=r+0.42 and sees(at,q.w.global_position):
			_free_wand(q)
			note("scrambled",at)
	if not heap.is_empty() and pile.distance_to(at)<r+0.46:
		heap.clear()
		piled_until = -1.0


func busy() -> bool:
	return super() or not crowns.is_empty() or not heap.is_empty()


func retire() -> void:
	for q: Dictionary in crowns.values():
		_free_wand(q)
	heap.clear()
	super()


func _crown(out: Array,a: Vector3,scale_: float) -> void:
	for i in 9:
		var d := flat_aim().rotated(UP,i*TAU/9.0)
		var v := d.cross(UP)
		var low := a+d*0.33
		var tip := a+d*0.21+UP*scale_*(0.57 if i%2 else 0.42)
		Ink.line(out,low-v*0.081,tip,0.071,RUBY,0.46)
		Ink.line(out,low+v*0.081,tip,0.053,INK[2],0.81)
		Ink.line(out,tip,tip+UP*0.069*scale_,0.044,STEEL,1.06)


func paint(out: Array) -> void:
	if spec.form=="beam" and held>=0.0 and not retired and not jet.is_empty():
		for filament: int in 8:
			var thread_a: Vector3 = jet.from.lerp(jet.to,filament/8.0)
			var thread_b: Vector3 = jet.from.lerp(jet.to,(filament+1)/8.0)
			Ink.line(out,thread_a,thread_b,0.092,Color("ffd6bc") if filament%3==1 else STEEL,1.09)
		_paint_thorn_crown_contacts(out)
		return
	if spec.form=="wall" and not retired and not line.is_empty():
		var gate_axis := flat_aim().cross(UP)
		var elevation := clampf(age/maxf(0.01,float(cfg.arm_s)),0.13,1.0)
		for site: Dictionary in line:
			var root_point: Vector3 = site.at+UP*0.07
			var wing := gate_axis*clampf(float(site.r),0.69,1.0)
			var sway := 0.0 if calm else sin(age*4.6+root_point.dot(gate_axis)*2.0)
			var collar := root_point+UP*elevation*0.72
			Ink.line(out,root_point,collar,0.121,RUBY,0.38)
			for tooth: int in 5:
				var stride := float(tooth-2)
				var base_point := collar+wing*stride*0.17
				var tip_point := base_point+wing*stride*0.095+UP*elevation*(0.62+0.15*sway if tooth%2==0 else 0.26)
				Ink.line(out,collar,base_point,0.107,STEEL,0.41)
				Ink.line(out,base_point,tip_point,0.084,STEEL,0.65)
				out.append(VoxelShape.cube(tip_point,0.113,RUBY,1.03))
		_paint_thorn_crown_contacts(out)
		return
	super(out)
	_paint_thorn_crown_contacts(out)


func _paint_thorn_crown_contacts(out: Array) -> void:
	for q: Dictionary in crowns.values():
		if age>=float(q.end) or not is_instance_valid(q.w):
			continue
		var a: Vector3 = q.w.global_position
		var gain := clampf((age-float(q.born)-float(cfg.fall_s))/float(cfg.warning_s),0.0,1.0)
		_crown(out,a,gain)
	if not heap.is_empty():
		_crown(out,pile,0.81)
