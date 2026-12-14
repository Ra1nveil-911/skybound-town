extends Control

var ui
var quest
var source:=0
var page:=""
var sheet:Panel
var title:Label
var kicker:Label
var body:Label
var footer:Label
var primary:Button
var secondary:Button
var lens:=Control.new()
var shade:=ColorRect.new()
var aim:=Vector2.ZERO
var ready_light:=false
var focus:Button
var instruction:Label
var scope_title:Label
var marks:Array[Panel]=[]
var sight:Control


func setup(hud) -> void:
	ui=hud
	quest=ui.game.echo
	sheet=ui._panel(self,Rect2(350,89,580,542),Color("#112f39fa"),Color("#efcf88bb"))
	ui._place(sheet,preload("res://emblem.gd").new(),Rect2(431,25,112,29))
	kicker=ui._text(sheet,"",Rect2(36,25,384,30),16,ui.MINT)
	title=ui._text(sheet,"",Rect2(35,65,516,55),31,ui.GOLD)
	for i in 6:
		marks.append(ui._panel(sheet,Rect2(36+86*i,137,79,4),ui.INK))
	body=ui._text(sheet,"",Rect2(36,163,508,200),20)
	body.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_constant_override("line_spacing",6)
	footer=ui._text(sheet,"",Rect2(36,363,508,70),17,ui.MINT)
	footer.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	primary=ui._button(sheet,"echo_main","",Rect2(36,450,248,54),act.bind(0),true)
	secondary=ui._button(sheet,"echo_other","",Rect2(296,450,248,54),act.bind(1))
	ui._place(self,lens,Rect2(0,0,1280,720))
	ui._place(lens,shade,Rect2(0,0,1280,720))
	shade.material=ShaderMaterial.new()
	shade.material.shader=preload("res://shaders/viewfinder.gdshader")
	shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	scope_title=ui._text(lens,"",Rect2(320,18,640,49),24,ui.GOLD,true)
	instruction=ui._text(lens,"",Rect2(312,578,656,49),17,ui.CREAM,true)
	for item in [scope_title,instruction]:
		item.add_theme_constant_override("outline_size",5)
		item.add_theme_color_override("font_outline_color",ui.INK)
	sight=Control.new()
	ui._place(lens,sight,Rect2(385,105,510,510))
	sight.draw.connect(draw_finder)
	sight.gui_input.connect(point_at)
	focus=ui._button(lens,"echo_expose","留下底片",Rect2(358,636,183,48),act.bind(0),true)
	ui._button(lens,"align","辅助对准",Rect2(551,636,178,48),align)
	ui._button(lens,"lower","收起",Rect2(739,636,183,48),act.bind(1))


func present(which:String) -> void:
	page=which
	var m=quest
	lens.visible=which=="scope"
	sheet.visible=not lens.visible
	sheet.position.x=651 if which=="finish" else 350
	primary.text="继续"
	secondary.text="稍后再来"
	kicker.text="第三章     /     山间邮路"
	title.text=m.TITLES[m.step]
	body.text=m.HELP[m.step]
	footer.text=m.detail()
	for i in 6:
		var index:int=[0,0,1,2,3,4,5,6][m.step]
		marks[i].add_theme_stylebox_override("panel",ui._box(ui.GOLD if i==index else (ui.MINT if i<index else Color("#35555f"))))
	match which:
		"record":
			if m.step==m.Step.IDLE:
				var home:int=ui.game.story.completed_home()
				var trace:="伊诺在红邮筒上画过一只歪翅膀。十年前，他在这里听见姐姐从云里敲了两下。"
				if home>=0:trace=ui.game.story.PLACES[home]+"的回信灯亮起那晚，伊诺听见了第三声敲门。"
				var reply:="暴风雨过后，米拉在灯塔的旧录音里找到了第三声。声音来自初雪峰。"
				if ui.game.gale.data.get("ending",-1)==0:reply="翡恩借着长明的金灯，把风暴夜的录音倒回去。第三声来自山上。"
				if ui.game.gale.data.get("ending",-1)==1:reply="米拉让海岬的青灯闪了两次。山那边，有人替她补上了第三下。"
				if ui.game.gale.coda==6:reply+=" 米拉还从酒馆那盏旧灯底下找到了半张借书卡。"
				body.text=trace+"\n\n"+reply
				footer.text="借书人    蕾雅        归还地点    山谷书屋"
				primary.text="赴山谷之约"
			elif m.step==m.Step.COMPLETE:
				primary.text="重玩第三章"
				show_result()
			else:
				primary.text="继续邮路"
				if m.step==m.Step.LAND and not ui.game.plane.airborne:body.text="信已送到，录音仍在机上。驾机离地后再安全返航，取出回声筒。"
				if m.step==m.Step.MAIL and m.posted:body.text="一封已送到。只差"+m.POSTS[1 if m.posted==1 else 0]+"的信。带齐两段回声再降落。"
				if m.step==m.Step.HEAR:body.text="带上回声筒，在"+str(m.receiver()[0])+"旁听完十年前的留言。"
			secondary.text="返回"
		"book":
			title.text="一张迟还十年的借书卡"
			body.text="航图里夹着一张借书卡，背面有蕾雅的笔迹。\n\n「伊诺，我第一次飞夜航时，害怕得说不出话。于是我们约好，敲一下是出发，两下是平安，第三下……」"
			footer.text="墨迹断在这里。西林和初雪峰的两支望远镜，镜筒里还各有一张底片。"
			primary.text="查看环岛图"
			secondary.text="收好借书卡"
		"scope":
			aim=Vector2(-138,81) if m.which_scope==0 else Vector2(122,-89)
			scope_title.text=m.NAMES[m.which_scope]+"观景台     /     "+("钟楼方向" if m.which_scope==0 else "湖畔方向")
			aim_camera()
		"plate":
			title.text="玻璃上的小翅膀" if m.which_scope==0 else "倒映在湖里的字"
			body.text=["「姐姐飞走前，我偷偷敲了第三下。她没听见。我把耳朵贴在镜筒上，风里面有她的声音。」\n\n底片背面露出半枚邮戳，写着西林。","「那天我过了雪线才敢开口。风太大，录音被两座山邮台各收走一半。」\n\n另一半邮戳的图案正是苍月瀑布。"][m.which_scope]
			footer.text="两张合在一起，是两封能乘风的信。" if m.plates==3 else "还差一张底片，在"+m.NAMES[1-m.which_scope]+"观景台。"
			primary.text="准备投递" if m.plates==3 else "去另一座观景台"
			secondary.text="留在这里"
		"prepare":
			title.text="让信自己飞回去"
			body.text="两张玻璃底片一重合，折痕便展成了翅膀。只要飞近西林和苍月瀑布的山邮台，放飞两封信，回声筒就能把十年前的声音带回来。"
			footer.text="普通邮班没有时限。特快邮班限时 52 秒，投递范围更小，成功可得金邮戳。"
			primary.text="回机场搭普通邮班"
			secondary.text="回机场搭特快邮班"
		"retry":
			title.text="末班风过去了"
			body.text="邮台还亮着。可以留住签收记录，改乘下一班慢风。也可以回到跑道，再挑战一次特快邮班。"
			footer.text="重试只重置本趟投递，两张观测底片都会保留。"
			primary.text="保留进度转普通"
			secondary.text="重飞特快邮班"
		"recipient":
			title.text="第三下，是什么意思？"
			body.text="「伊诺，刚才那两下，我听到了。第三下是我在敲机窗。等你长大，第一次害怕的时候，敲三下，我就知道你需要我陪你。」\n\n伊诺把手放在回声筒上。他也要去飞第一次夜航了。"
			footer.text="回声筒只能刻录一次。今晚，谁来听他出发？"
			primary.text="留给姐弟两人"
			secondary.text="接通全镇广播"
		"finish","souvenir":
			show_result()
			primary.text="回到小镇"
			secondary.text="飞行手记"
			if page=="finish":secondary.text="第四章   把灯留给明天"


func show_result() -> void:
	var m=quest
	kicker.text="云端童话镇     /     第三封回信"
	title.text="两个人的夜航" if m.data.last==0 else "灯火接力"
	body.text=["伊诺轻轻敲了三下。蕾雅什么也没问，从身后拿出一副旧耳机。\n\n「左边给你，右边给我。今夜换你坐前面。」","三下敲门声传遍全镇。面包房先亮了，花房紧跟着亮了，连南港的船都摇了三次铃。\n\n伊诺在电台里笑着说，「收到。我看得见家了。」"][m.data.last]
	var best:float=m.data.get("best",0.0)
	footer.text=("金邮戳    %.1f 秒"%best if best>0 else "山间邮戳")+"     ·     书屋里多了一枚星形纪念章。"
	if page=="finish":footer.text+="\n天刚亮，山顶那间停运十年的邮台，寄来了一封挂号信。"


func act(i:int) -> void:
	var m=quest
	match page:
		"record":
			if i==1:
				ui.set_mode(source)
				return
			if source==ui.PanelState.JOURNAL and m.tracking:
				ui._begin()
				return
			ui.game.begin_chapter(2,source==ui.PanelState.TITLE)
		"book":
			if i==0:
				ui.open_map()
				return
		"scope":
			if i==0:
				if ready_light:m.expose(m.which_scope)
				else:
					ui.game.sound.effect("hover",.7)
					instruction.text="星光还在刻度外。把亮点移到十字中央。"
				return
		"plate":
			if i==0 and m.plates==3:
				present("prepare")
				return
			if i==0:
				ui.open_map()
				return
		"prepare":
			m.pack(i==1)
			ui.game.player.reset_to(ui.game.START,ui.game.START_HEADING)
			ui.game._note("折翼信已装好。向北转弯，靠近金色或青色邮台。")
		"retry":m.retry(i==1)
		"recipient":
			m.finish(i)
			return
		"finish","souvenir":
			if i==1:
				if page=="finish":
					ui.open_lantern("record")
					return
				ui.previous=ui.PanelState.PLAY
				ui.set_mode(ui.PanelState.JOURNAL)
				return
	ui._begin()


func align() -> void:
	aim=Vector2.ZERO
	aim_camera()


func point_at(event:InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		aim=(aim+event.position-Vector2(255,255)).limit_length(193)
		aim_camera()
		sight.accept_event()


func aim_camera() -> void:
	var tale=ui.game.story
	var i:int=quest.which_scope
	quest.signals[i].visible=true
	tale.lookout=i
	tale.zoomed=false
	tale.frame("scope")
	var camera:Camera3D=tale.camera
	var tangent:=tan(deg_to_rad(camera.fov)/2.0)
	var scale_factor:float=ui.panel_layer.scale.x/maxf(1.0,get_viewport().get_visible_rect().size.y)
	camera.basis=camera.basis*Basis(Vector3.UP,-atan(aim.x*scale_factor*2*tangent))*Basis(Vector3.RIGHT,-atan(aim.y*scale_factor*2*tangent))
	ready_light=aim.length()<22
	instruction.text="焦点稳定，留下底片" if ready_light else "把闪光对准镜心"
	focus.text="留下底片" if ready_light else "检查焦点"
	sight.queue_redraw()


func draw_finder() -> void:
	var p:=Vector2(255,255)-aim
	var ink:=Color("#102738")
	var light:Color=ui.MINT if ready_light else ui.GOLD
	for r in [26,17,9]:
		sight.draw_circle(p,r,Color(light,.16),true,-1,true)
	for i in 4:
		var arm:=Vector2.from_angle(i*PI*.5)
		var flap:=arm.orthogonal()*3
		sight.draw_colored_polygon(PackedVector2Array([p+arm*11,p+flap,p-arm*2,p-flap]),light)
	sight.draw_arc(Vector2(255,255),22,0,TAU,48,light,2.1,true)
	for i in 36:
		var d:=Vector2.from_angle(TAU*i/36.0)
		sight.draw_line(Vector2(255,255)+d*222,Vector2(255,255)+d*(207 if i%3==0 else 216),Color("#f6dd93cc"),1.6,true)
	sight.draw_arc(p,12,0,TAU,24,ink,5,true)
	sight.draw_arc(p,12,0,TAU,24,light,2.6,true)
	for i in 4:
		var d:=Vector2.from_angle(i*PI*.5)
		sight.draw_line(p+d*14,p+d*20,light,2,true)


func _process(delta:float) -> void:
	if not is_visible_in_tree():return
	if page=="finish":quest.animate_finale(delta)
	if page!="scope":return
	var motion:=Input.get_vector("strafe_left","strafe_right","walk_forward","walk_back")
	if motion.length_squared()>.001:
		aim=(aim+motion*delta*(86 if aim.length()<46 else 178)).limit_length(193)
		aim_camera()


func key_input(event:InputEvent) -> void:
	if event.is_action_pressed("pause_village"):
		if page=="record":ui.set_mode(source)
		elif page=="retry":act(0)
		else:ui._begin()
	elif event.is_action_pressed("examine") and page not in ["recipient","prepare"]:act(0)
	elif event is InputEventKey and event.pressed and not event.echo:
		if page=="finish" and event.physical_keycode==KEY_4:act(1)
		elif page=="scope" and event.physical_keycode==KEY_H:align()
		elif event.physical_keycode==KEY_1:act(0)
		elif event.physical_keycode==KEY_2:act(1)
