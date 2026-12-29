extends "res://tests/av_stock_kit.gd"
const ID := "giant_prop"
const ORDER := "animation+size"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)
	await _bench_checks(ID,ORDER)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await travel_bot(ORDER)
	await friendly_lens(ID, ORDER)



func test_advancing_rival() -> void:
	await moving_lens(ID, ORDER)


func test_only_contact_grows_the_frame_or_shrinks_the_victim() -> void:
	for reverse: bool in [false,true]:
		var m := await lab_match(BOOK[ID])
		await lane(m,6.2,5.0)
		var f := m.wizard(1).f
		var point := f.torso.global_position
		var c := await small_cast(m,ID,point) if reverse else await cast_pair(m,BOOK[ID],"bolt",point)
		if windy_paid(c,ID,"bolt"):
			var seen: Dictionary = c.told
			t.check(seen.has("lifted") and not seen.has("barricade") and not seen.has("pebble"),"real object, ordinary in flight")
			var wanted := "pebble" if reverse else "pinned"
			if t.check(await until(HZ,func():return seen.has(wanted)),"only on impact"):
				await Kit.steps(self,2)
				if reverse:
					t.check(f.has_meta(&"measure_owner") and not seen.has("barricade") and c.holds.is_empty(),"small body rather than a second pin")
				else:
					t.check(seen.has("grown") and seen.has("barricade") and is_instance_valid(c.gate),"one real frame after impact")
					t.check(not c.holds.is_empty(),"brief grip remains")
				c.felt("size",f.torso.global_position,0.79,1.0,point)
				t.check(c.holds.is_empty() and not f.has_meta(&"measure_owner") and not is_instance_valid(c.gate),"size releases the victim and opens the lane")
		await Kit.close(self,m)


func test_missing_stock_means_no_borrowed_projectile() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.4,5.0)
	var stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	# Empty the actual yard, including hidden furniture and loose fuel.
	# The caster moves during the stroke, changing the first visible set.
	await _bench_stock(m.court,m.wizard(0).f,m.wizard(1).f.torso.global_position)
	for b: Breakable in Breakable.all.duplicate():
		if is_instance_valid(b) and m.court.is_ancestor_of(b) and stock._accept(b,false):
			stock.take({"body":b})
	for chip: Variant in Breakable.pieces.duplicate():
		if is_instance_valid(chip) and chip is Breakable.Piece and m.court.is_ancestor_of(chip):
			if String(chip.get_meta(&"kind","")) in stock.FUEL:
				stock.take({"body":chip})
	await Kit.steps(self,3)
	t.check(stock.nearest(m.court,m.wizard(0).f.torso.global_position,false).is_empty(),"empty shelf before the paid stroke")
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		t.check(c.told.has("no_prop") and c.thrown.is_empty() and c.struck.is_empty(),"no free substitute without matter")
	await Kit.close(self,m)


func _bench_needed() -> bool:
	return true
