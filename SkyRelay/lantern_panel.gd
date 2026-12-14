extends Control

var ui
var m
var source:=0
var page:=""
var sheet:Panel
var header:Label
var title:Label
var body:Label
var aside:Label
var main:Button
var back:Button
var strip:Control
var options:Array[Button]=[]
var dials:=[0,0,0]
var slips:=[]
var strikes:=0
var missed:=0
var phase:=0.
var marks:Array[Panel]=[]
var subtitles:Panel
var words:Label
var scene_name:Label
var screen_fade:=ColorRect.new()
var controls:=Control.new()
var banner:Label
var curtain:Button
var press_space:Button
var _last_frame_us:=0
var frame_locked:=OS.has_feature("movie") or DisplayServer.get_name()=="headless"

func setup(hud) -> void:
	ui=hud
	m=ui.game.lantern
	sheet=ui._panel(self,Rect2(319,67,642,586),Color("#0d2a34fc"),Color("#ead39d"))
	header=ui._text(sheet,"",Rect2(40,28,390,29),16,ui.MINT)
	title=ui._text(sheet,"",Rect2(39,64,564,52),29,ui.GOLD)
	ui._place(sheet,preload("res://emblem.gd").new(),Rect2(476,25,123,31))
	for i in 10:marks.append(ui._panel(sheet,Rect2(40+i*57,129,49,4),ui.INK))
	body=ui._text(sheet,"",Rect2(40,154,562,186),20)
	body.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_constant_override("line_spacing",6)
	aside=ui._text(sheet,"",Rect2(40,407,563,77),17,ui.MINT)
	aside.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	main=ui._button(sheet,"lantern_main","收信",Rect2(40,498,274,53),act.bind(0),true)
	back=ui._button(sheet,"lantern_other","返回",Rect2(328,498,274,53),act.bind(1))
	for i in 3:
		var button=ui._button(sheet,"reed"+str(i),"",Rect2(40+191*i,340,180,52),pick.bind(i))
		button.add_theme_font_size_override("font_size",17)
		options.append(button)
	strip=Control.new()
	ui._place(sheet,strip,Rect2(40,316,562,88))
	strip.draw.connect(wind_scale)
	strip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	screen_fade.color=Color("#091d2b")
	screen_fade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ui._place(self,screen_fade,Rect2(-1700,-1000,4680,2720))
	subtitles=ui._panel(self,Rect2(89,562,1102,115),Color("#09232ccf"),Color("#b0b4a745"))
	scene_name=ui._text(subtitles,"",Rect2(26,10,1048,32),17,ui.GOLD)
	words=ui._text(subtitles,"",Rect2(26,41,1046,62),24)
	words.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var paper_font:=SystemFont.new()
	paper_font.font_names=["KaiTi","STKaiti","Microsoft YaHei UI","Noto Serif CJK SC"]
	paper_font.font_weight=550
	words.add_theme_font_override("font",paper_font)
	ui._place(self,controls,Rect2(811,24,436,40))
	banner=ui._text(controls,"",Rect2(0,0,284,40),16,ui.CREAM)
	banner.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	banner.add_theme_color_override("font_outline_color",ui.INK)
	banner.add_theme_constant_override("outline_size",4)
	curtain=ui._button(controls,"curtain","回到小镇",Rect2(304,0,132,40),leave_film)
	press_space=ui._button(controls,"fireworks","直接看烟花",Rect2(118,0,174,40),skip_film)
	for button in [curtain,press_space]:
		button.focus_mode=Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size",16)
		button.add_theme_stylebox_override("normal",ui._box(Color("#0b2838ac"),Color("#d1e9e038")))

func _tracks() -> String:
	var clues:=[]
	for i in 3:
		if m.data.traces&(1<<i):clues.append(["晨雾  三","松林  五","晚潮  二"][i])
	return "     ·     ".join(clues) if clues.size()>0 else "纸套里的三格都还空着。"

func present(key:String) -> void:
	page=key
	sheet.visible=page!="finish"
	subtitles.visible=not sheet.visible
	screen_fade.visible=not sheet.visible
	controls.visible=not sheet.visible
	if page=="finish":
		get_viewport().gui_release_focus()
		m.art.start_film()
		_last_frame_us=Time.get_ticks_usec()
		_caption()
		return
	header.text="终章     /     环岛值班簿"
	title.text=m.TITLES[m.step]
	body.text=m.HELP[m.step]
	aside.text=m.detail()
	main.text="收好"
	back.text="返回"
	main.disabled=false
	back.visible=true
	strip.visible=false
	for option in options:
		option.hide()
		option.disabled=false
	for i in 10:
		marks[i].add_theme_stylebox_override("panel",ui._box(ui.MINT if i+1<m.step else (ui.GOLD if i+1==m.step else Color("#38535a"))))
	match page:
		"record":
			if m.step==m.Step.IDLE:
				main.text="赴最后一班夜航"
				var previous:int=ui.game.echo.data.get("last",-1)
				body.text=m.HELP[0]+"\n\n"+["蕾雅摘下那副共用的耳机。弟弟刚平安落地，耳机里竟又响起了三声。","昨夜全镇都接通了电台。钟声散去后，米拉听见山顶有人回敲了三下。","镇上用三下敲门声求助。可山顶的邮台已经停运十年，谁还在那儿守夜？"][previous if previous>=0 else 2]
				aside.text="寄件人   空白       ·       收件人   下一位领航员"
			elif m.step==m.Step.COMPLETE:
				main.text="重走终章"
				back.text="重温归航与烟花"
				body.text=ending_text()
				aside.text="航次  %d    ·    回信  %d / 2    ·    旅途仍在继续"%[m.data.runs,int(bool(m.data.endings&1))+int(bool(m.data.endings&2))]
			else:
				main.text="继续旅程"
				if m.step==m.Step.TRAILS:
					_trail_controls()
				elif m.step==m.Step.CAVE:aside.text=m.sequence()+"     已唤醒 %d / 3"%m.data.notes
				elif m.step==m.Step.BEACON:aside.text=_tracks()
				elif m.step==m.Step.BUOYS:
					aside.text=m.detail()+"    "+("三卷齐了，驶回南港。" if m.data.buoys==7 else "录音卷会自动收好。")
				elif source!=ui.PanelState.TITLE and m.step==m.Step.POST and ui.game.plane.position.distance_to(ui.game.plane.PARK)<3:
					body.text="山顶的报务员还在等你。云雀号已回到山下，再从柳树机场飞到瀑顶，找到停机坪旁的红邮筒。"
				elif source!=ui.PanelState.TITLE and m.step==m.Step.RETURN and ui.game.plane.position.distance_to(ui.game.plane.PARK)<3:
					body.text="你的录音还在。请先飞回瀑顶机场，或从主页继续本章，再从山顶把回信带回柳树。"
		"invitation":
			header.text="一封倒着寄的信"
			title.text="给下一个不敢起飞的人"
			var home:int=ui.game.story.completed_home()
			var place:String="红邮筒" if home<0 else ui.game.story.PLACES[home]+"的回信灯"
			body.text="「我在"+place+"旁看到了你的名字。可有谁问过，你第一次飞的时候怕不怕？」\n\n信封里有三把小钥匙。一把沾着麦粉，一把缠着松针，还有一把，系在一根很长的线上。"
			_trail_controls()
			main.text="展开环岛图"
			back.text="收好来信"
		"cabin":
			slips.clear()
			title.text="被风吹乱的值班簿"
			body.text="抽屉里三张纸都沾着松脂。\n\n「把一天拼起来，我就告诉你，松林里有几个人在听。」"
			aside.text="纸角印着三个不同的时刻。"
			main.text="重新排列"
			for i in 3:
				options[i].text=["月升了","晨霜未化","正午的影子"][i]
				options[i].show()
		"mill":
			title.text="风车下的和弦"
			body.text="琴箱上刻着三处磨痕。风穿过铜管，金色区间里传来和声。\n\n「风慢下来的时候，替我把这支曲子接完吧。」"
			strip.show()
			strikes=0
			missed=0
			phase=0.
			aside.text="已合声   0 / 3"
			main.text="合奏"
		"trace":
			var i:int=m.active_clue
			title.text=["晨雾散开了","五个人的名字","麦粉里的脚印"][i]
			body.text=["山脊上亮了一下，海边回了两下。玻璃片晒出一行字。\n\n「三盏灯。头一盏照给远行的人，后两盏照给等他回来的人。」","清早，烤炉里的火先醒。正午，浇花的人接过听筒。入夜，旅馆里还留着热水。\n\n五个人轮流值班，却没有一个人在末尾署名。","第三只风管里掉出一小截蜡纸。两排脚印一大一小，都朝着灯塔。\n\n「走夜路时我牵着弟弟。后来我飞过海峡，他把我的名字写在灯里。」"][i]
			aside.text=_tracks()
			main.text="去下一站" if m.count<3 else "去灯塔"
			back.text="查看环岛图"
		"tuner":
			title.text="三路收音机"
			body.text="「值班时别说名字，就用我们约好的数字。听见几盏灯，看见几个人，数到几排脚印？」\n\n三枚拨轮停在旧刻度上。"
			dials=[0,0,0]
			aside.text=_tracks()
			main.text="接通电台"
			_draw_dials()
		"tide":
			title.text="海水退去以后"
			var gold:bool=ui.game.gale.data.get("ending",-1)==0
			body.text=("金色长明灯下，翡恩从木匣里取出半张潮汐表。" if gold else "米拉看着灯塔的余光，一点一点抄下了乐谱。")+"\n\n「你听过回声吗？海岬下面有一座旧邮站，天花板上全是星星。我小时候，总以为海是倒过来的天空。」"
			aside.text="南港东侧   ·   "+m.sequence()
			main.text="收好乐谱"
			back.text="查看环岛图"
		"logbook":
			title.text="一场没有发生的海难"
			body.text="录音最后，传来了三次敲击。\n\n「那年大雾，山上一架飞机也没失踪。因为海上的人整夜摇铃。谁都说自己只是碰巧醒着。」"
			aside.text="三枚旧浮标还在海面上。海燕号的钥匙就挂在南港。"
			main.text="动身"
			back.text="查看环岛图"
		"ocean":
			title.text=m.LIGHTS[m.active_clue]
			body.text=["有人一边和面一边说话。\n\n「我把第一炉面包烤焦了。她问我灯会亮到几点。我哪儿知道，就说，等你回来吃早饭。」","水滴敲着甲板。\n\n「那天救我的人手也在抖。所以我知道，是可以一边害怕，一边把手伸出去的。」","少年的声音细得像一根线。\n\n「姐，要是哪天轮到我，别告诉大家我哭了。啊，还有，替我谢谢一直开着灯的那个人。」"][m.active_clue]
			aside.text=m.detail()
			main.text="驶回南港" if m.data.buoys==7 else "继续寻声"
			back.hide()
		"ashore":
			title.text="缺席的第六个人"
			body.text="三卷录音里有五个声音。第六把椅子空着，桌面上刻着云雀号的轮廓。\n\n「当初约好，每个人值一夜。今天轮到你。瀑布顶上的小机场，终于又能降落了。」"
			aside.text="柳树机场   →   瀑顶机场   ·   东侧红邮筒"
			main.text="回镇准备"
			back.text="查看环岛图"
		"signal":
			title.text="有人在呼叫你"
			body.text="「这里是伊诺。山下起雾了。我知道航向，也记得怎么落地。可我的手还在抖。你第一次飞的时候，是什么感觉？」\n\n话筒里传来很轻的三声。"
			aside.text="收发机还亮着。"
			main.text="我也怕过"
			back.text="我陪你数灯"
		"takehome":
			title.text="两架飞机之间"
			body.text=("「真的吗？那我不用装得像个老手了。」" if m.data.choice==0 else "「一盏、两盏……第五盏旁边是我家的窗户！」")+"\n\n伊诺在山下喊出你的呼号。「换我了。你慢慢飞。我会一直听到你落地。」"
			aside.text="带着接收机飞回柳树机场，停稳后取出最后一封信。"
			main.text="返航"
			back.hide()
		"reply":
			title.text="信封上，你的笔迹"
			body.text="挂号信的第二层纸终于松开。原来信是空白的。十年来，每位平安到家的人，都在里面留过一句话。\n\n你也提起了笔。下一位飞行员拆开时，你希望他看见什么？"
			aside.text="这一页会留在小岛上。"
			main.text="给他留一盏灯"
			back.text="把整条邮路交给他"
	main.grab_focus()

func _trail_controls():
	for i in 3:
		options[i].text=m.trail_name(i)
		options[i].show()
		options[i].disabled=bool(m.data.traces&(1<<i))
	aside.text=_tracks()

func _draw_dials():
	for i in 3:
		options[i].text=m.Log.BANDS[i]+"     %02d"%dials[i]
		options[i].show()

func pick(i:int) -> void:
	if options[i].disabled:return
	match page:
		"record","invitation":
			if page=="record":
				ui.game.begin_chapter(3,source==ui.PanelState.TITLE)
			m.pin(i)
			ui._begin()
		"cabin":
			if i==[1,2,0][slips.size()]:
				options[i].disabled=true
				slips.append(i)
				aside.text=["早班  ·  炉口有个没睡着的孩子。","午班  ·  花架上多了一张值班表。","夜班  ·  仍有人在等。"][slips.size()-1]
				ui.game.sound.effect("bell%d"%i)
				if slips.size()==3:m.clue_done(1)
			else:
				aside.text="墨迹接不上。"+["一天刚刚开始。","最短的影子落到窗下。","星星亮了。"][slips.size()]
		"tuner":
			dials[i]=(dials[i]+1)%7
			_draw_dials()
			ui.game.sound.effect("bell%d"%i,.81+.061*dials[i])

func act(i:int) -> void:
	match page:
		"record":
			if i==1:
				if m.step==m.Step.COMPLETE:present("finish")
				else:ui.set_mode(source)
				return
			ui.game.begin_chapter(3,source==ui.PanelState.TITLE)
		"invitation":
			if i==0:
				ui.open_map()
				return
		"cabin":
			if i==0:
				present("cabin")
				return
		"mill":
			if i==0:
				var gap:float=absf(needle()-sweet())
				if gap<width():
					ui.game.sound.effect("bell%d"%strikes)
					strikes+=1
					aside.text="已合声   %d / 3"%strikes
					if strikes==3:m.clue_done(2)
				else:
					missed+=1
					aside.text="风掠过了琴键。再等一拍。    %d / 3"%strikes
				return
		"tuner":
			if i==0:
				if dials==m.Log.TARGETS:m.tune()
				else:
					var matched:=0
					for k in 3:
						if dials[k]==m.Log.TARGETS[k]:matched+=1
					aside.text="接通 %d / 3    ·    "%matched+_tracks()
				return
		"trace","tide","logbook","ashore":
			if i==1:
				ui.open_map()
				return
		"signal":
			m.transmit(i)
			return
		"reply":
			if m.tracking and m.step==m.Step.REPLY:
				m.data.memories=m.art.Memories.route(ui.game)
			m.conclude(i)
			return
		"finish":
			leave_film()
			return
	ui._begin()

func sweet() -> float:
	return [.71,.27,.61][mini(strikes,2)]

func width() -> float:
	return minf(.28,.105+.026*missed+(.05 if ui.game.plane.reduced_motion else 0.))

func needle() -> float:
	return .5+.49*sin(phase)

func wind_scale() -> void:
	strip.draw_rect(Rect2(0,33,562,20),Color("#315660"))
	strip.draw_rect(Rect2((sweet()-width())*562,30,width()*1124,26),ui.GOLD)
	for j in range(1,30):
		strip.draw_line(Vector2(j*18.7,60),Vector2(j*18.7,71 if j%5==0 else 65),ui.MINT,1.)
	strip.draw_circle(Vector2(needle()*562,43),11,ui.INK)
	strip.draw_circle(Vector2(needle()*562,43),7,ui.CREAM)

func ending_text() -> String:
	return "「飞过最后一座山时，看左边。我会把灯留在那儿。」\n\n那盏灯一直亮在柳树机场。伊诺把值班表往左挪了一格，给你的名字留了位置。" if m.ledger.previous==0 else "「今晚你也来值班吧。第一封信，写给你自己。」\n\n广场上挂起一圈灯。现在，第一班夜航的人总会在上面找到一张空白的信纸。"

func _caption() -> void:
	var art=m.art
	var night:bool=art.in_festival
	press_space.visible=not night
	banner.visible=night
	subtitles.visible=not night
	if night:
		banner.text="归航之夜    ·    %02d 秒"%clampi(ceili(art.DURATION-art.elapsed),0,60)
		screen_fade.modulate.a=1.-smoothstep(0.,.38,minf(art.elapsed-art.Memories.LENGTH,art.DURATION-art.elapsed))
	else:
		screen_fade.modulate.a=art.memories.fade
		subtitles.modulate.a=1.-art.memories.fade
		scene_name.text="回忆录      /      "+art.Memories.CHAPTERS[art.cue]
		words.text=art.memories.notes[art.view]

func _process(delta:float) -> void:
	if not is_visible_in_tree():return
	if page=="mill":
		phase+=delta*maxf(.96,1.72-.12*missed)
		strip.queue_redraw()
	elif page=="finish" and m.art.last_hour>=0:
		# Godot caps simulation delta on slow frames. The two scores use real time.
		if not frame_locked:
			var now:=Time.get_ticks_usec()
			delta=(now-_last_frame_us)*.000001
			_last_frame_us=now
			if not m.art.in_festival:
				delta=minf(delta,m.art.Memories.LENGTH-m.art.elapsed)
		var was_night:bool=m.art.in_festival
		m.art.roll(delta)
		if m.art.in_festival and not was_night:_last_frame_us=Time.get_ticks_usec()
		_caption()
		if m.art.elapsed>=m.art.DURATION-.000001:leave_film()

func skip_film() -> void:
	if page!="finish" or m.art.last_hour<0 or m.art.in_festival:return
	m.art.skip_to_festival()
	_last_frame_us=Time.get_ticks_usec()
	_caption()

func leave_film() -> void:
	if page!="finish" or m.art.last_hour<0:return
	ui._begin()

func key_input(event:InputEvent) -> void:
	if page=="finish" and event.is_action_pressed("jump"):
		skip_film()
		return
	if event.is_action_pressed("pause_village"):
		if page=="record":ui.set_mode(source)
		elif page=="finish":leave_film()
		else:ui._begin()
	elif event.is_action_pressed("examine") and page not in ["reply","signal"]:act(0)
	elif event is InputEventKey and event.pressed and not event.echo:
		var i:int=event.physical_keycode-KEY_1
		if i in [0,1,2] and page in ["cabin","tuner"]:pick(i)
		elif i in [0,1] and page not in ["mill","cabin","tuner"]:act(i)
