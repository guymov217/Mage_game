extends Node
## docs/style/hud_hub.md A11. Exercise the same preference broadcast that
## Settings uses while the scene is paused, plus saved choices on a fresh HUD.

const Kit := preload("res://tests/duel_c_kit.gd")

var t


func _switch(mode: String) -> void:
	get_tree().call_group(&"ordan_motion_preferences", "set_motion_preference", mode)


func test_low_focus_keeps_a_still_warning_without_changing_the_hand() -> void:
	var before: Variant = Save.get_value("settings", {})
	Save.set_value("settings", {"camera_motion": "normal", "color_vision": "contrast"})
	var pool := ManaPool.new()
	var h := OrdanHud.attach(self, pool)
	h.set_process(false)
	var rest: Rect2 = h.rects().focus
	var low := Tuning.f("focus.low_tremor_below")
	pool.focus = low * 0.25
	h.tick(0.0)
	var penalty := pool.tremor_amplitude()
	t.check(penalty > 0.0 and h.rects().focus != rest, "low focus normally shakes the bar")
	t.check(h._warning_points(rest, "focus").is_empty(), "no duplicate warning in normal motion")
	_switch("reduced")
	var mark := h._warning_points(rest, "focus")
	t.eq(h.rects().focus, rest, "the live choice immediately settles the focus bar")
	await get_tree().process_frame
	t.eq(pool.tremor_amplitude(), penalty, "the actual stroke penalty is untouched")
	if t.check(mark.size() == 3, "a stationary chevron replaces the tremor"):
		t.check(is_equal_approx(mark[1].x, rest.position.x + rest.size.x * low / Tuning.f("focus.max")), "points to the recovery threshold")
		for p: Vector2 in mark:
			t.check(p.y > rest.end.y and get_viewport().get_visible_rect().has_point(p), "clear of both bars and on screen")
	pool.focus = 0.0
	_switch("off")
	h.tick(0.61)
	t.eq(h.rects().focus, rest, "no drift even when exhausted")
	t.eq(h._warning_points(rest, "focus"), mark, "a zero-length fill still warns in the same place")
	t.eq(Save.get_value("settings", {}).get("color_vision"), "contrast", "independent palette preference")
	pool.focus = low
	h.tick(0.01)
	t.check(h._warning_points(rest, "focus").is_empty(), "the chevron clears on recovery")
	_switch("normal")
	pool.focus = 0.0
	h.tick(0.05)
	t.check(h.rects().focus != rest, "normal tremor returns without rebuilding the scene")
	h.queue_free()
	Save.set_value("settings", before)
	await get_tree().process_frame


func test_saved_motion_keeps_duel_clock_cost_and_result_readable() -> void:
	var before: Variant = Save.get_value("settings", {})
	Save.set_value("settings", {"camera_motion": "off"})
	var m := Kit.start(self, {"round_s": 30.0, "final_test_at_s": 20.0})
	var reached_bow := await Kit.wait_phase(self, m, "bow", 240)
	Save.set_value("settings", before)
	if not t.check(reached_bow, "the court reached its opening bow"):
		await Kit.close(self, m)
		return
	var h: OrdanHud = m.court.hud
	h.set_process(false)
	var dial: Rect2 = h.rects().dial
	t.check(h.reduce_motion and h._dial_scale() == 1.0, "saved choice prevents the opening zoom")
	h.tick(float(Tuning.arr("hud.dial_start")[1]) + 0.01)
	t.eq(h.rects().dial, dial, "no size jump as the bell ends")
	await Kit.fight(self, m)
	m.set_physics_process(false)
	var cs: Caster = m.casters[0]
	cs.set_physics_process(false)
	cs.pool.mana = 5.0
	cs.preview = {"cost": 25.0, "debt": 20.0, "perfect": false}
	h.tick(Tuning.f("hud.fade_in_s") + 0.05)
	var marker := h._warning_points(h._quill_rect(), "mana")
	await get_tree().process_frame
	t.check(marker.size() == 3 and h.visible_elements().has("quill"), "low mana has a visible still warning")
	var hz := Tuning.f("hud.low_pulse_hz")
	h.tick((floorf(h.t * hz) + 1.75) / hz - h.t)
	t.eq(h._quill_tip_alpha(0.7), 0.7, "even at the usual dimmest phase, keep the opacity")
	_switch("normal")
	t.check(h._quill_tip_alpha(0.7) < 0.4, "the normal low-mana pulse can be restored live")
	_switch("reduced")
	cs.pool.mana = 0.0
	h.tick(0.5 / hz)
	t.eq(h._quill_tip_alpha(0.7), 0.7, "reduced also keeps the quill steady")
	t.eq(h._warning_points(h._quill_rect(), "mana"), marker, "the marker survives empty mana")
	t.check(cs.preview.debt == 20.0 and cs.pool.mana == 0.0, "the debt preview and actual pool are unchanged")
	cs.preview = {}
	cs.pool.mana = Tuning.f("hud.low_mana")
	h.tick(0.01)
	t.check(h._warning_points(h._quill_rect(), "mana").is_empty(), "the marker clears at the threshold")
	m.clock = 19.4
	t.check(h.dial_numeral() == 1 and h.dial_alpha() == 1.0, "urgent final-test countdown retained")
	m._set_phase("over")
	h._on_round_ended({"cause": "draw", "winner_slot": -1})
	h.tick(0.01)
	var verdict: Rect2 = h.rects().caption
	h.tick(Tuning.f("hud.fade_s"))
	t.eq(h.rects().dial, dial, "the clock is anchored through the result")
	t.check(h.caption.visible and h.rects().caption == verdict, "the verdict stays readable in place")
	_switch("normal")
	t.check(h.rects().dial.size.y > dial.size.y, "the normal finish zoom is available")
	_switch("off")
	t.eq(h.rects().caption, verdict, "a paused switch repositions the verdict immediately")
	await Kit.close(self, m)
