extends "res://scripts/duel/pairs/pond_cast.gd"
## Common paid coat, rune, friend and slot rules. These animals never
## pour water. Each turns only at its own stopping point.
const Runner := preload("res://scripts/duel/pairs/field_runner.gd")
const Rock := preload("res://scripts/duel/pairs/fold_cover.gd")
var spent := {}
var ice_feet := false


func start() -> void:
	ice_feet = spec.payload=="ice"
	super()


func release_look() -> Dictionary:
	var colors := Rock.COLD if ice_feet else Rock.STONE
	return {"chunks":colors,"sparks":[colors[3]],"light":colors[2],"n":11}


func can_bite(f: Fighter,single := 0) -> bool:
	return super(f,single) and not spent.has(f.get_instance_id())


func make_pet(foot: Vector3,d: Vector3,life: float,single := 0,tiny := false) -> Fold:
	var body := Runner.new()
	if body.unfold(self,foot,d,life,single,tiny,float(cfg.hp)):
		body.direction = body.face
		body.mode = "ready"
		created(body)
		return body
	body.free()
	return null


func created(_body: Runner) -> void: pass


func send(a: Vector3,d: Vector3,life: float,tiny := false) -> Runner:
	var foot := ground(a)
	if not foot.is_finite() or not sees(ev.tip,foot+UP*0.33):
		return null
	return make_pet(foot,d,life,0,tiny) as Runner


func bolt() -> void:
	send(ev.tip+flat_aim()*0.37,flat_aim(),Tuning.f("combo.beasts.bite_time"))


func raise() -> void:
	send(start_at+flat_aim()*0.71,flat_aim(),INF)


func burst() -> void:
	send(start_at+flat_aim()*0.67,flat_aim(),float(cfg.close_s))


func waterway() -> void:
	var d := (jet.dir as Vector3).slide(UP).normalized()
	var body := send(start_at+d*0.71,d,float(cfg.run_s))
	if body!=null and is_instance_valid(jet.hit.get("fighter")) and can_bite(jet.hit.fighter):
		body.prey = jet.hit.fighter.get_instance_id()


func rune() -> void:
	var a := spot_ahead()
	if not a.is_finite() or not sees(ev.tip,a+UP*0.271):
		return
	var body := make_pet(a-flat_aim()*0.72,flat_aim(),spec.duration_s+float(cfg.pet_s)) as Runner
	if body!=null:
		body.emerge(false)
		set_trap(a,float(cfg.rune_m))
		cue("rune_carve",a)


func _watch() -> void:
	super()
	if told.has("sprung") and not pets.is_empty():
		pets[0].emerge(true)


func impact(body: Runner,q: Dictionary,force: float,kick: float) -> bool:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if not can_bite(f,body.prey) or p.missing or p.severed or p.fighter!=f:
		return false
	var d := body.face
	if warded(f,d,q.at,"beasts"):
		body.retire("repelled")
		return false
	var h := blow(f,p,q.at,d,force*(0.73 if p==f.head else 1.0),"beasts","stab" if ice_feet else "blunt")
	if h==null:
		return false
	h.set_meta(&"school_trial",true)
	if not ice_feet:
		var impulse := h.momentum()
		h.mass_kg = float(cfg.mass_kg)*Tuning.f("combo.payload_share")*(0.67 if body.small else 1.0)
		h.velocity = d*(impulse/h.mass_kg)
	if ice_feet or body.small or p==f.head or spec.size_class==RecognitionResult.Size.SMALL:
		h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*sqrt(clampf(spec.power,0.45,1.42))*(0.79 if body.small else 1.0))
	var colors := Rock.COLD if ice_feet else Rock.STONE
	var look := {"kind":"plaster","colors":colors,"emit":0.44,"fill":0.127,"climb_s":0.12,"burn_s":0.18,"linger_s":0.39}
	pay_off(f,d,kick/maxf(0.1,Tuning.f("knockback.gain_hit")),look,"beasts")
	spent[f.get_instance_id()] = true
	body.strikes += 1
	splash(h.point,UP,15,3.22,0.097,colors,0.39)
	note("pressure",f.get_instance_id())
	note("bite",p)
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	return true


func repel(body: Runner) -> void:
	body.retire("scared")


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired or school!="psychic":
		return
	for body: Runner in pets.duplicate():
		var a := body.global_position+UP*0.27
		if at.distance_to(a)<r and body.clear_line(a,at):
			repel(body)
