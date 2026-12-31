extends Node
## Which blows put a man down and leave his hat on, askew (not a gate suite).
const Grip := preload("res://tests/grip_part_kit.gd")
func _ready() -> void:
	_run.call_deferred()
func _run() -> void:
	for school: String in ["air", "water", "earth", "fire", "ice"]:
		for size in [0, 1, 2]:
			for charge: float in [1.0, 2.5]:
				var m := await Grip.open(self)
				var f := m.wizard(1).f
				m.wizard(0).f.teleport(Grip.ME, true)
				f.teleport(Grip.HIM, true)
				m.cams[0].yaw = PI / 2
				m.cams[1].yaw = PI / 2
				await Grip.Kit.steps(self, 60)
				var p: VoxelPart = f.torso
				var at := Grip.aim(p)
				var from := at + Grip.clear(p, at, Vector3.LEFT) * 1.6
				SpellPhysics.bolt({"school": school, "caster": m.wizard(0).f, "from": from, "to": at, "size": size, "charge": charge, "cast": 800007})
				var down := -1
				var up := -1
				var most := 0.0
				for i in 500:
					await Grip.Kit.steps(self, 1)
					if f.state == "down" and down < 0:
						down = i
					most = maxf(most, m.wizard(1).hat._knock)
					if down >= 0 and f.state == "stand":
						up = i
						break
				print("SLIP %s size %d charge %.1f down %d up %d alive %s hat off %s tilt %s knock %.2f push %s" % [school, size, charge, down, up, f.alive, m.wizard(1).hat.flown, m.wizard(1).hat.tilt, most, m.court.knock.record.map(func(r): return [r.get("tier"), snappedf(float(r.get("dv", 0)), 0.1)])])
				await Grip.Kit.close(self, m)
	get_tree().quit()
