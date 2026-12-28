extends RefCounted
## An owned hold, never untouchable or a copied health snapshot.
## Clearing the wrapper changes no other control or wound.
const KEY := &"frost_cocoon"
var cast: Node
var f: Fighter
var ci: CasterInput
var layers := 1
var born := 0.0
var ends := 0.0
var done := false
var stopped := 0
var marked := []


# A live kneel shares "rising" with recovery after a knockdown.
# Only a kneeling wizard is still upright enough for an ally's shell.
static func _can_wrap(target: Fighter) -> bool:
	return target.state == "stand" or (target.state == "rising" and target.kneeling and "kneel" in RuneTrap.reaction(target))


func put_on(owner: Node, target: Fighter, thick: bool) -> bool:
	if not is_instance_valid(target) or not target.alive or not is_instance_valid(target.torso) or target.has_meta(KEY):
		return false
	var pen: Caster = owner.home.room.hand(target.slot)
	if not is_instance_valid(pen) or not is_instance_valid(pen.input) or pen.wizard.f != target:
		return false
	if DuelDodge.passing(target) or not _can_wrap(target):
		return false
	cast = owner
	f = target
	ci = pen.input
	born = float(cast.age)
	var share := float(owner.spec.power) * Tuning.f("combo.payload_share")
	ends = born + Tuning.f("combo.frost_cocoon.s") * clampf(share, 0.78, 1.0)
	layers = 2 if thick else 1
	if ci.drawing:
		ci.cancel("button")
	ci.holds[KEY] = self
	ci.fire_held = false
	ci.fire_hand = -1
	var ward := DuelWard.of_fighter(f)
	if is_instance_valid(ward):
		ward.press(false)
	f.set_meta(KEY, self)
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		p.set_meta(&"cocoon_dry", self)
		marked.append(p)
		# Matter.douse_part also cleans acid. This shell puts out fire only.
		ClothLayer.douse(p)
		var keep := p.spots.filter(func(spot): return spot.kind != "fire")
		if keep.size() < p.spots.size():
			p.spots = keep
			p.set_flames(false)
			if is_instance_valid(p.flames):
				p.flames.visible = false
			if not keep.any(func(spot): return spot.kind == "acid"):
				Fire.cool(p)
			cast.note("doused")
	if ClothLayer.on():
		var hat := ClothLayer.hat_surface(f, false)
		if hat != null and hat.live() and not hat.hat.flown and not hat.fronts.is_empty():
			ClothLayer.current._op(f, hat, "out", {})
	cast.cue("ice_grow", f.torso.global_position)
	cast.note("wrapped", f)
	return true


func absorb(at: Vector3) -> bool:
	if done or not is_instance_valid(cast) or cast.retired or not is_instance_valid(f) or not f.alive:
		return false
	layers -= 1
	stopped += 1
	cast.note("caught", stopped)
	if layers <= 0:
		open_shell("cracked")
	else:
		cast._crackle(at, Vector3.UP)
	return true


func live() -> bool:
	return not done and is_instance_valid(f) and f.alive and is_instance_valid(f.torso) and _can_wrap(f) \
		and is_instance_valid(ci) and is_same(ci.holds.get(KEY), self) and float(cast.age) < ends


func open_shell(reason: String) -> void:
	if done:
		return
	done = true
	if is_instance_valid(ci) and is_same(ci.holds.get(KEY), self):
		ci.holds.erase(KEY)
	for p: VoxelPart in marked:
		if is_instance_valid(p) and p.has_meta(&"cocoon_dry") and is_same(p.get_meta(&"cocoon_dry"), self):
			p.remove_meta(&"cocoon_dry")
	marked.clear()
	if is_instance_valid(f) and f.has_meta(KEY) and is_same(f.get_meta(KEY), self):
		f.remove_meta(KEY)
	if is_instance_valid(cast) and not cast.retired:
		if is_instance_valid(f) and is_instance_valid(f.torso):
			cast._crackle(f.torso.global_position, Vector3.UP)
		cast.note(reason)
		if cast.spec.form == "imbue":
			cast.coat = 0.0
			cast.note("shed")
