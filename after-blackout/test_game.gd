extends SceneTree
var game
func _initialize():
	call_deferred("run")
func key(k:Key, down:bool):
	var ev=InputEventKey.new()
	ev.keycode=k
	ev.physical_keycode=k
	ev.pressed=down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
func frames(n:int):
	for i in n: await physics_frame
func run():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await frames(3)
	assert(game.phase=="title")
	key(KEY_ENTER,true); await frames(2); key(KEY_ENTER,false)
	assert(game.phase=="play")
	var s:Vector2=game.player
	key(KEY_D,true); await frames(20); key(KEY_D,false)
	print("moved ",game.player-s)
	assert(game.player.x>s.x+20)
	key(KEY_F,true); await frames(2); key(KEY_F,false)
	assert(not game.light)
	key(KEY_ESCAPE,true); await frames(2); key(KEY_ESCAPE,false)
	assert(game.phase=="pause")
	key(KEY_ESCAPE,true); await frames(2); key(KEY_ESCAPE,false)
	assert(game.phase=="play")
	game.enemy=game.player+Vector2(17,0)
	await frames(2)
	assert(game.phase=="dead")
	key(KEY_ENTER,true); await frames(2); key(KEY_ENTER,false)
	assert(game.phase=="play" and game.powered==[false,false])
	print("input/title/movement/light/pause/failure/retry passed")
	game.queue_free(); await frames(3); quit()
