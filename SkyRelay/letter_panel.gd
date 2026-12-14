extends Control

var ui
var tale
var page := ""
var source:=0
var onward:Button
var panel: Panel
var viewfinder := Control.new()
var lens_mask := ColorRect.new()
var scope_name: Label
var inscription: Label
var margins: Button
var zoom: Button
var eyebrow: Label
var title: Label
var body: Label
var postscript: Label
var notes: Array[Button] = []
var destinations: Array[Button] = []
var close: Button
var mark := preload("res://emblem.gd").new()


func setup(hud) -> void:
	ui=hud
	tale=ui.game.story
	panel=ui._panel(self,Rect2(692,73,528,574),Color("#112f37f5"),Color("#efd599aa"))
	eyebrow=ui._text(panel,"",Rect2(33,27,320,29),16,ui.MINT)
	ui._place(panel,mark,Rect2(368,27,125,34))
	title=ui._text(panel,"",Rect2(32,68,467,53),31,ui.GOLD)
	var rule := ColorRect.new()
	rule.color=Color("#dcc99866")
	ui._place(panel,rule,Rect2(34,132,460,1))
	body=ui._text(panel,"",Rect2(34,155,460,198),19)
	body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	body.add_theme_constant_override("line_spacing",6)
	postscript=ui._text(panel,"",Rect2(34,351,460,65),17,ui.MINT)
	postscript.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	for k in 3:
		notes.append(ui._button(panel,"bell%d"%k,tale.NOTES[k],Rect2(34+156*k,421,146,48),ring.bind(k)))
	for k in 2:
		destinations.append(ui._button(panel,"home%d"%k,tale.PLACES[k],Rect2(34+234*k,421,224,48),choose.bind(k)))
	margins=ui._button(panel,"margins","观景夹页",Rect2(34,421,458,48),turn_page)
	onward=ui._button(panel,"next_gale","第二章    收听海岬电台",Rect2(34,421,458,48),func():ui.open_gale("record"))
	ui._place(self,viewfinder,Rect2(0,0,1280,720))
	ui._place(viewfinder,lens_mask,Rect2(0,0,1280,720))
	lens_mask.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var vignette:=ShaderMaterial.new()
	vignette.shader=preload("res://shaders/viewfinder.gdshader")
	lens_mask.material=vignette
	scope_name=ui._text(viewfinder,"",Rect2(240,28,800,48),24,ui.CREAM,true)
	scope_name.add_theme_constant_override("outline_size",4)
	scope_name.add_theme_color_override("font_outline_color",ui.INK)
	inscription=ui._text(viewfinder,"",Rect2(951,118,268,456),19,ui.CREAM)
	inscription.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	inscription.add_theme_constant_override("line_spacing",8)
	zoom=ui._button(viewfinder,"scope_zoom","拉近",Rect2(446,635,186,49),toggle_zoom,true)
	ui._button(viewfinder,"scope_done","放下望远镜",Rect2(648,635,186,49),finish)
	close=ui._button(panel,"letter_done","收好",Rect2(34,488,458,54),finish,true)


func present(which: String) -> void:
	page=which
	onward.visible=page=="finish"
	panel.visible=page!="scope"
	viewfinder.visible=page=="scope"
	if page=="scope":
		scope_name.text="西林观景台    /    镇中心" if tale.lookout==0 else "初雪峰    /    湖畔"
		zoom.text="拉近"
		inscription.visible=false
		return
	margins.visible=page in ["record","margins"]
	for b in notes:b.visible=page=="music"
	for b in destinations:b.visible=page=="choose"
	eyebrow.text="柳树邮局     /     第一封信"
	postscript.text=""
	close.text="收好"
	match page:
		"mail":
			title.text="寄给明天的信"
			body.text="给第一位找到这封信的飞行员：\n\n等我长高，就能给夜航的人点灯了。万一我忘记了，请替我找回小镇醒来的声音，把信带上天。\n\n落款被雨水洇开了，只剩一只歪歪的小翅膀。"
			postscript.text=tale.summary() if tale.stage!=tale.Stage.SEALED else "信封里藏着三样东西。面包屑、蓝花瓣，还有一张旧船票。"
			close.text="接下这封信" if tale.stage==tale.Stage.SEALED else "收好旧信"
		"music":
			title.text="小镇醒来的声音"
			update_notes()
		"choose":
			title.text="灯要挂在哪里？"
			body.text="蕾雅把信纸翻过来。铅笔画的小飞机下面，歪歪扭扭地写着伊诺的名字。\n\n「机场的灯能照着夜航的人落地。湖边的灯，能让每一条晚归的船也找得到家。」"
			postscript.text="挂灯之前，还能回旅馆改选。"
			close.text="再想一想"
		"finish":
			title.text=["跑道尽头的星星","湖面上的第二个月亮"][tale.data.home]
			eyebrow.text="柳树邮局     /     回信"
			body.text=["「昨晚落地时，我一眼就认出了那盏灯。伊诺站在下面，个子已经比十年前画的那架飞机还高了。」","「昨晚我从湖上飞过，灯在水里晃呀晃。泰德的小船先靠了岸。等我落地，他们都在等我吃夜宵。」"][tale.data.home]+"\n\n「明天换我送信。谢谢你替我们记住这个约定。」\n\n蕾雅"
			postscript.text=tale.PLACES[tale.data.home]+"的灯刚亮起，钟楼就多响了一声。电台里，有人在喊「爸爸」。"
			close.text="继续探索"
		"record":
			margins.text="观景夹页    %d / 2"%(int(tale.data.get("outlook0",false))+int(tale.data.get("outlook1",false)))
			title.text=tale.objective()
			var text: String=tale.summary()+"\n\n"
			for k in 3:
				text+=tale.WITNESS[k][0]+"    "+(tale.WITNESS[k][3] if tale.has_voice(k) else "还没有听到这段回忆。")+"\n"
			body.text=text
			postscript.text="南港风灯   "+("已点亮" if tale.data.sky&1 else "未点亮")+"      海岬风灯   "+("已点亮" if tale.data.sky&2 else "未点亮")
			close.text="重玩第一章" if tale.stage==tale.Stage.COMPLETE else ("去取信" if tale.stage==tale.Stage.SEALED else "继续追踪")
		"margins":
			eyebrow.text="柳树邮局     /     观景夹页"
			title.text="镜筒上的两行小字"
			body.text="西林    "+(tale.MARGINS[0] if tale.data.get("outlook0",false) else "松林深处的木台上，黄铜镜筒正对着小镇。")
			body.text+="\n\n初雪峰    "+(tale.MARGINS[1] if tale.data.get("outlook1",false) else "盘山路尽头有一面红旗，镜筒对着湖心。")
			postscript.text="两处字迹旁都刻着一只小翅膀。" if tale.data.get("outlook0",false) and tale.data.get("outlook1",false) else "镜筒拉开时，藏在铜环下的刻字才露出来。"
			margins.text="翻回信件"
			close.text="收好手记"


func turn_page() -> void:
	present("margins" if page=="record" else "record")


func update_notes() -> void:
	var memory := ""
	for k in 3:
		memory+=tale.WITNESS[k][0]+"    "+(tale.WITNESS[k][3] if tale.has_voice(k) else "还差这段回忆。")+"\n"
	var tune := PackedStringArray()
	for k in 3:tune.append(tale.NOTES[tale.performed[k]] if k<tale.performed.size() else "…")
	body.text=memory+"\n"+"     /     ".join(tune)
	postscript.text=tale.last_result if tale.last_result else ("按清晨发生的先后，奏出三声铃音。" if tale.solving else tale.summary())
	close.text="收好信件" if tale.stage==tale.Stage.SKY else "离开风铃台"


func ring(k: int) -> void:
	tale.strike(k)
	update_notes()


func choose(k: int) -> void:
	tale.send_to(k)
	ui._begin()
	ui.game._note("带着回信灯去"+tale.PLACES[k])


func toggle_zoom() -> void:
	tale.zoomed=not tale.zoomed
	tale.frame("scope")
	zoom.text="拉远" if tale.zoomed else "拉近"
	inscription.visible=tale.zoomed
	if tale.zoomed:
		tale.read_margin()
		inscription.text="铜环下的刻字\n\n「"+tale.MARGINS[tale.lookout]+"」\n\n已收录至观景夹页"


func finish() -> void:
	if page=="mail" and tale.stage==tale.Stage.SEALED:
		tale.data.read=true
		tale.data.follow=true
		tale.persist()
		ui.game._note("信里的面包屑还带着栗子的香气")
	if page=="record":
		ui.game.begin_chapter(0,source==ui.PanelState.TITLE)
	ui._begin()


func key_input(event: InputEvent) -> void:
	if event.is_action_pressed("examine") and page!="choose":
		finish()
		return
	if not event is InputEventKey or not event.pressed or event.echo:return
	var k: int=event.physical_keycode-KEY_1
	if page=="finish" and k==1:ui.open_gale("record")
	elif page=="music" and k>=0 and k<3:ring(k)
	elif page=="choose" and k>=0 and k<2:choose(k)
