extends "res://scripts/duel/pairs/psychic_gaze.gd"
## Count before the ordinary brow impact. A controlled kneel uses
## the fighter's recovery pose and never prolongs a ragdoll.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Cuts := preload("res://scripts/duel/pairs/life_suture.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const FAINT := &"ord_swoon"
const KNEE := &"ord_swoon_kneel"
const RED := Color("981c46")
const RIM := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform float dose = 0.0;
void vertex(){POSITION=vec4(VERTEX.xy*2.0,1.0,1.0);}
void fragment(){
	vec2 p = floor(SCREEN_UV * vec2(128.0,72.0)) / vec2(128.0,72.0) - vec2(0.5);
	float width = length(p*vec2(1.38,1.0));
	ALBEDO=vec3(0.035,0.036,0.05);
	ALPHA=dose*smoothstep(0.32-0.42*dose,0.69-0.43*dose,width);
}
"""
var before := {}
var faints := {}
var quiet := false


func start() -> void:
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	super()


func core() -> Color:
	return RED


func _rim(f: Fighter) -> MeshInstance3D:
	if f is Creature or not home.room.mine(f) or DisplayServer.get_name()=="headless":
		return null
	var shape := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	shape.mesh = quad
	shape.layers = MagisterCam.caster_layer(f.slot)
	shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shape.custom_aabb = AABB(-Vector3.ONE*1000.0,Vector3.ONE*2000.0)
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = RIM
	mat.render_priority = -20
	shape.material_override = mat
	add_child(shape)
	return shape


func _meet(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster!=source or p.has_meta(&"catcher_hold") or retired or hit.get("curtain",false):
		return
	var f: Fighter = hit.get("fighter")
	if p.ward_hit or hit.get("ward",false):
		p.state = SolidPieces.GONE
		note("ward")
		return
	if is_instance_valid(f) and f!=source and Cuts.friendly(self,f):
		p.state = SolidPieces.GONE
		_through(p,f,hit.at,hit.dir)
		return
	super(p,hit)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if coat>0.0:
		super(h,p)


func _strike_eye(f: Fighter) -> bool:
	if retired or not is_instance_valid(f) or f==source or not Garden.opponent(self,f) or f.has_meta(&"ord_clear_mind"):
		return false
	var id := f.get_instance_id()
	if not struck.has(id):
		var count := 0
		for p: VoxelPart in Cuts.wounds(f):
			if p.bleed+p.artery>0.0 and not p.has_meta(&"rime_stump") and not p.has_meta(&"cocoon_dry") and not SpellHits.cauterized(p):
				count += 1
		before[id] = count
	return super(f)


func gazed(f: Fighter,_part: VoxelPart,at: Vector3,first: bool) -> void:
	var id := f.get_instance_id()
	if not first:
		if faints.has(id):
			faints[id].deep = true
		return
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	var cuts := int(before.get(id,0))
	note("seen",cuts)
	if cuts<=0 or f.has_meta(FAINT) or is_instance_valid(f.grabbed_by) or f.state!="stand" or Knockback.guarded(f) or Tuning.i("combo.zone_control_hits")<1:
		return
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return
	var span := minf(Tuning.f("combo.swoon.max_s"),cuts*Tuning.f("combo.swoon.base_s"))*clampf(float(home.room.dazes(f)),0.0,1.0)
	if span<0.055 or not RuneTrap.claim_control(f,span):
		return
	var buckle := cuts>1
	faints[id] = {"f":f,"born":age,"end":age+span,"mask":_rim(f),"deep":buckle,"n":cuts}
	f.set_meta(FAINT,self)
	if f is Creature:
		f.stagger = maxf(f.stagger,span)
	elif buckle:
		f.set_meta(KNEE,self)
	else:
		f.reel_tilt = flat_aim()*float(cfg.sway_rad)*(0.44 if quiet else 1.0)
		f.reel_tilt_s = span
		f.reel_tilt_t = span
		f.reel_tilt_rise = 0.44
	note("faint",id)
	note("span",span)
	cue("orb_seat",at)


func _awaken(id: int) -> void:
	var q: Dictionary = faints[id]
	faints.erase(id)
	if is_instance_valid(q.f):
		for key: StringName in [FAINT,KNEE]:
			if q.f.has_meta(key) and q.f.get_meta(key)==self:
				q.f.remove_meta(key)
	if is_instance_valid(q.mask):
		q.mask.hide()
		q.mask.queue_free()
	note("awake",id)


func work(dt: float) -> void:
	super(dt)
	for id: int in faints.keys():
		var q: Dictionary = faints[id]
		if age>=float(q.end) or not Garden.still_opposed(source,q.f) or q.f.has_meta(&"ord_clear_mind") or not q.f.has_meta(FAINT) or q.f.get_meta(FAINT)!=self:
			_awaken(id)
			continue
		if is_instance_valid(q.mask):
			q.mask.visible = home.room.mine(q.f)
			var k := clampf(minf(age-float(q.born),float(q.end)-age)*8.7,0.0,1.0)
			q.mask.material_override.set_shader_parameter("dose",k*float(cfg.quiet if quiet else (cfg.deep if q.deep else cfg.soft)))


func busy() -> bool:
	return super() or not faints.is_empty()


func retire() -> void:
	for id: int in faints.keys():
		_awaken(id)
	super()


func _exit_tree() -> void:
	retire()
	super()


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in faints.values():
		var eye := Sight.point(q.f)
		if not eye.is_finite():
			continue
		var k := clampf((age-float(q.born))/(float(q.end)-float(q.born)),0,1)
		var side := flat_aim().cross(UP)
		var open := 0.19*(0.16+0.84*absf(cos(k*PI)))
		var mid := eye+UP*0.34
		for j: int in [-1,1]:
			for n in 12:
				var a := PI*n/12.0
				var b := PI*(n+1)/12.0
				Ink.line(out,mid+side*cos(a)*0.34+UP*sin(a)*open*j,mid+side*cos(b)*0.34+UP*sin(b)*open*j,0.058,Lens.ROSE,1.12)
		for n: int in mini(5,int(q.n)):
			var u := fposmod(k+n*0.19,1.0)
			out.append(VoxelShape.cube(mid+side*0.091*(n-2)-UP*(0.1+u*0.42),0.113-0.044*u,RED,0.84))
