extends SceneTree
const Main=preload("res://main.tscn")
var game
func _initialize():
	call_deferred("run")
func key(k: Key,down: bool):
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
func run():
	game=Main.instantiate()
	root.add_child(game)
	await frames(5)
	await tap(KEY_ENTER)
	check(game.state=="play","start")
	await frames(15)
	var warp=InputEventMouseMotion.new()
	warp.relative=Vector2(576,324)
	game._input(warp)
	check(absf(game.player.rotation.y)<.01 and absf(game.pitch)<.01,"ignore first artificial recenter motion")
	var look=InputEventMouseMotion.new()
	look.relative=Vector2(30,-15)
	game._input(look)
	check(absf(game.player.rotation.y)>.05 and absf(game.pitch)>.02,"small relative motion turns view")
	game.player.rotation=Vector3.ZERO
	game.camera.rotation=Vector3.ZERO
	game.pitch=0.0
	await frames(60)
	check(game.player_steps_played==0 and game.enemy_steps_played>0,"standing still emits no player steps; moving patrol emits steps")
	game.enemy.position=game.at(Vector2i(5,7))
	game.enemy.rotation=Vector3.ZERO
	game.player.rotation=Vector3.ZERO
	game.camera.rotation=Vector3.ZERO
	await frames(1)
	check(game.visible_to(game.enemy.position+Vector3(0,1.52,0),game.player.position+Vector3(0,1.15,0)),"clear hallway LOS")
	await frames(3)
	check(game.mode=="chase","aimed flashlight at enemy 6m triggers chase")
	game.reset_level()
	await tap(KEY_F)
	game.enemy.position=game.at(Vector2i(5,7))
	game.enemy.rotation=Vector3.ZERO
	await frames(3)
	check(game.mode!="chase","flashlight off, still behind enemy at 6m is not detected")
	game.player.position=game.at(Vector2i(1,5))
	game.enemy.position=game.at(Vector2i(3,5))
	await frames(2)
	check(not game.visible_to(game.enemy.position+Vector3(0,1.5,0),game.player.position+Vector3(0,1.15,0)),"solid wall blocks LOS")
	game.reset_level()
	await tap(KEY_F)
	key(KEY_S,true)
	await frames(75)
	key(KEY_S,false)
	await frames(1)
	check(game.player.position.z<28.3 and game.player.position.z>27.8,"solid perimeter blocks walking")
	game.reset_level()
	await tap(KEY_F)
	key(KEY_A,true)
	key(KEY_SHIFT,true)
	await frames(45)
	key(KEY_A,false)
	key(KEY_SHIFT,false)
	check(game.stamina<.95 and game.player_steps_played>=3,"sprint spends stamina and produces steps")
	await frames(30)
	check(game.stamina>.90,"stamina recovers when standing")
	game.player_sound.stop()
	game.enemy_sound.stop()
	game.effects.stop()
	game.vent.stop()
	game.queue_free()
	await process_frame
	await process_frame
	quit(0)
