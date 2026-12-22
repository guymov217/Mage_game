extends Node
## Compare cold wizard and mixed catalogs with the actual body and palette.
## Keep the gate independent of any wizard or beast built by earlier suites.
var t


func test_wizard_first_preserves_its_exact_build_when_a_giant_joins() -> void:
	var prior := FineBody._tpl
	var full := FineBody._full_catalog
	var parsed := FineBody._parsed
	var style := Physique.forced
	FineBody._tpl = {}
	FineBody._full_catalog = false
	FineBody._parsed = {}
	var room := Node3D.new()
	add_child(room)
	Wizard.stage(room, true)
	var w := Wizard.spawn(room, Vector3.ZERO, Vector3.RIGHT, Color("385b82"), 0)
	var key := w.f.build_pref
	var first := FineBody.for_build(key)
	var torso := FineBody.part_data(key, "torso")
	t.check(key.begins_with("adept~") and FineBody.is_wizard(key), "palette variant used for an actual wizard")
	t.check(w.f.torso.fine.has("cells") and not torso.is_empty(), "full fine body under the robe")
	t.check(w.f._outline(w.f.torso) != null, "live torso outline available")
	t.check(not FineBody._full_catalog and not first.builds.has("hero"), "no gladiator cells at wizard spawn")
	t.check(is_same(first, FineBody.dimensions()), "outline, wounds and armour use the loaded grid")
	var next := FineBody.for_build("cyclops")
	t.check(FineBody._full_catalog and next.builds.has("cyclops"), "a giant can follow a wizard")
	t.check(is_same(next, FineBody.template()), "the full API is cached")
	t.check(FineBody._same_grid(first, next), "both shipped files have matching grid dimensions")
	t.check(is_same(first.builds.get(key), next.builds.get(key)), "no palette replacement or regenerated wizard")
	t.check(is_same(torso, FineBody.part_data(key, "torso")), "the existing packed arrays survive")
	t.eq(WizardLook.build_of(w), key, "matching palette retains its identifier")
	room.free()
	Physique.forced = style
	FineBody._tpl = prior
	FineBody._full_catalog = full
	FineBody._parsed = parsed


func test_complete_template_includes_old_builds_and_wizards() -> void:
	var catalog := FineBody.template()
	for id in FineBody.BUILDS + FineBody.GIANTS:
		t.check(catalog.builds.has(id) and not FineBody.is_wizard(id), "original build %s" % id)
	for id in WizardLook.identities():
		t.check(catalog.builds.has(id) and FineBody.is_wizard(id), "wizard build %s" % id)
	t.check(not FineBody._same_grid({"res":3, "margin":10, "na":32}, catalog), "incompatible resolutions rejected")
	t.check(not FineBody._same_grid({"res":2, "margin":8, "na":32}, catalog), "incompatible margins rejected")
	t.check(not FineBody._same_grid({"res":2, "margin":10, "na":64}, catalog), "incompatible angular grids rejected")
	t.check(FineBody.part_data("missing", "torso").is_empty(), "unknown build still returns no geometry")
