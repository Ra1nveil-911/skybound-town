extends Node3D

const PEOPLE := [
	["伊诺", "机场管理员", Vector3(-18.92, 0.04, 4.1), 0.75,
	 "你来的时候，风向袋正往海那边飘。云雀号的油箱已经加满了，今天的第一封信就交给你吧。",
	 "飞过东南边的红白灯塔。旧邮路的第一枚邮戳，就藏在塔灯上方。"],
	["伯特", "面包店老板", Vector3(-7.13, 0.12, 10.75), 0.48,
	 "刚出炉的栗子面包，闻到了吗？以前每天清晨，我都给西林的护林员留一只。",
	 "穿过机场西北的松林，找找木头观景台。树顶上有一枚松果邮戳。"],
	["蔷薇", "花店老板", Vector3(7.18, .16, 2.49), -.90,
	 "蓝色苍月草喜欢凉爽的水雾。我把去年的花种埋在了山脚，不知道今年开了没有。",
	 "循着河水往北飞，在瀑布前找一枚水滴邮戳。"],
	["蕾雅", "旅馆前台", Vector3(9.64, 1.45, -11.26), -.35,
	 "阁楼一直为赶夜航的人留着。晴天推开北窗，连山巅木台上的旗子都看得清。",
	 "北面的雪峰上有枚雪花邮戳。飞高一点，别让山雾遮住了视线。"],
	["泰德", "湖边居民", Vector3(19.95, 0.02, 16.06), -.82,
	 "我的小船今天休息。以前邮船在南港靠岸时，这里的钟都要敲上三遍。",
	 "去南边的双栈桥看看。最远那排系船桩旁，藏着一枚海螺邮戳。"]
]
var actors: Array[Node3D] = []
var schedule:=preload("res://timetable.gd").new()
const Performer = preload("res://performer.gd")
var speaking := -1
var portrait := Camera3D.new()
var portrait_fill := OmniLight3D.new()


func populate(_island: Node3D) -> void:
	name = "Residents"
	portrait.name = "Conversation"
	portrait.fov = 49.0
	add_child(portrait)
	portrait_fill.visible = false
	portrait_fill.light_color = Color("#ffe6cb")
	portrait_fill.omni_range = 3.5
	portrait_fill.omni_attenuation = .85
	portrait_fill.light_energy = 1.28
	add_child(portrait_fill)
	for i in PEOPLE.size():
		var person := StaticBody3D.new()
		person.name = "Resident%d" % i
		add_child(person)
		person.position = PEOPLE[i][2]
		person.rotation.y = PEOPLE[i][3]
		var shape := CapsuleShape3D.new()
		shape.radius = .26
		shape.height = 1.54
		var collision := CollisionShape3D.new()
		collision.name = "Resident%dBody"%i
		collision.shape = shape
		collision.position.y = .77
		person.add_child(collision)
		var figure := Performer.new()
		person.add_child(figure)
		figure.prepare(i)
		actors.append(figure)
	schedule.setup(self)


func frame_speaker(visitor: Vector3) -> void:
	var focus := actors[speaking].global_position + Vector3.UP * 1.28
	var axis := visitor - focus
	axis.y = 0
	axis = axis.normalized()
	if axis.is_zero_approx():
		axis = Vector3.BACK
	var side := axis.cross(Vector3.UP)
	var best := -INF
	var chosen := focus + axis * 1.2
	var space := get_world_3d().direct_space_state
	for amount in [1.0, -1.0, 1.52, -1.52, .66, -.66]:
		var wanted: Vector3 = focus + axis * 1.60 + side * amount * .86 + Vector3.UP * .28
		var ray := PhysicsRayQueryParameters3D.create(focus, wanted, 5, [actors[speaking].get_parent().get_rid()])
		var hit := space.intersect_ray(ray)
		if hit:
			wanted = hit.position.move_toward(focus, .2)
		var score := minf(1.82, wanted.distance_to(focus)) - absf(absf(amount)-1.0)*.43
		if speaking == 2 and amount < 0:score += .19
		if score > best:
			chosen = wanted
			best = score
	portrait_fill.global_position = focus + axis * 1.21 + Vector3.UP * .53
	portrait_fill.visible = true
	portrait.global_position = chosen
	portrait.look_at(focus - Vector3.UP * .074)
	portrait.make_current()


func nearest(point: Vector3) -> int:
	var index := -1
	var distance := 2.42
	for i in actors.size():
		var d := point.distance_to(actors[i].global_position)
		if d < distance:
			index = i
			distance = d
	return index


func animate(delta: float, visitor: Vector3) -> void:
	schedule.update(delta,get_parent().weather.hour,visitor)
	for i in actors.size():
		var actor := actors[i] as Performer
		var offset := visitor - actor.global_position
		var distance_squared := offset.length_squared()
		var facing: float = schedule.heading(i,PEOPLE[i][3])
		if not schedule.moving[i] and distance_squared < 14.0 and absf(offset.y) < 2.0 and (speaking==i or not schedule.duty[i] in ["钓鱼","浇花"]):
			facing = atan2(offset.x, offset.z)
		var person := actor.get_parent() as Node3D
		person.rotation.y = rotate_toward(person.rotation.y, facing, delta * (4.4 if speaking == i else 2.3))
		actor.walking=schedule.moving[i]
		actor.working=schedule.duty[i] in schedule.WORK and schedule.routes[i].is_empty()
		actor.advance(delta, distance_squared, speaking == i)


func line_pair(i:int) -> Array:
	var usual:Array=[PEOPLE[i][4],PEOPLE[i][5]]
	var duty:String=schedule.duty[i]
	var lines:={
		"烤面包":["刚好，帮我听一听。","面包出炉时，外壳会噼啪响一小会儿。等它安静下来，就能切了。"],
		"浇花":["别踩到那圈水。苍月草渴了一夜，喝得可快。","要去看月镜冰湖吗？到了红白路标，顺着西边石路走，钟声就会从对岸传来。"],
		"检查飞机":["我在看起落架。昨天回来时，左轮带了两片金黄的树叶。","带回树叶没关系，下次记得也给我捎一张冰湖的照片。"],
		"码头卸货":["这箱是给书屋的。听听，一晃就有纸页响。","我可得先送它上岸。等水汽钻进箱里，书页就要卷边了。"],
		"灯塔值守":["灯亮起来以后，我就能看清海上的每一条白线。","有一条最远的，朝着冰湖去了。每次我眨眼，它就像在朝我挥手。"],
		"钓鱼":["嘘，浮子动了。","又是一片柳叶！今天已经钓上来四片，够给书屋做一套书签了。"],
		"补货":["下午的货刚送来，留一点空位给我。","最沉的那箱放在下面，这样就不会压坏浅色的那一层。"],
		"休息":["今天的活都收好了。你也刚回来吗？","再坐一会儿吧。风小了，山上的钟声就听得清了。"],
		"酒馆晚餐":["热汤端上来了，闻得见迷迭香吗？","我要趁天还没完全黑，沿海岬那条路去灯塔接班。"]
	}
	if duty.ends_with("午餐"):
		return [["面包里夹了点什么？怪香的。","伯特说是海盐。要是我告诉他我以为是风，他一定会笑。"],["杯子边上还有一圈奶泡。","这口面包正好拿来蘸。别告诉孩子们是我教的。"],["这束花是给广场长椅旁边那位客人的。","他天天来这里吃午饭，总要把最漂亮的花留给别人。"],["旅馆的客人说这里能听见喷泉在唱歌。","我今天特地早点来，想听听午间这一段。"],["这杯咖啡太烫，正好坐着等一趟船。","有时候光看着别人的船回来，心里也踏实。"]][i]
	return lines.get(duty,usual)


func speak(line: String) -> void:
	if speaking >= 0:
		actors[speaking].say(line)
