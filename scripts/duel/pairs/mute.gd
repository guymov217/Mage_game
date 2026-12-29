extends "res://scripts/duel/pairs/loom_wisp.gd"
## Quiet fields eat 3D sound in both directions. A short Nova lock is a
## separate, control-gated rune status. Nothing else takes the hand.
const Ear := preload("res://scripts/duel/pairs/acoustic_lens.gd")
const MistGlass := preload("res://scripts/duel/pairs/mist_glass.gd")
var clouds := []
var hush := {}


func start() -> void:
	add_to_group(Ear.GROUP)
	super()


func busy() -> bool:
	return not clouds.is_empty() or not hush.is_empty() or super()


func _span() -> float:
	return Tuning.f("combo.mute.duration_s")*Tuning.f("combo.payload_share")


func plume(q: Dictionary) -> void:
	if q.kind=="touch" and spec.form=="imbue":
		return
	var a: Vector3=q.at
	var rad := float(cfg.bank_m)
	var stop := float(q.armed)+_span()
	var cloud := {"at":a,"r":rad,"armed":q.armed,"end":stop,"hush":true}
	match q.kind:
		"coat":
			cloud["host"]=source
			cloud["label"]=Ear.label(self)
			cloud.end=age+coat
		"burst":
			var middle := a+flat_aim()*float(cfg.fan_m)*0.53
			cloud.at=middle if sees(a,middle) else a
			cloud.r=float(cfg.fan_m)*0.56
		"wall":
			if not clouds.is_empty():
				return
			var finish: Vector3=posts.back()+UP
			if sees(q.at,finish):
				cloud["b"]=finish
			else:
				for post: Vector3 in posts:
					if sees(q.at,post+UP):
						cloud["b"]=post+UP
			cloud.end=minf(float(q.end),stop)
		"raise":
			cloud["b"]=a+UP*1.36
			cloud.end=minf(float(q.end),stop)
		"nova":
			if not clouds.is_empty():
				return
			cloud.at=wave
			cloud.r=float(cfg.nova_m)
			cloud.end=age+_span()*0.68
		_:
			if not clouds.is_empty():
				return
	if q.kind=="wall" or q.kind=="raise":
		q.end=cloud.end
	clouds.append(cloud)
	note("quiet",cloud.at)


func _rider(f: Fighter, _p: VoxelPart, _h: HitEvent, at: Vector3, k: float) -> void:
	if not f.alive or Knockback.guarded(f) or (f is Creature and f.boss):
		return
	var strength := clampf(sqrt(spec.power*k),0.36,1.0)*clampf(home.room.dazes(f),0.0,1.0)
	f.stagger=maxf(f.stagger,float(cfg.limp_s)*strength)
	if spec.form!="nova" or f is Creature or RuneTrap.has_status(f,"silenced"):
		return
	var span := float(cfg.hush_s)*strength
	if span<0.07 or not RuneTrap.claim_control(f,span):
		return
	var id := f.get_instance_id()
	if not RuneTrap._status.has(id):
		RuneTrap._status[id]={}
	var until := RuneTrap.clock()+span
	RuneTrap._status[id]["silenced"]=until
	hush[id]={"f":f,"until":until,"at":at}
	note("held_voice",id)


func _free_voice(id: int) -> void:
	var flags: Dictionary=RuneTrap._status.get(id,{})
	if flags.get("silenced",-1.0)==hush[id].until:
		flags.erase("silenced")
	hush.erase(id)


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	for q: Dictionary in clouds.duplicate():
		if age>=float(q.end) or (q.has("host") and not Ear.live(self,q)):
			clouds.erase(q)
	for id: int in hush.keys():
		var q: Dictionary=hush[id]
		if RuneTrap.clock()>=float(q.until) or not is_instance_valid(q.f) or not q.f.alive:
			_free_voice(id)


func gust(at: Vector3, r: float) -> void:
	if retired:
		return
	for q: Dictionary in clouds.duplicate():
		if Ear.closest(q,at).distance_to(at)>r+float(q.r):
			continue
		if q.has("host"):
			coat=0.0
		clouds.erase(q)
		note("aired",at)
		for site: Dictionary in mounts:
			site.alive=false
		wave=Vector3.INF
		posts.clear()
		rise=Vector3.INF
		for id: int in hush.keys():
			_free_voice(id)


func _exit_tree() -> void:
	# A round can remove the actor directly without calling retire.
	for id: int in hush.keys():
		_free_voice(id)
	clouds.clear()
	super()


func retire() -> void:
	for id: int in hush.keys():
		_free_voice(id)
	clouds.clear()
	super()


func paint(out: Array) -> void:
	super(out)
	var t := 0.0 if _quiet else age
	MistGlass.draw(out,self,t,2)
	for q: Dictionary in mounts:
		if not q.alive or q.kind not in ["wall","raise"]:
			continue
		var a: Vector3=q.foot
		var k := clampf((age-float(q.start))/maxf(0.07,float(cfg.arm_s)),0.12,1.0)
		var high := 2.79 if q.kind=="raise" else 1.81
		for j in 12:
			var edge := Vector3.RIGHT.rotated(UP,TAU*j/12.0+t*0.43)
			var p := a+edge*(0.51+0.14*sin(j*2.6))
			Night.LINE.line(out,p,p+UP*k*high*(0.72+0.27*cos(j*1.7)),0.123,Night.INK[j%3],0.056)
			out.append(VoxelShape.cube(p+UP*0.09,0.085,MistGlass.GOLD,1.0))
	for q: Dictionary in hush.values():
		if is_instance_valid(q.f) and is_instance_valid(q.f.head):
			var a: Vector3=q.f.head.global_position+UP*0.31
			Night.LINE.line(out,a-Vector3.RIGHT*0.24,a+Vector3.RIGHT*0.24,0.061,MistGlass.GOLD,1.05)
