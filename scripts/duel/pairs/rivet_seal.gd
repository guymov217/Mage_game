extends RefCounted
## The attachment belongs to the struck part. A second cast cannot store
## the same blood flow twice. Wounds received later keep bleeding normally.
const Lodged := preload("res://scripts/duel/pairs/lodged.gd")
const MARK := &"ice_rivet_owner"
var on: Lodged
var f: Fighter
var part: VoxelPart
var t := 0.0
var flush := false
var done := false
var saved := 0.0
var artery := 0.0
var pins := 1
var local := Vector3.ZERO
var normal := Vector3.UP
var settled := false


func _init(body: Fighter, p: VoxelPart, at: Vector3, out: Vector3) -> void:
	f = body
	part = p
	local = part.to_local(at)
	normal = part.global_basis.inverse()*out
	on = Lodged.new(f,part,at,out)
	part.set_meta(MARK,get_instance_id())


func live() -> bool:
	return not done and is_instance_valid(f) and f.alive and is_instance_valid(part) and not part.severed and not part.missing and part.get_meta(MARK,0) == get_instance_id()


func holds() -> bool:
	if not live():
		return false
	if on.holds():
		return true
	# A monster's first impact may chip off the cell struck. Seat the
	# plug in the new lip of that crater once, never on a distant section.
	if not f is Creature or settled:
		return false
	settled = true
	var spot := part.to_global(local)
	on = Lodged.new(f,part,spot,(part.global_basis*normal).normalized())
	return on.holds() and on.at().distance_to(spot) < 0.27


func close() -> void:
	if flush or not live():
		return
	flush = true
	if f is Creature:
		return
	saved = part.bleed
	artery = part.artery
	part.bleed = 0.0
	part.artery = 0.0


## Reopen exactly once. Severed parts, death and a healed wound must
## never put old bleeding onto a fresh body. Do not replace a new wound.
func end(burst := false, healed := false) -> void:
	if done:
		return
	if live() and flush and not healed and not f is Creature:
		var extra := 0.0
		if burst:
			extra = minf(Fighter.BLEED_BLOW,saved*maxf(0.0,Tuning.f("blades.serrated_bleed_mult")-1.0))
		part.bleed += saved+extra
		part.artery = maxf(part.artery,artery)
	if is_instance_valid(part) and part.get_meta(MARK,0) == get_instance_id():
		part.remove_meta(MARK)
	done = true
