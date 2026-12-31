extends "res://tests/duel_a_kit.gd"
## The School Lab's spring: who answers a drawn alchemy + levitation, and the deck's and bumper's bounded artwork.
const Takeover := preload("res://tests/lab_pair_kit.gd")
const Spring := preload("res://scripts/duel/spring_pair.gd")
const Look := preload("res://scripts/duel/spring_pair_art.gd")


func _aim(c: Courtyard, at: Vector3) -> void:
	var cam := c.magister
	for i in 7:
		var d := at - cam.global_position
		cam.yaw = atan2(d.x,d.z)
		cam.pitch = atan2(d.y,Vector2(d.x,d.z).length())
		cam.place(0.0)


## A drawn pair of these two schools is the Springboard or the Steel Disc now (scripts/duel/pairs; who walks onto a pad, on either
## side, is in test_pairs_springboard): the Lab's old deck and bumper never answer it.
func test_live_bolts_are_the_springboard_and_the_steel_disc() -> void:
	var lab: Node = Takeover.with(self, t)
	var pad: Dictionary = await lab.owned("springboard", "bolt", func(told: Dictionary) -> bool: return told.has("pad_up"), 6.2, Vector3.DOWN * 0.62)
	t.check(not pad.is_empty() and pad.lift > 2.5, "the pad under him throws him up")
	var disc: Dictionary = await lab.owned("steel_disc", "bolt", func(told: Dictionary) -> bool: return told.has("body_bank"))
	t.check(not disc.is_empty() and disc.hits == 1 and disc.side > 0.05, "the coil kicks him away once")
	lab.queue_free()


func test_bounded_artwork_and_reduced_motion() -> void:
	for vertical: bool in [false,true]:
		var art := Look.new()
		add_child(art)
		art.setup(Vector3.ZERO,vertical,Vector3.FORWARD,Spring.RADIUS,0.32,true)
		var live := PackedVector3Array()
		for x in range(-5,6):
			for z in range(-5,6):
				var p := Vector3(x,0,z)*0.32
				if p.length()<=1.52:
					live.append(p)
		art.show_tiles(live)
		art.wind(1.0)
		t.check(art.used>64 and art.used<Look.CAP and art.multimesh.visible_instance_count==art.used,
			"one bounded batch per device")
		art.show_tiles(PackedVector3Array())
		t.check((art.used==0)!=vertical,"only the deck follows active paving")
		art.released = true
		art.finish(false)
		t.check(art.is_queued_for_deletion() and not art.visible,"no extra animation in reduced motion")
