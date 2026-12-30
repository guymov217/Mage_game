extends "res://scripts/duel/pairs/force_order.gd"
## A single amber pupil fades behind the reticle. The outer field,
## the HUD, the stroke and everyone else’s view remain clear.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const WHITE := Color("fffbff")
var reply := {}
const Flash := preload("res://scripts/duel/pairs/glare_flash.gd")
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const Veil := preload("res://scripts/duel/pairs/veil.gd")
const TAG := &"ord_afterspot"
const GOLD := Color("ffd16c")
const MASK_CODE := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform float level = 0.0;
uniform float radius = 0.12;
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	vec2 p = (SCREEN_UV - 0.5) * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
	float d = length(p) / radius;
	ALBEDO = mix(vec3(1.0, 0.98, 0.91), vec3(1.0, 0.69, 0.34), smoothstep(0.4, 0.97, d));
	ALPHA = level * (1.0 - smoothstep(0.57, 1.0, d));
}
"""
var spots := {}
var waiting := {}
var dimmed := false


func _allowed(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or not super(f):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		return summoner_slot<0 or (summoner_slot!=source.slot and not SpellHits.teammate(summoner_slot,source))
	return not friend(f)


func _contact(p: SolidPieces.Piece,hit: Dictionary,k: float) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit,k)


func answer(h: HitEvent,p: VoxelPart) -> void:
	if reply.is_empty() and coat>0.0:
		reply = coat_hit(h,p.global_position)
		coat = 0.0


func _return_hit() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by):
		var other: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		if other is Fighter:
			reply = coat_grab(other,source.torso.global_position)
			coat = 0.0
	if reply.is_empty():
		return
	var hit := reply
	reply = {}
	for f: Fighter in others():
		if not _allowed(f) or not coat_from(f,hit):
			continue
		var p := brushes(f,hit.at,float(cfg.coat_m))
		if _live(p) and sees(hit.at,p.global_position):
			_touch(f,p,p.global_position,p.global_position-hit.at,0.85)
		break


func release_look() -> Dictionary:
	return {"chunks":[WHITE,GOLD],"light":WHITE,"sparks":[GOLD,Art.LILAC],"n":12}


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> bool:
	if not _allowed(f) or _touched.has(f.get_instance_id()):
		return false
	var id := f.get_instance_id()
	var looking := Sight.sees(self,f,at,true) if spec.form=="rune" else Flash.looking(self,f,at)
	waiting[id] = {"at":at,"look":looking,"end":age+0.23}
	if not super(f,p,at,d,k):
		waiting.erase(id)
		return false
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	return true


func _reveal(at: Vector3,f: Fighter) -> void:
	for c: Node in home._alive():
		if c==self or c.retired or c.spec==null or not c.has_method(&"lit_segment"):
			continue
		if c.spec.subject in ["illusion","shadow"] or c.spec.payload in ["illusion","shadow"]:
			c.lit_segment(at-UP*0.04,at+UP*0.04,float(cfg.flash_m),f)
	note("revealed",at)


func _mask(f: Fighter,span: float) -> MeshInstance3D:
	if f is Creature or not home.room.mine(f) or DisplayServer.get_name()=="headless":
		return null
	var calm := is_instance_valid(court.hud) and court.hud.reduce_motion
	var mesh := Veil.over(home,home.room,f,Tuning.value("light.glare"),span,calm)
	mesh.layers = MagisterCam.caster_layer(f.slot)
	var mat := mesh.material_override as ShaderMaterial
	mat.shader = Shader.new()
	mat.shader.code = MASK_CODE
	var height := deg_to_rad(Tuning.f("combo.arcane_light.spot_deg"))
	var cam := get_viewport().get_camera_3d()
	var fov := deg_to_rad(cam.fov if is_instance_valid(cam) else 72.0)
	mat.set_shader_parameter("radius",clampf(0.5*tan(height)/tan(fov*0.5),0.052,0.18))
	return mesh


func deliver(f: Fighter,_p: VoxelPart) -> void:
	var id := f.get_instance_id()
	var q: Dictionary = waiting.get(id,{})
	waiting.erase(id)
	if q.is_empty() or not _allowed(f) or dimmed:
		return
	_reveal(q.at,f)
	if not q.look:
		note("averted",id)
		return
	if f.has_meta(TAG) or Knockback.guarded(f) or f.state in ["down","rising"] or Tuning.i("combo.zone_control_hits")<1:
		return
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return
	var span := float(cfg.flash_s)*clampf(home.room.dazes(f),0.0,1.0)
	if span<0.12 or not RuneTrap.claim_control(f,span):
		return
	f.set_meta(TAG,self)
	spots[id] = {"id":id,"f":f,"end":age+span,"mesh":_mask(f,span)}
	if f is Creature:
		f.stagger = maxf(f.stagger,minf(0.17,span))
	note("afterspot",id)
	cue("prism_ray",q.at)


func conceals(f: Fighter,at: Vector3) -> bool:
	if retired or not is_instance_valid(f) or not spots.has(f.get_instance_id()) or not _allowed(f):
		return false
	var h: Caster = home.room.hand(f.slot)
	if not is_instance_valid(h) or not is_instance_valid(h.wizard) or h.wizard.f!=f:
		return false
	var d := (at-f.torso.global_position).slide(UP)
	var front := Vector3(sin(h.wizard.face_yaw),0.0,cos(h.wizard.face_yaw))
	return d.length()>0.05 and front.angle_to(d)<=deg_to_rad(Tuning.f("combo.arcane_light.spot_deg"))


func _clear(q: Dictionary) -> void:
	if is_instance_valid(q.f) and q.f.has_meta(TAG) and q.f.get_meta(TAG)==self:
		q.f.remove_meta(TAG)
	if is_instance_valid(q.mesh):
		q.mesh.visible = false
		q.mesh.queue_free()
	spots.erase(q.id)


func advance(_dt: float) -> void:
	_return_hit()
	for id: int in waiting.keys():
		if age>=float(waiting[id].end):
			waiting.erase(id)
	for q: Dictionary in spots.values():
		if age>=float(q.end) or not is_instance_valid(q.f) or not _allowed(q.f):
			_clear(q)


func shade(at: Vector3,r: float) -> void:
	cancel_at(at,r,"shadow")
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at)<=r+p.radius and sees(at,p.pos):
			dimmed = true
			note("dimmed",at)


func cancel_at(at: Vector3,r: float,school: String) -> void:
	for q: Dictionary in spots.values():
		var eye := Sight.point(q.f)
		if eye.is_finite() and eye.distance_to(at)<r+0.32 and sees(at,eye):
			_clear(q)
			note("clear",school)
	for id: int in waiting.keys():
		if at.distance_to(waiting[id].at)<r+0.24 and sees(at,waiting[id].at):
			waiting.erase(id)
	if school=="space" and coat>0.0 and is_instance_valid(brushes(source,at,r)):
		coat = 0.0


func active() -> bool:
	return not spots.is_empty() or not waiting.is_empty() or not reply.is_empty()


func clear_objects() -> void:
	for q: Dictionary in spots.values():
		_clear(q)
	waiting.clear()
	reply.clear()


func picture(out: Array,t: float) -> void:
	if spec.form=="wall":
		# Amber pupils open with the live sites and recede when they fire.
		var lid_axis := flat_aim().cross(UP)
		for post: Dictionary in sites:
			var iris_at: Vector3 = post.at+UP*1.79
			var lid_h := 0.32+0.076*cos(4.7*t)
			for sign_: int in [-1,1]:
				var prev_at := iris_at-lid_axis*0.57
				for span: int in range(1,9):
					var u := span/8.0
					var arc_at := iris_at+lid_axis*(1.14*u-0.57)+UP*lid_h*sin(PI*u)*sign_
					Ink.line(out,prev_at,arc_at,0.098,GOLD,1.04)
					prev_at = arc_at
			out.append(VoxelShape.cube(iris_at,0.244,WHITE,1.25))
	for q: Dictionary in spots.values():
		var eye := Sight.point(q.f)
		if not eye.is_finite():
			continue
		var n := flat_aim().cross(UP)
		for i in 8:
			var side := n.rotated(flat_aim(),i*TAU/8.0+t*0.86)
			Ink.line(out,eye+side*0.25,eye+side*(0.44 if i%2 else 0.57),0.049,WHITE if i%2 else GOLD,1.16)
