extends Node3D

var game
var quest
var buoys:Array[MeshInstance3D]=[]
var glasses:Array[MeshInstance3D]=[]
var parade:Array[MeshInstance3D]=[]
var markers:Array[MeshInstance3D]=[]
var camera:=Camera3D.new()
var last_hour:=-1.0
const Memories = preload("res://memories.gd")
const Festival = preload("res://festival.gd")
const FESTIVAL_LENGTH := Festival.LENGTH
const DURATION := Memories.LENGTH + FESTIVAL_LENGTH
var memories := Memories.new()
var festival := Festival.new()
var in_festival := false
var last_storm := 0.
var last_time := 0.
var last_elapsed := 0.
var last_beacon:Color
var original_player := false
var original_plane := false
var original_view:Camera3D
var base_fov:=49.
var elapsed:=0.
var cue:=-1
var view:=-1
var song:AudioStreamPlayer

func setup(mission) -> void:
	quest=mission
	game=quest.game
	var art:Node3D=game.island.load_art("res://assets/nightmail.glb")
	for i in 3:
		var buoy:MeshInstance3D=art.get_node("SoundingBell%d"%i)
		var glass:MeshInstance3D=art.get_node("BellFire%d"%i)
		_glow(glass,Color("#ffbf5d"),2.7)
		buoys.append(buoy)
		glasses.append(glass)
	game.island._obstacle("WindOrgan",Vector3(14.14,2.85,67.97),Vector3(1.08,1.52,.56))
	for x in [-5.77,-.23]:
		game.island._obstacle("ArchPost",Vector3(x,1.92,24.8),Vector3(.25,3.92,.25))
	game.island._obstacle("RoseLintel",Vector3(-3,3.875,24.8),Vector3(5.41,.21,.16))
	var lantern:MeshInstance3D=art.get_node("Vigil")
	var letter:MeshInstance3D=art.get_node("Postscript")
	for i in 6:
		var seal:MeshInstance3D=letter if i==0 else letter.duplicate()
		if i!=0:add_child(seal)
		_glow(seal,Color("#f7ad48"),.44)
		markers.append(seal)
	for i in 28:
		var gondola:MeshInstance3D=lantern if i==0 else lantern.duplicate()
		if i!=0:add_child(gondola)
		gondola.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_glow(gondola,Color("#ffac46") if i%3 else Color("#5ce5e0"),1.84)
		parade.append(gondola)
	camera.name="AfterTheLastPost"
	camera.fov=49.
	add_child(camera)
	song=AudioStreamPlayer.new()
	add_child(song)
	add_child(memories)
	memories.setup(self)
	add_child(festival)
	festival.setup(game,camera)

func _glow(item:MeshInstance3D,tint:Color,strength:float) -> void:
	var paint:StandardMaterial3D=item.material_override.duplicate()
	paint.emission_enabled=true
	paint.emission=tint
	paint.emission_energy_multiplier=strength
	item.material_override=paint

func refresh() -> void:
	for i in 3:
		var paint:StandardMaterial3D=glasses[i].material_override
		paint.emission=Color("#67fff0") if int(quest.data.buoys)&(1<<i) else Color("#ffb040")
		buoys[i].visible=quest.tracking and quest.step==quest.Step.BUOYS
		glasses[i].visible=buoys[i].visible
	for item in markers:item.hide()
	if quest.tracking:
		match quest.step:
			quest.Step.LETTER,quest.Step.REPLY:_mark(0,game.story.mailbox.global_position+Vector3.UP*2.17)
			quest.Step.TRAILS:
				for i in 3:
					if not quest.data.traces&(1<<i):_mark(i,quest.SPOTS[i]+Vector3.UP*(2.18 if i!=0 else 1.8))
			quest.Step.POST:_mark(0,quest.POST+Vector3(0,2.5,1.21))
			quest.Step.BEACON:_mark(0,game.rooms.ENTRY[11]+Vector3.UP*2.54)
	var has_lights:bool=quest.ledger.previous>=0
	for i in parade.size():
		var item:=parade[i]
		item.visible=has_lights and i<10
		item.position=home(i)
		item.scale=Vector3.ONE
		item.rotation=Vector3.ZERO

func home(i:int) -> Vector3:
	if i<5:return Vector3(-3+(i-2)*.93,3.8-.07*absf(i-2),24.8)
	var a:=float(i-5)*TAU/5.
	var center:=Vector3(-21,3.25,14.85) if quest.ledger.previous==0 else Vector3(.0,4.2,.0)
	return center+Vector3(2.35*sin(a),.34*cos(a*3),1.42*cos(a))

func _mark(i:int,p:Vector3) -> void:
	markers[i].position=p
	markers[i].show()

func advance(dt:float) -> void:
	elapsed+=dt
	if buoys[0].visible:
		for i in 3:
			var item:=buoys[i]
			item.position.y=-3.+game.weather.swell(item.position)
			item.rotation.z=sin(elapsed*1.62+2.06*i)*.11
			glasses[i].transform=item.transform
			var mat:StandardMaterial3D=glasses[i].material_override
			mat.emission_energy_multiplier=1.8+1.4*sin(elapsed*(2.7+.4*i)+i)
	for marker in markers:
		if marker.visible:
			marker.rotation.y=elapsed*.93
			marker.rotation.z=.145*sin(elapsed*1.42)
	if parade[0].visible:
		for i in 10:
			parade[i].rotation.z=.085*sin(elapsed*1.48+i)
			parade[i].material_override.emission_energy_multiplier=.11+1.85*(1.-game.weather.daylight)
			if i>=5:parade[i].position=home(i)+Vector3.UP*.13*sin(elapsed*1.35+i)

func start_film() -> void:
	if last_hour>=0:return
	last_hour=game.weather.hour
	last_time=game.weather.elapsed
	last_storm=game.weather.storm
	last_beacon=game.weather.beacon.light_color
	last_elapsed=elapsed
	original_player=game.player.visible
	original_plane=game.plane.visible
	original_view=get_viewport().get_camera_3d()
	base_fov=camera.fov
	game.player.hide()
	game.plane.hide()
	elapsed=0.
	cue=-1
	view=-1
	camera.make_current()
	memories.begin()
	if not song.stream:song.stream=AudioStreamWAV.load_from_file("res://assets/audio/letters_reprise.wav")
	song.volume_db=linear_to_db(maxf(.0001,game.sound.volume*.68))
	song.play()
	roll(0.)

func skip_to_festival() -> void:
	if last_hour<0 or in_festival:return
	elapsed=Memories.LENGTH
	roll(0.)

func roll(dt:float) -> void:
	if last_hour<0:return
	elapsed=minf(elapsed+maxf(0.,dt),DURATION)
	if elapsed<Memories.LENGTH-.000001:
		memories.seek(elapsed)
		view=memories.shot
		cue=memories.chapter
		return
	if not in_festival:
		in_festival=true
		song.stop()
		memories.finish()
		refresh()
		game.weather.hour=21.
		game.weather.storm=0.
		game.weather.elapsed=last_time+Memories.LENGTH
		game.weather.advance(0.)
		camera.fov=base_fov
		festival.start()
	view=8
	cue=4
	var seconds:=clampf(elapsed-Memories.LENGTH,0.,FESTIVAL_LENGTH)
	festival.seek(seconds)

func close_film() -> void:
	if last_hour<0:return
	song.stop()
	if in_festival:festival.stop()
	else:memories.finish()
	in_festival=false
	elapsed=last_elapsed
	camera.fov=base_fov
	game.player.visible=original_player
	game.plane.visible=original_plane
	game.weather.hour=last_hour
	game.weather.storm=last_storm
	game.weather.elapsed=last_time
	game.weather.beacon.light_color=last_beacon
	if is_instance_valid(original_view):
		original_view.make_current()
		game.island.detail.update_view(original_view.global_position)
	game.weather.advance(0.)
	last_hour=-1
	refresh()
