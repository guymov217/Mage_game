extends "res://scripts/duel/pairs/winter_bind.gd"
## An ally trades a moment of movement and casting for a single catch.
## A foe keeps the wand and takes a short, hard bind on both shins.
const Husk := preload("res://scripts/duel/pairs/winter_shell.gd")
var shells := {}


func release_look() -> Dictionary:
	return {"chunks": Winter.ICE, "sparks": [Winter.MINT], "light": Winter.ICE[2], "n": 11}


func bolt() -> void:
	shoot(Winter.point)


func beam() -> void:
	super()
	cue("ice_grow", ev.tip)


func burst() -> void:
	sweep(source.torso.global_position, float(cfg.burst_m), true)


func wall() -> void:
	fence()


func nova() -> void:
	sweep(source.torso.global_position, float(cfg.nova_m), false, true)


func rune() -> void:
	trap_at()


func raise() -> void:
	stand_pod()


func imbue() -> void:
	if help_friend(source, source.torso.global_position):
		coat = Tuning.f("combo.frost_cocoon.s")


func help_friend(f: Fighter, _at: Vector3) -> bool:
	if spec.form == "raise":
		return false
	var id := f.get_instance_id()
	if f.has_meta(&"frost_cocoon"):
		# A friendly beam can restore the second layer but never extend
		# the original trade-off or keep adding layers frame after frame.
		var old: Husk = f.get_meta(&"frost_cocoon")
		if spec.form == "beam" and not old.done and old.stopped == 0:
			old.layers = 2
			note("thickened", f)
			return true
		return false
	var shell := Husk.new()
	if not shell.put_on(self, f, spec.form == "beam"):
		return false
	shells[id] = shell
	if shell.layers == 2:
		note("thickened", f)
	return true


func tend(_dt: float) -> void:
	for id: int in shells.keys():
		var shell: Husk = shells[id]
		if not shell.live():
			shell.open_shell("opened")
			shells.erase(id)


func clear_work() -> void:
	for shell: Husk in shells.values():
		shell.open_shell("retired")
	shells.clear()


func busy() -> bool:
	return super() or not shells.is_empty()


func paint(out: Array) -> void:
	Winter.common(self, out, true)
	for shell: Husk in shells.values():
		if not shell.done and is_instance_valid(shell.f) and is_instance_valid(shell.f.torso):
			Winter.husk(out, shell.f.torso.global_position, age - shell.born, shell.layers, home.room.mine(shell.f))
