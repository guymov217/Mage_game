extends "res://scripts/duel/pairs/living_scale.gd"
## Moss travels with the person it grew on. It cannot hide anyone behind
## that person or blur the trace of a visible bystander.
const Plot := preload("res://scripts/duel/pairs/dark_plot.gd")
const MossShroud := preload("res://scripts/duel/pairs/veil.gd")
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const INK := [Color("14252c"),Color("39716b"),Color("c8f195"),Color("ae91c7")]
var hoods := {}


func palette() -> Array:
	return INK


func start() -> void:
	add_to_group(&"pair_conceals_trace")
	super()


func imbue() -> void:
	super()
	_seed(source,true)


func _seed(f: Fighter, friendly: bool) -> void:
	if not is_instance_valid(f.torso) or not f.alive or hoods.has(f.get_instance_id()):
		return
	var span := float(cfg.cover_s)*Tuning.f("combo.payload_share")
	if f==source:
		span = minf(span,coat)
	var id := f.get_instance_id()
	var q := {"id":id,"f":f,"born":age,"end":age+span,"ally":friendly,"grown":false}
	hoods[id] = q
	note("sown",id)
	cue("orb_seat",f.torso.global_position)


func aid(f: Fighter,_p: VoxelPart,_flat: Vector3) -> void:
	_seed(f,true)


func received(f: Fighter,_p: VoxelPart,_at: Vector3,_d: Vector3,_k: float) -> void:
	_seed(f,false)


func _sweep(q: Dictionary) -> void:
	super(q)
	if spec.form not in ["wall","raise","nova"]:
		return
	var from: Vector3 = q.at+UP*0.82
	for f: Fighter in Growth.bodies():
		if f==source or not is_instance_valid(f.torso) or assisted.has(f.get_instance_id()) or not Suture.friendly(self,f):
			continue
		var at := f.torso.global_position
		if flat_gap(f,q.at)<=float(q.r) and absf(at.y-from.y)<1.46 and sees(from,at):
			_impact(f,f.torso,at,at-from,0.0,false)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty():
		return
	if is_instance_valid(jet.hit.get("fighter")):
		_impact(jet.hit.fighter,jet.hit.part,jet.to,jet.dir,0.77,false)
	if age<beam_due:
		return
	beam_due = age+float(cfg.read_s)
	for f: Fighter in Growth.bodies():
		if f==source or not is_instance_valid(f.torso) or assisted.has(f.get_instance_id()) or not Suture.friendly(self,f):
			continue
		var at := f.torso.global_position
		if at.distance_to(Geometry3D.get_closest_point_to_segment(at,jet.from,jet.to))<float(cfg.beam_width) and sees(jet.from,at):
			_impact(f,f.torso,at,jet.dir,0.0,false)


func _hang(q: Dictionary) -> void:
	q.grown = true
	var f: Fighter = q.f
	if q.ally or home.blinded(f):
		return
	var span := control(f,float(cfg.shade_s)*Tuning.f("combo.payload_share"))
	if span<=0.0:
		return
	q.end = age+span
	home.blind(f,span)
	q.blind = f.get_meta(&"pair_blind")
	if f is Creature:
		(f as Creature).stagger = maxf((f as Creature).stagger,minf(0.13,span))
	elif home.room.mine(f) and DisplayServer.get_name()!="headless":
		var overlay := MossShroud.over(home,home.room,f,Tuning.value("light.glare"),span,quiet)
		overlay.layers = MagisterCam.caster_layer(f.slot)
		(overlay.material_override as ShaderMaterial).set_shader_parameter("rime",INK[0])
		q.mask = overlay
	note("brim",q.id)


func _drop(q: Dictionary) -> void:
	hoods.erase(q.id)
	if is_instance_valid(q.f):
		if q.f==source:
			coat = 0.0
		if q.has("blind") and q.f.get_meta(&"pair_blind",-1.0)==q.blind:
			q.f.remove_meta(&"pair_blind")
	if is_instance_valid(q.get("mask")):
		q.mask.hide()
		q.mask.queue_free()
	note("cleared",q.id)


func upkeep(_dt: float) -> void:
	for q: Dictionary in hoods.values():
		var f: Fighter = q.f
		if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or age>=float(q.end) or (f==source and coat<=0.0) or (not q.ally and not BodyStep.hostile(self,f)):
			_drop(q)
		elif Reveal.marked(f):
			_drop(q)
		elif not q.grown and age>=float(q.born)+float(cfg.weave_s):
			_hang(q)


func _dim(q: Dictionary,viewer: Vector3) -> bool:
	if not q.ally or not q.grown or not is_instance_valid(q.f) or not is_instance_valid(q.f.torso) or Reveal.marked(q.f):
		return false
	var at: Vector3 = q.f.torso.global_position
	return viewer.distance_to(at)>float(cfg.read_m) and Plot.unlit(self,at)


func hides_trace(viewer: Wizard,owner: Wizard) -> bool:
	if not is_instance_valid(viewer) or not is_instance_valid(owner) or not is_instance_valid(viewer.f) or not is_instance_valid(owner.f):
		return false
	var id := owner.f.get_instance_id()
	return hoods.has(id) and not Suture.friendly(self,viewer.f) and _dim(hoods[id],viewer.tip())


func obscures(a: Vector3,b: Vector3) -> bool:
	for q: Dictionary in hoods.values():
		if _dim(q,a) and b.distance_to(q.f.torso.global_position)<0.93:
			return true
	return false


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	for q: Dictionary in hoods.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var at: Vector3 = q.f.torso.global_position
		var point := Geometry3D.get_closest_point_to_segment(at,a,b)
		if skin==q.f or (at.distance_to(point)<=width+0.58 and sees(point,at)):
			_drop(q)


func flame(at: Vector3,r: float) -> void:
	lit_segment(at,at+UP*0.93,r,null)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school in ["light","fire"]:
		flame(at,r)


func extra() -> bool:
	return not hoods.is_empty()


func stop_all() -> void:
	for q: Dictionary in hoods.values():
		_drop(q)


func details(out: Array) -> void:
	for q: Dictionary in hoods.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var f: Fighter = q.f
		var focus := f.torso if q.ally or f is Creature or not is_instance_valid(f.head) else f.head
		var full := clampf((age-float(q.born))/float(cfg.weave_s),0.07,1.0)
		var base := focus.global_position+UP*focus.half_ext.y
		var bend := 0.0 if quiet else sin(age*3.1)*0.021
		var r := maxf(0.21,focus.half_ext.x+0.087)
		for n in 11:
			var leg_ := Vector3.RIGHT.rotated(UP,n*TAU/11.0)
			var high := base+leg_*r*(0.23+full*0.77)
			var fall := (0.29 if q.ally else 0.12)+0.086*(n%3)
			for j in 4:
				var at := high-UP*(fall*full*j/3.0)+leg_*(bend*j)
				out.append(VoxelShape.cube(at,0.115-j*0.015,INK[(j+n)%2],0.0))
			if n%2==0:
				out.append(VoxelShape.cube(high+UP*(0.091+bend),0.061,INK[2+(n/2)%2],0.0))
	for q: Dictionary in fields:
		if spec.form not in ["wall","raise"]:
			continue
		var height := 1.91 if spec.form=="raise" else 1.04
		for n in 5:
			var axis := Vector3.RIGHT.rotated(UP,TAU*n/5.0)
			var spot: Vector3 = q.at+axis*float(q.r)*0.28
			for i in 8:
				out.append(VoxelShape.cube(spot+UP*height*(i+0.32)/8+axis*0.08*sin(i),0.19,INK[i%2],0.0))
			Stencil.shoot(out,spot+UP*height,axis,UP,0.89,INK,0.0)
