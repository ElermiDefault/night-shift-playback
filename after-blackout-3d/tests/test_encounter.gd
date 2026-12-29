extends SceneTree
const Main=preload("res://main.tscn")
var game
func _initialize():
	call_deferred("run")
func key(k: Key, down: bool):
	var e=InputEventKey.new()
	e.keycode=k
	e.physical_keycode=k
	e.pressed=down
	Input.parse_input_event(e)
func frames(n: int):
	for i in n:
		await physics_frame
func tap(k: Key):
	key(k,true)
	await frames(2)
	key(k,false)
	await frames(2)
func check(ok: bool,msg: String):
	if not ok:
		printerr("FAILED: "+msg)
		quit(1)
		assert(false,msg)
	else:
		print("PASS: "+msg)
func turn_to(yaw: float):
	var d=wrapf(yaw-game.player.rotation.y,-PI,PI)
	var parts=maxi(1,ceili(absf(d/.0026)/100))
	for i in parts:
		var e=InputEventMouseMotion.new()
		e.relative=Vector2(-d/.0026/parts,0)
		game._input(e)
	await frames(1)
func go(cell: Vector2i, speed: float):
	var target: Vector3=game.at(cell)
	var d: Vector3=target-game.player.position
	d.y=0
	await turn_to(atan2(-d.x,-d.z))
	key(KEY_W,true)
	var n=0
	var limit=ceili(d.length()/speed*60)+65
	while game.state=="play" and game.player.position.distance_to(target)>.14 and n<limit:
		await frames(1)
		n+=1
	key(KEY_W,false)
	await frames(1)
	check(game.state=="play" and game.player.position.distance_to(target)<.25,"move safely to %s, mode %s, position %s"%[cell,game.mode,game.player.position])
func run():
	game=Main.instantiate()
	root.add_child(game)
	await frames(4)
	await tap(KEY_ENTER)
	# First few real seconds allow reading the controls and moving.
	await frames(300)
	check(game.state=="play","stationary lamp-on player survives first five game seconds")
	game.reset_level()
	await tap(KEY_F)
	check(not game.beam.visible and not game.fill.visible and not game.lamp_on,"both light sources shut off")
	await tap(KEY_F2)
	check(game.caption_enabled,"F2 captions opt-in")
	# Initial patrol crosses the visible central corridor; wait quietly at spawn.
	var heard_before_visible=false
	var crossing=false
	for i in 500:
		await frames(1)
		var clear=game.visible_to(game.camera.global_position,game.enemy.position+Vector3(0,1.65,0))
		if not clear and game.caption_time>0 and game.last_cue_muffled:
			heard_before_visible=true
		if clear and absf(game.enemy.position.x-game.player.position.x)<.8 and game.enemy.position.distance_to(game.player.position)<7.5:
			crossing=true
			break
	check(heard_before_visible,"first encounter has audible muffled cue before sight")
	check(crossing and game.state=="play" and game.mode!="chase","quiet lamp-off wait survives close visible patrol crossing")
	await tap(KEY_F)
	check(game.beam.visible and game.fill.visible,"both beam and spill activate")
	await frames(32)
	check(game.mode=="chase" and game.encounter_cues>0,"beam exposure escalates to real chase after anticipation")
	await tap(KEY_F)
	key(KEY_SHIFT,true)
	await go(Vector2i(1,9),5.0)
	await go(Vector2i(1,7),5.0)
	key(KEY_SHIFT,false)
	key(KEY_CTRL,true)
	await go(Vector2i(1,6),1.65)
	await frames(160)
	check(game.state=="play" and game.mode!="chase","survived active chase by two turns and crouched hiding")
	key(KEY_CTRL,false)
	game.queue_free()
	await process_frame
	quit(0)
