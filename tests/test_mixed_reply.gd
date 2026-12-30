extends Node
## Sample the actual two impulses at different steps. Group by vectors
## only. Costs, colour, spell labels and timestamps are not part of a key.
const Profile := preload("res://scripts/duel/contact_profile.gd")
const Transfer := preload("res://scripts/duel/mixed_reply.gd")
const F := Vector3.FORWARD
const U := Vector3.UP
var t


func _cm(v: Vector3) -> Vector3i:
	return Vector3i((v*100).round())


func test_mixed_replies_respond_to_motion_without_a_second_budget() -> void:
	var cfg: Dictionary = Tuning.value("party.lab")
	var lead_cap := float(cfg.dv_mps)*float(cfg.share)
	var tail_cap := float(cfg.dv_mps)-lead_cap
	var groups := {}
	var ties := []
	var count := 0
	var schools: Dictionary = Tuning.value("lab.contact").schools
	for a: String in schools:
		for b: String in schools:
			if not Profile.mixed(a,b):
				continue
			count += 1
			var key := []
			for step: Vector3 in [Vector3.ZERO,Vector3(0.48,-0.18,-0.1),Vector3(-0.3,0.23,0.42)]:
				var wet := 0.0 if step==Vector3.ZERO else 1.0
				var v := step*4.0
				var lead := Profile.response(a,F,v,wet,0.33,0.5)
				var first := Profile.combine(lead,Vector3.ZERO,lead_cap)
				var second := Profile.response(b,F,v+first,wet,0.33,0.5)
				var reply := Transfer.reply(b,F,first/lead_cap,second,step)
				var impulse := Profile.combine(reply,Vector3.ZERO,tail_cap)
				t.check(first.is_finite() and impulse.is_finite() and first.length()+impulse.length()<=float(cfg.dv_mps)+0.0001,"shared motion budget")
				t.check(Transfer.reply(b,F,Vector3.ZERO,second,step)==second,"no extra impulse for a rider alone")
				key.append(_cm(first))
				key.append(_cm(impulse))
			if groups.has(key):
				ties.append([groups[key],a+"/"+b])
			groups[key] = a+"/"+b
	t.eq(count,714,"mixed input profiles")
	t.eq(ties.slice(0,5),[],"orders with the same response across all samples")


func test_counters_in_motion_and_reversing_the_shot() -> void:
	var left := Vector3.LEFT*0.47
	var right := -left
	var pull := Transfer.reply("telekinesis", F, U, -F, left)
	t.check(pull.y<0 and pull.x>0,"a lifted runner is pulled down and back against the sidestep")
	var slide := Transfer.reply("water", F, -U, F*0.2, left)
	t.check(slide.z < -0.2 and slide.x<0,"landing in water converts a drop into a forward skid")
	var rewind := Transfer.reply("time", F, U, Vector3.ZERO, right)
	t.check(rewind.x<0 and rewind.y>0,"time returns the target along its step")
	var swing := Transfer.reply("space", F, F, U*0.1, Vector3.ZERO)
	var turn := Basis(U,0.72)
	var rotated := Transfer.reply("space",turn*F,turn*F,U*0.1,Vector3.ZERO)
	t.check((turn*swing).is_equal_approx(rotated),"folding is relative to the real cast direction")
