extends SceneTree
const Main = preload("res://main.tscn")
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
func check(ok: bool, msg: String):
	if not ok:
		printerr("FAILED: "+msg)
		quit(1)
		assert(false,msg)
	else:
		print("PASS: "+msg)
func turn_to(yaw: float):
	# Exercise actual mouse event input. Rotation y wraps in Godot; compare shortest angle.
	var d=wrapf(yaw-game.player.rotation.y,-PI,PI)
	var parts=maxi(1,ceili(absf(d/.0026)/100.0))
	for i in parts:
		var e=InputEventMouseMotion.new()
		e.relative=Vector2(-d/.0026/parts,0)
		game._input(e) # Headless driver has no mouse-capture device.
	await frames(1)
func go(cell: Vector2i):
	var target: Vector3=game.at(cell)
	var d: Vector3=target-game.player.position
	d.y=0
	var yaw=atan2(-d.x,-d.z)
	await turn_to(yaw)
	key(KEY_W,true)
	var max_steps=ceili(d.length()/1.65*60)+30
	var count=0
	while game.player.position.distance_to(target)>.15 and count<max_steps and game.state=="play":
		await frames(1)
		count+=1
	key(KEY_W,false)
	await frames(1)
	check(game.state=="play" and game.player.position.distance_to(target)<.25,"walk to %s (%s, %s)"%[cell,game.player.position,game.state])
func restore():
	key(KEY_E,true)
	await frames(120)
	key(KEY_E,false)
	await frames(1)
func run():
	game=Main.instantiate()
	root.add_child(game)
	await frames(4)
	check(game.state=="title","scene title")
	await tap(KEY_ENTER)
	check(game.state=="play","Enter starts")
	await tap(KEY_F)
	check(not game.lamp_on and not game.beam.visible,"F toggles lamp")
	await tap(KEY_ESCAPE)
	check(game.state=="pause","Esc pauses")
	await tap(KEY_ESCAPE)
	check(game.state=="play","Esc resumes")
	await frames(15)
	check(game.path_between(game.SPAWN,game.EXIT).size()>0,"connected map")
	key(KEY_CTRL,true)
	await frames(2)
	await go(Vector2i(1,9))
	await go(Vector2i(1,5))
	await restore()
	check(game.restored[0],"west breaker restored by hold E")
	await go(Vector2i(1,1))
	await go(Vector2i(9,1))
	await go(Vector2i(9,5))
	await restore()
	check(game.restored[1],"east breaker restored by hold E")
	await go(Vector2i(9,1))
	await go(Vector2i(5,1))
	await tap(KEY_E)
	key(KEY_CTRL,false)
	check(game.state=="won","escaped with both breakers")
	check(game.player_steps_played>15 and game.enemy_steps_played>10,"both actual movement-dependent Foley emitters triggered (%d,%d)"%[game.player_steps_played,game.enemy_steps_played])
	print("Elapsed: ",game.elapsed,"s")
	await tap(KEY_ENTER)
	check(game.state=="play" and not game.restored[0] and not game.restored[1],"win restart resets")
	# Isolated deterministic collision/contact fixture, not a full run.
	game.enemy.position=game.player.position+Vector3(0,0,-.45)
	await frames(4)
	check(game.state=="dead","enemy contact fails")
	await tap(KEY_ENTER)
	check(game.state=="play","failure restart")
	game.player_sound.stop()
	game.enemy_sound.stop()
	game.effects.stop()
	game.vent.stop()
	game.queue_free()
	await process_frame
	await process_frame
	quit(0)
