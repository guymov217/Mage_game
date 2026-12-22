extends Node
## The wizard maker and the robing room (docs/style/title_and_maker.md 3, 4, 5, 7; scripts/ordan/look/): every option
## changes the wizard that is built (the real Wizard: FineBody palette, FineHead colours, WizardHat, the wand) and
## survives the save; Randomise always gives a valid look; a look survives the wire and bad values come back as the
## defaults; the robing room's mirror opens the maker and Apply changes the wizard in the hub (Cancel restores him); the
## maker answers the keyboard and the gamepad; a designed wizard still takes hits, chips, tears cloth and severs as the
## default one does (never hollow); every line it shows is in all 16 languages.

var t

const ROBE_PAINT := 2   # tools/gen_wizard_body.py P_ROBE
const CODES := ["en", "zh_CN", "ru", "es", "es_419", "pt_BR", "de", "ja", "fr", "pl", "ko", "zh_TW", "tr", "it", "uk", "th"]


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _until(cond: Callable, max_frames := 600) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await get_tree().process_frame
	return bool(cond.call())


func _key(kc: Key, ctrl := false) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = kc
		e.physical_keycode = kc
		e.pressed = down
		e.ctrl_pressed = ctrl
		get_viewport().push_input(e)
	await get_tree().process_frame


func _pad(b: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = down
		get_viewport().push_input(e)
	await get_tree().process_frame


func _court() -> Node3D:
	var h := Node3D.new()
	add_child(h)
	var fl := StaticBody3D.new()
	fl.collision_layer = VoxelPart.LAYER_WORLD
	fl.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(40, 1, 40)
	cs.shape = bs
	fl.add_child(cs)
	h.add_child(fl)
	fl.position = Vector3(0, -0.5, 0)
	Wizard.stage(h, true)
	return h


func _spawn(h: Node3D, look: Dictionary, at := Vector3.ZERO) -> Wizard:
	return Wizard.spawn(h, at, at + Vector3(0, 0, 5), Color.GRAY, 0, "ice", "W", "adept", look)


## What was built, as numbers and names (never whole nodes): the body's build and palette, the head file and its
## drawn colours, the hat's file and colours, the hands' skin, the wand's wood.
func _print(w: Wizard) -> String:
	var f := w.f
	var head_cols := ""
	if f.head != null and f.head.fine.has("own"):
		head_cols = str(hash(f.head.fine.own))
	var pal := ""
	if f.torso != null and f.torso.fine.has("d"):
		pal = str((f.torso.fine.d as Dictionary).get("palette", {}))
	return "|".join([String(f.build_pref), pal, String(f.get_meta("own_head", "")), head_cols, WizardLook.hat_of(w),
		WizardLook.hat_color(w).to_html(), WizardLook.band_color(w).to_html(), WizardLook.skin_color(w).to_html(),
		w.wand_wood.to_html(), str(w.hat.cell_count if w.hat != null else 0)])


## Another value for `key` that differs from the default look's (as drawn: a derived key gets a real swatch).
func _other(look: Dictionary, key: String) -> Variant:
	var vals: Array = LookData.trims_for(String(look.robe)) if key == "trim" else LookData.options(key)
	var now := LookData.color(key, String(look[key]), look) if LookData.SETS.has(key) else Color.BLACK
	for v: Variant in vals:
		if String(v) == String(look[key]) or String(v) == "":
			continue
		if LookData.SETS.has(key) and LookData.color(key, String(v), look).is_equal_approx(now):
			continue
		return v
	return null


func test_every_option_changes_the_built_wizard_and_survives_the_save() -> void:
	var h := _court()
	var base := LookData.default_look()
	var w0 := _spawn(h, base)
	var p0 := _print(w0)
	w0.queue_free()
	var x := 0.0
	var keys := LookData.keys()
	var tried := 0
	for key: String in keys:
		if key == "v" or key == "name":
			continue
		var v: Variant = _other(base, key)
		if v == null:
			t.check(false, "%s: no other value to try" % key)
			continue
		var l := base.duplicate(true)
		var ref := p0
		if key == "beard_c":
			# (The young face has no beard to colour: the bearded elder's face, with and without the change.)
			l["face"] = "old_long"
			x += 2.5
			var wb := _spawn(h, LookData.clean(l), Vector3(x, 0, -6))
			ref = _print(wb)
			wb.queue_free()
		l[key] = v
		l = LookData.clean(l)
		t.eq(l[key], v, "%s = %s is a clean look" % [key, v])
		x += 2.5
		var w := _spawn(h, l, Vector3(x, 0, 0))
		var p := _print(w)
		t.check(p != ref, "%s = %s changes the wizard that is built" % [key, v])
		# Through the save and back: the same look, the same wizard.
		Save.set_value("look", l)
		Save.data = {}
		Save.load_save()
		var back := AcademySession.saved_look()
		t.eq(LookData.build_key(back), LookData.build_key(l), "%s survives the save" % key)
		var w2 := _spawn(h, back, Vector3(x, 0, 6))
		t.eq(_print(w2), p, "%s: the loaded look builds the same wizard" % key)
		w.queue_free()
		w2.queue_free()
		tried += 1
		await get_tree().process_frame
	t.check(tried >= 15, "every look key tried (%d)" % tried)
	# The name too (no rebuild: it is a name).
	var named := base.duplicate(true)
	named["name"] = "Corwin Ashby"
	Save.set_value("look", named)
	Save.data = {}
	Save.load_save()
	t.eq(String(AcademySession.saved_look().name), "Corwin Ashby", "the name survives the save")
	# An old save (no look): the default, nothing written.
	Save.data = {"name": "Gladiator"}
	t.eq(LookData.build_key(AcademySession.saved_look()), LookData.build_key(LookData.default_look()), "an old save gets the default look")
	t.check(AcademySession.is_first_run(), "and is a first run")
	h.queue_free()
	await _steps(2)
	Physique.forced = ""


func test_randomise_always_gives_a_valid_look() -> void:
	var seen := {}
	for i in 400:
		var l := LookData.random(i * 7 + 3, "Nim Hale")
		if LookData.clean(l) != l:
			t.check(false, "seed %d: a look that is not clean" % i)
		if LookData.forbidden(String(l.robe), String(l.trim)):
			t.check(false, "seed %d: a forbidden house pair" % i)
		seen[LookData.build_key(l)] = true
	t.check(seen.size() >= 380, "Randomise varies (%d of 400 distinct)" % seen.size())
	var h := _court()
	for i in 3:
		var w := _spawn(h, LookData.random(1000 + i), Vector3(i * 2.5, 0, 0))
		t.check(w.f != null and w.f.parts.size() >= 10 and w.hat != null, "random look %d builds a whole wizard" % i)
	h.queue_free()
	await _steps(2)
	Physique.forced = ""


func test_a_look_survives_the_wire_and_bad_values_are_rejected() -> void:
	t.eq(NetMsg.LOOK, "look", "the look message (a contract)")
	var l := LookData.random(77, "Ysolde Marr")
	var msg := LookNet.pack(1, l)
	var bytes := var_to_bytes(msg)
	t.check(bytes.size() < 1200, "small on the wire (%d bytes)" % bytes.size())
	var got := LookNet.unpack(bytes_to_var(bytes))
	t.eq(got.size(), 2, "it unpacks")
	t.eq(int(got[0]), 1, "the slot")
	t.eq(got[1], LookData.clean(l), "the same look")
	# Bad values: each key's default, never an error.
	var d := LookData.default_look()
	# Godot replaces a NUL in a string literal while parsing the script.
	# Check that code point directly and exercise the replacement on the wire.
	t.check(LookData._bad_char(0), "the name filter rejects NUL")
	var bad := LookNet.unpack({"t": "look", "w": "seven", "look": {"robe": "neon_pink", "trim": 12, "hat": "crown",
		"skin": null, "frame": ["lean"], "wood": {"x": 1}, "name": "<b>\t\ufffd\u202e</b>", "speed": 99, "v": 999}})
	t.eq(int(bad[0]), 0, "a slot that is not a number: 0")
	for k: String in ["robe", "hat", "skin", "frame", "wood"]:
		t.eq(bad[1][k], d[k], "a bad %s: the default" % k)
	t.check(not (bad[1] as Dictionary).has("speed"), "an unknown key dropped")
	t.eq(bad[1].name, d.name, "only two letters survive the controls and punctuation")
	t.check(LookData.NAME_MIN <= String(bad[1].name).length() and String(bad[1].name).length() <= LookData.NAME_MAX, "the name cleaned ('%s')" % bad[1].name)
	t.check(not String(bad[1].name).contains("\u202e"), "no control characters in the name")
	t.check(LookData.trims_for(String(bad[1].robe)).has(String(bad[1].trim)), "the trim a house pair allows")
	var huge := {}
	for i in 300:
		huge["k%d" % i] = "x".repeat(20)
	t.eq(LookNet.unpack({"t": "look", "w": 0, "look": huge})[1], d, "an oversized look: the default")
	t.eq(LookNet.unpack({"t": "cast"}), [], "another message is not a look")
	t.eq(LookNet.unpack("look"), [], "not a dictionary: nothing")
	t.eq(LookNet.unpack({"t": "look", "w": 99, "look": l})[0], LookNet.MAX_SLOT, "a slot out of range clamped")
	# The host's side (net.gd): a guest's look is taken only from a guest in the room, cleaned, kept with him and
	# handed to the game with whose it is. (An offline peer is its own server, so the autoload reads as the host.)
	var was_transport := Net.transport
	Net.transport = "enet"
	var seen: Array = []
	var cb := func(ty: String, data: Variant, from: int) -> void:
		if ty == NetMsg.LOOK:
			seen.append([data, from])
	Net.message.connect(cb)
	Net._receive(NetMsg.LOOK, LookNet.pack(0, l), 4242)
	t.eq(seen.size(), 0, "a look from nobody in the room: dropped")
	Net.peers[4242] = {"name": "Guest"}
	Net._receive(NetMsg.LOOK, {"t": "look", "w": 0, "look": {"robe": "neon_pink", "hat": "crown", "name": "Corwin Ashby"}}, 4242)
	t.eq(seen.size(), 1, "a guest's look reaches the game")
	if seen.size() == 1:
		var back := LookNet.unpack(seen[0][0])
		t.eq(int(seen[0][0].get("f", 0)), 4242, "with whose it is")
		t.eq(back[1].robe, d.robe, "his bad robe: the default")
		t.eq(back[1].hat, d.hat, "his bad hat: the default")
		t.eq(String(back[1].name), "Corwin Ashby", "his name kept")
		t.eq(Net.peers[4242].get("look", {}), back[1], "kept with him on the host")
	Net._receive("cast", {"t": "look"}, 4242)
	t.eq(seen.size(), 1, "nothing else reads as a look")
	Net.message.disconnect(cb)
	Net.peers.erase(4242)
	Net._rate.erase(4242)
	Net.transport = was_transport


func test_the_robing_room_opens_the_maker_and_apply_changes_the_wizard() -> void:
	Save.set_value("look", LookData.default_look())
	var s := AcademySession.start(self, true, "hub")
	await _steps(30)
	var hub := s.scene as AcademyHub
	t.check(hub.mirror_spot != null, "the robing room has its mirror")
	# Walk there with his own controls.
	hub.walk_path(AcademyHub.PATH_TO_ROBING + [Vector2(AcademyHub.MIRROR.x - 2.2, AcademyHub.MIRROR.y)])
	var n := 0
	while hub.walking() and n < 120 * 25:
		await get_tree().physics_frame
		n += 1
	t.check(not hub.walking(), "he walks into the robing room (%.1f s)" % (float(n) / 120.0))
	var d := hub.mirror_spot.global_position - hub.magister.global_position
	hub.magister.yaw = atan2(d.x, d.z)
	await _steps(10)
	t.check(await _until(func() -> bool: return s.focus == hub.mirror_spot, 60), "the mirror's prompt: Change your look")
	await _key(KEY_E)
	t.check(await _until(func() -> bool: return s.state == "maker" and not s._busy), "[E] opens the maker")
	var m := s.maker
	t.check(m != null and not m.first_run and m.button_ids().has("cancel"), "the robing room's maker: Apply and Cancel")
	t.check(hub.wizard != null and hub.player_plan().distance_to(AcademyHub.ROBING_DAIS) < 0.8, "his wizard on the dais")
	# Change the robe and the hat; the preview is him, rebuilt.
	var before := LookData.build_key(hub.wizard.look)
	m.set_key("robe", "forest")
	m.set_key("hat", "wide_fold")
	m.rebuild_now()
	t.eq(String(hub.wizard.look.robe), "forest", "the preview wears the new robe")
	t.eq(WizardLook.hat_of(hub.wizard), "scholar", "and the new hat")
	m.apply()
	t.check(await _until(func() -> bool: return s.state == "hub"), "Apply: back in the academy")
	t.eq(String(AcademySession.saved_look().robe), "forest", "the look is saved")
	t.eq(String(hub.wizard.look.hat), "wide_fold", "his wizard in the hub is the new one")
	t.check(hub.caster != null and hub.magister != null, "and walks again")
	t.check(LookData.build_key(hub.wizard.look) != before, "a different wizard than before")
	# Cancel restores the look exactly.
	s._on_mirror()
	t.check(await _until(func() -> bool: return s.state == "maker" and not s._busy), "the mirror again")
	var kept := LookData.build_key(AcademySession.saved_look())
	s.maker.set_key("robe", "wine")
	s.maker.rebuild_now()
	s.maker.cancel()
	t.check(s.maker != null and s.maker.asking, "Cancel with changes asks first")
	s.maker._answer(true)
	t.check(await _until(func() -> bool: return s.state == "hub"), "Yes: leaves")
	t.eq(LookData.build_key(hub.wizard.look), kept, "Cancel restores the look he had, exactly")
	t.eq(LookData.build_key(AcademySession.saved_look()), kept, "nothing saved")
	# The room sits clear of the academy: no other building's piece inside it.
	var inside: Array = []
	var room := Rect2(AcademyHub.ROBING_X.x + 0.3, AcademyHub.ROBING_Y.x + 0.3, AcademyHub.ROBING_X.y - AcademyHub.ROBING_X.x - 0.6, AcademyHub.ROBING_Y.y - AcademyHub.ROBING_Y.x - 0.6)
	for b in hub.kit.placed:
		if b == null or not is_instance_valid(b) or hub.robing_pieces.has(b):
			continue
		var p := (b as Node3D).global_position
		if room.has_point(Vector2(p.x, -p.z)):
			inside.append(String((b as Node).name))
	t.check(inside.is_empty(), "no other piece inside the robing room: %s" % [inside])
	Loc.apply("en")
	s.queue_free()
	await _steps(3)
	Physique.forced = ""


func test_the_maker_by_keyboard_and_gamepad() -> void:
	var s := AcademySession.start(self, true, "maker")
	await _steps(10)
	var m := s.maker
	t.check(m != null, "--maker: the maker is open")
	t.eq(m.section_id(), "body", "on Body")
	await _key(KEY_E)
	t.eq(m.section_id(), "face", "E: the next section")
	await _key(KEY_Q)
	await _key(KEY_TAB)
	await _key(KEY_TAB)
	await _key(KEY_TAB)
	t.eq(m.section_id(), "robe", "Q back, Tab on: Robe")
	var robe0 := String(m.look.robe)
	await _key(KEY_RIGHT)
	t.check(String(m.look.robe) != robe0, "Right: another robe (%s)" % m.look.robe)
	await _key(KEY_DOWN)
	t.eq(m.row_key(), "trim", "Down: the trim row")
	var trim0 := String(m.look.trim)
	await _key(KEY_D)
	t.check(String(m.look.trim) != trim0, "D: another trim")
	await _key(KEY_Z, true)
	t.eq(String(m.look.trim), trim0, "Ctrl+Z: undone")
	var k0 := LookData.build_key(m.look)
	await _key(KEY_R)
	t.check(LookData.build_key(m.look) != k0, "R: Randomise")
	t.eq(LookData.clean(m.look), m.look, "a valid look")
	# The gamepad alone.
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	t.eq(m.section_id(), "hat", "RB: the next section")
	var hat0 := String(m.look.hat)
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	t.check(String(m.look.hat) != hat0, "d-pad right: another hat")
	await _pad(JOY_BUTTON_X)
	t.eq(String(m.look.hat), hat0, "X: undone")
	for i in 8:
		await _pad(JOY_BUTTON_DPAD_DOWN)
	t.eq(m.row_kind(), "buttons", "down to the buttons")
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	t.eq(String(m.buttons[m.btn][0]), "undo", "across them")
	# The name: typed in its field.
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	t.eq(m.section_id(), "name", "the Name section")
	t.check(m.name_edit != null and m.name_edit.has_focus(), "its field takes the keys")
	m.name_edit.text = "Brannoc Teague"
	await _key(KEY_ENTER)
	t.eq(String(m.look.name), "Brannoc Teague", "the name is his")
	m.rebuild_now()
	var want := LookData.build_key(m.look)
	await _pad(JOY_BUTTON_START)
	t.check(await _until(func() -> bool: return s.state == "hub"), "Start: Apply")
	t.eq(LookData.build_key(AcademySession.saved_look()), want, "the look applied is the one made")
	t.eq(String(AcademySession.saved_look().name), "Brannoc Teague", "with his name")
	s.queue_free()
	await _steps(3)
	Physique.forced = ""


func test_womens_faces_and_names_that_follow_them() -> void:
	# The lead's review: women among the faces, their hair seen under the hat; Randomise names someone new each time.
	var women: Array = []
	for f: String in LookData.options("face"):
		if LookData.womans_face(f):
			women.append(f)
	t.check(women.size() >= 3, "three women's faces (%s)" % [women])
	var names := {}
	var lists: Dictionary = LookData.catalog().names
	for i in 40:
		var l := LookData.random(500 + i)
		var n := String(l.name)
		names[n] = true
		t.check(LookData.generated_name(n) and n.length() <= LookData.NAME_MAX, "random %d: a generated name that fits ('%s')" % [i, n])
		if LookData.womans_face(String(l.face)):
			t.check((lists.first_f as Array).has(n.split(" ")[0]), "random %d: a woman's face, a woman's name ('%s')" % [i, n])
	t.check(names.size() >= 25, "Randomise names someone new (%d names in 40)" % names.size())
	var h := _court()
	var i := 0
	for f: String in women:
		var look := LookData.preset("apprentice", "Elowen Vale")
		look["face"] = f
		look["hair_c"] = "auburn"
		look["beard_c"] = "white"
		var w := _spawn(h, LookData.clean(look), Vector3(i * 2.5, 0, 0))
		i += 1
		var head := String(LookData.head_id(look))
		t.eq(String(w.f.get_meta("own_head", "")), "wizard_" + head, "%s: her own head" % f)
		var tmpl := FineHead.giant_template("wizard_" + head)
		var below := 0
		for c: Array in tmpl.get("cells", []):
			if int(c[1]) < 0 and int(c[11]) == 2:
				below += 1
		t.check(below > 40, "%s: her hair falls below the head (%d cells)" % [f, below])
		var tint := WizardLook.head_tint(LookData.clean(look))
		t.eq(tint.beard_to, tint.hair_to, "%s: her long hair takes the hair's colour, whatever the beard's is" % f)
		t.check(w.f.parts.size() >= 10 and w.hat != null, "%s: a whole wizard, hat and all" % f)
	h.queue_free()
	await _steps(2)
	# In the maker: a generated name is drawn anew by Randomise and follows the face; a typed one is kept.
	var s := AcademySession.start(self, true, "maker")
	await _steps(10)
	var m := s.maker
	m.look["name"] = "Aldric Venn"
	m.randomise()
	t.check(String(m.look.name) != "Aldric Venn" and LookData.generated_name(String(m.look.name)), "Randomise: a new name (%s)" % m.look.name)
	m.set_key("face", "young_narrow")
	m.set_key("face", String(women[0]))
	t.check((lists.first_f as Array).has(String(m.look.name).split(" ")[0]), "a woman's face: the generated name follows (%s)" % m.look.name)
	m.set_section(m.SECTIONS.size() - 1)
	await _steps(2)
	m.name_edit.text = "Nim Hale"
	m._commit_name()
	m.randomise()
	t.eq(String(m.look.name), "Nim Hale", "a name he typed: kept by Randomise")
	s.queue_free()
	await _steps(3)
	Physique.forced = ""


func test_a_designed_wizard_still_chips_tears_cloth_and_severs() -> void:
	var h := _court()
	var look := LookData.preset("hermit", "Odo Fenn")
	look["robe"] = "wine"
	look = LookData.clean(look)
	var w := _spawn(h, look)
	var f := w.f
	await _steps(30)
	t.check(String(f.get_meta("physique", "")) == "human", "drawn in the detailed look, never the blocks")
	# A light edge on the thigh: voxels off, cloth over them torn, flesh under it (never hollow).
	var th: VoxelPart = f.by_name.thighR
	var alive0 := th.alive.duplicate()
	var gt := th.global_transform
	var bz := gt.basis.orthonormalized()
	f.apply_hit(th, {"impulse": 40.0, "type": "edge", "hardness": 0.9, "sharpness": 1.0, "point": gt * Vector3(0.0, 0.0, th.half_ext.z), "dir": -bz.z, "axis": bz.x, "edge": -bz.z, "weapon": true})
	await _steps(3)
	var lost := 0
	var robe_lost := 0
	var cells: PackedInt32Array = th.fine.cells if th.fine.has("cells") else PackedInt32Array()
	var robe_at := {}
	for s in cells.size() / FineBody.CELL:
		if cells[s * FineBody.CELL + 8] == ROBE_PAINT:
			robe_at[Vector3i(cells[s * FineBody.CELL + 3], cells[s * FineBody.CELL + 4], cells[s * FineBody.CELL + 5])] = true
	for i in th.fx.size():
		if alive0[i] and not th.alive[i]:
			lost += 1
			if robe_at.has(Vector3i(th.fx[i], th.fy[i], th.fz[i])):
				robe_lost += 1
	t.check(lost > 0, "the hit takes voxels (%d)" % lost)
	t.check(robe_lost > 0, "the robe over them is torn (%d cloth voxels)" % robe_lost)
	# The forearm comes off as the default wizard's does (test_ordan_wizard_inside: blasted from all round), not at once.
	var fo: VoxelPart = f.arm.L.fore
	var n0 := fo.alive_count
	var k := 0
	while not fo.severed and k < 16:
		fo.hp = 1000.0
		var side := (fo.global_position - f.torso.global_position)
		side.y = 0.0
		side = side.normalized().rotated(Vector3.UP, float(k) * 2.4)
		var p := fo.global_position + side * (maxf(fo.half_ext.x, fo.half_ext.z) + 0.02)
		f.apply_hit(fo, {"impulse": 30.0, "type": "blunt", "hardness": 0.6, "point": p, "dir": -side, "blast": p, "blast_r": 0.14, "blast_power": 40.0, "blast_radius": 1.0})
		k += 1
		await _steps(3)
	t.check(fo.severed, "a designed wizard's forearm comes off (%d of %d voxels left, %d blasts)" % [fo.alive_count, n0, k])
	t.check(k >= 2, "in stages, not one blow (%d)" % k)
	t.check(not f.torso.severed and not f.head.severed, "his trunk and head stay")
	h.queue_free()
	await _steps(2)
	Physique.forced = ""


func test_every_line_of_the_maker_is_in_every_language() -> void:
	var lines: Array = []
	for sct: Array in LookMaker.SECTIONS:
		lines.append(String(sct[1]))
		for r: Array in sct[2]:
			lines.append(String(r[1]))
	for id in ["randomise", "undo", "apply", "cancel", "done"]:
		lines.append(LookMaker.button_label(id))
	for key: String in LookData.SHAPES:
		for id in LookData.options(key):
			lines.append(LookData.label(key, String(id)))
	for id in LookData.preset_ids():
		lines.append(LookData.preset_label(String(id)))
	lines.append_array(["Presets", "The Robing Room", "You can change your look at any time in the Robing Room.",
		"Leave without applying?", "Yes", "No", "Start", "Continue", "Settings", "Quit", "Quit to the title",
		"Leave the duel? It counts as a loss.", "Arrive where I left", "Change your look"])
	var missing: Array = []
	for code: String in CODES:
		var path := "res://i18n/catalog.json" if code == "en" else "res://i18n/%s.json" % code
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		for l: String in lines:
			if not (d is Dictionary and (d as Dictionary).has(l) and (code == "en" or String(d[l]).strip_edges() != "")):
				missing.append("%s:%s" % [code, l])
	t.check(missing.is_empty(), "no line missing (%d lines x 16): %s" % [lines.size(), missing.slice(0, 8)])
