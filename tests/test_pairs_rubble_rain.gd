extends "res://tests/mouth_kit.gd"
const ID := "rubble_rain"
const ORDER := "earth+space"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await mouth_bot(ORDER)
	await friendly_flue(ID, ORDER)



# Match the falling stone's vertical line. The floor's rock_m gathers
# ammunition. It is not a damage or tracking radius.
func _rain_column(c: Node, q: Dictionary, f: Fighter, rock: Breakable.Piece) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(q.exit, q.at + UP * 0.116,
		c.MASK | VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE)
	ray.exclude = [rock.get_rid()]
	var result := f.torso.get_world_3d().direct_space_state.intersect_ray(ray)
	var part := result.get("collider") as VoxelPart
	return is_instance_valid(part) and part.fighter == f


func test_same_loose_stone_rains_on_the_person_who_stays() -> void:
	for stay: bool in [true, false]:
		var m := await duel()
		await lane(m, 8.1, 5.0)
		var f := m.wizard(1).f
		var ci: CasterInput = m.inputs[1]
		var hits := gravity_hits(m, f, ORDER)
		var mid := foot_of(m.wizard(0).f).lerp(foot_of(f), 0.5)
		var c := await cast_pair(m, BOOK[ID], "bolt", mid)
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			var cap: float = c.budget
			if t.check(await until(HZ, func(): return notes.has("hopper")), "open crater"):
				var q: Dictionary = c.fields[0]
				var p := hour_stone(m, q.inlet + Vector3.FORWARD * 0.83 + UP * 0.14)
				var other := hour_stone(m, q.inlet - Vector3.FORWARD * 1.91 + UP * 0.14)
				# Translate the whole initial stance once, as in pair_wave_kit.
				# Only ordinary controller input can move him after this setup.
				var shift: Vector3 = q.at - foot_of(f)
				f.teleport(q.at, true)
				for pose: Variant in f.feet.values():
					if pose != null:
						for point: String in ["anchor", "from", "land"]:
							pose[point] += shift
				await Kit.steps(self, 4)
				t.check(not notes.has("adopted") and not notes.has("outlet") and hits.is_empty(), "the ring warns first")
				t.check(_rain_column(c, q, f, p), "the same body starts under the outlet, delta %s" % [foot_of(f) - q.at])
				if not stay:
					ci.move_axis = Vector2(0, 1)
				if t.check(await until(HZ, func(): return notes.get("adopted") == p), "nearby fragment only"):
					t.check(not p.is_in_group(&"ammo") and p.has_meta(&"hour_debris"), "stone held once")
					if t.check(await until(HZ, func(): return notes.get("outlet") == p), "the same piece fell from above"):
						t.check(p.global_position.distance_to(q.exit) < 0.26, "portal height")
						var delta: Vector3 = foot_of(f) - q.at
						var occupied := _rain_column(c, q, f, p)
						print("RAIN outlet stay=%s delta=%s occupied=%s age=%.3f" % [stay, delta, occupied, c.age])
						if stay:
							t.check(occupied, "the stationary body still intersects the fall line at release")
						else:
							t.check(f.last_move.length() > 0.1 and delta.slide(UP).length() > 0.1, "the defender steps out on the warning")
						t.check(await until(HZ, func(): return notes.get("loose") == p), "the piece comes back")
						ci.move_axis = Vector2.ZERO
						await Kit.steps(self, 4)
						t.check(p.is_in_group(&"ammo") and not p.has_meta(&"hour_debris") and other.freeze and other.is_in_group(&"ammo"), "no extra stone spawned or hidden")
						t.eq(hits.size(), 1 if stay else 0, "only a real overhead intersection")
						if stay and hits.size() == 1:
							var h: HitEvent = hits[0].h
							t.check(notes.get("patter") == hits[0].part and h.get_meta(&"falling_piece", 0) == p.get_instance_id()
								and is_equal_approx(h.mass_kg, p.mass) and h.velocity.y < 0.0 and h.momentum() > 0.0
								and h.momentum() <= minf(cap * float(c.cfg.fall_k), p.mass * 7.6) + 0.001, "mass and speed of this piece")
							t.check(not f.has_meta(&"floor_door_cast") and not notes.has("passed") and RuneTrap.claim_control(f, 0.11), "no body transport or control")
						elif not stay:
							t.check(not _rain_column(c, q, f, p) and not notes.has("patter") and not notes.has("paid_off"),
								"walking clear of the marked line leaves the loose stone on the floor")
		ci.move_axis = Vector2.ZERO
		await Kit.close(self, m)


func test_portal_closure_returns_held_ammo() -> void:
	var m := await duel()
	await lane(m, 8.1, 5.0)
	var mid := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
	var c := await cast_pair(m, BOOK[ID], "bolt", mid)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("hopper")), "crater mouth"):
			var q: Dictionary = c.fields[0]
			var p := hour_stone(m, q.inlet + Vector3.FORWARD * 0.83 + UP * 0.14)
			if t.check(await until(HZ, func(): return notes.get("adopted") == p), "held"):
				pairs_of(m).touch("arcane", "bolt", q.inlet)
				t.check(notes.has("sealed") and p.is_in_group(&"ammo") and not p.has_meta(&"hour_debris"), "closed mid-transfer")
				await Kit.steps(self, HZ)
				t.check(not notes.has("outlet") and not notes.has("patter"), "no delayed rain")
	await Kit.close(self, m)


func test_air_deflects_a_full_weight_rock() -> void:
	await payload_deflected(ID, "air")
