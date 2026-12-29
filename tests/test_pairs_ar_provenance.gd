extends "res://tests/pair_robe_kit.gd"
## Check a moving creature and a defending opponent using the same live witnesses as AP.


func test_dusk_spire_bolt_credit() -> void:
	var witness := preload("res://tests/test_pairs_ap_provenance.gd").new()
	witness.t = t
	add_child(witness)
	await witness._bolt_credit("dusk_spire")
	witness.queue_free()


func test_dusk_spire_ward_credit() -> void:
	var witness := preload("res://tests/test_pairs_ap_provenance.gd").new()
	witness.t = t
	add_child(witness)
	await witness._guarded_credit("dusk_spire")
	witness.queue_free()


func test_ar_cushion_bolt_credit() -> void:
	var witness := preload("res://tests/test_pairs_ap_provenance.gd").new()
	witness.t = t
	add_child(witness)
	await witness._bolt_credit("ar_cushion")
	witness.queue_free()


func test_ar_cushion_ward_credit() -> void:
	var witness := preload("res://tests/test_pairs_ap_provenance.gd").new()
	witness.t = t
	add_child(witness)
	await witness._guarded_credit("ar_cushion")
	witness.queue_free()


func test_hopvine_bolt_credit() -> void:
	var witness := preload("res://tests/test_pairs_ap_provenance.gd").new()
	witness.t = t
	add_child(witness)
	await witness._bolt_credit("hopvine")
	witness.queue_free()


func test_hopvine_ward_credit() -> void:
	var witness := preload("res://tests/test_pairs_ap_provenance.gd").new()
	witness.t = t
	add_child(witness)
	await witness._guarded_credit("hopvine")
	witness.queue_free()


func test_ar_seam_bolt_credit() -> void:
	var witness := preload("res://tests/test_pairs_ap_provenance.gd").new()
	witness.t = t
	add_child(witness)
	await witness._bolt_credit("ar_seam")
	witness.queue_free()


func test_ar_seam_ward_credit() -> void:
	var witness := preload("res://tests/test_pairs_ap_provenance.gd").new()
	witness.t = t
	add_child(witness)
	await witness._guarded_credit("ar_seam")
	witness.queue_free()


func test_red_lens_bolt_credit() -> void:
	var witness := preload("res://tests/test_pairs_ap_provenance.gd").new()
	witness.t = t
	add_child(witness)
	await witness._bolt_credit("red_lens")
	witness.queue_free()


func test_red_lens_ward_credit() -> void:
	var witness := preload("res://tests/test_pairs_ap_provenance.gd").new()
	witness.t = t
	add_child(witness)
	await witness._guarded_credit("red_lens")
	witness.queue_free()


func test_ar_bigfoot_bolt_credit() -> void:
	var witness := preload("res://tests/test_pairs_ap_provenance.gd").new()
	witness.t = t
	add_child(witness)
	await witness._bolt_credit("ar_bigfoot")
	witness.queue_free()


func test_ar_bigfoot_ward_credit() -> void:
	var witness := preload("res://tests/test_pairs_ap_provenance.gd").new()
	witness.t = t
	add_child(witness)
	await witness._guarded_credit("ar_bigfoot")
	witness.queue_free()
