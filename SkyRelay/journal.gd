extends Node3D

signal discovered(index: int)
const STAMPS := [
	["灯塔来信", Vector3(115, 35, 88), "海岬灯塔"],
	["西林松果", Vector3(-97, 19, -47), "西林木台"],
	["山泉水滴", Vector3(54, 15, -99), "苍月瀑布"],
	["初雪印记", Vector3(-13, 68, -147), "山顶观景台"],
	["潮声海螺", Vector3(65, 5, 146), "南港栈桥"]
]
var letter := {}
var gale := {}
var echo := {}
var lantern := {}
var waypoints := {}
var rooms := {}
var daily := {"coins":0,"parcel":-1,"turn":0,"keepsakes":0}
var met := {}
var stamps := {}
var sights := {}
var flights := 0
var landings := 0
var spinning: Array[Node3D] = []
var tick := 0.0
var selected := -1
const SAVE_NAME := "skybound-windrose.cfg"
var travel := {"landings":0, "splashes":0, "found":false, "cards":0}
var save_file := "user://" + SAVE_NAME


func _ready() -> void:
	name = "Postmarks"
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("#ffca59")
	gold.emission_enabled = true
	gold.emission = Color("#f0982e")
	gold.emission_energy_multiplier = 1.45
	var ring := TorusMesh.new()
	ring.inner_radius = 1.02
	ring.outer_radius = 1.15
	ring.rings = 28
	ring.ring_segments = 8
	ring.material = gold
	var star := PrismMesh.new()
	star.size = Vector3(.57, .91, .15)
	star.material = gold
	for i in STAMPS.size():
		var marker := Node3D.new()
		marker.position = STAMPS[i][1]
		add_child(marker)
		var rim := MeshInstance3D.new()
		rim.mesh = ring
		rim.rotation.x = PI / 2
		marker.add_child(rim)
		for k in 4:
			var point := MeshInstance3D.new()
			point.mesh = star
			point.rotation.z = PI / 2 * k
			point.position = point.basis.y * .31
			marker.add_child(point)
		spinning.append(marker)


func visit(index: int, track := true) -> void:
	met[index] = true
	if track and not stamps.has(index):
		selected = index
	save_progress()


func advance(delta: float, point: Vector3, in_air: bool) -> void:
	tick += delta
	for i in STAMPS.size():
		if stamps.has(i):
			continue
		var marker := spinning[i]
		marker.rotation.y = tick * 1.3 + i
		marker.position.y = STAMPS[i][1].y + .36 * sin(tick * 1.53 + i)
		var offset: Vector3 = point - STAMPS[i][1]
		if in_air:
			if offset.length() > 17.5:
				continue
		elif Vector2(offset.x, offset.z).length() > 5.3 or absf(offset.y) > 30:
			continue
		stamps[i] = true
		marker.hide()
		if selected == i:
			selected = -1
		save_progress()
		discovered.emit(i)


func objective() -> String:
	if selected >= 0:
		return "寻访" + STAMPS[selected][2]
	if flights == 0:
		return "从柳树机场起飞"
	if landings == 0:
		return "在柳树机场降落"
	if stamps.size() == STAMPS.size() and met.size() == 5:
		return "环岛邮路已完成"
	for i in met:
		if not stamps.has(i):
			return "寻访" + STAMPS[i][2]
	return "拜访镇上的居民"


func save_progress() -> void:
	var file := ConfigFile.new()
	for key in ["met", "stamps", "sights", "flights", "landings", "selected"]:
		file.set_value("journal", key, get(key))
	file.set_value("story", "tomorrow", letter)
	file.set_value("story", "gale", gale)
	file.set_value("story", "echo", echo)
	file.set_value("story","lantern",lantern)
	file.set_value("journal", "waypoints", waypoints)
	file.set_value("journal", "interiors", rooms)
	file.set_value("journal", "daily", daily)
	file.set_value("journal","travel",travel)
	var next:=save_file+".next"
	var backup:=save_file+".bak"
	file.set_value("journal","edition","homeward")
	var err:=file.save(next)
	var probe:=ConfigFile.new()
	if err!=OK or probe.load(next)!=OK or probe.get_value("journal","edition","")!="homeward" or probe.encode_to_text()!=file.encode_to_text():
		push_warning("Could not verify the new journal. Previous save kept.")
		return
	# Only rotate a readable file. A recovered backup must survive a failed write.
	if FileAccess.file_exists(save_file) and _readable(save_file):
		err=DirAccess.rename_absolute(save_file,backup)
		if err!=OK:
			push_warning("Unable to back up journal: "+error_string(err))
			return
	err=DirAccess.rename_absolute(next,save_file)
	if err!=OK:
		push_warning("Unable to finish journal: "+error_string(err))


func _readable(path:String) -> bool:
	if not FileAccess.file_exists(path):return false
	var cfg:=ConfigFile.new()
	if cfg.load(path)!=OK or not cfg.has_section("journal"):return false
	if cfg.get_value("journal","edition","")=="homeward":
		return cfg.get_value("story","lantern",null) is Dictionary and cfg.has_section_key("journal","daily")
	for key in ["met","stamps","sights","flights","landings","selected","waypoints","interiors","daily"]:
		if cfg.has_section_key("journal",key):return true
	return cfg.has_section("story")


func restore() -> void:
	var file := ConfigFile.new()
	var source := save_file
	for candidate in [save_file,save_file+".next",save_file+".bak"]:
		if _readable(candidate):
			source=candidate
			break
	# Older releases replace the whole journal when saving. Only import from them.
	if source.get_file() == SAVE_NAME and not _readable(source):
		for previous in ["skybound-homeward.cfg","skybound-homeward.cfg.next","skybound-homeward.cfg.bak","skybound-moonmirror.cfg","skybound-trilogy.cfg", "skybound-gale.cfg", "skybound.cfg"]:
			var candidate := save_file.get_base_dir().path_join(previous)
			if _readable(candidate):
				source = candidate
				break
	if not _readable(source) or file.load(source) != OK:
		return
	var story_data = file.get_value("story", "tomorrow", {})
	if story_data is Dictionary:
		letter = story_data
	var rescue=file.get_value("story","gale",{})
	if rescue is Dictionary:gale=rescue
	var last_post = file.get_value("story","echo",{})
	if last_post is Dictionary:echo=last_post
	var book=file.get_value("story","lantern",{})
	if book is Dictionary:lantern=book
	var sites = file.get_value("journal","waypoints",{})
	if sites is Dictionary:waypoints=sites
	var buildings=file.get_value("journal","interiors",{})
	if buildings is Dictionary:
		rooms=buildings
	var journey=file.get_value("journal","travel",{})
	if journey is Dictionary:
		for field in ["landings","splashes","cards"]:
			var raw=journey.get(field,0)
			travel[field]=clampi(raw,0,15 if field=="cards" else 999999) if raw is int else 0
		travel.found=journey.get("found",false)==true or travel.cards>0
	var local=file.get_value("journal","daily",{})
	if local is Dictionary:
		for key in daily.keys():
			if local.get(key) is int:daily[key]=maxi(-1 if key=="parcel" else 0,local[key])
		if daily.parcel>3:daily.parcel=-1
		daily.keepsakes&=15
	for key in ["met", "stamps", "sights"]:
		var values = file.get_value("journal", key, {})
		if values is Dictionary:
			for k in values:
				if k is int and k >= 0 and k < 5:
					get(key)[k] = true
	flights = maxi(0, int(file.get_value("journal", "flights", 0)))
	landings = maxi(0, int(file.get_value("journal", "landings", 0)))
	selected = clampi(int(file.get_value("journal", "selected", -1)), -1, 4)
	if stamps.has(selected):
		selected = -1
	for i in stamps:
		spinning[i].hide()
