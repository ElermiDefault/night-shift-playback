extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await physics_frame
	var bus_index := AudioServer.bus_count
	AudioServer.add_bus(bus_index)
	AudioServer.set_bus_name(bus_index,"QA Foley")
	var recorder := AudioEffectRecord.new()
	recorder.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(bus_index,recorder)
	game.enemy_sound.bus = "QA Foley"
	game.player.position = Vector3(15,.02,27)
	game.player.rotation = Vector3.ZERO
	game.camera.rotation = Vector3.ZERO
	await process_frame
	var levels: Array[Vector2] = []
	for pos in [Vector3(12,.01,24),Vector3(18,.01,24),Vector3(15,.01,24),Vector3(15,.01,12)]:
		game.enemy.position=pos
		await process_frame
		game.enemy_sound.stream=load("res://assets/enemy0.wav")
		game.enemy_sound.pitch_scale=1.0
		game.tune_emitter(game.enemy_sound,-7,true)
		recorder.set_recording_active(true)
		game.enemy_sound.play()
		await create_timer(.8).timeout
		recorder.set_recording_active(false)
		var sample := recorder.get_recording()
		if sample == null or not sample.stereo or sample.data.size() < 1000:
			printerr("FAILED: no stereo recording ",pos)
			quit(1)
			return
		var l := 0.0
		var r := 0.0
		var data := sample.data
		for i in range(0,data.size()-3,4):
			l+=pow(float(data.decode_s16(i))/32768.0,2)
			r+=pow(float(data.decode_s16(i+2))/32768.0,2)
		var level := Vector2(sqrt(l/maxf(1,data.size()/4.0)),sqrt(r/maxf(1,data.size()/4.0)))
		levels.append(level)
		print("QA ",pos," stereo=",sample.stereo," bytes=",data.size()," L/R=",level)
	if levels.size()!=4 or levels[0].x < 1.2*levels[0].y or levels[1].y < 1.2*levels[1].x or levels[2].length()<3*levels[3].length() or levels[3].length()<.0001:
		printerr("FAILED: expected left/right panning and near/far attenuation")
		quit(1)
		return
	print("PASS: actual stereo bus samples pan to source and near is more than 3x far")
	game.queue_free()
	await process_frame
	quit(0)
