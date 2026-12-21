extends Node
const Kit := preload("res://tests/duel_c_kit.gd")
const Lab := preload("res://scripts/duel/school_bolt.gd")
const Fields := preload("res://scripts/duel/double_force.gd")
const LAB := {"mode":"bot","party":true,"school_lab":true,"probe":true,"clear_lane":true,
	"round_s":120.0,"final_test_at_s":110.0}
var t


func _hit(lab:Lab,id:String,at:Vector3,body:Fighter=null,guard:=false) -> void:
	var p:=SolidPieces.Piece.new()
	p.caster=lab.duel.wizard(0).f
	p.ward_hit=guard
	var hit:={"first":true,"at":at,"body":body!=null,"part":body.torso if body else null,
			"fighter":body,"normal":Vector3.UP,"dir":Vector3.FORWARD}
	var budget:={"double":true,"used":false,"reverse":false,"effects":{id:1.0}}
	lab._impact(p,hit,budget)
	lab._impact(p,hit,budget)


func test_magnet_collects_visible_metal_only() -> void:
	var m:=Kit.start(self,LAB)
	t.check(await Kit.fight(self,m),"lab")
	await Kit.steps(self,48)
	var lab:Lab=m.court.get_node("PartyMagic").lab
	var origin:=Vector3(5,1.2,-2.75)
	var pieces: Array[SolidPieces.Piece]=[]
	for i in 7:
		var p:=m.court.solid.spawn({"school":"metal","pos":origin+Vector3(1.15,0,0.075*i),"cls":"metal","form":"bolt","draw":false})
		p.state=SolidPieces.REST
		p.cls="stone" if i==0 else "metal"
		p.vel=Vector3.ZERO
		p.energy=i==1
		pieces.append(p)
	_hit(lab,"metal",origin,null,true)
	t.check(lab.forces==null,"Ward stops entire magnet")
	_hit(lab,"metal",origin)
	var field:Fields=lab.forces
	t.eq(field.fields.size(),1,"one paid field")
	var row:Dictionary=field.fields[0]
	field._tick(row,0.08)
	t.eq(row.props.size(),0,"telegraph before attraction")
	field._tick(row,0.21)
	t.eq(row.props.size(),4,"four loose pieces at most")
	t.check(pieces[0].vel==Vector3.ZERO and pieces[1].vel==Vector3.ZERO and pieces[6].vel==Vector3.ZERO,"stone, energy and fifth metal untouched")
	for i in range(2,6):
		var p:=pieces[i]
		t.check(p.vel.x<0 and p.vel.length()<=3.601 and p.hits==1,"spare metal pulled but unarmed")
	_hit(lab,"metal",origin)
	t.eq(field.fields.size(),1,"no stacking")
	_hit(lab,"lightning",origin)
	t.eq(field.fields.size(),0,"lightning releases the lodestone")
	await Kit.close(self,m)


func test_escapable_fields_and_one_control_gate() -> void:
	var m:=Kit.start(self,LAB)
	t.check(await Kit.fight(self,m),"lab")
	m.wizard(0).f.teleport(Vector3(6,0,3),true)
	m.wizard(1).f.teleport(Vector3(6,0,-1.5),true)
	await Kit.steps(self,60)
	var lab:Lab=m.court.get_node("PartyMagic").lab
	var b:=m.wizard(1).f
	var here:=b.torso.global_position
	_hit(lab,"gravity",here+Vector3.BACK*4.8)
	var field:Fields=lab.forces
	field._tick(field.fields[0],0.46)
	t.check(lab.ready_at.is_empty(),"sidestep the heavy fall")
	_hit(lab,"gravity",here+Vector3.FORWARD*1.5)
	var gravity:Dictionary=field.fields[0]
	t.check(lab._clear(gravity.at,here),"clear approach in the duelling lane")
	field._tick(gravity,0.1)
	t.check(lab.ready_at.is_empty(),"windup before gravity")
	field._tick(gravity,0.46)
	t.check(lab.ready_at.has(1) and gravity.spent,"gravity moves the target once")
	var previous:=lab.ready_at.duplicate()
	_hit(lab,"levitation",here)
	field._tick(field.fields.back(),0.2)
	t.eq(lab.ready_at,previous,"no new displacement during immunity")
	for id in ["animation","time","nature","beasts","necromancy","metal"]:
		_hit(lab,id,here)
	t.eq(field.fields.size(),Fields.LIMIT,"limited live fields")
	m.forfeit(0)
	field._physics_process(0.1)
	t.check(field.fields.is_empty(),"clear at verdict")
	await Kit.close(self,m)


func test_swarm_warns_even_when_arriving_during_an_old_stroke() -> void:
	var m:=Kit.start(self,LAB)
	t.check(await Kit.fight(self,m),"lab")
	await Kit.steps(self,48)
	var lab:Lab=m.court.get_node("PartyMagic").lab
	var b:=m.wizard(1).f
	var ci:CasterInput=m.inputs[1]
	ci.press(ci.wand_hand())
	ci._t0=ci.now()-1.12
	_hit(lab,"beasts",b.torso.global_position,b)
	var field:Fields=lab.forces
	var row:Dictionary=field.fields[0]
	field._tick(row,0.02)
	t.check(ci.drawing and not row.spent and row.has("warned"),"existing stroke receives a fresh warning")
	row.warned=m.clock-0.45
	field._tick(row,0.47)
	t.check(ci.drawing and not row.spent,"half a second to finish the stroke or dodge")
	row.warned=m.clock-0.54
	field._tick(row,0.56)
	t.check(row.spent and not ci.drawing,"one forced release after the warning")
	await Kit.close(self,m)


func test_polarity_and_chaos_stay_in_budget() -> void:
	var m:=Kit.start(self,LAB)
	t.check(await Kit.fight(self,m),"lab")
	await Kit.steps(self,48)
	var lab:Lab=m.court.get_node("PartyMagic").lab
	var b:=m.wizard(1).f
	var a:=m.wizard(0).f
	var here:=b.torso.global_position
	_hit(lab,"time",here)
	var field:Fields=lab.forces
	for id in ["alchemy","size","space","arcane","chaos"]:
		for polarity in [false,true]:
			var axis:=Vector3.FORWARD if not polarity else Vector3.BACK
			var v:=field.resolve(id,a,b,b.torso,here,axis,0.78,polarity,2314)
			t.check(v.is_finite() and v.length()<=float(lab.cfg.dv_mps)*0.78+0.0001,id+" shared budget")
			if id=="alchemy" or id=="size":
				t.check(v.y>0 if (polarity==(id=="alchemy")) else v.y<0,id+" clear inverse")
	await Kit.close(self,m)
