extends "res://scripts/duel/pairs/perfect_quartet.gd"
## These payloads use the Quartet's one body and three pictures. The
## arcane stabiliser is absent, so the false lenses have a soft pulse.
var spare := Color("b472ff")
var ink := Color("e496cc")


func start() -> void:
	super()
	steady = 0.0


func _send(d: Vector3,k: float) -> void:
	var p := throw_body(spec.payload,budget*k,_contact.bind(k),_empty,ev.tip,d,float(cfg.bolt_mps))
	if p!=null:
		p.hits = p.bounces+1
		p.g = 0.0
		p.drag = 0.0
		p.can_sever = false
		p.kind = "blunt"
		p.set_meta(&"violet_share",k)
		travelling(p)


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,amount: float,_school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var h := super(f,p,at,d,amount,spec.payload,kind,heat)
	if h!=null:
		h.set_meta(&"mind_cast",cast_id)
	return h


func pay_off(f: Fighter,way: Vector3,dv: float,look: Dictionary,_school: String) -> Payoff:
	look.colors = [spare,ink,Snowglass]
	return super(f,way,dv,look,spec.payload)


func clear_lens(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	lit_segment(a,b,width,skin)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="light":
		clear_lens(at,at,r,null)


func cancel_at(at: Vector3,r: float,school: String) -> void:
	if school=="light" and coat>0.0 and brushes(source,at,r)!=null:
		_expose()


func _panel(out: Array,a: Vector3,high: bool,t: float) -> void:
	var d := flat_aim()
	var side := d.cross(UP)
	var h := 1.94 if high else 1.53
	for j: float in [-1.0,1.0]:
		var root := a+side*j*0.38
		var elbow := a+UP*h*0.68+side*j*0.46
		var tip := a+UP*h
		Etch.line(out,root,elbow,0.062,spare,0.76)
		Etch.line(out,elbow,tip,0.068,ink,1.06)
		Etch.line(out,elbow,a+UP*0.32,0.036,ink,0.64)
	_orb(out,a+UP*(h*0.61+0.043*sin(t*2.91)),d,0.94)


func _glyph(out: Array,a: Vector3,r: float,t: float) -> void:
	var axis := flat_aim()
	var across := axis.cross(UP)
	for sign_: float in [-1.0,1.0]:
		var end := a+across*sign_*r*0.93+UP*0.11
		for side: float in [-1.0,1.0]:
			var corner := a+(across*sign_*0.34+axis*side*0.38)*r+UP*0.083
			var tip := a+axis*side*0.49*r+UP*0.13
			Etch.line(out,end,corner,0.068,spare,1.06)
			Etch.line(out,corner,tip,0.075,ink,1.23)
			Etch.line(out,corner,corner+(axis*side*0.23+across*sign_*0.19)*r,0.049,Snowglass,0.84)
	_orb(out,a+UP*(0.16+0.032*sin(t*2.74)),UP,0.71)
