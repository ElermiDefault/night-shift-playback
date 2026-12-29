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
const PATROL := [Vector2i(5,5),Vector2i(3,5),Vector2i(3,3),Vector2i(7,3),Vector2i(7,5),Vector2i(7,7),Vector2i(3,7)]
const FONT = preload("res://assets/StationSans.otf")
var player: CharacterBody3D
var enemy: CharacterBody3D
var camera: Camera3D
var beam: SpotLight3D
var fill: OmniLight3D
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
var legs: Array[MeshInstance3D] = []
var enemy_arms: Array[MeshInstance3D] = []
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
	environment.background_color = Color("#10191b")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#a3c7c9")
	environment.ambient_light_energy = .21
	environment.fog_enabled = true
	environment.fog_light_color = Color("#243334")
	environment.fog_light_energy = .35
	environment.fog_density = .041
	env_node.environment = environment
	add_child(env_node)
	mats.wall = material(Color(.61,.67,.63),0,"res://assets/wall.png")
	mats.floor = material(Color(.72,.75,.71),0,"res://assets/floor.png")
	mats.ceil = material(Color(.40,.45,.43),0,"res://assets/ceil.png")
	mats.trim = material(Color("#253431"))
	mats.metal = material(Color("#555e5b"))
	mats.stripe = material(Color("#896f32"))
	mats.tube = material(Color("#b8cdbb"),.75)
	mats.red = material(Color("#a12f25"),1.15)
	mats.green = material(Color("#74b093"),.9)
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
	# Landmark lights are deliberately limited; the flashlight is the main source.
	for c in [Vector2i(5,9),Vector2i(5,7),Vector2i(1,3),Vector2i(9,7),Vector2i(5,3),EXIT]:
		var light := omni(self,at(c)+Vector3(0,2.65,0),Color("#a4c5bf"),1.35,5.3)
		if c == EXIT:
			light.light_color = Color("#a9c8ab")
			light.light_energy = 1.6
	# Two service panels, placed against the outer walls. Their glowing indicators are landmarks.
	for i in 2:
		var p := at(POWER[i])
		var side := -1 if i==0 else 1
		var face := p+Vector3(side*1.36,1.40,0)
		box(self,face,Vector3(.22,.98,.80),mats.ink)
		box(self,face+Vector3(-side*.12,-.08,0),Vector3(.03,.58,.58),mats.metal)
		var panel := box(self,face+Vector3(-side*.14,.32,0),Vector3(.05,.12,.48),mats.red)
		panels.append(panel)
		var lamp := omni(self,face+Vector3(-side*.45,.15,0),Color("#e15f46"),1.2,4.0)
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
	beam.light_color = Color("#f6e5c6")
	beam.light_energy = 3.2
	beam.spot_range = 14
	beam.spot_angle = 31
	beam.spot_attenuation = 1.65
	beam.shadow_enabled = true
	camera.add_child(beam)
	beam.position = Vector3(.11,-.09,-.05)
	fill = omni(camera,Vector3.ZERO,Color("#a9b8b4"),.26,2.8)
	fill.shadow_enabled = false
	enemy = body_at("Watcher",at(PATROL[0])+Vector3(0,.01,0),.32,1.9,4,1)
	var cloth := material(Color("#222626"))
	var face := material(Color("#897d69"))
	var limbs := material(Color("#1a2221"))
	box(enemy,Vector3(0,1.11,0),Vector3(.46,.79,.25),cloth)
	box(enemy,Vector3(0,1.70,-.035),Vector3(.24,.31,.24),face)
	box(enemy,Vector3(0,1.62,-.173),Vector3(.18,.035,.018),mats.dark)
	box(enemy,Vector3(0,1.48,0),Vector3(.50,.16,.29),mats.trim)
	for side in [-1,1]:
		legs.append(box(enemy,Vector3(side*.125,.38,0),Vector3(.19,.71,.21),limbs))
		enemy_arms.append(box(enemy,Vector3(side*.31,1.03,-.01),Vector3(.14,.65,.17),cloth))
		box(enemy,Vector3(side*.105,.065,-.05),Vector3(.22,.13,.31),mats.dark)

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
	enemy_sound.unit_size = 4.2
	enemy_sound.max_distance = 20
	enemy_sound.volume_db = -3
	enemy.add_child(enemy_sound)
	enemy_sound.position.y = .17
	effects = AudioStreamPlayer.new()
	add_child(effects)
	effects.volume_db = -9
	vent = AudioStreamPlayer.new()
	var ambience: AudioStreamWAV = load("res://assets/vent.wav")
	ambience.loop_mode = AudioStreamWAV.LOOP_FORWARD
	vent.stream = ambience
	vent.volume_db = -18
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
	label(play_hud,Vector4(32,600,1080,24),15,cool,"WASD 移动   鼠标 观察   F 手电   Shift 奔跑   Ctrl 蹲行   E 交互   Esc 暂停",true)
	overlay = ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0.012,0.022,0.025,.86)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(overlay)
	title = label(overlay,Vector4(82,140,988,76),52,warm,"",true)
	instructions = label(overlay,Vector4(96,235,960,220),24,light,"",true)
	label(overlay,Vector4(32,590,1088,26),14,cool,"耳机体验更佳 · V 切换低动态效果",true)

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
	vent.stop()
	match state:
		"title":
			title.text = "断电之后：末站"
			instructions.text = hook + "\n\n去两侧检修区恢复电箱，然后从北侧出口离开。\n别让那个在黑暗里走动的人发现你。\n\n按 Enter 开始"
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
					play_effect("relay")
			KEY_V:
				low_motion = not low_motion
				post.set_shader_parameter("grain_strength",.012 if low_motion else .038)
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

func update_enemy(dt: float) -> void:
	var dist := player.position.distance_to(enemy.position)
	var is_visible := visible_to(enemy.position+Vector3(0,1.52,0),player.position+Vector3(0,1.15,0))
	var toward := player.position-enemy.position
	toward.y = 0
	var facing := (-enemy.basis.z).dot(toward.normalized())
	var player_aim := (-camera.global_basis.z).dot(-toward.normalized())
	var flashlight_reaches := lamp_on and is_visible and dist < 10.0 and player_aim > .857
	var sees := is_visible and (dist < 1.8 or (dist < (2.5 if crouched else 5.0) and facing > .25) or flashlight_reaches)
	var moving := Vector2(player.velocity.x,player.velocity.z).length() > .2
	var hear_range := 1.8 if crouched else (9.0 if sprinting else 3.7)
	if force_notice > 0:
		hear_range = maxf(hear_range,5.8)
	var hears := (moving or force_notice > 0) and dist < hear_range * (1.0 if is_visible else .53)
	var old_mode := mode
	if sees:
		mode = "chase"
		memory = 3.3
		target_cell = cell_at(player.position)
	elif hears:
		mode = "investigate"
		memory = 2.5
		target_cell = cell_at(player.position)
	elif mode != "patrol":
		memory -= dt
		if memory <= 0:
			mode = "patrol"
			target_cell = PATROL[patrol_at]
			route_timer = 0
	if mode == "chase" and old_mode != "chase":
		play_effect("alarm")
	if dist < .73 and is_visible:
		play_effect("alarm")
		state = "dead"
		apply_state()
		return
	route_timer -= dt
	var direct := mode == "chase" and is_visible
	if direct:
		route.clear()
		planned_goal = Vector2i(-1,-1)
	elif route_timer <= 0 and (planned_goal != target_cell or route.is_empty()):
		# Never skip a turn's center just because rounding crossed a cell boundary.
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
		route_timer = .24
	var destination := player.position if direct else (at(route[0]) if not route.is_empty() else at(target_cell))
	destination.y = enemy.position.y
	var delta := destination-enemy.position
	if delta.length() < .18:
		if not route.is_empty():
			route.pop_front()
		elif mode == "patrol":
			patrol_at = (patrol_at+1)%PATROL.size()
			target_cell = PATROL[patrol_at]
			route_timer = 0
		elif mode == "investigate":
			memory = minf(memory,.65)
	var speed := 3.55 if mode == "chase" else (2.15 if mode == "investigate" else 1.45)
	var move := delta.normalized()*minf(speed,delta.length()/maxf(dt,.001))
	enemy.velocity = Vector3(move.x,-2.5,move.z)
	if delta.length()>.08:
		enemy.rotation.y = lerp_angle(enemy.rotation.y,atan2(-move.x,-move.z),minf(dt*8,1))
	var before := enemy.position
	enemy.move_and_slide()
	var travelled := Vector2(enemy.position.x-before.x,enemy.position.z-before.z).length()
	enemy_stride += travelled
	if enemy_stride >= .86:
		enemy_stride -= .86
		enemy_sound.stream = enemy_steps[rng.randi_range(0,4)]
		enemy_sound.pitch_scale = rng.randf_range(.83,.97)
		enemy_sound.volume_db = (-2 if mode=="chase" else -5) - (0 if is_visible else 5)
		enemy_sound.play()
		enemy_steps_played += 1
	for i in 2:
		var swing: float = sin(elapsed*(10 if mode=="chase" else 6)+i*PI)*(.5 if travelled>.001 else 0)
		legs[i].rotation.x = swing
		enemy_arms[i].rotation.x = -swing*.65
	post.set_shader_parameter("fear",.65 if mode=="chase" else 0.0)

func refresh_hud() -> void:
	if not is_instance_valid(objective):
		return
	var count := int(restored[0])+int(restored[1])
	objective.text = "恢复电箱 %d / 2    A 西侧 · B 东侧" % count if count<2 else "电力恢复。前往北侧安全出口，按 E 离开。"
	var forward := -player.basis.z
	var card := "北" if forward.z < -absf(forward.x) else ("南" if forward.z > absf(forward.x) else ("东" if forward.x>0 else "西"))
	direction.text = "末站 / 检修层     朝向 " + card
	var movement: String = "蹲行" if crouched else ("奔跑" if sprinting else "行走")
	var awareness := "  ·  它正在追你！" if mode=="chase" else ("  ·  有脚步在靠近" if mode=="investigate" else "")
	status.text = ("手电开启" if lamp_on else "手电关闭")+"   "+movement+awareness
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
