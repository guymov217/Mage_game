extends "res://tests/duel_a_kit.gd"
const Art := preload("res://scripts/ordan/hub/graduation_art.gd")
const Kit := preload("res://tests/duel_c_kit.gd")


func test_seal_only_for_exam_winner_and_freed_with_court() -> void:
	var m := DuelMatch.start(self,{"mode":"bot","foe":"bot","arena":"library","headless":true,
		"rector":true,"rector_tier":"trials","probe":true,"seed":82})
	await Kit.steps(self,3)
	var room := m.court
	var other := m.wizard(1).f.torso
	var pose := other.global_transform
	t.check(Art.celebrate(room)==null,"no seal during the duel")
	m.decided = true
	m.winner = 1
	t.check(Art.celebrate(room)==null,"no seal on defeat")
	m.winner = 0
	m.opts.rector = false
	t.check(Art.celebrate(room)==null,"no seal in an ordinary duel")
	m.opts.rector = true
	var art := Art.celebrate(room) as Art
	if t.check(art!=null,"award created on the final result"):
		t.check(Art.celebrate(room)==art,"one ceremony")
		t.eq(art.symbols.size(),27,"the ring surrounds Arcane")
		t.check(not art.symbols.has("infinity"),"Arcane is set apart")
		for symbol in art.symbols:
			t.check(GlyphBank.has(symbol),"real school mark "+str(symbol))
		art._clock = 1.9
		art._pose()
		t.check(art.medal.global_position.y>m.wizard(0).f.torso.global_position.y,"seal over the actual winner")
		t.check(art.relief.rotation.z>0.5,"Rector offers her wand in relief")
		t.eq(other.global_transform,pose,"the losing body has not been posed")
		t.check(art.lens.current,"award camera")
		var view := get_viewport().get_visible_rect()
		var at := art.lens.unproject_position(art.medal.global_position)
		t.check(view.has_point(at) and at.y<view.size.y*0.42,"seal above the result card")
		t.check(art.find_children("*","CollisionObject3D",true,false).is_empty(),"no gameplay collision")
	await Kit.close(self,m)
	t.check(not is_instance_valid(art),"a rematch cannot inherit the award camera")
