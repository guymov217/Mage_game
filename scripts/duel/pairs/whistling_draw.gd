extends "res://scripts/duel/pairs/edge_lottery.gd"
## Heavy matter has a low whistle. An ordered Burst stays the native
## fan, with the pitch of each lane offset by its place in that fan.
var tones := []
var again_at := 0.0
var dulled := false


static func pitch_for(momentum: float) -> float:
	var limits: Dictionary = Tuning.value("combo.chaos.blades_pitch")
	var u := clampf(inverse_lerp(float(limits.low_J),float(limits.high_J),momentum),0.0,1.0)
	return lerpf(float(limits.high),float(limits.low),u)


func _tone(at: Vector3,pitch: float,quiet_db: float) -> void:
	var director := VfxDirector.current
	if not is_instance_valid(director) or DisplayServer.get_name()=="headless" or director.cues.muted:
		return
	var cue_data: Dictionary = director.cues.cues.get("stone_whistle",{})
	var path: String = director.cues._take_path(cue_data,1)
	if not path.is_empty():
		director.cues._play(path,at,float(cue_data.get("db",0.0))-quiet_db,pitch,float(cue_data.get("from_s",0.0)))


func start() -> void:
	_setup()
	if ticket.is_empty():
		retire()
		return
	var momentum := SpellPhysics.momentum(card_id,"bolt",spec.size_class,spec.charge)
	var pitch := pitch_for(momentum)
	var n := 3 if spec.form=="burst" else 1
	var side := flat_aim().cross(UP)
	for i: int in n:
		var lane := float(i)-float(n-1)*0.5
		var voice := pitch*pow(2.0,lane*float(cfg.steps)/12.0)
		tones.append(voice)
		_tone(ev.tip+side*lane*0.32,voice,7.1 if n>1 else 3.0)
	again_at = age+float(cfg.repeat_s)
	note("roll_J",momentum)
	note("roll_pitch",pitch)
	note("voices",tones.duplicate())
	super()


func step(dt: float) -> void:
	super(dt)
	if not retired and spec.form=="beam" and not tones.is_empty() and is_instance_valid(actor) and not actor.retired and age>=again_at and age<spec.duration_s:
		if ev.held_fn.is_valid() and not bool(ev.held_fn.call()):
			return
		again_at = age+float(cfg.repeat_s)
		_tone(ev.caster.tip(),tones[0],5.1)


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if school=="earth":
		if not retired and not dulled and is_instance_valid(actor) and _hit_roll(actor,at,r):
			dulled = true
			actor.set_meta(&"dull_lottery",true)
			note("edge_dulled",at)
			cue("brand_clang",at)
		return
	super(school,at,r,energy,from_)


func _edge(out: Array,at: Vector3,d: Vector3,tint: Color,m: float) -> void:
	var width := m*(0.64 if dulled else 1.0)
	var x := d.cross(UP).normalized()
	if x.is_zero_approx():
		x = d.cross(Vector3.RIGHT).normalized()
	var col := PINK.lerp(tint,smoothstep(0.0,float(cfg.settle_s),age))
	for j: int in [-1,1]:
		var start := at-d*width*1.72+x*j*width*0.74
		var hook := at+x*j*width*0.46
		Etch.line(out,start,hook,0.053,col,0.94)
		Etch.line(out,hook,at+d*width*0.55,0.036,Color("bca996") if dulled else RIM,1.17)
		Etch.line(out,at-d*width*0.46,hook,0.026,col,0.71)
