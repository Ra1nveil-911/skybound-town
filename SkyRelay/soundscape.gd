extends Node

const LOOPS := ["motor","propeller","wind","brook","town","birds","overture"]
const EFFECTS := ["hover","accept","speech","stamp"]
const BELLS := ["bell0","bell1","bell2"]
var loops := {}
var samples := {}
var voices: Array[AudioStreamPlayer] = []
var cursor := 0
var volume := .68


func _ready() -> void:
	name = "Soundscape"
	for key in LOOPS + EFFECTS + BELLS:
		var stream := AudioStreamWAV.load_from_file("res://assets/audio/" + key + ".wav")
		if not stream:
			push_error("Missing sound " + key)
			continue
		if key in LOOPS:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin = 0
			stream.loop_end = int(stream.get_length() * stream.mix_rate)
			var voice := AudioStreamPlayer.new()
			voice.stream = stream
			voice.name = key
			voice.volume_db = -80
			add_child(voice)
			voice.play()
			loops[key] = voice
		else:
			samples[key] = stream
	for i in 4:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		voices.append(voice)


func stop_all() -> void:
	for player in get_children():
		if player is AudioStreamPlayer:
			player.stop()
			player.stream = null


func drain() -> void:
	stop_all()
	# Fixed-step tests can complete many game frames before the next audio buffer.
	var until := Time.get_ticks_msec() + maxi(180, ceili(4000 * AudioServer.get_time_to_next_mix()))
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame


func _exit_tree() -> void:
	stop_all()


func effect(key: String, pitch := 1.0) -> void:
	if not samples.has(key):
		return
	var voice := voices[cursor]
	cursor = (cursor + 1) % voices.size()
	voice.stream = samples[key]
	voice.pitch_scale = pitch
	voice.volume_db = linear_to_db(maxf(.00001, volume * (.09 if key == "hover" else .25)))
	voice.play()


func _mix(key: String, gain: float, pitch: float, delta: float) -> void:
	var voice := loops[key] as AudioStreamPlayer
	var current := db_to_linear(voice.volume_db)
	var envelope := lerpf(current, gain * volume, 1.0 - exp(-delta * 5.0))
	voice.volume_db = linear_to_db(maxf(.00001, envelope))
	voice.pitch_scale = lerpf(voice.pitch_scale, pitch, 1.0 - exp(-delta * 4.0))


func update(delta: float, point: Vector3, plane: CharacterBody3D, daylight: float, title: bool, paused: bool, storm:=0.0, slipstream:=0.0) -> void:
	var ratio: float = plane.speed / plane.MAX_SPEED
	var shaft := clampf(plane.propeller_speed / 50.0, 0, 1)
	var power := smoothstep(.0,.24,shaft) * (.45 if paused else 1.0)
	if plane.ferrying:power*=1.-smoothstep(4.,64.,point.distance_to(plane.position))
	if title:
		power = 0
	var local := (.28 if paused else 1.0) * (1.0 - power * .75)
	var town := clampf(1.0 - point.length() / 67.0,0,1)
	var distance := minf(point.distance_to(Vector3(20,0,5)), point.distance_to(Vector3(0,1,-1)) * 2.4)
	distance = minf(distance, point.distance_to(Vector3(52,11,-99))*.45)
	if point.z > -99 and point.z < 155:
		var source := Vector3(preload("res://island.gd").stream_x(point.z), 0, point.z)
		source.y = preload("res://island.gd").water_at(source)
		distance = minf(distance, point.distance_to(source)*1.75)
	distance = minf(distance, absf(point.y+3.0)*2.0 + maxf(0,138-point.z))
	var stream := clampf(1.0 - distance / 25, 0.0, 1.0)
	_mix("motor", power * (.12 + shaft*.265), .62+shaft*1.25, delta)
	_mix("propeller", power * (.10 + shaft*.25), .53+shaft*1.38, delta)
	_mix("wind", .09+ratio*power*.36+storm*local*.42+slipstream*.35, .91+slipstream*.28+ratio*.57+storm*.31, delta)
	_mix("brook", stream * local * .32, 1, delta)
	_mix("birds", local * daylight * .22 * (1.0-storm), 1, delta)
	_mix("town", town * local * .18, 1, delta)
	_mix("overture", .26 if title else 0.0, 1, delta)
