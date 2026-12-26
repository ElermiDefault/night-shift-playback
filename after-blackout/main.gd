extends Node2D

const TILE = 41.0
const ORIGIN = Vector2(70,132)
const MAP = [
"####################",
"#S....#.......#...E#",
"#.....#.......#....#",
"###.###.###.#####.##",
"#.......#.....#....#",
"#.##.##.#.###.#.##.#",
"#.#A..#.#.#.....#..#",
"#.#...#...#.#####.##",
"#.##.#.#.##.....#..#",
"#......#.....##...##",
"###.##.#####.#..B..#",
"#...#..............#",
"#.......#......M...#",
"####################"]
const FONT = preload("res://assets/StationSans.otf")
var player = Vector2.ZERO
var enemy = Vector2.ZERO
var look = Vector2.RIGHT
var e_look = Vector2.LEFT
var start_pos = Vector2.ZERO
var exit_pos = Vector2.ZERO
var breakers:Array[Vector2] = []
var powered = [false,false]
var patrol:Array[Vector2] = []
var patrol_i = 0
var target = Vector2.ZERO
var chase_time = 0.0
var danger = "巡逻"
var light = true
var running = false
var stamina = 1.0
var hold = 0.0
var phase = "title"
var elapsed = 0.0
var hint_timer = 0.0
var event_line = ""
var step_time = 0.0
var gait = 0.0
var walk_blend = 0.0
var encounter_pulse = 0.0
var relay_pulse = 0.0
var last_path: Array[Vector2] = []
var waypoint = Vector2.ZERO
var fx:AudioStreamPlayer
var foot:AudioStreamPlayer
var hiss:AudioStreamPlayer

func _ready():
	for y in MAP.size():
		for x in MAP[y].length():
			var p = center(Vector2i(x,y))
			match MAP[y][x]:
				"S": start_pos=p
				"E": exit_pos=p
				"A","B": breakers.append(p)
				"M": enemy=p
	patrol=[enemy,center(Vector2i(18,11)),center(Vector2i(16,10)),center(Vector2i(17,6)),center(Vector2i(11,6)),center(Vector2i(11,2)),center(Vector2i(7,4)),center(Vector2i(3,4)),center(Vector2i(3,11)),center(Vector2i(9,12))]
	target=patrol[0]
	waypoint=enemy
	player=start_pos
	fx=AudioStreamPlayer.new()
	foot=AudioStreamPlayer.new()
	hiss=AudioStreamPlayer.new()
	add_child(fx); add_child(foot); add_child(hiss)
	foot.stream=load("res://step.wav")
	foot.volume_db=-16
	hiss.stream=load("res://vent.wav")
	hiss.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
	hiss.stream.loop_begin=0
	hiss.stream.loop_end=66150
	hiss.volume_db=-22
	queue_redraw()

func center(cell:Vector2i)->Vector2:
	return ORIGIN+(Vector2(cell)+Vector2(0.5,0.5))*TILE
func grid(p:Vector2)->Vector2i:
	return Vector2i(floor((p.x-ORIGIN.x)/TILE),floor((p.y-ORIGIN.y)/TILE))
func wall(c:Vector2i)->bool:
	return c.x<0 or c.y<0 or c.y>=MAP.size() or c.x>=MAP[0].length() or MAP[c.y][c.x]=="#"
func free_at(p:Vector2,r:float)->bool:
	for offset in [Vector2(-r,-r),Vector2(r,-r),Vector2(-r,r),Vector2(r,r), Vector2.ZERO]:
		if wall(grid(p+offset)): return false
	return true
func move_body(p:Vector2,delta:Vector2,r:float)->Vector2:
	var out=p
	if free_at(p+Vector2(delta.x,0),r): out.x+=delta.x
	if free_at(out+Vector2(0,delta.y),r): out.y+=delta.y
	return out
func see(a:Vector2,b:Vector2)->bool:
	var d=a.distance_to(b)
	for i in range(1,ceili(d/9.0)):
		if wall(grid(a.lerp(b,minf(i*9.0/d,1.0)))): return false
	return true
func path_between(a:Vector2,b:Vector2)->Array[Vector2]:
	var src=grid(a)
	var goal=grid(b)
	var q:Array[Vector2i]=[src]
	var prev:Dictionary={src:src}
	while not q.is_empty():
		var c:Vector2i=q.pop_front()
		if c==goal: break
		for v in [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN]:
			var n:Vector2i=c+v
			if not wall(n) and not prev.has(n):
				prev[n]=c
				q.append(n)
	if not prev.has(goal): return []
	var path:Array[Vector2]=[]
	var c=goal
	while c!=src:
		path.push_front(center(c))
		c=prev[c]
	return path

func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode==KEY_ENTER or event.keycode==KEY_ENTER:
			if phase in ["title","dead","win"]: begin()
		if event.physical_keycode==KEY_R or event.keycode==KEY_R:
			if phase!="title": begin()
		if event.physical_keycode==KEY_F or event.keycode==KEY_F:
			if phase=="play": light=not light
		if event.physical_keycode==KEY_ESCAPE or event.keycode==KEY_ESCAPE:
			if phase=="play": phase="pause"; hiss.stop()
			elif phase=="pause": phase="play"; hiss.play()

func begin():
	phase="play"
	player=start_pos
	enemy=patrol[0]
	powered=[false,false]
	look=Vector2.RIGHT
	light=true
	stamina=1.0
	elapsed=0.0
	gait=0.0
	walk_blend=0.0
	encounter_pulse=0.0
	relay_pulse=0.0
	danger="巡逻"
	chase_time=0.0
	patrol_i=1
	target=patrol[1]
	last_path=[]
	waypoint=enemy
	hold=0.0
	event_line="门禁失灵了。找到两处电箱，再从北侧出口离开。"
	hint_timer=5.0
	hiss.play()

func pressed(k:Key)->bool:
	return Input.is_physical_key_pressed(k) or Input.is_key_pressed(k)

func _physics_process(dt:float):
	if phase!="play":
		queue_redraw()
		return
	elapsed+=dt
	hint_timer=maxf(0,hint_timer-dt)
	encounter_pulse=maxf(0,encounter_pulse-dt*.9)
	relay_pulse=maxf(0,relay_pulse-dt*1.25)
	walk_blend=move_toward(walk_blend,0.0,dt*5)
	var dir=Vector2(float(pressed(KEY_D) or pressed(KEY_RIGHT))-float(pressed(KEY_A) or pressed(KEY_LEFT)),float(pressed(KEY_S) or pressed(KEY_DOWN))-float(pressed(KEY_W) or pressed(KEY_UP))).normalized()
	running=pressed(KEY_SHIFT) and stamina>0.08 and dir!=Vector2.ZERO
	if running: stamina=maxf(0,stamina-dt*0.29)
	else: stamina=minf(1,stamina+dt*0.20)
	if dir!=Vector2.ZERO:
		look=dir
		var next=move_body(player,dir*dt*(154.0 if running else 105.0),10)
		if next.distance_to(player)>0.2:
			gait+=dt*(15.0 if running else 9.5)
			walk_blend=1.0
			step_time-=dt
			if step_time<=0:
				foot.volume_db=-9 if running else -19
				foot.pitch_scale=randf_range(.84,1.18)
				foot.play()
				step_time=.27 if running else .46
		player=next
	var dist=enemy.distance_to(player)
	var visible=see(enemy,player)
	var lit=light and visible and (dist<184 or (dist<310 and look.dot((enemy-player).normalized())>0.38))
	var heard=running and dist<196
	var detected=visible and (dist<56 or lit) or heard
	if detected:
		if chase_time<=0: encounter_pulse=1.0
		target=player
		chase_time=2.6
		danger="追来了"
	elif chase_time>0.0:
		chase_time=maxf(0,chase_time-dt)
		danger="别出声"
	elif danger!="巡逻":
		if enemy.distance_to(target)<16:
			danger="巡逻"
			target=patrol[patrol_i]
	if danger=="巡逻" and enemy.distance_to(target)<15:
		patrol_i=(patrol_i+1)%patrol.size()
		target=patrol[patrol_i]
	# Follow one tile center at a time; a moving target never cancels a turn mid-corner.
	if enemy.distance_to(waypoint)<3:
		last_path=path_between(enemy,target)
		if not last_path.is_empty():
			waypoint=last_path[0]
		else:
			waypoint=target
	var gap=enemy.distance_to(waypoint)
	var edir=(waypoint-enemy).normalized()
	if gap>0.1: e_look=edir
	enemy=move_body(enemy,edir*minf(gap,dt*(119.0 if chase_time>0 else 62.0)),12)
	# If the last target is within a tile, move to its center to recover from a corner.
	if gap>1 and not free_at(enemy+edir*minf(gap,dt*70),12):
		waypoint=center(grid(enemy))
	if enemy.distance_to(player)<24 and see(enemy,player):
		phase="dead"
		hiss.stop()
		play_fx("res://hit.wav")
	var near=near_breaker()
	if phase=="play" and near>=0 and not powered[near] and pressed(KEY_E):
		hold+=dt
		if hold>=1.2:
			powered[near]=true
			relay_pulse=1.0
			hold=0
			event_line="电箱接通。它听见了！"
			hint_timer=3.5
			target=breakers[near]
			danger="别出声"
			chase_time=0
			play_fx("res://relay.wav")
	else: hold=0
	if phase=="play" and player.distance_to(exit_pos)<31 and powered[0] and powered[1]:
		phase="win"
		hiss.stop()
		play_fx("res://relay.wav")
	queue_redraw()

func near_breaker()->int:
	for i in breakers.size():
		if player.distance_to(breakers[i])<36 and see(player,breakers[i]): return i
	return -1

func play_fx(path:String):
	fx.stream=load(path)
	fx.volume_db=-12
	fx.play()

func text_at(s:String,p:Vector2,size:int=18,col:Color=Color("#b9c9c5")):
	draw_string(FONT,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,col)

func _draw():
	draw_rect(Rect2(0,0,960,760),Color("#071113"))
	text_at("断电之后",Vector2(40,43),30,Color("#efeee1"))
	text_at("02:17   /   最后一班",Vector2(42,73),15,Color("#77918a"))
	var count=int(powered[0])+int(powered[1])
	text_at("电箱 %d / 2"%count,Vector2(754,41),21,Color("#c5cdae"))
	text_at("出口 "+("已通电" if count==2 else "断电"),Vector2(754,70),16,Color("#8ba4a0"))
	draw_line(Vector2(40,94),Vector2(920,94),Color("#42615b"),1)
	var risk=enemy.distance_to(player)<145 and phase=="play"
	text_at(("手电：亮" if light else "手电：灭")+"   "+("危险：靠近" if risk else "危险：未见"),Vector2(40,117),16,Color("#d9a29a") if risk else Color("#9db1a9"))
	draw_rect(Rect2(772,107,147,5),Color("#223334"))
	draw_rect(Rect2(772,107,147*stamina,5),Color("#a6b48e"))
	for y in MAP.size():
		for x in MAP[y].length():
			var c=Vector2i(x,y)
			var pos=ORIGIN+Vector2(x,y)*TILE
			var cp=center(c)
			var ds=player.distance_to(cp)
			var vis=see(player,cp)
			var bright=vis and (ds<66 or light and ds<220 and look.dot((cp-player).normalized())>.13)
			var checker=(x+y)%2
			var floor_col=Color("#253435") if checker==0 else Color("#2a3b3a")
			if wall(c):
				draw_rect(Rect2(pos,Vector2(TILE,TILE)),Color("#111d20"))
				var wall_tint=Color("#43514f") if bright else Color("#253133")
				draw_rect(Rect2(pos+Vector2(1,2),Vector2(TILE-2,TILE-7)),wall_tint)
				draw_line(pos+Vector2(2,2),pos+Vector2(TILE-2,2),Color("#697773") if bright else Color("#384546"),2)
				draw_line(pos+Vector2(2,TILE-5),pos+Vector2(TILE-2,TILE-5),Color("#111a1b"),4)
				if (x*19+y*7)%5==0:
					draw_rect(Rect2(pos+Vector2(7,9),Vector2(27,21)),Color("#303e40") if bright else Color("#1d2b2d"))
					draw_rect(Rect2(pos+Vector2(9,11),Vector2(23,17)),Color("#65716a") if bright else Color("#344142"),false,1)
					for k in 4:
						draw_line(pos+Vector2(11,13+k*4),pos+Vector2(30,13+k*4),Color("#1c2829"),1)
				if (y==3 and x in [1,2,4,5,8,9,10]) or (x in [6,14] and y in [1,2]):
					for k in 4:
						draw_line(pos+Vector2(3+k*9,TILE-9),pos+Vector2(9+k*9,TILE-4),Color("#97865c") if bright else Color("#5d5941"),3)
				continue
			draw_rect(Rect2(pos,Vector2(TILE,TILE)),floor_col if bright else Color("#142426"))
			# Floor mosaic, seams and tactile strips. All props are painted floor details or part of solid wall tiles.
			var grout=Color("#192827") if bright else Color("#101b1c")
			draw_line(pos+Vector2(TILE/2,0),pos+Vector2(TILE/2,TILE),grout,1)
			draw_line(pos+Vector2(0,TILE/2),pos+Vector2(TILE,TILE/2),grout,1)
			var pat=(x*19+y*13)%7
			if pat==1 or pat==4:
				draw_line(pos+Vector2(3,8+pat),pos+Vector2(13,13+pat),Color("#4a5650") if bright else Color("#253436"),1)
				draw_line(pos+Vector2(13,13+pat),pos+Vector2(18,8+pat),Color("#45534f") if bright else Color("#253436"),1)
			if y==2 and (x in [2,3,4,5,7,8,9,10,11,12,13,15,16,17,18]):
				for k in 5:
					draw_circle(pos+Vector2(5+k*8,TILE-6),1.9,Color("#baad6a") if bright else Color("#6b6344"))
			if bright:
				draw_rect(Rect2(pos+Vector2.ONE,Vector2(TILE-2,TILE-2)),Color("#40514e"),false,1)
			if bright and (x*17+y*31)%11==0:
				draw_line(pos+Vector2(5,27),pos+Vector2(17,31),Color("#52635c"),2)
			if MAP[y][x]=="E":
				draw_rect(Rect2(pos+Vector2(9,4),Vector2(26,36)),Color("#6eaf89") if count==2 else Color("#895849"))
				draw_rect(Rect2(pos+Vector2(14,9),Vector2(16,24)),Color("#151f21"))
				for k in 4:
					draw_line(pos+Vector2(11,9+k*7),pos+Vector2(33,9+k*7),Color("#4f6760"),1)
				draw_circle(pos+Vector2(30,22),2.0,Color("#e7d69a") if count==2 else Color("#ac6b62"))
				text_at("出口",pos+Vector2(7,31),13,Color("#dfe1bf"))
			if MAP[y][x] in ["A","B"]:
				var ind=0 if MAP[y][x]=="A" else 1
				draw_rect(Rect2(pos+Vector2(10,11),Vector2(24,25)),Color("#5b806b") if powered[ind] else Color("#8b7953"))
				draw_rect(Rect2(pos+Vector2(12,13),Vector2(20,17)),Color("#273c36"))
				for k in 3:
					draw_rect(Rect2(pos+Vector2(14+k*5,24),Vector2(3,5)),Color("#acab87"))
				draw_circle(pos+Vector2(29,17),3,Color("#b8eeaa") if powered[ind] else Color("#e5b776"))
				if powered[ind] and relay_pulse>0.0:
					draw_arc(cp,22+(1.0-relay_pulse)*19,0,TAU,40,Color(.88,.78,.48,relay_pulse*.55),2)
				text_at("电箱",pos+Vector2(8,43),13,Color("#ced6bc"))
	if light:
		for i in range(8,0,-1):
			var pts=PackedVector2Array([player])
			for n in 21:
				var v=look.rotated(lerpf(-.63,.63,n/20.0))
				var dest=player
				for j in range(1,ceili(225.0*i/8/5)):
					var p=player+v*j*5
					if wall(grid(p)): break
					dest=p
				pts.append(dest)
			draw_colored_polygon(pts,Color(0.84,0.87,0.59,0.025))
	if phase!="title" and see(player,enemy) and (enemy.distance_to(player)<105 or (light and enemy.distance_to(player)<222 and look.dot((enemy-player).normalized())>.13)):
		draw_circle(enemy+Vector2(4,5),18,Color("#090e10"))
		draw_set_transform(enemy,e_look.angle())
		var e_swing=sin(elapsed*9.0)*3.0
		draw_line(Vector2(-6,-4),Vector2(-15+e_swing,-7),Color("#302b33"),5)
		draw_line(Vector2(-6,4),Vector2(-16-e_swing,6),Color("#302b33"),5)
		draw_colored_polygon(PackedVector2Array([Vector2(-16,-10),Vector2(-7,-6),Vector2(2,-12),Vector2(7,-7),Vector2(6,8),Vector2(1,12),Vector2(-8,7),Vector2(-16,10)]),Color("#6e6670"))
		draw_line(Vector2(0,-10),Vector2(9,-14),Color("#9d988d"),4)
		draw_line(Vector2(9,-14),Vector2(16,-11+e_swing),Color("#a19b94"),3)
		draw_line(Vector2(0,10),Vector2(7,14),Color("#a19b94"),4)
		draw_line(Vector2(7,14),Vector2(15,10-e_swing),Color("#9d988d"),3)
		draw_circle(Vector2(8,0),7,Color("#b6b1a0"))
		draw_line(Vector2(11,-4),Vector2(13,-2),Color("#33282d"),2)
		draw_line(Vector2(13,2),Vector2(11,4),Color("#33282d"),2)
		draw_circle(Vector2(13,-3),1.2,Color("#e9a39b"))
		draw_circle(Vector2(13,3),1.2,Color("#e9a39b"))
		draw_set_transform(Vector2.ZERO)
	# Night worker silhouette: a blue coat, grey trousers, work bag, head, boots and hand-held torch.
	draw_circle(player+Vector2(4,6),15,Color(0.015,0.035,0.04,.72))
	draw_set_transform(player,look.angle())
	var stride=sin(gait)*4.0*walk_blend
	draw_line(Vector2(-7,-4),Vector2(-13+stride,-5),Color("#576465"),5)
	draw_line(Vector2(-7,4),Vector2(-13-stride,5),Color("#576465"),5)
	draw_rect(Rect2(Vector2(-16+stride,-7),Vector2(6,4)),Color("#202b2c"))
	draw_rect(Rect2(Vector2(-16-stride,3),Vector2(6,4)),Color("#202b2c"))
	draw_rect(Rect2(-9,-10,16,20),Color("#476c77"))
	draw_line(Vector2(2,-9),Vector2(2,9),Color("#7598a0"),2)
	draw_rect(Rect2(-10,-7,9,14),Color("#9f9070"))
	draw_rect(Rect2(-9,-6,6,12),Color("#6a715c"))
	draw_line(Vector2(2,-10),Vector2(8-stride*.5,-12),Color("#638893"),5)
	draw_line(Vector2(2,10),Vector2(11,10),Color("#638893"),5)
	draw_circle(Vector2(8,0),6.4,Color("#cab69c"))
	draw_arc(Vector2(8,0),6.4,-2.5,2.5,16,Color("#2f3536"),2)
	draw_line(Vector2(11,10),Vector2(18,10),Color("#a8ab91"),4)
	draw_rect(Rect2(16,8,4,4),Color("#fff0b4") if light else Color("#4f615e"))
	draw_set_transform(Vector2.ZERO)
	if phase=="play" and (risk or encounter_pulse>0 or relay_pulse>0):
		var red=maxf(encounter_pulse*.23,(.10+.025*sin(elapsed*4)) if risk else 0.0)
		for i in 4:
			var pad=float(i)*5.0
			draw_rect(Rect2(ORIGIN+Vector2(pad,pad),Vector2(TILE*20-pad*2,TILE*14-pad*2)),Color(.62,.25,.21,red*(1.0-float(i)/5.0)),false,5)
	var near=near_breaker()
	text_at("移动 WASD / 方向键    F 手电    Shift 奔跑    E 互动    Esc 暂停",Vector2(40,726),15)
	if phase=="play" and near>=0 and not powered[near]:
		draw_arc(breakers[near],21,-PI/2,-PI/2+TAU*hold/1.2,36,Color("#ecde9f"),3)
		text_at("按住 E 接通电箱",Vector2(40,749),18,Color("#e8d9ae"))
	elif phase=="play" and player.distance_to(exit_pos)<44 and count<2:
		text_at("出口没电，先找到两处电箱。",Vector2(40,749),18,Color("#e8d9ae"))
	elif phase=="play" and hint_timer>0:
		text_at(event_line,Vector2(40,749),17,Color("#e8d9ae"))
	if phase in ["title","dead","win","pause"]:
		draw_rect(Rect2(0,0,960,760),Color(0.01,0.02,0.025,.86))
		draw_rect(Rect2(152,225,656,310),Color("#142222"))
		draw_rect(Rect2(152,225,656,310),Color("#58716a"),false,1)
		match phase:
			"title":
				text_at("断电之后",Vector2(192,290),44,Color("#efeee1"))
				text_at("末班车已经走了。广播突然报出你的名字。",Vector2(193,341),21)
				text_at("这座车站里，明明只剩你一个人。",Vector2(193,375),21)
				text_at("接通两处电箱逃出去。手电能照路，也会暴露你。",Vector2(193,421),18,Color("#d5c89f"))
				text_at("移动 WASD / 方向键   F 手电   Shift 奔跑   E 互动",Vector2(193,461),17)
				text_at("Enter 开始",Vector2(193,508),24,Color("#f4d89d"))
			"dead":
				text_at("它找到你了。",Vector2(193,313),38,Color("#f3a5a1"))
				text_at("关灯、慢走，利用墙壁甩开它。",Vector2(193,386),21)
				text_at("Enter 再试一次",Vector2(193,472),23,Color("#f4d89d"))
			"win":
				text_at("你走出了车站。",Vector2(193,313),37,Color("#d8e6ba"))
				text_at("00:%02d:%02d   /   身后，闸门终于落下。"%[floori(elapsed/60),int(elapsed)%60],Vector2(193,386),21)
				text_at("Enter 重新开始",Vector2(193,472),23,Color("#f4d89d"))
			"pause":
				text_at("已暂停",Vector2(193,313),38)
				text_at("Esc 继续",Vector2(193,454),23,Color("#f4d89d"))

func _exit_tree():
	for audio in [hiss,foot,fx]:
		if is_instance_valid(audio):
			audio.stop()
			audio.stream=null
