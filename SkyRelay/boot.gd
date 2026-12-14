extends Control

const Island=preload("res://island.gd")
const LIST:=[
	["柳树机场","lanes","airpark"],["环岛山脉","gale_island","alpine","valley"],
	["南港与海岬","harbor","beacon","boatyard","dockwalk"],["星帆号与西林","beacon_port","orchard","pine_lodge"],
	["初雪峰与瀑顶机场","summit","chapel"],["蜂蜜农场","harvest","errands"],
	["潮汐邮站","grotto","nightmail"],["云端邮路","letters","echo_post","rooms"]]
var scene_name:="柳树机场"
var progress:=0.
var font:=SystemFont.new()
var title:=SystemFont.new()
var art:Texture2D
var transferring:=false

# Render the materials used on departure and the coastal approaches while the
# illustrated loading screen covers the viewport. Use the same world and LODs.
const SURVEY:=[
	[Vector3(-17.5,2.2,8),Vector3(-45,0,6),78.],
	[Vector3(-40,4,5),Vector3(-59,1,99),80.],
	[Vector3(-41,7,22),Vector3(-20,2,95),99.],
	[Vector3(-36,12,40),Vector3(64,6,142),99.],
	[Vector3(-32,25,65),Vector3(-75,3,138),99.],
	[Vector3(-6,55,170),Vector3(-128,9,163),82.],
	[Vector3(-30,52,188),Vector3(-45,4,21),74.],
	[Vector3(-40,27,115),Vector3(20,7,-50),99.],
	[Vector3(-62,5,26),Vector3(-31,3,32),99.],
	[Vector3(-31,5.9,7),Vector3(-55.,-.3,26.),70.],
	[Vector3(-42,4.5,2),Vector3(-40.,0.,18.),70.],
	[Vector3(-44,35,204),Vector3(6,7,90),70.],
	[Vector3(-41,27,172),Vector3(-41,16,140),70.],
	[Vector3(-41,21,136),Vector3(-41,12,100),70.],
	[Vector3(68,56,-28),Vector3(68,32,-140),75.],
	[Vector3(86,37,-151),Vector3(87,32,-144),78.],
	[Vector3(65,5,150),Vector3(85,0,96),87.],
	[Vector3(15,27,26),Vector3(36,11,9),85.]
]

func _prepare_arrival(town) -> void:
	var tree:=get_tree()
	var lens:=Camera3D.new()
	lens.name="ScoutingView"
	lens.far=town.plane.chase.far
	town.add_child(lens)
	town.hud.hide()
	town.set_process_unhandled_input(false)
	lens.make_current()
	# Prime the rotating signal as well as the landscape. A stationary light
	# misses material combinations that only appear on the coastal turn.
	var beam:SpotLight3D=town.weather.beacon
	var prior_rotation:=beam.rotation
	var was_visible:=beam.visible
	var power:=beam.light_energy
	const SIGNAL_STEPS:=16
	const COURTYARD_STEPS:=9
	beam.show()
	beam.light_energy=19.
	for i in SURVEY.size():
		if town.hud.quitting:break
		scene_name="准备山海航线" if i<14 else "准备环岛邮路"
		progress=.72+.215*(i+1)/SURVEY.size()
		queue_redraw()
		var view:Array=SURVEY[i]
		beam.rotation=Vector3(-.125,TAU*i/SURVEY.size(),0)
		lens.fov=view[2]
		lens.position=view[0]
		lens.look_at(view[1])
		town.island.detail.update_view(lens.position)
		if i<6:
			# The first departure can be flown with or without a rescue signal.
			beam.hide()
			await tree.process_frame
			beam.show()
		await tree.process_frame
	lens.position=Vector3(-36.7,38.5,169.5)
	lens.look_at(Vector3(-39.3,32.,153.))
	lens.fov=75.
	town.island.detail.update_view(lens.position)
	scene_name="点亮海岬灯塔"
	for i in SIGNAL_STEPS:
		if town.hud.quitting:break
		progress=.935+.06*float(i+1)/(SIGNAL_STEPS+COURTYARD_STEPS)
		queue_redraw()
		beam.rotation=Vector3(-.125,TAU*i/SIGNAL_STEPS,0.)
		await tree.process_frame
	# Sample more densely when the beam crosses the reply lights.
	for i in COURTYARD_STEPS:
		if town.hud.quitting:break
		progress=.935+.06*float(SIGNAL_STEPS+i+1)/(SIGNAL_STEPS+COURTYARD_STEPS)
		queue_redraw()
		beam.rotation=Vector3(-.125,.5+.05*i,0.)
		await tree.process_frame
	beam.rotation=prior_rotation
	beam.visible=was_visible
	beam.light_energy=power
	town.hud.title_camera.make_current()
	town.island.detail.update_view(town.hud.title_camera.global_position)
	lens.free()
	if town.hud.quitting:return
	scene_name="第一班邮机即将启程"
	progress=1.
	queue_redraw()
	await tree.process_frame
	town.set_process_unhandled_input(true)
	town.hud.show()
	town.hud.set_mode(town.hud.PanelState.TITLE)

func _ready() -> void:
	font.font_names=["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC"]
	title.font_names=["Georgia","Constantia","Times New Roman"]
	title.font_weight=700
	if DisplayServer.get_name()!="headless":
		var photo:=Image.load_from_file("res://assets/homeward.jpg")
		if photo:
			photo.generate_mipmaps()
			art=ImageTexture.create_from_image(photo)
	call_deferred("_open")

func _draw() -> void:
	if art:
		var scale_factor:=maxf(size.x/art.get_width(),size.y/art.get_height())
		var extent:=art.get_size()*scale_factor
		draw_texture_rect(art,Rect2((size-extent)*.5,extent),false)
	var level:=size.y-119
	draw_rect(Rect2(0,level,size.x,119),Color("#102e38fa"))
	draw_rect(Rect2(0,level,size.x,2),Color("#ad9672"))
	draw_rect(Rect2(0,level,size.x*progress,3),Color("#ffce72"))
	draw_string(title,Vector2(44,level+54),"SKYBOUND TOWN",HORIZONTAL_ALIGNMENT_LEFT,-1,29,Color("#fff8e1"))
	draw_string(font,Vector2(44,level+88),"云端童话镇     ·     风笺",HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color("#f5ca79"))
	draw_string(font,Vector2(size.x-390,level+70),scene_name,HORIZONTAL_ALIGNMENT_RIGHT,343,19,Color("#faeed3"))

func _open() -> void:
	var t:=Time.get_ticks_msec()
	var n:=0
	for group in LIST:n+=group.size()-1
	var done:=0
	for group in LIST:
		scene_name=group[0]
		for j in range(1,group.size()):
			progress=.72*done/n
			queue_redraw()
			await get_tree().process_frame
			if not Island.prepare_art("res://assets/"+str(group[j])+".glb"):
				scene_name="资源读取失败   ·   "+str(group[j])
				Island.discard_prepared()
				queue_redraw()
				return
			done+=1
	progress=.72
	scene_name="布置岛屿"
	queue_redraw()
	var tree:=get_tree()
	await tree.process_frame
	var home:=load("res://village.tscn") as PackedScene
	if home==null:
		scene_name="小镇载入失败"
		Island.discard_prepared()
		queue_redraw()
		return
	var town=home.instantiate()
	tree.root.add_child(town)
	if art and DisplayServer.get_name()!="headless":
		await _prepare_arrival(town)
	if town.hud.quitting:return
	transferring=true
	tree.current_scene=town
	print("Island art ready ",done," packages in ",Time.get_ticks_msec()-t," ms")
	queue_free()

func _exit_tree() -> void:
	if not transferring:Island.discard_prepared()
