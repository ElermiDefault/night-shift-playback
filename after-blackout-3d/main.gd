extends Node3D

# Each walkable square is 3m wide. Coordinates are (column,row), north is -Z.
const MAP := [
	"###########",
	"#....E....#",
	"#.###.###.#",
	"#.........#",
	"#.#.###.#.#",
	"#A#.....#B#",
	"#.#.###.#.#",
	"#.........#",
	"#.###.###.#",
	"#....S....#",
	"###########"
]
const CELL := 3.0
const SPAWN := Vector2i(5,9)
const EXIT := Vector2i(5,1)
const POWER := [Vector2i(1,5),Vector2i(9,5)]
const PATROL := [Vector2i(3,7),Vector2i(5,7),Vector2i(7,7),Vector2i(9,7),Vector2i(9,3),Vector2i(5,3),Vector2i(1,3),Vector2i(1,7)]
const WALK_HEARING := 4.1
const RUN_HEARING := 11.0
const CROUCH_HEARING := 1.45
const RELAY_HEARING := 10.0
const BEAM_RANGE := 12.0
const BEAM_ANGLE := 24.0
const FONT = preload("res://assets/StationSans.otf")
var player: CharacterBody3D
var enemy: CharacterBody3D
var camera: Camera3D
var beam: SpotLight3D
var fill: SpotLight3D
var orient: OmniLight3D
var enemy_voice: AudioStreamPlayer3D
var voice_base := -9.0
var breath: AudioStreamPlayer
var creature_torso: Node3D
var creature_head: Node3D
var audio_caption: Label
var caption_enabled := false
var caption_time := 0.0
var last_caption := ""
var last_cue_distance := 0.0
var last_cue_muffled := false
var noise_position := Vector3.ZERO
var noise_radius := 0.0
var noise_time := 0.0
var noise_serial := 0
var heard_serial := -1
var listen_time := 0.0
var patrol_wait := 0.0
var enemy_speed := 0.0
var chase_time := 0.0
var last_seen := Vector3.ZERO
var seen_meter := 0.0
var encounter_cues := 0
var enemy_beat := 0
var floor_lights: Array[OmniLight3D] = []
var player_sound: AudioStreamPlayer3D
var enemy_sound: AudioStreamPlayer3D
var effects: AudioStreamPlayer
var vent: AudioStreamPlayer
var hud: CanvasLayer
var play_hud: Control
var title: Label
var instructions: Label
var status: Label
var objective: Label
var action_text: Label
var direction: Label
var stamina_bar: ProgressBar
var switch_bar: ProgressBar
var overlay: ColorRect
var post: ShaderMaterial
var panels: Array[MeshInstance3D] = []
var switch_lights: Array[OmniLight3D] = []
var gate: MeshInstance3D
var legs: Array[Node3D] = []
var enemy_arms: Array[Node3D] = []
var mats := {}
var player_steps: Array[AudioStream] = []
var enemy_steps: Array[AudioStream] = []
var rng := RandomNumberGenerator.new()
var state := "title"
var pitch := 0.0
var mouse_guard := 0.0
var first_motion := true
var lamp_on := true
var low_motion := false
var sprinting := false
var crouched := false
var stamina := 1.0
var restored := [false,false]
var progress := 0.0
var target_switch := -1
var player_stride := 0.0
var enemy_stride := 0.0
var player_steps_played := 0
var enemy_steps_played := 0
var patrol_at := 0
var mode := "patrol"
var target_cell := Vector2i(5,5)
var route: Array[Vector2i] = []
var route_timer := 0.0
var planned_goal := Vector2i(-1,-1)
var memory := 0.0
var phase := 0.0
var force_notice := 0.0
var notice := ""
var notice_time := 0.0
var tick := 0.0
var elapsed := 0.0
var hook := "末班车已经离站。广播里，却有人喊出了你的名字。"

func at(cell: Vector2i) -> Vector3:
	return Vector3(cell.x*CELL, 0, cell.y*CELL)

func cell_at(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x/CELL), roundi(p.z/CELL))

func walkable(c: Vector2i) -> bool:
	return c.y >= 0 and c.y < MAP.size() and c.x >= 0 and c.x < MAP[0].length() and MAP[c.y][c.x] != "#"

func path_between(start: Vector2i, goal: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if not walkable(start) or not walkable(goal):
		return result
	var queue: Array[Vector2i] = [start]
	var came := {start:start}
	var i := 0
	while i < queue.size():
		var c := queue[i]
		i += 1
		if c == goal:
			while c != start:
				result.push_front(c)
				c = came[c]
			return result
		for step in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var next: Vector2i = c + step
			if walkable(next) and not came.has(next):
				queue.append(next)
				came[next] = c
	return result

func material(color: Color, glow: float = 0.0, texture_path: String = "") -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.92
	if glow > 0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	if not texture_path.is_empty():
		m.albedo_texture = load(texture_path)
	return m

func box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, solid: bool = false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.material_override = mat
	parent.add_child(node)
	node.position = pos
	if solid:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		node.add_child(body)
		var shape := CollisionShape3D.new()
		var bounds := BoxShape3D.new()
		bounds.size = size
		shape.shape = bounds
		body.add_child(shape)
	return node

func omni(parent: Node3D,pos: Vector3,color: Color, energy: float,reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.45
	l.shadow_enabled = true
	parent.add_child(l)
	l.position = pos
	return l

func sign_at(pos: Vector3, caption: String, rot: float, color: Color, size: float = .012) -> void:
	var sign := Label3D.new()
	sign.text = caption
	sign.font = FONT
	sign.font_size = 54
	sign.pixel_size = size
	sign.modulate = color
	sign.shaded = true
	sign.outline_size = 0
	sign.no_depth_test = false
	add_child(sign)
	sign.position = pos
	sign.rotation.y = rot
	var width := 0.0
	for i in caption.length():
		width += (1.0 if caption.unicode_at(i)>128 else .56)*54.0*size
	var board := box(self,pos-Vector3(sin(rot),0,cos(rot))*.035,Vector3(width+.10,54.0*size*1.32,.045),mats.trim)
	board.rotation.y = rot

func _ready() -> void:
	rng.seed = 48290
	build_station()
	build_characters()
	build_audio()
	build_ui()
	reset_level()
	state = "title"
	apply_state()

func build_station() -> void:
	var env_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#05090b")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#9baab1")
	environment.ambient_light_energy = .018
	environment.fog_enabled = true
	environment.fog_light_color = Color("#0c1115")
	environment.fog_light_energy = .07
	environment.fog_density = .027
	env_node.environment = environment
	add_child(env_node)
	mats.wall = material(Color(.61,.67,.63),0,"res://assets/wall.png")
	mats.floor = material(Color(.72,.75,.71),0,"res://assets/floor.png")
	mats.ceil = material(Color(.40,.45,.43),0,"res://assets/ceil.png")
	mats.trim = material(Color("#253431"))
	mats.metal = material(Color("#555e5b"))
	mats.stripe = material(Color("#896f32"))
	mats.tube = material(Color("#52625a"),.07)
	mats.red = material(Color("#76271e"),.65)
	mats.green = material(Color("#597964"),.7)
	mats.dark = material(Color("#0f1515"))
	mats.ink = material(Color("#3c4540"))
	mats.window = material(Color("#203332"))
	for z in MAP.size():
		for x in MAP[z].length():
			var c := Vector2i(x,z)
			var p := at(c)
			if not walkable(c):
				box(self,p+Vector3(0,1.5,0),Vector3(3,3,3),mats.wall,true)
				continue
			box(self,p+Vector3(0,-.11,0),Vector3(3,.2,3),mats.floor,true)
			box(self,p+Vector3(0,3.12,0),Vector3(3,.22,3),mats.ceil)
			for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				if walkable(c+d):
					continue
				var side := Vector3(d.x,0,d.y)
				var along := Vector3(absf(d.y)*2.96,.12,absf(d.x)*2.96) + Vector3(absf(d.x)*.055,0,absf(d.y)*.055)
				box(self,p+side*1.46+Vector3(0,.13,0),along,mats.trim)
				box(self,p+side*1.46+Vector3(0,.91,0),along,mats.stripe)
			if (x+z)%3 == 0:
				box(self,p+Vector3(0,2.89,0),Vector3(1.5,.08,.21),mats.trim)
				box(self,p+Vector3(0,2.82,0),Vector3(1.3,.025,.11),mats.tube if (x+z)%2==0 else mats.metal)
			# Ceiling cables and brackets lend continuity to the long corridors.
			if x % 2 == 0:
				box(self,p+Vector3(.85,2.86,0),Vector3(.055,.055,2.98),mats.ink)
				box(self,p+Vector3(.98,2.86,0),Vector3(.04,.04,2.98),mats.ink)
			if z in [3,7] and x%2==0:
				box(self,p+Vector3(0,.006,.94),Vector3(2.93,.025,.08),mats.stripe)
	# Low emergency wall markers guide orientation; pools are small, not general lighting.
	var marker_mat := material(Color("#9a532d"),.48)
	for c in [SPAWN,Vector2i(1,9),Vector2i(9,9),Vector2i(1,7),Vector2i(9,7),Vector2i(5,7),Vector2i(1,3),Vector2i(9,3),Vector2i(1,1),Vector2i(9,1),EXIT]:
		var pos := at(c)
		var side := Vector3(0,0,1)
		for d in [Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP]:
			if not walkable(c+d):
				side = Vector3(d.x,0,d.y)
				break
		var holder := pos+side*1.38+Vector3(0,.27,0)
		box(self,holder,Vector3(.16 if absf(side.x)>.5 else .40,.15,.16 if absf(side.z)>.5 else .40),mats.ink)
		box(self,holder-side*.09,Vector3(.025 if absf(side.x)>.5 else .27,.065,.025 if absf(side.z)>.5 else .27),marker_mat)
		var l := omni(self,holder-side*.17,Color("#c47747"),.11 if c != EXIT else .18,2.5)
		l.shadow_enabled = false
		floor_lights.append(l)
	# Two service panels, placed against the outer walls. Their glowing indicators are landmarks.
	for i in 2:
		var p := at(POWER[i])
		var side := -1 if i==0 else 1
		var face := p+Vector3(side*1.36,1.40,0)
		box(self,face,Vector3(.22,.98,.80),mats.ink)
		box(self,face+Vector3(-side*.12,-.08,0),Vector3(.03,.58,.58),mats.metal)
		var panel := box(self,face+Vector3(-side*.14,.32,0),Vector3(.05,.12,.48),mats.red)
		panels.append(panel)
		var lamp := omni(self,face+Vector3(-side*.45,.15,0),Color("#e15f46"),.29,2.3)
		switch_lights.append(lamp)
		sign_at(face+Vector3(-side*.15,.73,0), "电箱 0%d" % (i+1), PI/2 if i==0 else -PI/2,Color("#dce1cc"),.0038)
	# Telltale exit door, green only when power is on.
	var exit_p := at(EXIT)
	gate = box(self,exit_p+Vector3(0,1.22,-1.38),Vector3(2.1,2.44,.18),mats.window)
	box(self,exit_p+Vector3(0,2.56,-1.25),Vector3(2.45,.35,.12),mats.trim)
	sign_at(exit_p+Vector3(0,2.58,-1.16),"安全出口",0,Color("#d2e2c9"),.008)
	# Place orientation signs on the walls at junctions, facing entry side.
	sign_at(at(Vector2i(5,7))+Vector3(0,2.26,-1.42),"A  ←        →  B",0,Color("#eadbaf"),.005)
	sign_at(at(Vector2i(5,3))+Vector3(0,2.26,-1.42),"↑  安全出口",0,Color("#d2e0d5"),.005)
	sign_at(at(SPAWN)+Vector3(0,2.26,-1.42),"检修通道  /  末站",0,Color("#b7c5ba"),.004)
	# Ticket machine, conduit and service equipment (outside central travel lane).
	for c in [Vector2i(2,9),Vector2i(8,9),Vector2i(2,1),Vector2i(8,1)]:
		var p := at(c)
		box(self,p+Vector3(0,.68,-1.27),Vector3(.85,1.34,.36),mats.trim,true)
		box(self,p+Vector3(0,1.02,-1.05),Vector3(.62,.32,.04),mats.window)
		box(self,p+Vector3(0,.55,-1.05),Vector3(.48,.08,.04),mats.metal)

func body_at(name_text: String, pos: Vector3, radius: float, height: float, layer: int, mask: int) -> CharacterBody3D:
	var b := CharacterBody3D.new()
	b.name = name_text
	b.collision_layer = layer
	b.collision_mask = mask
	b.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	add_child(b)
	b.position = pos
	var cs := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = height
	cs.shape = capsule
	cs.position.y = height/2
	b.add_child(cs)
	return b

func build_characters() -> void:
	player = body_at("Player",at(SPAWN)+Vector3(0,.01,0),.27,1.65,2,1)
	camera = Camera3D.new()
	camera.fov = 73
	camera.near = .055
	camera.far = 80
	player.add_child(camera)
	camera.position = Vector3(0,1.63,0)
	camera.current = true
	var listener := AudioListener3D.new()
	camera.add_child(listener)
	listener.make_current()
	beam = SpotLight3D.new()
	beam.light_color = Color("#ece6cc")
	beam.light_energy = 5.8
	beam.spot_range = BEAM_RANGE
	beam.spot_angle = BEAM_ANGLE
	beam.spot_attenuation = 1.35
	beam.shadow_enabled = true
	camera.add_child(beam)
	beam.position = Vector3(.11,-.07,-.05)
	fill = SpotLight3D.new()
	fill.light_color = Color("#c7d1c8")
	fill.light_energy = .5
	fill.spot_range = 7.0
	fill.spot_angle = 51
	fill.spot_attenuation = 1.6
	fill.shadow_enabled = true
	camera.add_child(fill)
	orient = omni(camera,Vector3(0,-.75,-.2),Color("#798590"),.075,2.35)
	orient.shadow_enabled = false
	enemy = body_at("Watcher",at(PATROL[0])+Vector3(0,.01,0),.39,2.37,4,1)
	# A collapsed station uniform, not a human face: uneven fabric planes,
	# recessed hood, and a fractured, almost featureless ceramic fragment.
	var cloth := material(Color("#202625"))
	var fold := material(Color("#131918"))
	var seam := material(Color("#34403c"))
	var skin := material(Color("#77776b"))
	var mask := material(Color("#958d75"))
	var void_mat := material(Color("#080b0a"))
	for m in [cloth,fold,seam,skin,mask,void_mat]:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	creature_torso = Node3D.new()
	enemy.add_child(creature_torso)
	creature_torso.position = Vector3(0,1.24,0)
	creature_torso.rotation.x = -.17
	shroud(creature_torso,[
		[Vector3(.025,-.54,.12),Vector2(.28,.19)],
		[Vector3(-.035,-.21,.06),Vector2(.19,.145)],
		[Vector3(.015,.26,.03),Vector2(.26,.19)],
		[Vector3(-.025,.58,.075),Vector2(.35,.20)],
		[Vector3(.025,.74,-.025),Vector2(.105,.115)]],cloth,0,TAU,8,.095)
	# One shoulder slumps lower, with a torn triangular flap and hanging seam.
	var flap := flesh(creature_torso,Vector3(-.23,.57,.01),.17,.105,.37,fold)
	flap.rotation.z = -.64
	flap.scale.z = .72
	var collar := shroud(creature_torso,[
		[Vector3(.01,.50,-.06),Vector2(.20,.13)],
		[Vector3(-.03,.76,-.015),Vector2(.12,.19)]],fold,0,TAU,6,.08)
	var zipper := box(creature_torso,Vector3(.035,.05,-.185),Vector3(.022,.58,.018),seam)
	zipper.rotation.z = -.15
	var dangling := box(creature_torso,Vector3(-.135,-.31,-.12),Vector3(.055,.40,.018),fold)
	dangling.rotation.z = -.25
	creature_head = Node3D.new()
	creature_torso.add_child(creature_head)
	creature_head.position = Vector3(-.045,.78,-.13)
	creature_head.rotation.z = .24
	var neck := flesh(creature_head,Vector3(.01,-.09,.04),.065,.12,.22,fold)
	neck.rotation.x = -.34
	# Deep dark recess behind the hood, with no pair of eyes or mouth.
	var inner := flesh(creature_head,Vector3(.005,.17,.018),.12,.13,.35,void_mat)
	inner.scale.z = .78
	# Hood opening faces -Z. The partial irregular shell leaves a shadowed hollow.
	shroud(creature_head,[
		[Vector3(.02,-.09,.025),Vector2(.11,.15)],
		[Vector3(-.025,.08,.015),Vector2(.22,.205)],
		[Vector3(-.04,.31,.035),Vector2(.19,.17)],
		[Vector3(-.09,.45,.065),Vector2(.035,.06)]],fold,-.45,3.58,9,.07)
	# A dull cracked fragment sits unevenly inside the hollow, blank on one side.
	# Explicit asymmetrical facets avoid the cartoon face of the prior prototype.
	mask_fragment(creature_head,mask,seam)
	for side in [-1,1]:
		var arm := Node3D.new()
		creature_torso.add_child(arm)
		arm.position = Vector3(side*(.28 if side==-1 else .32),.53 if side==-1 else .58,-.02)
		arm.rotation.z = side*(.14 if side==-1 else .26)
		enemy_arms.append(arm)
		var upper := flesh(arm,Vector3(side*.048,-.25,.03),.071,.105,.55,cloth)
		upper.rotation.z = side*.13
		var fore := flesh(arm,Vector3(side*.095,-.69,-.10),.041,.072,.58 if side==-1 else .50,fold)
		fore.rotation.x = .42 if side==-1 else .61
		fore.rotation.z = -side*.17
		var hand := Node3D.new()
		arm.add_child(hand)
		hand.position = Vector3(side*.12,-1.00 if side==-1 else -.91,-.205)
		hand.rotation.x = .30
		var palm := flesh(hand,Vector3(0,0,0),.047,.055,.15,skin)
		palm.scale.z = .50
		# Long narrow irregular fingers, never rectangular mitten-like blocks.
		for digit in 4:
			var px := (digit-1.5)*.023
			var finger := flesh(hand,Vector3(px,-.11,-.008),.008,.015,.14+(.035 if digit==1 else 0),skin)
			finger.rotation.z = (digit-1.5)*.10
			finger.rotation.x = -.35+digit*.075
		var thumb := flesh(hand,Vector3(side*.054,-.04,-.015),.012,.015,.09,skin)
		thumb.rotation.z = side*.48
		var leg := Node3D.new()
		enemy.add_child(leg)
		leg.position = Vector3(side*.127,1.10,0)
		legs.append(leg)
		flesh(leg,Vector3(0,-.27,.015),.118,.13,.59,cloth)
		var shin := flesh(leg,Vector3(side*.015,-.79,-.015),.065,.095,.58,fold)
		shin.rotation.z = -side*.055
		var shoe := flesh(leg,Vector3(0,-1.03,-.10),.097,.11,.13,void_mat)
		shoe.scale.z = 1.75

func shroud(parent: Node3D,rings: Array,mat: Material,start: float,finish: float,sides: int,rough: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var verts: Array[Vector3] = []
	for row in rings.size():
		var center: Vector3 = rings[row][0]
		var radii: Vector2 = rings[row][1]
		for i in sides+1:
			var a := lerpf(start,finish,float(i)/sides)
			var ridge := 1.0+sin(float((i%sides)*11+row*7))*rough
			var uneven := sin(float((i%sides)*9+row*3))*rough*.28
			verts.append(center+Vector3(cos(a)*radii.x*ridge,uneven,sin(a)*radii.y*ridge))
	for row in rings.size()-1:
		for i in sides:
			var a := row*(sides+1)+i
			var b := a+sides+1
			st.add_vertex(verts[a])
			st.add_vertex(verts[b])
			st.add_vertex(verts[a+1])
			st.add_vertex(verts[a+1])
			st.add_vertex(verts[b])
			st.add_vertex(verts[b+1])
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = mat
	parent.add_child(node)
	return node

func mask_fragment(parent: Node3D,mat: Material,shadow: Material) -> void:
	# Blank triangular half-shell: no eyes/mouth. Its split silhouette is asymmetric.
	var vertices: Array[Vector3] = [
		Vector3(-.115,.28,-.132),Vector3(.022,.31,-.158),Vector3(.075,.21,-.181),
		Vector3(.025,.135,-.194),Vector3(.065,.078,-.165),Vector3(-.065,-.005,-.144),
		Vector3(-.117,.11,-.138),Vector3(-.035,.165,-.201)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for edge in 7:
		st.add_vertex(vertices[edge])
		st.add_vertex(vertices[(edge+1)%7])
		st.add_vertex(vertices[7])
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh=st.commit()
	node.material_override=mat
	parent.add_child(node)
	var crack:=box(parent,Vector3(-.047,.164,-.204),Vector3(.013,.13,.008),shadow)
	crack.rotation.z=-.48

func flesh(parent: Node3D,pos: Vector3,r1: float,r2: float,h: float,mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = r1
	mesh.bottom_radius = r2
	mesh.height = h
	mesh.radial_segments = 7
	mesh.rings = 1
	node.mesh = mesh
	node.material_override = mat
	parent.add_child(node)
	node.position = pos
	return node

func build_audio() -> void:
	for i in 5:
		player_steps.append(load("res://assets/walk%d.wav"%i))
		enemy_steps.append(load("res://assets/enemy%d.wav"%i))
	player_sound = AudioStreamPlayer3D.new()
	player_sound.unit_size = 2
	player_sound.max_distance = 10
	player_sound.volume_db = -10
	player.add_child(player_sound)
	player_sound.position.y = .17
	enemy_sound = AudioStreamPlayer3D.new()
	enemy_sound.unit_size = 3.8
	enemy_sound.max_distance = 23
	enemy_sound.volume_db = -3
	enemy.add_child(enemy_sound)
	enemy_sound.position.y = .17
	enemy_voice = AudioStreamPlayer3D.new()
	enemy_voice.unit_size = 3.5
	enemy_voice.max_distance = 18
	enemy_voice.volume_db = -7
	enemy.add_child(enemy_voice)
	enemy_voice.position.y = 2.05
	breath = AudioStreamPlayer.new()
	breath.stream = load("res://assets/breath.wav")
	breath.volume_db = -19
	add_child(breath)
	effects = AudioStreamPlayer.new()
	add_child(effects)
	effects.volume_db = -9
	vent = AudioStreamPlayer.new()
	var ambience: AudioStreamWAV = load("res://assets/vent.wav")
	ambience.loop_mode = AudioStreamWAV.LOOP_FORWARD
	vent.stream = ambience
	vent.volume_db = -29
	add_child(vent)

func label(parent: Control, rect: Vector4, size: int, color: Color, text_value: String = "", center: bool = false) -> Label:
	var l := Label.new()
	l.position = Vector2(rect.x,rect.y)
	l.size = Vector2(rect.z,rect.w)
	l.add_theme_font_override("font",FONT)
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	l.add_theme_color_override("font_shadow_color",Color(.015,.025,.03,.95))
	l.add_theme_constant_override("shadow_offset_x",2)
	l.add_theme_constant_override("shadow_offset_y",2)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	l.text = text_value
	parent.add_child(l)
	return l

func bar(parent: Control, rect: Vector4, color: Color) -> ProgressBar:
	var p := ProgressBar.new()
	p.position = Vector2(rect.x,rect.y)
	p.size = Vector2(rect.z,rect.w)
	p.min_value = 0
	p.max_value = 1
	p.step = 0.001
	p.show_percentage = false
	var back := StyleBoxFlat.new()
	back.bg_color = Color(.02,.04,.04,.85)
	var front := StyleBoxFlat.new()
	front.bg_color = color
	p.add_theme_stylebox_override("background",back)
	p.add_theme_stylebox_override("fill",front)
	parent.add_child(p)
	return p

func build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	var film := ColorRect.new()
	film.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post = ShaderMaterial.new()
	post.shader = preload("res://grain.gdshader")
	film.material = post
	layer.add_child(film)
	hud = CanvasLayer.new()
	hud.layer = 2
	add_child(hud)
	var frame := Control.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(frame)
	play_hud = Control.new()
	play_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	play_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(play_hud)
	var warm := Color("#ddd4ba")
	var cool := Color("#acc1b7")
	var light := Color("#f0eee4")
	direction = label(play_hud,Vector4(32,22,450,26),16,cool)
	objective = label(play_hud,Vector4(32,52,880,34),22,light)
	status = label(play_hud,Vector4(32,88,900,26),17,warm)
	stamina_bar = bar(play_hud,Vector4(94,124,132,5),Color("#b8ccaf"))
	label(play_hud,Vector4(32,120,60,24),14,cool,"体力")
	label(play_hud,Vector4(560,306,32,36),22,Color(.84,.9,.85,.75),"·",true)
	action_text = label(play_hud,Vector4(156,484,840,44),22,light,"",true)
	switch_bar = bar(play_hud,Vector4(446,542,260,7),Color("#c8d1a8"))
	audio_caption = label(play_hud,Vector4(225,552,702,34),18,Color("#dbccac"),"",true)
	label(play_hud,Vector4(32,600,1080,24),14,cool,"WASD 移动   鼠标 观察   F 手电   Shift 奔跑   Ctrl 蹲行   E 交互   H 声音字幕   Esc 暂停",true)
	overlay = ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0.012,0.022,0.025,.86)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(overlay)
	title = label(overlay,Vector4(82,140,988,76),52,warm,"",true)
	instructions = label(overlay,Vector4(96,235,960,220),24,light,"",true)
	label(overlay,Vector4(32,590,1088,26),14,cool,"耳机体验更佳 · V 低动态效果 · H 声音字幕",true)

func reset_level() -> void:
	player.position = at(SPAWN)+Vector3(0,.01,0)
	player.rotation = Vector3.ZERO
	player.velocity = Vector3.ZERO
	enemy.position = at(PATROL[0])+Vector3(0,.01,0)
	enemy.velocity = Vector3.ZERO
	enemy.rotation = Vector3.ZERO
	camera.rotation = Vector3.ZERO
	camera.position = Vector3(0,1.63,0)
	pitch = 0.0
	lamp_on = true
	beam.visible = true
	fill.visible = true
	post.set_shader_parameter("lamp_on",true)
	stamina = 1.0
	sprinting = false
	crouched = false
	restored = [false,false]
	progress = 0.0
	target_switch = -1
	player_stride = 0.0
	enemy_stride = 0.0
	player_steps_played = 0
	enemy_steps_played = 0
	patrol_at = 1
	mode = "patrol"
	target_cell = PATROL[patrol_at]
	route.clear()
	planned_goal = Vector2i(-1,-1)
	route_timer = 0.0
	memory = 0.0
	listen_time = .85
	patrol_wait = 1.35
	enemy_speed = 0.0
	chase_time = 0.0
	seen_meter = 0.0
	last_seen = Vector3.ZERO
	noise_position = Vector3.ZERO
	noise_radius = 0
	noise_time = 0
	noise_serial = 0
	heard_serial = -1
	caption_time = 0
	last_caption = ""
	last_cue_distance = 0
	last_cue_muffled = false
	encounter_cues = 0
	enemy_beat = 0
	phase = 0.0
	force_notice = 0.0
	tick = 0.0
	elapsed = 0.0
	notice = ""
	notice_time = 0.0
	for i in 2:
		panels[i].material_override = mats.red
		switch_lights[i].light_color = Color("#e15f46")
	gate.position.y = 1.22
	post.set_shader_parameter("fear",0)
	player_sound.stop()
	enemy_sound.stop()
	enemy_voice.stop()
	breath.stop()
	effects.stop()
	refresh_hud()

func apply_state() -> void:
	overlay.visible = state != "play"
	play_hud.visible = state == "play"
	if state == "play":
		mouse_guard = .18
		first_motion = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		if not vent.playing:
			vent.play()
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player_sound.stop()
	enemy_sound.stop()
	enemy_voice.stop()
	breath.stop()
	vent.stop()
	match state:
		"title":
			title.text = "断电之后：末站"
			instructions.text = hook + "\n\n去两侧检修区恢复电箱，然后从北侧出口离开。\n脚步与手电会暴露位置。听见声音靠近时，关灯、蹲行或停步。\n\n按 Enter 开始"
		"pause":
			title.text = "暂停"
			instructions.text = "按 Enter 或 Esc 继续\n\nWASD 移动 · 鼠标 观察 · F 手电\nShift 奔跑 · Ctrl 蹲行 · 按住 E 恢复电箱"
		"dead":
			title.text = "它找到你了"
			instructions.text = "关掉手电、蹲行，利用转角躲开它。\n它听得到奔跑的声音。\n\n按 Enter 再试一次"
		"won":
			title.text = "你逃出了车站"
			instructions.text = "电力恢复，出口打开了。\n你身后的广播，终于安静。\n\n按 Enter 重新开始"

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ENTER, KEY_KP_ENTER:
				if state == "title" or state == "won" or state == "dead":
					reset_level()
					state = "play"
					apply_state()
				elif state == "pause":
					state = "play"
					apply_state()
			KEY_ESCAPE:
				if state == "play":
					state = "pause"
					apply_state()
				elif state == "pause":
					state = "play"
					apply_state()
			KEY_F:
				if state == "play":
					lamp_on = not lamp_on
					beam.visible = lamp_on
					fill.visible = lamp_on
					post.set_shader_parameter("lamp_on",lamp_on)
					play_effect("relay")
			KEY_F2, KEY_H:
				caption_enabled = not caption_enabled
				refresh_hud()
			KEY_V:
				low_motion = not low_motion
				post.set_shader_parameter("grain_strength",.011 if low_motion else .030)
	if event is InputEventMouseMotion and state == "play":
		if mouse_guard > 0:
			return
		var rel: Vector2 = event.relative
		if first_motion:
			first_motion = false
			if rel.length() > 150:
				return # The display may report an artificial recentering motion.
		player.rotation.y -= clampf(rel.x,-160,160)*.0026
		pitch = clampf(pitch-clampf(rel.y,-120,120)*.0026,-1.25,1.25)
		camera.rotation.x = pitch

func play_effect(name_text: String) -> void:
	effects.stream = load("res://assets/"+name_text+".wav")
	effects.play()

func key_down(k: Key) -> bool:
	return Input.is_physical_key_pressed(k) or Input.is_key_pressed(k)

func visible_to(a: Vector3,b: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(a,b,1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _physics_process(dt: float) -> void:
	if state != "play":
		return
	elapsed += dt
	tick += dt
	mouse_guard = maxf(0,mouse_guard-dt)
	notice_time = maxf(0,notice_time-dt)
	force_notice = maxf(0,force_notice-dt)
	noise_time = maxf(0,noise_time-dt)
	caption_time = maxf(0,caption_time-dt)
	move_player(dt)
	update_switches(dt)
	if state != "play":
		return
	update_enemy(dt)
	refresh_hud()

func move_player(dt: float) -> void:
	var x := float(key_down(KEY_D) or key_down(KEY_RIGHT))-float(key_down(KEY_A) or key_down(KEY_LEFT))
	var z := float(key_down(KEY_S) or key_down(KEY_DOWN))-float(key_down(KEY_W) or key_down(KEY_UP))
	var move := Vector3(x,0,z).normalized()
	move = player.basis * move
	crouched = key_down(KEY_CTRL) or key_down(KEY_C)
	sprinting = key_down(KEY_SHIFT) and not crouched and stamina > .04 and move.length()>.1
	if sprinting:
		stamina = maxf(0,stamina-dt*.21)
	else:
		stamina = minf(1,stamina+dt*.17)
	var speed := 1.65 if crouched else (5.0 if sprinting else 3.0)
	player.velocity.x = move.x*speed
	player.velocity.z = move.z*speed
	player.velocity.y = -2.5
	var before := player.position
	player.move_and_slide()
	var distance := Vector2(player.position.x-before.x,player.position.z-before.z).length()
	player_stride += distance
	var stride := .72 if crouched else (.96 if sprinting else .86)
	if player_stride >= stride:
		player_stride -= stride
		player_sound.stream = player_steps[rng.randi_range(0,4)]
		player_sound.volume_db = -20 if crouched else (-5 if sprinting else -10)
		player_sound.pitch_scale = rng.randf_range(.91,1.10)
		player_sound.play()
		player_steps_played += 1
		emit_noise(CROUCH_HEARING if crouched else (RUN_HEARING if sprinting else WALK_HEARING))
	if stamina < .23 and not breath.playing:
		breath.play()
	phase += distance*6.7
	var bob := sin(phase)*(.018 if crouched else (.045 if sprinting else .025))
	if low_motion or distance < .002:
		bob = 0.0
	camera.position.y = lerpf(camera.position.y,(1.09 if crouched else 1.63)+bob,minf(dt*13,1))
	camera.rotation.z = lerpf(camera.rotation.z,0.0 if low_motion else -x*.012,minf(dt*10,1))

func near_switch(i: int) -> bool:
	var p: Vector3 = at(POWER[i])+Vector3(0,1.3,0)
	return player.position.distance_to(at(POWER[i])) < 1.55 and visible_to(player.position+Vector3(0,1.25,0),p)

func update_switches(dt: float) -> void:
	var closest := -1
	for i in 2:
		if not restored[i] and near_switch(i):
			closest = i
			break
	if closest != target_switch:
		target_switch = closest
		progress = 0
	if closest >= 0 and key_down(KEY_E):
		progress += dt/1.8
		if progress >= 1:
			restored[closest] = true
			panels[closest].material_override = mats.green
			switch_lights[closest].light_color = Color("#76ba94")
			play_effect("relay")
			notice = "电箱 0%d 已恢复。" % (closest+1)
			notice_time = 2.4
			force_notice = 1.2
			emit_noise(RELAY_HEARING)
			target_switch = -1
			progress = 0
	else:
		progress = maxf(0,progress-dt*1.5)
	if restored[0] and restored[1]:
		gate.position.y = lerpf(gate.position.y,3.65,minf(dt*2.4,1))
	if player.position.distance_to(at(EXIT)) < 1.28:
		if restored[0] and restored[1] and key_down(KEY_E):
			state = "won"
			apply_state()

# Hearing is event-driven: a footstep or breaker produces a brief pulse at that position.
# The creature never receives a continuously updated hidden player coordinate.
func emit_noise(radius: float) -> void:
	noise_position = player.position
	noise_radius = radius
	noise_time = .32
	noise_serial += 1

func heard_noise_at(origin: Vector3, radius: float) -> bool:
	var blocked := not visible_to(enemy.position+Vector3(0,1.2,0),origin+Vector3(0,.5,0))
	return enemy.position.distance_to(origin) <= radius*(.53 if blocked else 1.0)

func flashlight_hits() -> bool:
	if not lamp_on or not beam.visible:
		return false
	var origin := beam.global_position
	var target := enemy.position+Vector3(0,1.67,0)
	var toward := target-origin
	return toward.length() < BEAM_RANGE and (-beam.global_basis.z).dot(toward.normalized()) > cos(deg_to_rad(BEAM_ANGLE)) and visible_to(origin,target)

func audible_caption(kind: String, dist: float, muffled: bool) -> void:
	# Caption only actual audible emissions with broad sectors, never a tracking arrow.
	if dist > (11.0 if muffled else 20.0):
		return
	var relative := player.global_basis.inverse()*(enemy.position-player.position)
	var sector: String
	if absf(relative.x) < absf(relative.z)*.45:
		sector = "前方" if relative.z<0 else "后方"
	elif absf(relative.z) < absf(relative.x)*.45:
		sector = "左侧" if relative.x<0 else "右侧"
	else:
		sector = ("左" if relative.x<0 else "右")+("前方" if relative.z<0 else "后方")
	last_cue_distance = dist
	last_cue_muffled = muffled
	var range_text := "近处" if dist < 4.5 else ("远处" if dist > 10 else "")
	last_caption = sector+"  "+range_text+kind+("（隔墙）" if muffled else "")
	caption_time = 1.25

func acoustic_path() -> bool:
	return visible_to(camera.global_position,enemy.position+Vector3(0,1.2,0))

func tune_emitter(emitter: AudioStreamPlayer3D, volume: float, clear: bool) -> void:
	emitter.volume_db = volume - (0 if clear else 9)
	# Built-in distance filtering varies by distance; blocked line of sight lowers cutoff too.
	emitter.attenuation_filter_cutoff_hz = 10500.0 if clear else 1100.0
	emitter.attenuation_filter_db = -5.0 if clear else -20.0

func creature_voice(name_text: String, kind: String) -> void:
	var clear := acoustic_path()
	var dist := enemy.position.distance_to(player.position)
	voice_base = -6.0 if name_text=="alert" else -9.0
	tune_emitter(enemy_voice,voice_base,clear)
	enemy_voice.stream = load("res://assets/"+name_text+".wav")
	enemy_voice.pitch_scale = rng.randf_range(.91,1.04)
	enemy_voice.play()
	encounter_cues += 1
	audible_caption(kind,dist,not clear)

func enter_listen(point: Vector3) -> void:
	target_cell = cell_at(point)
	mode = "listen"
	listen_time = .85
	enemy_speed = 0
	route.clear()
	planned_goal = Vector2i(-1,-1)
	route_timer = 0
	creature_voice("search","停步，拖擦声")

func begin_chase() -> void:
	mode = "chase"
	chase_time = 0
	memory = 4.8
	route.clear()
	planned_goal = Vector2i(-1,-1)
	route_timer = 0
	creature_voice("alert","急促吸气")

func return_patrol() -> void:
	mode = "patrol"
	patrol_wait = .38
	target_cell = PATROL[patrol_at]
	route.clear()
	planned_goal = Vector2i(-1,-1)
	route_timer = 0

func update_enemy(dt: float) -> void:
	var dist := player.position.distance_to(enemy.position)
	var is_visible := visible_to(enemy.position+Vector3(0,1.85,0),player.position+Vector3(0,1.05,0))
	var toward := player.position-enemy.position
	toward.y = 0
	var facing := (-enemy.basis.z).dot(toward.normalized())
	var flashlight_reaches := flashlight_hits()
	var sees := is_visible and (dist < 1.40 or (dist < (1.8 if crouched else (5.4 if lamp_on else 3.15)) and facing > .42) or flashlight_reaches)
	if sees:
		seen_meter = minf(1.0,seen_meter+dt*(2.8 if flashlight_reaches else (5.5 if dist<1.8 else 2.1)))
		last_seen = player.position
		if mode == "chase":
			memory = 4.8
			target_cell = cell_at(last_seen)
		elif seen_meter >= 1.0:
			begin_chase()
			target_cell = cell_at(last_seen)
		elif mode == "patrol":
			enter_listen(last_seen)
	else:
		seen_meter = maxf(0.0,seen_meter-dt*1.7)
		if mode == "chase":
			memory -= dt
			if memory <= 0:
				mode = "search"
				listen_time = 2.0
				creature_voice("search","拖擦声")
	var new_noise := noise_time>0 and heard_serial!=noise_serial and heard_noise_at(noise_position,noise_radius)
	if new_noise:
		heard_serial=noise_serial
		if mode == "patrol" or mode == "search":
			enter_listen(noise_position)
		elif mode == "listen":
			target_cell = cell_at(noise_position)
		elif mode == "investigate":
			target_cell = cell_at(noise_position)
			memory = 7.0
	# Distinct pauses create meaningful openings in the soundscape.
	if mode == "listen":
		listen_time -= dt
		var look := at(target_cell)-enemy.position
		enemy.rotation.y = lerp_angle(enemy.rotation.y,atan2(-look.x,-look.z),minf(dt*4.5,1))
		if listen_time <= 0:
			mode = "investigate"
			memory = 7.0
			route_timer = 0
	elif mode == "investigate":
		memory -= dt
		if memory <= 0:
			mode = "search"
			listen_time = 1.6
			creature_voice("search","拖擦声")
	elif mode == "search":
		listen_time -= dt
		enemy.rotation.y += dt*.80
		if listen_time <= 0:
			return_patrol()
	if mode == "chase":
		chase_time += dt
	if dist < .70 and is_visible:
		play_effect("alarm")
		state = "dead"
		apply_state()
		return
	route_timer -= dt
	patrol_wait = maxf(0.0,patrol_wait-dt)
	var stopped := mode=="listen" or mode=="search" or (mode=="patrol" and patrol_wait>0)
	var direct := mode == "chase" and sees and is_visible
	if direct:
		route.clear()
		planned_goal = Vector2i(-1,-1)
	elif not stopped and route_timer <= 0 and (planned_goal != target_cell or route.is_empty()):
		var here := cell_at(enemy.position)
		if not route.is_empty() and route[0].distance_to(here) <= 1.0:
			var next := route[0]
			route = path_between(next,target_cell)
			route.push_front(next)
		else:
			route = path_between(here,target_cell)
			if here != target_cell and enemy.position.distance_to(at(here)) > .22:
				route.push_front(here)
		planned_goal = target_cell
		route_timer = .20
	var destination := last_seen if direct else (at(route[0]) if not route.is_empty() else at(target_cell))
	destination.y = enemy.position.y
	var delta := destination-enemy.position
	if not stopped and delta.length() < .19:
		if not route.is_empty():
			route.pop_front()
		elif mode == "patrol":
			patrol_at = (patrol_at+1)%PATROL.size()
			target_cell = PATROL[patrol_at]
			route_timer = 0
			patrol_wait = .70
			stopped = true
			creature_voice("search","停步，拖擦声")
		elif mode == "investigate" or (mode == "chase" and not direct):
			mode = "search"
			listen_time = 2.0
			stopped = true
			creature_voice("search","拖擦声")
	var cap := 4.48 if mode == "chase" else (1.98 if mode=="investigate" else 1.28)
	if stopped:
		enemy_speed = 0.0
	else:
		enemy_speed = move_toward(enemy_speed,cap,dt*(4.2 if mode=="chase" else 2.9))
	var move := delta.normalized()*minf(enemy_speed,delta.length()/maxf(dt,.001))
	enemy.velocity = Vector3(move.x,-2.5,move.z)
	if not stopped and delta.length()>.08:
		enemy.rotation.y = lerp_angle(enemy.rotation.y,atan2(-move.x,-move.z),minf(dt*(10 if mode=="chase" else 5),1))
	var before := enemy.position
	enemy.move_and_slide()
	var travelled := Vector2(enemy.position.x-before.x,enemy.position.z-before.z).length()
	enemy_stride += travelled
	var clear := acoustic_path()
	# Alternating heavy and dragging steps make rhythm recognizable even with eyes closed.
	var step_length := (.69 if mode=="chase" else .84) * (1.14 if enemy_beat%2==0 else .86)
	tune_emitter(enemy_sound,-1.5 if mode=="chase" else -7.0,clear)
	if enemy_voice.playing:
		tune_emitter(enemy_voice,voice_base,clear)
	if enemy_stride >= step_length:
		enemy_stride -= step_length
		var index := (enemy_beat%2)*2+rng.randi_range(0,1)
		if enemy_beat%5==4:
			index=4
		enemy_sound.stream = enemy_steps[index]
		enemy_sound.pitch_scale = rng.randf_range(.89,.99) * (1.12 if mode=="chase" else 1.0)
		enemy_sound.play()
		enemy_beat += 1
		enemy_steps_played += 1
		audible_caption("沉重脚步",dist,not clear)
	for i in 2:
		var swing: float = sin(elapsed*(11 if mode=="chase" else 5.6)+i*PI)*(.72 if mode=="chase" else .43)
		if travelled < .001:
			swing=0.0
		legs[i].rotation.x = lerpf(legs[i].rotation.x,swing,minf(dt*12,1))
		enemy_arms[i].rotation.x = lerpf(enemy_arms[i].rotation.x,-swing*.82-(.52 if mode=="chase" else .04),minf(dt*10,1))
	creature_torso.rotation.x = lerpf(creature_torso.rotation.x,-.49 if mode=="chase" else -.17,minf(dt*4,1))
	creature_torso.position.y = 1.24+sin(elapsed*(9 if mode=="chase" else 4.3))*(.08 if travelled>.001 else .012)
	creature_head.rotation.z = lerpf(creature_head.rotation.z, .34 if mode=="listen" else .20+sin(elapsed*2.1)*.075,minf(dt*3.5,1))
	var pressure := clampf((5.8-dist)/5.8,0,1) if mode=="chase" else 0.0
	post.set_shader_parameter("fear",0.0 if low_motion else pressure*.55)

func refresh_hud() -> void:
	if not is_instance_valid(objective):
		return
	var count := int(restored[0])+int(restored[1])
	objective.text = "恢复电箱 %d / 2    A 西侧 · B 东侧" % count if count<2 else "电力恢复。前往北侧安全出口，按 E 离开。"
	var forward := -player.basis.z
	var card := "北" if forward.z < -absf(forward.x) else ("南" if forward.z > absf(forward.x) else ("东" if forward.x>0 else "西"))
	direction.text = "末站 / 检修层     朝向 " + card
	var movement: String = "蹲行" if crouched else ("奔跑" if sprinting else "行走")
	status.text = ("手电开启" if lamp_on else "手电关闭")+"   "+movement
	audio_caption.visible = caption_enabled and caption_time>0
	audio_caption.text = last_caption if audio_caption.visible else ""
	stamina_bar.value = stamina
	switch_bar.visible = target_switch >= 0 and progress > 0
	switch_bar.value = progress
	if notice_time > 0:
		action_text.text = notice
	elif target_switch >= 0:
		action_text.text = "按住 E 恢复电箱 0%d"% (target_switch+1)
	elif player.position.distance_to(at(EXIT)) < 1.5:
		action_text.text = "按 E 离开" if count==2 else "出口没有电。先恢复两侧电箱。"
	else:
		action_text.text = ""
