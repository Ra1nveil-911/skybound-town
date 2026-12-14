extends "res://tests/flight_film.gd"

# Compare immediate departure with boarding after the title and apron have rendered.
var phase := "title"
var last := 0
var samples := {}
var extremes := []

func sample():
	var t := Time.get_ticks_usec()
	if last:
		var span := (t - last) * .001
		if not samples.has(phase): samples[phase] = []
		samples[phase].append(span)
		if span > 26:
			extremes.append([phase,Engine.get_frames_drawn(),snappedf(span,.001)])
	last = t

func shot(label):
	phase = label
	super.shot(label)

func test():
	if "--settled" not in OS.get_cmdline_user_args():
		process_frame.connect(sample)
		await super.test()
		return
	game = load("res://village.tscn").instantiate()
	game.journal.save_file = qa_dir+"/blank-reel.cfg"
	game.hud.save_path = qa_dir+"/reel-options.cfg"
	root.add_child(game)
	game.add_child(cam)
	game.journal.save_file = qa_dir+"/reel-scratch.cfg"
	game.weather.hour = 14.3
	game.weather.cycle = false
	process_frame.connect(sample)
	for i in 90: await process_frame
	phase = "apron"
	game.hud._begin()
	for i in 90: await process_frame
	phase = "board"
	p = game.plane
	await press("board")
	check(game.flying,"departure from title")
	for i in 100: await process_frame
	phase = "inspect"
	p.toggle_inspection()
	for i in 90: await process_frame
	phase = "walk"
	await press("board")
	check(not game.flying and game.player.active,"disembark")
	for i in 90: await process_frame
	await finish()

func finish():
	process_frame.disconnect(sample)
	for label in samples:
		var data = samples[label]
		data.sort()
		print("PHASE ",label," frames ",data.size()," p95 ",data[floori(data.size()*.95)]," peak ",data[-1])
	print("HITCHES ",extremes.slice(0,24))
	await super.finish()
