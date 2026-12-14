extends SceneTree

# Capture an in-engine teaser on a 96 bpm score. Each block is a bar of 75 frames.
const FPS:=30
const TOTAL:=60*FPS
const STEP:=1./FPS
const WARM:=Color("#fff0c9")
const CUES:=[
	[0.,5.,"有一封信，晚了十年。"],
	[10.,17.5,"去雪线之上，找一找寄信的人。"],
	[20.,30.,"风从湖上来。跟它走一段吧。"],
	[35.,42.5,"听见了吗？海上有人在敲门。"],
	[45.,50.,"这一次，换你为他们留灯。"]]
var game
var art
var mem
var d
var w
var cam:Camera3D
var caption:Label
var card:Control
var title:Label
var subtitle:Label
var wing:Control
var glaze:ColorRect
var shade:TextureRect
var out:=OS.get_environment("SKYBOUND_TEST_DIR")
var inspect_only:="--inspect" in OS.get_cmdline_user_args()
var preview:="--preview" in OS.get_cmdline_user_args()
var last:=-1
var gap:=0.
var names:=["letter","town","apron","airmail","falls","balloon","silk","walk","rose","rescue","beacon","cave","gliders","return","lakeside","sky","night"]
const BARS:=[0,2,4,5,7,8,10,12,13,14,16,17,18,19,20,21,22,24]

func _initialize():
	run.call_deferred()

func text_line(parent:Control,y:float,height:float,point:int,body:String,ink:Color,head:=false)->Label:
	var label=game.hud._text(parent,body,Rect2(0,y,1280,height),point,ink,true)
	if head:label.add_theme_font_override("font",game.hud.title_font)
	label.add_theme_constant_override("shadow_offset_x",1)
	label.add_theme_constant_override("shadow_offset_y",2)
	label.add_theme_color_override("font_shadow_color",Color("#05182cbb"))
	return label

func typography():
	var overlay=CanvasLayer.new()
	root.add_child(overlay)
	overlay.layer=30
	var layout=Control.new()
	overlay.add_child(layout)
	var rect:=root.get_visible_rect().size
	var factor:=minf(rect.x/1280.,rect.y/720.)
	layout.size=Vector2(1280,720)
	layout.position=(rect-layout.size*factor)*.5
	layout.scale=Vector2.ONE*factor
	shade=TextureRect.new()
	var g:=Gradient.new()
	g.colors=PackedColorArray([Color("#04192600"),Color("#041926bf")])
	var texture:=GradientTexture2D.new()
	texture.gradient=g
	texture.width=8
	texture.height=192
	texture.fill_to=Vector2.DOWN
	shade.texture=texture
	shade.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	game.hud._place(layout,shade,Rect2(0,514,1280,206))
	caption=text_line(layout,604,74,31,"",WARM)
	card=Control.new()
	game.hud._place(layout,card,Rect2(0,0,1280,720))
	var wash:=ColorRect.new()
	wash.color=Color("#08233087")
	game.hud._place(card,wash,Rect2(0,0,1280,720))
	wing=preload("res://emblem.gd").new()
	game.hud._place(card,wing,Rect2(568,197,144,36))
	title=text_line(card,240,109,78,"SKYBOUND TOWN",WARM,true)
	subtitle=text_line(card,352,74,42,"云端童话镇",Color("#ffdb91"))
	text_line(card,465,58,20,"风笺版     /     四章飞行冒险",Color("#daf1e7"))
	glaze=ColorRect.new()
	glaze.color=Color("#061c2c")
	game.hud._place(layout,glaze,Rect2(0,0,1280,720))

func words(t:float):
	var alpha:=0.
	for cue in CUES:
		if t>=cue[0] and t<cue[1]:
			caption.text=cue[2]
			alpha=smoothstep(.12,.7,minf(t-cue[0],cue[1]-t))
			break
	caption.modulate.a=alpha
	caption.position.y=608.+7.*(1.-alpha)
	shade.modulate.a=alpha
	card.modulate.a=smoothstep(55.,55.8,t)
	title.position.y=240.+14.*(1.-smoothstep(55.,56.25,t))
	subtitle.position.y=352.+9.*(1.-smoothstep(55.1,56.52,t))
	glaze.modulate.a=1.-smoothstep(0.,.72,minf(t,60.-t))

func frame(eye:Vector3,aim:Vector3,fov:float):
	cam.position=eye
	cam.look_at(aim)
	cam.fov=fov
	cam.make_current()
	game.island.detail.update_view(eye)

func cut(k:int):
	print("SHOT ",names[k]," ",Engine.get_frames_drawn())
	if last<14:
		mem._clear_stage()
		mem.shot=-1
	if last==5:
		game.balloon.height=0.
		game.balloon._pose()
	if last==2:
		print("TAXI greatest gap ",gap," m")
		if gap>.016:push_error("Check tyre clearance")
		game.plane.hide()
		game.plane.piloted=false
	if last==6:d.cancel()
	game.player.hide()
	cam.make_current()
	last=k
	w.storm=0.
	w.hour=[8.6,9.16,9.7,13.6,11.3,15.8,15.4,15.4,16.44,16.86,18.63,14.7,19.3,17.08,21.,21.,21.][k]
	w.advance(0.)
	if k==2:
		game.plane.show()
		game.plane.piloted=true
		game.plane.rotation=Vector3(0.,PI,0.)
		game.plane.frame.pieces.CockpitPilot.show()
		game.plane.frame.engine_rate=28.
	elif k==6:
		d.travel.found=true
		var f:=Vector3(-sin(d.HEADINGS[14]),0,-cos(d.HEADINGS[14]))
		d._begin(d.PADS[14]+Vector3.UP*47.-f*24.,f*5.5-Vector3.UP,d.HEADINGS[14],14)
		d.target_marker.hide()
		d.orbit=-.46
		d.pitch=.54
	elif k==7:
		game.player.show()
		game.player.reset_to(game.windrose.CENTER+Vector3(0,0,9),0.)
		game.player.adventurer.set_motion_enabled(true)
		game.player.adventurer.animator.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		game.player.adventurer.update_motion(STEP,Vector3(0,0,-1.53),true,false,false,true)
	elif k==8:
		game.windrose.set_lit(15)
	elif k==14:
		mem.finish()
		art.festival.start()

func take(k:int,t:float,u:float):
	if last!=k:cut(k)
	var s:=smoothstep(0.,1.,u)
	var rose:Vector3=game.windrose.CENTER
	if k<14:
		w.elapsed=t+16.
		game.windrose.advance(STEP)
	match k:
		0:mem.seek(.38+5.05*u)
		1:frame(Vector3(-13.+13.*u,22.-8.*s,30.-12.*u),Vector3(.3,2.8,-2.9),49.)
		2:
			var plane=game.plane
			var rig=plane.frame
			var p:=Vector3(-41.,.057,-15.+11.25*u+10.25*u*u)
			p.y=plane._ground_at(p,.38)+rig.CONTACT_OFFSET
			plane.position=p
			plane.speed=4.5+8.2*u
			plane.terrain_y=p.y-rig.CONTACT_OFFSET
			for n in 2:rig.advance(.5*STEP,plane,0.,0.,1.,false,0.)
			for wheel in [rig.pieces.WheelL,rig.pieces.WheelR]:
				var v:Vector3=wheel.global_position
				gap=maxf(gap,absf(v.y-plane._ground_at(v,.08)-rig.MAIN_RADIUS))
			frame(p+Vector3(7.7,1.98,4.3-5.8*u),p+Vector3(0,1.24,.34),37.)
		3:mem.seek(27.48+5.87*u)
		4:frame(Vector3(44.+9.*u,36.+3.*u,-50.-13.*u),Vector3(64.,23.,-116.),46.)
		5:
			var b=game.balloon
			b.elapsed=t
			b.height=1.7+16.8*u
			b.speed=3.36
			b._pose()
			var p:Vector3=b.balloon.position
			frame(p+Vector3(-15.6+6.*u,8.6+3.*u,13.9+4.*u),p+Vector3.UP*5.5,43.)
		6:
			d.orbit=-.42+.77*s
			d.pitch=.42+.25*s
			d.advance(STEP)
			if not d.active:push_error("Unexpected early splashdown")
			game.island.detail.update_view(d.camera.position)
		7:
			var p:=rose+Vector3(0,0,9.-u*3.825)
			game.player.position=p
			game.player.adventurer.animator.advance(STEP)
			frame(p+Vector3(2.38-1.5*s,1.9,3.66),p+Vector3(0,1.03,-.78),41.)
		8:frame(rose+Vector3(16.-9.*u,31.+7.*u,36.-3.*u),rose+Vector3.UP,49.)
		9:mem.seek(13.91+5.79*u)
		10:frame(Vector3(139.-10.*u,16.+4.*u,118.),Vector3(115.,20.6,88.),51.)
		11:frame(Vector3(93.07+3.1*u,2.6,149.21+1.56*u),Vector3(101.,2.47,153.18),65.)
		12:mem.seek(34.44+3.24*u)
		13:mem.seek(41.+3.66*u)
		14:art.festival.seek(34.73+2.5*u)
		15:art.festival.seek(18.3+2.5*u)
		16:art.festival.seek(55.+4.81*u)
	if k<14:w.advance(0.)
	words(t)

func run():
	if out.is_empty() or not out.is_absolute_path() or DirAccess.make_dir_recursive_absolute(out)!=OK:
		printerr("SKYBOUND_TEST_DIR must point to an absolute recording directory")
		quit(2)
		return
	game=load("res://village.tscn").instantiate()
	game.journal.save_file=out+"/demo-empty.cfg"
	game.hud.save_path=out+"/demo-ui.cfg"
	root.add_child(game)
	game.journal.save_file=out+"/unused.cfg"
	game.hud.hide()
	Input.mouse_mode=Input.MOUSE_MODE_HIDDEN
	w=game.weather
	w.cycle=false
	w.dynamic=false
	art=game.lantern.art
	mem=art.memories
	d=game.drop
	cam=art.camera
	mem.begin()
	mem.choices=[1,0,1,0]
	game.plane.hide()
	typography()
	for i in 7:await process_frame
	print("PROMO first ",Engine.get_frames_drawn())
	var k:=0
	for f in TOTAL:
		if f>=BARS[k+1]*75:k+=1
		var start:int=BARS[k]*75
		var length:int=(BARS[k+1]-BARS[k])*75
		take(k,f/30.,float(f-start)/length)
		if inspect_only:
			if not root.get_camera_3d().global_transform.is_finite():
				push_error("Camera transform at "+str(f))
				quit(2)
				return
			if f-start==length/2:
				await process_frame
		elif preview:
			if f-start in [14,int(length/2),length-14]:
				await process_frame
				await RenderingServer.frame_post_draw
				var file=out.path_join("frame-%04d.png"%f)
				if root.get_texture().get_image().save_png(file)!=OK:
					quit(3)
					return
		else:await process_frame
	print("PROMO after ",Engine.get_frames_drawn())
	if inspect_only:print("PASS reviewed all 1800 trailer frames" if gap<=.016 else "FAIL taxi clearance")
	art.festival.stop()
	await game.sound.drain()
	game.queue_free()
	await process_frame
	await process_frame
	quit(1 if gap>.016 else 0)
