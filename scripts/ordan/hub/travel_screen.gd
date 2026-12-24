extends CanvasLayer
## An illuminated travel page above the outgoing world, owned by the
## persistent session. No timers tied to combat, RNG, input or audio.
const Landscape = preload("res://scripts/ordan/hub/travel_landscape.gd")
const BRASS := Color("f1bd70")
const PAPER := Color("fff1d3")
const SKY := Color("b9d3eb")
const PAGES := {
	"lamp": ["The Library", "Nera lost a page. Its ink is still moving."],
	"night_river": ["Nera's night watch", "Ink is leaking onto my map. Block the stream!"],
	"night_wing": ["Nera's night watch", "Steam lifts the paper. Wind sends it home."],
	"seed": ["Greenhouse", "Liri found ink in the water. Save her last seedling."],
	"dial": ["The observatory", "The rod is awake. The dial is not."],
	"lift": ["The floating type", "The missing letter weighs as much as the wall."],
	"snake": ["The living atlas", "The letters stir. One line has fangs."],
	"seal": ["The sealed atlas", "The keeper is trapped between two pages."],
	"orbit": ["The living atlas", "Stars spill from the torn map."],
	"atlas": ["The living atlas", "Burn the red bookmark with a Fire Bolt."],
	"bones": ["The bone bird", "The bird wants to fly home. Most of it is missing."],
	"leech": ["The ink vault", "Something is drinking the light from your wand."],
	"koi": ["Golden koi", "Guide the koi through the arch of pearls."],
	"sluice": ["The ink sluice", "A buried sluice stands between you and the first letter."],
	"eater": ["The ink vault", "Even the last lantern has a shadow."],
	"whale": ["The ink vault", "Seal all but one pool with Ice Bolts."],
	"eyes": ["The dreaming eye", "A sealed letter sleeps behind the eye. The moth has the key."],
	"moth": ["The Moth Hall", "The ink is alive. Finish each glyph before the moth feeds."],
	"loom": ["The silk loom", "The silk archive has gone dark."],
	"mother": ["Mother of Moths", "Crack the glass with two Earth Bolts."],
	"pulse": ["The clockwork heart", "Three hearts beat. Only one of them is there."],
	"echo": ["The Mirror Hall", "The hall remembers every spell. Listen for the echo."],
	"chimes": ["The missing hour", "The bells rang before the clock stopped. Undo their song."],
	"toad": ["The Mirror Hall", "The toad swallowed the missing hour. Watch the jar."],
	"double": ["The Mirror Hall", "The double will copy three spells. Break its rhythm."],
	"pipes": ["The silent organ", "Every pipe has its own bell. Only one pair agrees."],
	"bell": ["Living Bell", "Freeze the gold ball with an Ice Bolt."],
	"quill": ["The enchanted quill", "The quill is thirsty. Its page stays white."],
	"lecturer": ["The Forgotten Lecturer", "Copy the glyph and fire at the teacher before time runs out."],
	"jar": ["The observatory", "The storm in the jar sleeps until moonlight finds it."],
	"academy": ["The Academy", "Follow the gold star. Talk to the students with E."],
	"library": ["The Library", "Dry nearby drops before they merge."],
	"greenhouse": ["Greenhouse", "Thorns! Ward or sidestep."],
	"observatory": ["The observatory", "Frost a mirror with Ice to stop reflections."],
	"maker": ["The Robing Room", "Change your robe, your hat and your face. It costs nothing."],
	"rector": ["Academy Rector", "Hold your Ward and draw the counter glyph before the Bolt hits."],
	"duel": ["Duel", "Lower your Ward to cast."],
	"practice": ["Free practice", "Cast two different glyphs to compare their order."],
	"league": ["Duel hall", "In different groups? Play together in a private room."],
	"trials": ["Academy trials", "A Bolt travels far. A Burst hits nearby targets."],
	"coop": ["Co-op", "Fallen allies return after each wave."],
	"storm": ["The observatory", "Hold fire. Ice drains a charge."],
	"lesson": ["First lesson", "A Bolt travels far. A Burst hits nearby targets."],
}
## The corridor before a fight past the first chapter tells the story of that page (TrialView.story), never what to cast.
const STORY_BEAT := {"greenhouse":5,"observatory":8,"storm":10,"snake":12,"orbit":14,"atlas":15,"leech":17,"eater":19,"whale":20,
	"moth":22,"mother":24,"echo":26,"toad":28,"double":29,"bell":31,"lecturer":33}
const Pages = preload("res://scripts/creatures/trial_view.gd")
const ART := {"lamp":"library","night_river":"library","night_wing":"library","seed":"greenhouse","dial":"observatory","jar":"observatory",
		"lift":"atlas","snake":"atlas","seal":"atlas","orbit":"atlas",
		"bones":"ink","leech":"ink","sluice":"ink","eater":"ink","whale":"ink","koi":"ink",
		"eyes":"moth","moth":"moth","loom":"moth","mother":"moth",
		"pulse":"mirror","echo":"mirror","chimes":"mirror","toad":"mirror","double":"mirror",
		"pipes":"lecture","bell":"lecture","quill":"lecture","lecturer":"lecture","rector":"lecture",
		"trials":"duel","coop":"league","storm":"observatory","lesson":"practice"}
var place := "academy"
var page := Control.new()
var _age := 0.0
var _last := -1.0


static func for_match(options: Dictionary) -> String:
	if options.get("coop", false):
		return "coop"
	if options.get("school_lab", false):
		return "practice"
	return "duel"


static func caption(where: String) -> String:
	if where == "rector":
		return "The chalk falls silent. The head of the Academy is waiting."
	return Pages.story(STORY_BEAT[where]) if STORY_BEAT.has(where) else String(PAGES[where][1])


func _ready() -> void:
	layer = 123
	process_mode = Node.PROCESS_MODE_ALWAYS
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.draw.connect(_paint)
	add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Only a cold entry from the application root precedes the session's
## language setup. A normal room transfer must keep the current locale.
func enter_from_boot(host: Node, destination: String) -> void:
	Loc.apply()
	await enter(host, destination)


## The caller can await this before its synchronous scene build. A finished
## tween alone is too early, as it runs before the compositing pass.
func enter(host: Node, destination: String, seconds := 0.0) -> void:
	place = destination if PAGES.has(destination) else "academy"
	host.add_child(self)
	if seconds > 0.0:
		page.modulate.a = 0.0
		var fade := create_tween().set_ignore_time_scale(true)
		fade.tween_property(page,"modulate:a",1.0,seconds).set_trans(Tween.TRANS_SINE)
		await fade.finished
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw


func leave(seconds := 0.22) -> Tween:
	var fade := create_tween().set_ignore_time_scale(true)
	fade.tween_property(page,"modulate:a",0.0,seconds).set_trans(Tween.TRANS_SINE)
	fade.tween_callback(queue_free)
	return fade


func _process(dt: float) -> void:
	_age += minf(dt,0.05)
	if _age-_last >= 1.0/30.0:
		_last = _age
		page.queue_redraw()


func _star(at: Vector2, r: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 8:
		var k := 1.0 if i%2 == 0 else 0.28
		points.append(at+Vector2.UP.rotated(PI*i*0.25)*r*k)
	page.draw_colored_polygon(points,color)


func _seal(p: Vector2, t: float) -> void:
	for i in 2:
		page.draw_arc(p,26+i*8,t*0.5+i*PI,t*0.5+PI*1.53+i*PI,48,Color(BRASS,0.75),1.4,true)
	for i in 12:
		var d := Vector2.RIGHT.rotated(i*TAU/12)
		page.draw_line(p+d*38,p+d*(44 if i%3==0 else 40),BRASS,1.3,true)
	_star(p,21+1.5*sin(3*t),BRASS)
	_star(p,10,PAPER)
	_star(p+Vector2.RIGHT.rotated(t*0.5+PI)*34,5,PAPER)


func _paint() -> void:
	var bounds := page.size
	if bounds.x < 1 or bounds.y < 1:
		return
	var canvas := Vector2(1600,900)
	var fit := minf(bounds.x/1600,bounds.y/900)
	var full := maxf(bounds.x/1600,bounds.y/900)
	var offset := (bounds-canvas*full)*0.5
	# Keep the towers on the right edge of narrow windows.
	offset.x *= 1.38
	page.draw_set_transform(offset,0,Vector2.ONE*full)
	Landscape.paint(page,ART.get(place,place),_age)
	# The foreground always fits inside the visible rectangle.
	page.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	var w := bounds.x
	var h := bounds.y
	var left := maxf(86*fit,w*0.074)
	var center := h*0.49
	var face := HubFonts.face(true)
	var body := HubFonts.face(false)
	var row: Array = PAGES[place]
	var heading := Loc.t(row[0])
	var tip := Loc.t(caption(place))
	var limit := minf(644*fit,w*0.43)
	var px := maxi(1,HubFonts.size_for(82*fit))
	var width := face.get_string_size(heading,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	px = maxi(1,int(px*minf(1.0,limit/maxf(1.0,width))))
	var baseline := center-px*0.05
	var small := maxi(1,roundi(24*fit))
	var tint := Color(BRASS,0.52)
	var edge := 40*fit
	for corner in [Vector2(edge,edge),Vector2(w-edge,edge),Vector2(edge,h-edge),Vector2(w-edge,h-edge)]:
		var inward: Vector2 = (bounds*0.5-corner).sign()
		for dir in [Vector2(inward.x,0),Vector2(0,inward.y)]:
			page.draw_line(corner+dir*fit*9,corner+dir*fit*70,tint,1.3*fit,true)
		_star(corner,6*fit,BRASS)
	var y := baseline-98*fit
	_star(Vector2(left+10*fit,y-7*fit),10*fit,BRASS)
	page.draw_string(face,Vector2(left+34*fit,y),'O R D A N',HORIZONTAL_ALIGNMENT_LEFT,-1,small,BRASS)
	page.draw_string(face,Vector2(left,baseline),heading,HORIZONTAL_ALIGNMENT_LEFT,-1,px,PAPER)
	var divider := Vector2(left,baseline+34*fit)
	page.draw_line(divider,divider+Vector2(209*fit,0),tint,1.5*fit,true)
	_star(divider+Vector2(222*fit,0),6*fit,BRASS)
	page.draw_multiline_string(body,divider+Vector2(0,50*fit),tip,HORIZONTAL_ALIGNMENT_LEFT,
			limit,HubFonts.size_for(30*fit),3,SKY)
	var pos := Vector2(w-left-25*fit,h-106*fit)
	page.draw_set_transform(pos,0,Vector2.ONE*fit)
	_seal(Vector2.ZERO,_age*2.3)
	page.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	var status := Loc.t("Loading")
	var size_px := HubFonts.size_for(24*fit)
	var text_w := body.get_string_size(status,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px).x
	page.draw_string(body,pos+Vector2(-66*fit-text_w,7*fit),status,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px,PAPER)
