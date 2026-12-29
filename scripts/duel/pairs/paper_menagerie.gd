extends "res://scripts/duel/pairs/menagerie_draw.gd"
## The real beast moves and can be stopped during the reveal. Its shell
## peels away on the living object's clock even for a late hatch or Rune.


func _marks(out: Array) -> void:
	super(out)
	if ticket.is_empty() or retired:
		return
	var fold_s := Tuning.f("combo.chaos.beast_fold_s")
	var card: Dictionary = ticket.tickets[0]
	for c: Node in _live_plays():
		for animal: Node3D in _owned(c):
			var since := age-float(seen_at.get(animal.get_instance_id(),age))
			if since>fold_s*1.82 or ("exposed" in animal and not animal.exposed):
				continue
			var u := smoothstep(0.0,fold_s,since)
			var d := flat_aim()
			if "face" in animal and animal.face is Vector3 and not animal.face.slide(UP).is_zero_approx():
				d = animal.face.slide(UP).normalized()
			var x := d.cross(UP)
			var center := animal.global_position
			if "until" in animal and not "crane" in animal:
				center += UP*0.33
			var tint := Die.color(card.hint).lerp(Die.color(card.id),smoothstep(fold_s,fold_s*1.53,since))
			if u<1.0:
				_crease(out,center,d,u,PLUM.lerp(PINK,u))
			for j in 7:
				var t := j/6.0
				var spin := TAU*t+(0.0 if quiet else since*9.41)
				var delta := x*cos(spin)+UP*sin(spin)
				var p := center-d*(0.14+t*0.46)+delta*(0.17+0.15*u)
				Etch.line(out,p,p-d*0.122+UP*0.093,0.055,tint if j%2 else PINK)
