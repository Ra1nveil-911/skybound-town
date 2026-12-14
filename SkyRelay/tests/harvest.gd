extends "res://tests/routes.gd"

func check(condition,label):
	if not condition:faults+=1
	print("PASS " if condition else "FAIL ",label)

func run():
	var game=load("res://village.tscn").instantiate()
	game.journal.save_file=qa_dir+"/farm-save.cfg"
	game.hud.save_path=qa_dir+"/farm-settings.cfg"
	root.add_child(game)
	await physics_frame
	game._set_paused(false)
	p=game.player
	var island=game.island
	var farm=island.farm_data
	var styles={}
	for lamp in farm.lights:
		styles[lamp[4]]=true
		if lamp[2]>=122:check(lamp[1]>-3.0 and lamp[3]>lamp[1],"pier lamp above water "+str(lamp[2]))
	check(styles.size()==3,"three lamp styles")
	var weather=game.weather
	weather.cycle=false
	weather.hour=22.
	weather.advance(0.)
	check(weather.lane_glass.emission_energy_multiplier>3 and weather.lanterns.back().light_energy>3,"night lights on")
	weather.hour=12.
	weather.advance(0.)
	check(not weather.lanterns.back().visible and weather.lane_glass.emission_energy_multiplier<.1,"day lights off")
	var before=island.sails.rotation.z
	p.reset_to(Vector3(28,2.85,47.64),0)
	for n in 36:await physics_frame
	check(absf(before-island.sails.rotation.z)>.01,"mill sails moving")
	var road=[]
	for pair in farm.routes[0]:road.append(Vector2(pair[0],pair[1]))
	await walk("farm north",road.slice(0,6))
	await walk("mill door",[Vector2(13,65),Vector2(13,67.83)])
	await walk("south loop",[Vector2(13,65),road[5]]+road.slice(6))
	road.reverse()
	await walk("farm return",road)
	Input.action_release("village_run")
	await game.sound.drain()
	quit(int(faults>0))
