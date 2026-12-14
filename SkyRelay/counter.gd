extends RefCounted

# Source, destination, parcel, story, arrival, payment.
const LETTERS := [
	[7,6,"归航钟谱","旧航图里夹着一页钟谱，角上沾着蓝色的封蜡。守钟人来信说，缺了这一页，教堂的晚钟总少一个音。","最后一个音穿过冰面。远处的灯塔，回应了两声短笛。",8],
	[6,2,"冰湖花种","守钟人在石阶下收了一袋花种。把它交给蔷薇，来年春天这里就能开出一条蓝色的小路。","蔷薇把花种摊在窗边，说要给雪山留一半。",6],
	[2,13,"露水香草","咖啡馆的老板在找一种配热可可的香草。蔷薇只摘了最嫩的几片。","柜台里飘出一阵薄荷香，一杯热可可已经打包好。",5],
	[13,7,"热可可","山谷书屋的店主又在通宵补书。橘窗咖啡馆给他留了一杯加肉桂的热可可。","店主从杯套里抽出一张借书卡，下一趟山邮又有着落了。",5]
]
const SALES := {0:[0,"栗子面包",3],2:[1,"苍月花束",4],7:[2,"烫金诗集",5],14:[3,"铜星摆件",6]}
const ITEMS := ["Picnic","Bouquet","BoundBook","BrassStar"]
var game
var ui
var page:Panel
var line:Label
var wallet:Label
var heading:Label
var job:Button
var sale:Button
var room:Button
var loft:=Node3D.new()
var ornaments:Array[Node3D]=[]
var home:=false
var data:Dictionary


func setup(hud) -> void:
	ui=hud
	game=ui.game
	data=game.journal.daily
	page=ui._modal(ui.PanelState.COUNTER,"山谷邮社",Rect2(354,104,572,510))
	wallet=ui._text(page,"",Rect2(344,28,194,39),19,ui.MINT)
	wallet.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	heading=ui._text(page,"",Rect2(34,91,505,38),21,ui.GOLD)
	line=ui._text(page,"",Rect2(34,137,500,107),18,ui.CREAM)
	line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	job=ui._button(page,"errand","",Rect2(34,258,504,50),deliver,true)
	sale=ui._button(page,"goods","",Rect2(34,319,504,50),buy)
	room=ui._button(page,"loft","登上阁楼",Rect2(34,319,504,50),enter)
	ui._button(page,"counter_close","返回",Rect2(34,421,504,52),ui._begin)
	loft.name="Attic"
	game.rooms.add_child(loft)
	loft.hide()


func fit(art) -> void:
	for key in ["Attic","HomeDesk","Quilt"]+ITEMS:
		var prop:=art.get_node(key) as Node3D
		prop.reparent(loft,false)
		prop.show()
		match key:
			"Attic":pass
			"HomeDesk":prop.position=Vector3(0,0,-2.68)
			"Quilt":prop.position=Vector3(2.74,0,-1.51)
			_:
				var i:=ornaments.size()
				prop.position=Vector3(-.633+i*.373,.82 if i!=2 else .865,-2.45)
				ornaments.append(prop)


func allowed() -> bool:
	return game.rooms.inside in [0,2,3,6,7,13,14] and game.rooms.near_table and not home and not game.gale.running and not game.echo.active_clock


func route() -> Array:
	return LETTERS[data.parcel if data.parcel>=0 else data.turn%LETTERS.size()]


func target() -> Array:
	if data.parcel<0:return []
	var i:int=route()[1]
	return [game.rooms.LABELS[i],game.rooms.ENTRY[i]]


func open() -> void:
	if not allowed():return
	ui.set_mode(ui.PanelState.COUNTER)
	refresh()


func refresh() -> void:
	var place:int=game.rooms.inside
	var post:=route()
	var from_here:bool=data.parcel<0 and post[0]==place
	var arrive:bool=data.parcel>=0 and post[1]==place
	wallet.text="%s   ·   %d 枚银币"%[game.rooms.LABELS[place],data.coins]
	heading.text=post[2]+"    ·    "+game.rooms.LABELS[post[0]]+" → "+game.rooms.LABELS[post[1]]
	line.text=post[3]
	job.disabled=not (from_here or arrive)
	if from_here:job.text="接下委托    + %d 枚银币"%post[5]
	elif arrive:job.text="交给"+game.rooms.LABELS[place]
	else:job.text=("送往" if data.parcel>=0 else "取件地点    ")+game.rooms.LABELS[post[1] if data.parcel>=0 else post[0]]
	sale.visible=SALES.has(place)
	room.visible=place==3
	if sale.visible:
		var good:Array=SALES[place]
		var owned:bool=(data.keepsakes & (1<<good[0]))!=0
		var closed:bool=place==14 and not game.daily.tavern_open
		sale.disabled=owned or closed or data.coins<good[2]
		sale.text=good[1]+("    ·    已放入阁楼" if owned else ("    ·    晚七点开售" if closed else "    ·    %d 枚银币"%good[2]))
	if not job.disabled:job.grab_focus()
	elif room.visible:room.grab_focus()
	elif sale.visible and not sale.disabled:sale.grab_focus()
	else:ui.buttons.counter_close.grab_focus()


func deliver() -> void:
	if not allowed() or ui.mode!=ui.PanelState.COUNTER:return
	var place:int=game.rooms.inside
	var post:=route()
	var message:String
	if data.parcel<0 and place==post[0]:
		data.parcel=data.turn%LETTERS.size()
		game.journal.lantern.erase("roam")
		message="已收件    ·    "+post[2]+"送往"+game.rooms.LABELS[post[1]]
	elif data.parcel>=0 and place==post[1]:
		data.parcel=-1
		data.coins+=post[5]
		data.turn+=1
		message=post[4]+"  +%d"%post[5]
		if place==6:game.sound.effect("bell2",.92)
	else:return
	game.journal.save_progress()
	ui._begin()
	game.sound.effect("stamp")
	game._note(message)


func buy() -> void:
	if not allowed() or ui.mode!=ui.PanelState.COUNTER:return
	var place:int=game.rooms.inside
	if not SALES.has(place) or (place==14 and not game.daily.tavern_open):return
	var good:Array=SALES[place]
	var bit:int=1<<good[0]
	if data.coins<good[2] or data.keepsakes&bit:return
	data.coins-=good[2]
	data.keepsakes|=bit
	game.journal.save_progress()
	game.sound.effect("stamp")
	refresh()


func enter() -> void:
	if not allowed() or game.rooms.inside!=3 or ui.mode!=ui.PanelState.COUNTER:return
	home=true
	var r=game.rooms
	r.art.hide()
	r._clear()
	loft.show()
	for i in ornaments.size():ornaments[i].visible=bool(data.keepsakes&(1<<i))
	r._shell()
	r._shape(Vector3(2.74,.421,-1.51),Vector3(1.55,.84,2.46))
	r._shape(Vector3(0,.41,-2.68),Vector3(1.71,.82,.715))
	game.player.reset_to(r.ORIGIN+Vector3(0,.11,2.53),0.)
	ui._begin()
	game._note("旅行家旅馆   ·   你的阁楼")


func rest() -> void:
	if not home or game.paused:return
	var clock=game.weather
	var times:=[6.05,8.1,12.1,16.12,19.22,22.17]
	var next:float=times[0]
	for h in times:
		if h>clock.hour+.06:
			next=h
			break
	clock.hour=next
	clock.advance(0)
	game._note("休息到   "+clock.time_label())
	game.sound.effect("bell0",.91)


func close_home() -> void:
	home=false
	loft.hide()
