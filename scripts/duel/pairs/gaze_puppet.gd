extends "res://scripts/duel/pairs/psychic_gaze.gd"
## Averted living eyes let the ripple through. A dropped limb needs
## only its caster's eyes, and those eyes can turn away at any time.
const Puppets := preload("res://scripts/duel/pairs/puppet_drive.gd")
var dolls := []
var taken := 0


func start() -> void:
	lasting = true
	super()
	gaze = gaze.duplicate()
	gaze.coat_m = float(cfg.coat_m)


func core() -> Color:
	return Puppets.Rib.MINT


func _strike_eye(f: Fighter) -> bool:
	if not is_instance_valid(f) or DuelDodge.passing(f) or blocked.has(f.get_instance_id()):
		return false
	if f is Creature and int(f.memory.get("summoner",-1))==source.slot:
		return false
	return super(f)


func _meet(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if not retired and not p.ward_hit and not p.has_meta(&"unfocused") and not hit.get("curtain",false):
		var part := hit.get("collider") as VoxelPart
		if is_instance_valid(part) and Puppets.cold(part):
			p.state = SolidPieces.GONE
			Puppets.tie(self,part.global_position,0.41)
			return
		if not is_instance_valid(hit.get("fighter")):
			Puppets.tie(self,hit.at,float(cfg.flesh_m))
	super(p,hit)


func gazed(f: Fighter,_brow: VoxelPart,at: Vector3,first: bool) -> void:
	if not first:
		return
	note("pressure",f.get_instance_id())
	Puppets.confuse(self,f)
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
		Puppets.tie(self,source.torso.global_position,float(cfg.coat_m),f.get_instance_id())
	else:
		Puppets.tie(self,at,float(cfg.flesh_m))


func _sweep(at: Vector3,radius: float,half: float) -> void:
	super(at,radius,half)
	Puppets.tie(self,at+UP*0.17,radius)


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	if taken==0:
		if tower.is_finite():
			Puppets.tie(self,tower-UP*float(gaze.pipe_h)+UP*0.19,float(cfg.flesh_m))
		elif not pane.is_empty():
			Puppets.tie(self,pane.at,float(cfg.flesh_m))
		elif not trap.is_empty() and age>=float(trap.arm) and Sight.sees(self,source,trap.at+UP*0.17):
			Puppets.tie(self,trap.at+UP*0.17,float(cfg.flesh_m))
			if taken>0:
				trap.clear()
		elif not jet.is_empty():
			Puppets.tie(self,jet.to,float(cfg.flesh_m))
	Puppets.advance(self,dt)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if not retired and school in ["light","life"]:
		Puppets.cut(self,at,r,school=="light")


func busy() -> bool:
	return super() or not dolls.is_empty() or Puppets.Mind.busy(self)


func retire() -> void:
	Puppets.cut(self)
	super()


func _exit_tree() -> void:
	Puppets.cut(self)
	super()


func paint(out: Array) -> void:
	super(out)
	for q: Puppets in dolls:
		if is_instance_valid(q):
			q.paint(out)
	if not pane.is_empty():
		for i in range(-2,3):
			var pt: Vector3 = pane.at+pane.side*i*0.63+UP*0.38
			Puppets.Rib.Hands.hand(out,pt,UP,flat_aim(),1.22,0.43,-1.0 if i<0 else 1.0)
			Puppets.Rib.bone(out,pt,pt-UP*0.66,0.084,Puppets.PINK)
