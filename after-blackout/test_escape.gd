extends SceneTree
var game
func _initialize():
	call_deferred("run")
func key(k:Key,down:bool):
	var ev=InputEventKey.new()
	ev.keycode=k
	ev.physical_keycode=k
	ev.pressed=down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
func frames(n:int):
	for i in n: await physics_frame
func tap(k:Key):
	key(k,true); await frames(2); key(k,false)
func walk(dest:Vector2)->bool:
	var path=game.path_between(game.player,dest)
	for p in path:
		for axis in 2:
			var count=0
			while absf((p-game.player)[axis])>2.0:
				if game.phase!="play": return game.phase=="win"
				var d=(p-game.player)[axis]
				var k=KEY_D if d>0 else KEY_A
				if axis==1: k=KEY_S if d>0 else KEY_W
				key(k,true); await frames(1); key(k,false)
				count+=1
				if count>75:
					printerr("stuck: ",game.player,p)
					return false
	return true
func run():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await frames(3)
	await tap(KEY_ENTER)
	await tap(KEY_F)
	var result=true
	for dest in game.breakers:
		if game.powered[0]:
			for cell in [Vector2i(7,4),Vector2i(7,2),Vector2i(11,2),Vector2i(11,6),Vector2i(15,6),Vector2i(18,4)]:
				if game.phase=="play": await walk(game.center(cell))
		if not await walk(dest):
			result=false; break
		key(KEY_E,true);await frames(80);key(KEY_E,false)
		print("breaker ",game.powered," / enemy ",game.grid(game.enemy)," / player ",game.grid(game.player)," / elapsed ",game.elapsed)
		if game.phase!="play": result=false;break
	if result:
		result=await walk(game.exit_pos)
	print("result ",result," phase ",game.phase," elapsed ",game.elapsed," player ",game.grid(game.player)," enemy ",game.grid(game.enemy))
	var won=game.phase=="win"
	game.queue_free();await frames(3)
	quit(0 if result and won else 1)
