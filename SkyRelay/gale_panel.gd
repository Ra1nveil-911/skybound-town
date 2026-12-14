extends Control

var ui
var mission
var page := ""
var source := 0
var title:Label
var channel:Label
var message:Label
var logline:Label
var primary:Button
var secondary:Button
var onward:Button
var step_marks: Array[Panel]=[]
var strip:Panel
var needle:Panel
var pointer:=0.0
var catches:=0
var sweet_spot:=.5
var zone:Panel


func setup(hud) -> void:
	ui=hud
	mission=ui.game.gale
	var sheet=ui._panel(self,Rect2(357,101,566,518),Color("#0e2a35fa"),Color("#f5d8898f"))
	ui._place(sheet,preload("res://emblem.gd").new(),Rect2(420,25,110,30))
	channel=ui._text(sheet,"",Rect2(32,25,382,32),16,ui.MINT)
	title=ui._text(sheet,"",Rect2(31,66,506,54),31,ui.GOLD)
	for i in 6:
		step_marks.append(ui._panel(sheet,Rect2(34+84*i,133,77,4),ui.INK))
	message=ui._text(sheet,"",Rect2(34,161,496,182),20)
	message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	message.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	message.add_theme_constant_override("line_spacing",7)
	logline=ui._text(sheet,"",Rect2(34,338,496,76),17,ui.MINT)
	logline.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	strip=ui._panel(sheet,Rect2(34,298,496,24),Color("#335460"))
	zone=ui._panel(strip,Rect2(195,0,106,24),ui.GOLD)
	needle=ui._panel(strip,Rect2(3,-5,6,34),Color.WHITE,ui.INK)
	primary=ui._button(sheet,"gale_main","",Rect2(34,430,243,54),act.bind(0),true)
	secondary=ui._button(sheet,"gale_secondary","",Rect2(289,430,243,54),act.bind(1))
	onward=ui._button(sheet,"next_echo","第三章    初雪峰的回声",Rect2(34,276,496,50),func():ui.open_echo("record"))


func present(key:String) -> void:
	page=key
	onward.visible=page in ["epilogue","gift"]
	message.add_theme_font_size_override("font_size",18 if onward.visible else 20)
	message.add_theme_constant_override("line_spacing",3 if onward.visible else 7)
	var m=mission
	channel.text="第二章     /     海岬电台"
	strip.hide()
	title.text=m.TITLES[m.step]
	message.text=m.NOTES[m.step]
	logline.text="航段 %d / 6     ·     "%clampi(m.step,1,6)+("等待接应" if m.kit<0 else m.SUPPLIES[m.kit])
	primary.text="继续追踪" if m.tracking else "接听电台"
	secondary.text="返回"
	for i in 6:
		var current:int=[0,0,1,2,3,4,4,5,6][m.step]
		var color:Color=ui.GOLD if current==i else (ui.MINT if current>i else Color("#335460"))
		step_marks[i].add_theme_stylebox_override("panel",ui._box(color))
	match key:
		"cups","missing","gift":
			channel.text="后日谈     /     两杯热可可"
			title.text={"cups":"肉桂和一杯无糖的","missing":"丢失的第三盏灯","gift":"橘窗下的灯"}[key]
			message.text={"cups":"纸杯套里夹着一张画。画里有灯塔，有邮船，岸上还有个举着灯的小姑娘。\n\n店主说，米拉和翡恩在停潮酒馆靠窗的位子等你。","missing":"翡恩把肉桂推给女儿。米拉没接，指着画问他，小时候我站在岸上等你，手里那盏灯呢？\n\n“风暴里掉了。我最后看见它，是在海岬正南。”","gift":m.AFTER_NOTES[6]}[key]
			logline.text=m.AFTER_TITLE[m.coda] if key!="gift" else "纪念物    ·    守夜人的手提灯"
			primary.text="收好杯套" if key=="cups" else ("出发" if key=="missing" else "收下故事")
			secondary.text="留在店里"
		"record":
			if m.step==m.Step.IDLE:
				message.text="“这里是米拉。能听见吗？灯塔停了。我爸还在海上……别跟着那盏红灯！”\n\n钟楼多敲的那一下，来自海上的求救信号。"
				logline.text="先去管理处。只有出海和升空后才会开始计时。"
				if ui.game.story.completed_home()>=0:
					message.text="伊诺刚从"+ui.game.story.PLACES[ui.game.story.completed_home()]+"回来，追着那一声钟响接通了海岬电台。\n\n「这里是米拉。灯塔停了，我爸还在海上……别跟着那盏红灯！」"
			elif m.step==m.Step.COMPLETE:
				primary.text="重玩第二章"
				if m.coda!=6:
					secondary.text="追踪后日谈" if not m.tracking else "暂停后日谈"
					title.text="两杯热可可"
					message.text=m.AFTER_NOTES[m.coda]
				else:message.text=m.AFTER_NOTES[6]
				if m.data.has("offshore_best"):
					logline.text="最快用时  %.1f 秒     ·     完成 %d 次"%[m.data.offshore_best,m.data.get("finishes",1)]
				elif m.data.has("best"):
					logline.text="近岸纪录  %.1f 秒     ·     远海航线待挑战"%m.data.best
				else:
					logline.text="完成 %d 次     ·     远海航线待挑战"%m.data.get("finishes",1)
			elif m.running:
				secondary.text="暂离航段"
				logline.text="任务计时已暂停。暂离会回到本段起点。"
			elif m.tracking:
				secondary.text="暂停追踪"
		"dispatch":
			title.text="比平时多出的一声钟响"
			message.text="米拉敲的是旧邮船的求救码。她和守灯人分散了，备用发信机还锁在湖心的漂流箱里。\n\n去拿一份补给。选好后还能在另一家店更换。"
			logline.text="保温面包多争取 18 秒。防潮花蜡让船舵抵御旋流。"
			primary.text="去面包房"
			secondary.text="去花房"
		"harbor":
			title.text="两张湿透的夜航证"
			message.text="照片上的小米拉坐在父亲肩头，伸手去够灯塔的玻璃罩。背面写着，今晚是他退休前最后一次值班。\n\n两枚金色浮标还亮着。驾驶海燕号把他们都接回来。"
			logline.text="外海搜救共 %d 秒。西南约 151 米，东南约 191 米。避开红圈，接近金灯时刹车。"%[m.SEA_SECONDS+(m.EXTRA_TIME if m.kit==0 else 0)]
			primary.text="搭便车去南港"
			secondary.text="沿南路步行"
		"sky":
			title.text="海上还有一艘邮船"
			message.text=("米拉先上了船。她把父亲冻僵的手塞进自己的围巾。" if m.data.first==0 else "翡恩先上了船。他一直攥着女儿小时候画的航图。")+"\n\n“邮船还在往礁石区开！” 飞过三道风门，把备用发信机的脉冲送回灯塔。"
			logline.text="离地后有 46 秒。穿过最后一道风门再返航。"
			primary.text="搭便车去机场"
			secondary.text="留在南港"
		"retry":
			title.text="这一趟没赶上"
			message.text=m.error+"\n\n前面的调查和补给都保留了。"
			logline.text="重试从"+("南港泊位" if m.step==m.Step.HARBOR else "柳树机场")+"出发。"
			primary.text="重试这一段"
			secondary.text="稍后再来"
		"signal":
			title.text="接通最后一道灯语"
			message.text="发条还在空转。等白针进入金色区域，连续锁住三次脉冲。\n\n米拉在电台里轻声数着拍子。"
			pointer=0
			catches=0
			_tune()
			strip.show()
			primary.text="锁住脉冲"
			secondary.text="暂时离开"
		"choice":
			title.text="把灯交给谁"
			message.text="港口传来两声汽笛。邮船已经转向。翡恩把守灯人的钥匙放在桌上。\n\n“从前是我替全镇的人留灯。往后，你们想让它怎么亮？”"
			logline.text="常亮的金灯留给守灯人。青色的双闪交给米拉。"
			primary.text="金灯长明"
			secondary.text="青灯双闪"
		"epilogue":
			title.text="最后一次换班" if m.data.ending==0 else "海岬的新暗号"
			message.text=("暖金色照进旅馆的双人房。翡恩终于脱下那件旧雨衣，第一次在山谷里看见自己守了半辈子的灯。" if m.data.ending==0 else "青光在海岬上闪了两下。邮船也回了两下。米拉笑起来，这是她小时候喊父亲回家吃饭的暗号。")
			if ui.game.story.stage==ui.game.story.Stage.COMPLETE:
				message.text+="\n\n"+ui.game.story.PLACES[ui.game.story.data.home]+"的回信灯也亮着。两条邮路终于连在了一起。"
			logline.text="海上 %.1f 秒    飞行 %.1f 秒    最快 %.1f 秒\n米拉倒回录音。第三声敲门，竟然来自初雪峰。"%[m.data.sea,m.data.air,m.data.best]
			primary.text="回到小镇"
			secondary.text="两杯热可可" if m.coda<6 else "查看航程"


func _tune() -> void:
	sweet_spot=[.53,.25,.73][catches]
	zone.position.x=sweet_spot*490-53
	logline.text="锁定脉冲    %d / 3"%catches


func _process(delta:float) -> void:
	if not is_visible_in_tree() or page!="signal" or not get_window().has_focus() and DisplayServer.get_name()!="headless":return
	pointer=fposmod(pointer+delta*(.72+catches*.12),2.0)
	needle.position.x=(1.0-absf(1.0-pointer))*490.0


func act(i:int) -> void:
	var m=mission
	match page:
		"record":
			if i==0:
				ui.game.begin_chapter(1,source==ui.PanelState.TITLE)
			elif m.step==m.Step.COMPLETE and m.coda<6:
				if m.tracking:m.untrack()
				else:
					if source==ui.PanelState.TITLE:ui.game.prepare_departure()
					m.afterword()
			elif not m.tracking:
				ui.set_mode(source)
				return
			elif m.running or m.step==m.Step.LAND:
				m.cancel_trip()
				m.retry(false)
			else:m.untrack()
		"dispatch":
			m.side=i
			m.data.side=i
			m._save()
		"harbor","sky":
			if i==0:m.transfer()
		"retry":m.retry(i==0)
		"signal":
			if i==0:
				if absf(needle.position.x-490*sweet_spot)<=53:
					ui.game.sound.effect("bell%d"%catches)
					catches+=1
					if catches==3:present("choice")
					else:_tune()
				else:
					logline.text="慢一点，听米拉数拍子。已锁定 %d / 3"%catches
					ui.game.sound.effect("hover",.54)
				return
		"choice":
			m.choose(i)
			return
		"epilogue":
			if i==1 and m.coda<6:m.afterword()
			elif i==1:
				source=ui.PanelState.PLAY
				present("record")
				return
	ui._begin()


func key_input(event:InputEvent) -> void:
	if event.is_action_pressed("examine"):act(0)
	elif event.is_action_pressed("pause_village"):
		if page=="record":ui.set_mode(source)
		elif page=="retry":act(1)
		else:ui._begin()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode==KEY_3 and onward.visible:ui.open_echo("record")
		elif event.physical_keycode==KEY_1:act(0)
		elif event.physical_keycode==KEY_2:act(1)
