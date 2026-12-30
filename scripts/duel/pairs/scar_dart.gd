extends "res://scripts/duel/pairs/red_shutter.gd"
## All eight blood forms share a single paid impact and the accepted
## tissue receipt. No recoil payload is granted on a friendly, turned,
## dodged or wholly stopped carrier.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")


func eligible(f: Fighter) -> bool:
	if retired or not is_instance_valid(f) or f==source or not is_instance_valid(source) or not source.alive or not super(f):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		return summoner_slot<0 or (summoner_slot!=source.slot and not SpellHits.teammate(summoner_slot,source))
	return not friend(f)


func _needle(d: Vector3,k: float) -> void:
	var count := thrown.size()
	super(d,k)
	if thrown.size()>count:
		var p: SolidPieces.Piece = thrown.back()
		p.wet = float(Grammar.element("blood").wet)


func _land(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit)


func intruder() -> Fighter:
	if trap.is_empty() or age<float(trap.arm):
		return null
	for f: Fighter in others():
		if not supports(f) or f.in_air() or not on_bed(f,trap.at,float(trap.r)):
			continue
		if trap.get("landing",0)!=f.get_instance_id():
			trap.landing = f.get_instance_id()
			return null
		note("sprung",f)
		return f
	trap.erase("landing")
	return null


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and supports(source.grabbed_by.f):
		counters.append(coat_grab(source.grabbed_by.f,source.torso.global_position))
		coat = 0.0
		note("shed")
	super()


func receive(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3) -> void:
	if eligible(f):
		super(f,p,at,d)


func work(dt: float) -> void:
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	super(dt)
