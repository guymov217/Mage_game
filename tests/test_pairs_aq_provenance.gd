extends "res://tests/pair_robe_kit.gd"
## Check a moving creature and a defending opponent using the same live witnesses as AP.


func test_balloon_bolt_credit() -> void:
	var witness := preload("res://tests/test_pairs_ap_provenance.gd").new()
	witness.t = t
	add_child(witness)
	await witness._bolt_credit("balloon")
	witness.queue_free()


func test_balloon_ward_credit() -> void:
	var witness := preload("res://tests/test_pairs_ap_provenance.gd").new()
	witness.t = t
	add_child(witness)
	await witness._guarded_credit("balloon")
	witness.queue_free()


func test_pinweight_bolt_credit() -> void:
	var witness := preload("res://tests/test_pairs_ap_provenance.gd").new()
	witness.t = t
	add_child(witness)
	await witness._bolt_credit("pinweight")
	witness.queue_free()


func test_pinweight_ward_credit() -> void:
	var witness := preload("res://tests/test_pairs_ap_provenance.gd").new()
	witness.t = t
	add_child(witness)
	await witness._guarded_credit("pinweight")
	witness.queue_free()


func test_wrench_bolt_credit() -> void:
	var witness := preload("res://tests/test_pairs_ap_provenance.gd").new()
	witness.t = t
	add_child(witness)
	await witness._bolt_credit("wrench")
	witness.queue_free()


func test_wrench_ward_credit() -> void:
	var witness := preload("res://tests/test_pairs_ap_provenance.gd").new()
	witness.t = t
	add_child(witness)
	await witness._guarded_credit("wrench")
	witness.queue_free()


func test_wand_scale_bolt_credit() -> void:
	var witness := preload("res://tests/test_pairs_ap_provenance.gd").new()
	witness.t = t
	add_child(witness)
	await witness._bolt_credit("wand_scale")
	witness.queue_free()


func test_wand_scale_ward_credit() -> void:
	var witness := preload("res://tests/test_pairs_ap_provenance.gd").new()
	witness.t = t
	add_child(witness)
	await witness._guarded_credit("wand_scale")
	witness.queue_free()


func test_scale_vertigo_bolt_credit() -> void:
	var witness := preload("res://tests/test_pairs_ap_provenance.gd").new()
	witness.t = t
	add_child(witness)
	await witness._bolt_credit("scale_vertigo")
	witness.queue_free()


func test_scale_vertigo_ward_credit() -> void:
	var witness := preload("res://tests/test_pairs_ap_provenance.gd").new()
	witness.t = t
	add_child(witness)
	await witness._guarded_credit("scale_vertigo")
	witness.queue_free()


func test_sundial_bolt_credit() -> void:
	var witness := preload("res://tests/test_pairs_ap_provenance.gd").new()
	witness.t = t
	add_child(witness)
	await witness._bolt_credit("sundial")
	witness.queue_free()


func test_sundial_ward_credit() -> void:
	var witness := preload("res://tests/test_pairs_ap_provenance.gd").new()
	witness.t = t
	add_child(witness)
	await witness._guarded_credit("sundial")
	witness.queue_free()
