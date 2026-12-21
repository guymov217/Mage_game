extends "res://tests/duel_a_kit.gd"
## A dressed campus must still be the same playable courtyard.

func test_architecture_is_visual_and_repairs_with_the_wall() -> void:
	var h := AcademyHub.open(self,false,"court",false)
	await frames(2)
	var counts := h.counts()
	t.eq(counts.breakables,584,"same destructible layout")
	t.eq(counts.spots,39,"no prompts lost")
	t.check(counts.lights<=58 and counts.shadowed<=3,"no extra light cost")
	for label in ["GreatClock","HighGallery","AcademyGardens","Moonrise","CompassCourt","Runner"]:
		var node := h.find_child(label,true,false)
		if t.check(node != null,"visual detail "+label):
			t.check(node.find_children("*","CollisionObject3D",true,false).is_empty(),"no new blockers")
			t.check(node is GeometryInstance3D or node.get_child_count()>0,"not an empty mount")
	var panes := h.find_children("Cloister","MultiMeshInstance3D",true,false)
	if t.check(panes.size()>=20,"shared glass gallery modules"):
		var pane := panes[0] as MultiMeshInstance3D
		var bay := pane.get_parent() as Breakable
		var record := h.repair.rec_of(bay)
		t.check(record.dress.is_valid(),"trim survives until the repair callback")
		pane.name = "Old"
		record.dress.call(bay)
		t.check(bay.get_node("Cloister").multimesh==pane.multimesh,"repair reuses the exact batch")
	h.queue_free()
	await frames(2)
	Physique.forced = ""
