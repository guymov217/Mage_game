extends "res://scripts/duel/pairs/scar_dart.gd"
## Only the scene loses colour. The HUD, wand, input and camera
## stay under the player's control. No blind or control slot consumed.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Pulse := preload("res://scripts/duel/pairs/pair_contacts.gd")
const Flash := preload("res://scripts/duel/pairs/glare_flash.gd")
const RED := &"ord_red_veil"
const GOLD := Color("ffc964")
const RIM := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform sampler2D scene : hint_screen_texture, filter_nearest, repeat_disable;
uniform float dose = 0.0;
void vertex(){POSITION=vec4(VERTEX.xy*2.0,1.0,1.0);}
void fragment(){
	vec3 raw = textureLod(scene,SCREEN_UV,0.0).rgb;
	float luma = dot(raw,vec3(0.2126,0.7152,0.0722));
	ALBEDO = vec3(luma*1.85,luma*0.62,luma*0.48);
	ALPHA = dose;
}
"""
var veils := {}
var muffled := []
var beat_due := 0.0


func eligible(f: Fighter) -> bool:
	return super(f) and Garden.opponent(self,f)


func release_look() -> Dictionary:
	return {"chunks":[INK[1],INK[2],GOLD],"light":GOLD,"sparks":[GOLD],"n":13}


func _arrow(t: float,v: float) -> Array:
	var out := super(t,v)
	for i in 12:
		var d := Vector3.UP.rotated(Vector3.BACK,i*TAU/12.0)
		out.append(VoxelShape.cube(d*(0.212 if i%3 else 0.268)+Vector3.BACK*0.08,0.073,GOLD,1.5))
	return out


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
	mat.render_priority = -80
	shape.material_override = mat
	add_child(shape)
	return shape


func _shut(_f: Fighter,_p: VoxelPart,_at: Vector3) -> void:
	# Contact, not a brow wound, carries this light.
	pass


func _shadow_at(at: Vector3) -> bool:
	for q: Dictionary in muffled:
		if age<q.end and at.distance_to(q.at)<=float(q.r) and sees(q.at,at):
			return true
	return false


func _glint(at: Vector3,dir: Vector3,f: Fighter) -> void:
	if retired or _shadow_at(at):
		return
	Pulse.light(self,at-dir.normalized()*0.06,at,f)
	splash(at,-dir.normalized(),9,1.93,0.054,[INK[2],INK[3],GOLD],1.73)
	note("glint",at)
	if not is_instance_valid(f) or not Flash.looking(self,f,at-dir.normalized()*1.04):
		return
	var id := f.get_instance_id()
	if veils.has(id):
		veils[id].end = age+Tuning.f("combo.blood_light.s")
		return
	if f.has_meta(RED):
		return
	veils[id] = {"f":f,"mask":_rim(f),"born":age,"end":age+Tuning.f("combo.blood_light.s")}
	f.set_meta(RED,self)
	note("red",id)
	cue("orb_seat",at)


func _land(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if not retired and p.caster==source and not p.has_meta(&"catcher_hold") and hit.get("first",false) and not hit.get("curtain",false) and not p.ward_hit and not hit.get("ward",false) and hit.get("fighter")==null:
		_glint(hit.at,hit.dir,null)
	super(p,hit)


func receive(f: Fighter,p: VoxelPart,at: Vector3,dir: Vector3) -> void:
	if retired or not is_instance_valid(f) or not eligible(f) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
		return
	var id := f.get_instance_id()
	var repeat := struck.has(id)
	if repeat and (spec.form!="beam" or age<beat_due or warded(f,dir,at,"blood")):
		return
	super(f,p,at,dir)
	if struck.has(id):
		beat_due = age+float(cfg.beam_s)
		_glint(at,dir,f)


func _drain(id: int) -> void:
	var q: Dictionary = veils[id]
	if is_instance_valid(q.f) and q.f.has_meta(RED) and q.f.get_meta(RED)==self:
		q.f.remove_meta(RED)
	if is_instance_valid(q.mask):
		q.mask.hide()
		q.mask.queue_free()
	veils.erase(id)
	note("clear",id)


func shade(at: Vector3,r: float) -> void:
	if retired:
		return
	muffled.append({"at":at,"r":r+float(cfg.flash_m),"end":age+0.26})
	for id: int in veils.keys():
		var nose := Garden.Sight.point(veils[id].f)
		if nose.is_finite() and _shadow_at(nose):
			_drain(id)


func felt(school: String,at: Vector3,r: float,j: float,from: Vector3) -> void:
	if school=="shadow":
		shade(at,r)
	else:
		super(school,at,r,j,from)


func work(dt: float) -> void:
	super(dt)
	muffled = muffled.filter(func(v):return float(v.end)>age)
	for id: int in veils.keys():
		var q: Dictionary = veils[id]
		if not Garden.still_opposed(source,q.f) or age>=float(q.end) or not q.f.has_meta(RED) or q.f.get_meta(RED)!=self:
			_drain(id)
			continue
		if is_instance_valid(q.mask):
			q.mask.visible = home.room.mine(q.f)
			q.mask.material_override.set_shader_parameter("dose",clampf(minf(age-float(q.born),float(q.end)-age)/float(cfg.fade_s),0,1))


func busy() -> bool:
	return super() or not veils.is_empty()


func retire() -> void:
	for id: int in veils.keys():
		_drain(id)
	muffled.clear()
	super()


func paint(out: Array) -> void:
	if spec.form=="beam" and held>=0.0 and not retired and not jet.is_empty():
		for filament: int in 8:
			var thread_a: Vector3 = jet.from.lerp(jet.to,filament/8.0)
			var thread_b: Vector3 = jet.from.lerp(jet.to,(filament+1)/8.0)
			Ink.line(out,thread_a,thread_b,0.092,GOLD if filament%3==1 else Color("fff0ac"),1.09)
		_paint_red_veil_contacts(out)
		return
	if spec.form=="wall" and not retired and not line.is_empty():
		var gate_axis := flat_aim().cross(UP)
		var elevation := clampf(age/maxf(0.01,float(cfg.arm_s)),0.13,1.0)
		for site: Dictionary in line:
			var root_point: Vector3 = site.at+UP*0.07
			var wing := gate_axis*clampf(float(site.r),0.69,1.0)
			var sway := 0.0 if calm else sin(age*4.6+root_point.dot(gate_axis)*2.0)
			var peak := root_point+UP*elevation*(1.75+0.078*sway)
			for thread in 5:
				var offset := float(thread-2)
				var pin_point := peak+wing*offset*0.193-UP*elevation*absf(offset)*0.12
				var hem := pin_point-UP*elevation*(0.61+0.37*absf(offset))+flat_aim()*0.094*sway
				Ink.line(out,peak,pin_point,0.079,GOLD,0.96)
				Ink.line(out,pin_point,hem,0.063,INK[1 if thread%2 else 2],0.52)
				out.append(VoxelShape.cube(hem,0.105,GOLD,0.85))
		_paint_red_veil_contacts(out)
		return
	super(out)
	_paint_red_veil_contacts(out)


func _paint_red_veil_contacts(out: Array) -> void:
	var t := 0.0 if calm else age
	for q: Dictionary in veils.values():
		var nose := Garden.Sight.point(q.f)
		if not nose.is_finite():
			continue
		for i in 21:
			var a := i*TAU/21.0
			var d := flat_aim().cross(UP)*cos(a)*0.38+UP*(0.28+0.15*sin(a))
			var at := nose+d+UP*0.059*sin(t*3.7)
			out.append(VoxelShape.cube(at,0.079,INK[2] if i%5 else GOLD,0.84))
		out.append(VoxelShape.cube(nose+UP*(0.28+0.059*sin(t*3.7)),0.112,GOLD,1.59))
