extends "res://scripts/duel/pairs/ice_lottery.gd"
## One delayed launch from the paid origin and direction. Moving after
## release never swings the recorded shot back towards a dodging foe.
var waiting := false


func start() -> void:
	if spec.form=="bolt" and not lasting:
		_setup()
		if ticket.is_empty():
			retire()
			return
		waiting = true
		note("windup",ev.tip)
	else:
		super()


func step(dt: float) -> void:
	super(dt)
	if retired:
		return
	if waiting and age>=float(cfg.lag_s):
		waiting = false
		start()
	if not retired and not told.has("frosted") and age>=Tuning.f("combo.chaos.ice_reveal_s"):
		note("frosted",true_colour)
		cue("prism_split",ev.tip)


func over() -> bool:
	return false if waiting and not retired else super()


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if waiting and not retired and school=="time":
		if at.distance_to(ev.tip)<=r+0.27:
			waiting = false
			marker = at
			end_at = age+float(cfg.fade_s)
			note("rewound",at)
			cue("bubble_pop",at)
			retire()
		return
	super(school,at,r,energy,from_)


func _marks(out: Array) -> void:
	if true_colour.is_empty() or not is_instance_valid(source):
		return
	var t := 0.0 if quiet else age
	var k := smoothstep(0.0,Tuning.f("combo.chaos.ice_reveal_s"),age)
	var tint := Die.color(hint).lerp(Die.color(true_colour),smoothstep(0.58,1.0,k))
	var d := ev.aim_dir.normalized()
	var side := flat_aim().cross(UP)
	if age<float(cfg.mark_s):
		var tip := ev.tip+d*(0.58+k*0.83)
		for i in 13:
			var u := i/12.0
			var p := tip-d*(0.93*u)+UP*(0.031*sin(7.7*u+19.0*t))
			var growing := smoothstep(u-0.15,u+0.02,k)
			out.append(VoxelShape.cube(p,0.088,PINK.lerp(RIME,growing),0.8))
			if growing<=0.0:
				continue
			for sign_: float in [-1.0,1.0]:
				var branch := p+growing*(side*0.12*sign_-d*0.105+UP*(0.08*sin(13.0*u)))
				Etch.line(out,p,branch,0.042,tint)
				out.append(VoxelShape.cube(branch,0.051,RIME,1.1))
	if trap.get("at") is Vector3 and trap.at.is_finite():
		for j in 7:
			var a := j*TAU/7.0
			var glint: Vector3 = trap.at+(cos(a)*side+sin(a)*flat_aim())*0.26+UP*(0.14+0.05*sin(j+t*11.0))
			out.append(VoxelShape.cube(glint,0.066,tint if j%2 else RIME,0.97))
