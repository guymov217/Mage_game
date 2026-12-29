extends "res://scripts/duel/pairs/loom_wisp.gd"
## Wisp pressure and the later physical bite share one damage budget.
## Light exposes the running hound. Psychic frees the ankle outright.
const NightRunner := preload("res://scripts/duel/pairs/night_runner.gd")
const Paws := preload("res://scripts/duel/pairs/night_paws.gd")
var pets := []
var born := 0
var bitten := {}


func _make(at: Vector3,d: Vector3,prey := 0,heel := false) -> void:
	if born >= (2 if spec.form=="burst" else 1):
		return
	var foot := ground(at+UP*0.14)
	if not foot.is_finite():
		return
	var life := maxf(float(cfg.pet_s),coat+1.09) if heel else float(cfg.pet_s)
	var body := NightRunner.make(self,foot,d,false,prey,heel,spec.form=="burst",life)
	if is_instance_valid(body):
		born+=1
		cue("mud_out",foot)


func _call(at: Vector3,d: Vector3,f: Fighter) -> void:
	var dir := d.slide(UP).normalized()
	if dir.is_zero_approx():
		dir = flat_aim()
	if spec.form=="imbue":
		for pet: NightRunner in pets:
			pet.waiting = false
			pet.prey = f.get_instance_id()
			pet.ready_at = age+0.078
		return
	_make(at-dir*0.83,dir,f.get_instance_id())


func _rider(f: Fighter,_p: VoxelPart,h: HitEvent,at: Vector3,_k: float) -> void:
	_call(at,h.velocity,f)


func plume(q: Dictionary) -> void:
	match q.kind:
		"burst":
			for s: float in [-1.0,1.0]:
				_make(q.foot+flat_aim().cross(UP)*s*0.59+flat_aim()*0.48,flat_aim())
		"coat":
			_make(feet_point()-flat_aim()*0.62,flat_aim(),0,true)
		"floor":
			_make(q.foot,flat_aim())
		"raise":
			q["spawn"] = true


func _upkeep(q: Dictionary) -> void:
	if q.get("spawn",false) and age>=float(q.armed):
		q.spawn = false
		_make(q.foot,flat_aim())


func quarry(_body: Node,f: Fighter) -> bool:
	if not home.can_hit(f) or f==source or blocked.has(f.get_instance_id()) or bitten.has(f.get_instance_id()) or DuelDodge.passing(f):
		return false
	if f is Creature:
		return int(f.memory.get("summoner",-1))!=source.slot
	return not friend(f)


func concealed(at: Vector3) -> bool:
	var end := at+UP*0.18
	return home.obscures(at,end) or (is_instance_valid(court.matter) and court.matter.obscures(at,end))


func bite(body: Node,f: Fighter,p: VoxelPart,at: Vector3) -> void:
	if retired or not quarry(body,f) or not is_instance_valid(p) or p.severed or p.missing:
		return
	var d: Vector3 = body.face
	if warded(f,d,at,"beasts"):
		body.retire("repelled")
		return
	var id := f.get_instance_id()
	var first := not struck.has(id)
	var amount := minf(budget*float(cfg.bite_k),float(cfg.beast_kg)*float(cfg.step_mps)*0.16)
	var h := blow(f,p,at,d,amount*(0.74 if body.small else 1.0),"beasts","cut")
	if h==null:
		body.retire("spent")
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*0.71)
	bitten[id] = true
	body.bites += 1
	body.snap = age
	cue("bone_click",at)
	note("bite",id)
	if first:
		pay_off(f,d,float(cfg.shove_mps)/maxf(0.1,Tuning.f("knockback.gain_hit")),Night.powder("beasts"),"beasts")
		note("pressure",id)
	var span := float(cfg.cling_s)*clampf(home.room.dazes(f),0.0,1.0)
	if f is Creature and f.boss or span<0.09 or Tuning.i("combo.zone_control_hits")<1:
		return
	var grip := hold(f,at,span,{"colors":Night.INK,"limbs":[p],"slow":0.56,"turns":1.32,"width_m":0.037})
	if is_instance_valid(grip):
		body.anchor(p,at,grip)
		note("clamped",id)


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive or not home.live():
		retire()
		return
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard:
		snag_grab(source.grabbed_by.f,source.torso.global_position)
	super(dt)
	for body: NightRunner in pets.duplicate():
		if not is_instance_valid(body):
			pets.erase(body)
		elif body.waiting and coat<=0.0:
			body.retire("unworn")
		else:
			body.advance(dt)


func busy() -> bool:
	return super() or not pets.is_empty()


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	Paws.contact(self,school,at,at,r)


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	super(a,b,width,skin)
	Paws.contact(self,"light",a,b,width)


func retire() -> void:
	if retired:
		return
	super()
	for body: NightRunner in pets.duplicate():
		if is_instance_valid(body):
			body.retire()


func _exit_tree() -> void:
	retire()
	super()


func paint(out: Array) -> void:
	super(out)
	Paws.draw(self,out,_quiet)
	var side := flat_aim().cross(UP)
	for q: Dictionary in mounts:
		if q.kind not in ["wall","raise","nova","burst"]:
			continue
		var h := 2.49 if q.kind=="raise" else (1.41 if q.kind=="wall" else 0.41)
		var foot: Vector3 = q.foot
		for i in 14:
			var u := i/13.0
			for s: float in [-1.0,1.0]:
				var a := foot+side*s*(0.29-0.16*sin(PI*u))+UP*h*u
				out.append(VoxelShape.cube(a,0.188-0.084*u,Night.INK[i%3],0.073))
		Paws.eyes(out,foot+UP*h*0.57,-flat_aim(),0.94,false)
