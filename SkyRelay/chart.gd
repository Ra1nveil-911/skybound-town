extends Control

const INK := Color("#193743")
const PAPER := Color("#fff0c5")
const GOLD := Color("#ffcb62")
var game
var topography: ImageTexture
var last_update := 0.0
var route_lines := [
	[Vector2(36,20),Vector2(36,11.1)],
	[Vector2(-97,-47),Vector2(-97,-49),Vector2(-95,-61.95),Vector2(-92,-81)],
	[Vector2(-95,-61.95),Vector2(-101.05,-61.95)],
	[Vector2(65,117),Vector2(65,118.15),Vector2(65,136.45),Vector2(65,145.3),Vector2(65,156),Vector2(65.64,160)],
	[Vector2(22,46),Vector2(28,47.64),Vector2(33,49)],
	[Vector2(68,-104),Vector2(68,-132),Vector2(68,-151),Vector2(88,-151),Vector2(91.45,-151),Vector2(91.45,-146.5),Vector2(87,-145.25)],
	[Vector2(-3,20),Vector2(-3.3,16),Vector2(-3,13),Vector2(-3,10),Vector2(-2.7,7),Vector2(-.9,3.3)],
	[Vector2(-23.6,0),Vector2(-20.3,2.1),Vector2(-17.85,5),Vector2(-17.4,8),Vector2(-16.9,10.95),Vector2(-13.4,13.15),Vector2(-10.1,14.4),Vector2(-7.5,14.65),Vector2(-3,13)],
	[Vector2(-3,13),Vector2(-9,12),Vector2(-9,9)],
	[Vector2(-3,10),Vector2(-.4,10.6),Vector2(4.2,13.1),Vector2(8.2,14.2),Vector2(12.3,14.35),Vector2(15.48,14.16)],
	[Vector2(15.48,14.16),Vector2(16.45,13.96),Vector2(18.8,13.38),Vector2(21.15,12.8),Vector2(22.18,12.55),Vector2(24,14.35),Vector2(27.7,13.3),Vector2(29.5,11.15),Vector2(29.3,10),Vector2(27.85,9.4),Vector2(27.25,8.1)],
	[Vector2(24,14.35),Vector2(24.6,14)],
	[Vector2(12.3,14.35),Vector2(14.8,14.62),Vector2(16.7,15.8),Vector2(18.6,16.06)],
	[Vector2(16.7,15.8),Vector2(17.2,16.84)],
	# The flower shop and the pier share a lane until the last bend.
	[Vector2(-.9,3.3),Vector2(1.5,2.9),Vector2(3.7,1.9),Vector2(4.7,2.9),Vector2(5.75,3.35),Vector2(9,2.94),Vector2(9,1.22)],
	[Vector2(5.75,3.35),Vector2(6.95,4.65),Vector2(8.25,5.18),Vector2(10.44,5),Vector2(13.5,5),Vector2(14.8,5),Vector2(15.85,7.58)],
	# Both stairs approach the plaza from the west of the fountain.
	[Vector2(-.9,3.3),Vector2(-2.75,1.8),Vector2(-2.9,-1.7),Vector2(-1.75,-3.5)],
	[Vector2(-1.75,-3.5),Vector2(-.8,-4.55),Vector2(-1.8,-5.6),Vector2(-3,-5.78),Vector2(-3,-8.13)],
	[Vector2(-1.75,-3.5),Vector2(-.25,-4.1),Vector2(1.25,-4.15),Vector2(2.6,-3.55),Vector2(3.95,-3.35),Vector2(4.65,-4.85),Vector2(5.9,-5.3),Vector2(7.75,-5.2),Vector2(9.25,-5.15),Vector2(9.25,-6.25),Vector2(9.25,-9.88),Vector2(10.5,-10.15),Vector2(12,-11.06)],
	[Vector2(65,118.15),Vector2(68.8,118.15),Vector2(71.14,115.12)],
	[Vector2(65,118.15),Vector2(61.2,118.15),Vector2(60.05,117.45)],
	[Vector2(-16.9,10.95),Vector2(-18,11.6),Vector2(-20.8,11.89),Vector2(-29,14),Vector2(-51,14),Vector2(-54,11)]
]


func _ready() -> void:
	var image := Image.load_from_file("res://assets/alpine_chart.png")
	image.generate_mipmaps()
	topography = ImageTexture.create_from_image(image)
	var paths = JSON.parse_string(FileAccess.get_file_as_string("res://assets/routes.json"))
	paths.append_array(JSON.parse_string(FileAccess.get_file_as_string("res://assets/gale_routes.json")))
	paths.append_array(JSON.parse_string(FileAccess.get_file_as_string("res://assets/alpine_route.json")))
	paths.append_array(JSON.parse_string(FileAccess.get_file_as_string("res://assets/harvest.json")).routes)
	for route in paths:
		var line := PackedVector2Array()
		for pt in route:
			line.append(Vector2(pt[0], pt[1]))
		if line[-1].is_equal_approx(Vector2(13,68.43)):line[-1]=Vector2(13,67.7)
		if line[-1].is_equal_approx(Vector2(115,90)):
			line.resize(line.size()-1)
			line.append_array(PackedVector2Array([Vector2(111,92.7),Vector2(111.6,94.2),Vector2(115,94.9),Vector2(115,92.55)]))
		# The older street survey ended behind the replacement bookshop door.
		if line[-1]==Vector2(4.8,40.6):
			var door:Vector3=preload("res://rooms.gd").ENTRY[7]
			line[-1]=Vector2(door.x,door.z)
		route_lines.append(line)
	var c:=preload("res://grotto.gd")
	for segment in [c.WEST,c.PASSAGE,c.EAST,c.TRAIL,c.RIDGE]:
		var trail:=PackedVector2Array()
		for point in segment:trail.append(Vector2(point.x,point.z))
		route_lines.append(trail)


func _process(delta: float) -> void:
	last_update += delta
	if visible and last_update >= .075:
		last_update = 0
		queue_redraw()


func _draw() -> void:
	if not is_instance_valid(game):
		return
	var center := size * .5
	var radius := minf(center.x, center.y) - 6
	var point: Vector3 = game.plane.position if game.flying else game.player.position
	if game.boats.active:point=game.boats.helm.position
	var here := Vector2(point.x, point.z)
	var scale_factor := radius / (275.0 if game.flying else 40.0)
	if game.boats.active:scale_factor=radius/(12.0 if game.boats.selected==0 else 83.0)
	if game.boats.active and game.boats.selected==1 and game.gale.running:scale_factor=radius/111.
	if game.drop.active:scale_factor=radius/72.
	var origin := Vector2.ZERO if game.flying else here
	draw_circle(center,radius+5,Color("#0d2939d9"),true,-1,true)
	draw_circle(center,radius+1,PAPER,true,-1,true)
	draw_circle(center,radius,Color("#317889"),true,-1,true)
	var polygon := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 72:
		var edge := Vector2.from_angle(i * TAU / 72.0) * radius
		polygon.append(center + edge)
		uvs.append(Vector2(.5,.5) + (origin + edge / scale_factor) / 552.0)
	draw_colored_polygon(polygon, Color.WHITE, uvs, topography)
	var island_offset:Vector2=(Vector2(game.windrose.CENTER.x,game.windrose.CENTER.z)-origin)*scale_factor
	if game.drop.travel.found or game.drop.on_islet or game.boats.active or game.flying or game.drop.active:
		var reach:=25.*scale_factor
		if island_offset.length()<radius+reach:
			if island_offset.length()+reach<=radius:
				draw_circle(center+island_offset,reach,Color("#e5c37d"))
				draw_circle(center+island_offset,reach*.86,Color("#629c74"))
			else:
				for k in 64:
					var a:=island_offset+Vector2.from_angle(k*TAU/64.)*reach
					var b:=island_offset+Vector2.from_angle((k+1)*TAU/64.)*reach
					if a.length()<radius and b.length()<radius:draw_line(center+a,center+b,Color("#ffe9ae"),2.1,true)
			for i in 4:
				var stop:Vector3=game.windrose.LANDMARKS[i]
				var pos:Vector2=(Vector2(stop.x,stop.z)-origin)*scale_factor
				if pos.length()<radius-3 and not game.flying:draw_circle(center+pos,3.4,GOLD if game.drop.travel.cards&(1<<i) else INK)
	for path in route_lines:
		for i in range(1,path.size()):
			_segment(center,radius,(path[i-1]-origin)*scale_factor,(path[i]-origin)*scale_factor,Color("#f2dc9a"),.9 if game.flying else 2.1)
	_segment(center,radius,(Vector2(-41,-77)-origin)*scale_factor,(Vector2(-41,77)-origin)*scale_factor,INK,4.4)
	_segment(center,radius,(Vector2(68,-160)-origin)*scale_factor,(Vector2(68,-104)-origin)*scale_factor,INK,4.4)
	_segment(center,radius,(Vector2(68,-159)-origin)*scale_factor,(Vector2(68,-105)-origin)*scale_factor,PAPER,1.2)
	for site in game.PLACES+[[null,game.rooms.ENTRY[6]],[null,game.rooms.ENTRY[7]],[null,game.rooms.ENTRY[13]],[null,game.rooms.ENTRY[14]]]:
		var v := (Vector2(site[1].x,site[1].z)-origin)*scale_factor
		if v.length()<radius-5:
			draw_rect(Rect2(center+v-Vector2(3,3),Vector2(6,6)),Color("#9a5136"))
	if not game.flying:
		for i in game.residents.actors.size():
			var p: Vector3 = game.residents.actors[i].global_position
			var v := (Vector2(p.x,p.z)-origin)*scale_factor
			if v.length()<radius-5:
				draw_circle(center+v,3.8,INK)
				draw_circle(center+v,2.6,PAPER if game.journal.met.has(i) else GOLD)
	var mission=game.gale
	if not game.flying:
		for spot in game.boats.BOARD:
			var loc:Vector2=(Vector2(spot.x,spot.z)-origin)*scale_factor
			if loc.length()<radius-6:
				draw_circle(center+loc,5.3,INK)
				draw_circle(center+loc,3.5,Color("#57cfed"))
	for place in [Vector2(36,8.8),Vector2(-101.6,-61.95)]:
		var pin:Vector2=(place-origin)*scale_factor
		if pin.length()<radius-6:
			draw_circle(center+pin,4.8,INK)
			draw_circle(center+pin,3.3,Color("#ff8957"))
	var field:Vector2=(Vector2(14,72)-origin)*scale_factor
	if field.length()<radius-5:draw_circle(center+field,3.5,Color("#f8c750"))
	if mission.tracking and mission.step==mission.Step.HARBOR and game.boats.selected==1:
		for eddy in mission.EDDIES:
			var spot:Vector2=(Vector2(eddy.x,eddy.z)-origin)*scale_factor
			if spot.length()+scale_factor*9.4<radius:
				draw_circle(center+spot,scale_factor*9.4,Color("#ee694999"))
				draw_arc(center+spot,scale_factor*9.4,0,TAU,26,Color("#ffc1a3"),1.3,true)
		for sailor in mission.people:
			if sailor.visible:
				var pos:=Vector2(sailor.position.x,sailor.position.z)
				draw_circle(center+((pos-origin)*scale_factor).limit_length(radius-5),5.6,GOLD)
	var last=game.lantern
	if last.tracking and last.step==last.Step.BUOYS and game.boats.selected==1:
		for i in last.SEA.size():
			var mark:Vector3=last.SEA[i]
			var v:Vector2=(Vector2(mark.x,mark.z)-origin)*scale_factor
			var received:bool=(last.data.buoys & (1<<i))!=0
			if received and v.length()>radius-7:continue
			var dot:=center+v.limit_length(radius-7)
			draw_circle(dot,5.2,INK,true,-1,true)
			draw_circle(dot,3.6,Color("#80dfcb") if received else GOLD,true,-1,true)
	var delivery:bool=game.counter.data.parcel>=0 and not game.lantern.data.has("roam")
	var active_stamp: int = -1 if last.tracking or mission.tracking or game.echo.tracking or delivery or game.story.tracked() else game.journal.selected
	for i in game.journal.STAMPS.size():
		if game.journal.stamps.has(i) or last.tracking or mission.tracking or game.echo.tracking:
			continue
		var goal: Vector3 = game.journal.STAMPS[i][1]
		var v := (Vector2(goal.x,goal.z)-origin)*scale_factor
		if v.length() < radius-5 or i == active_stamp:
			v = v.limit_length(radius-5)
			if i == active_stamp:
				draw_arc(center+v,6.3,0,TAU,20,PAPER,1.4,true)
			draw_circle(center+v,4.5,INK)
			draw_circle(center+v,3.2,GOLD)
	var plane := (Vector2(game.plane.position.x,game.plane.position.z)-origin)*scale_factor
	if not game.flying:
		var marker := center + plane.limit_length(radius-6)
		draw_circle(marker,5,INK)
		draw_line(marker-Vector2(4,0),marker+Vector2(4,0),PAPER,2,true)
		draw_line(marker-Vector2(0,4),marker+Vector2(0,4),PAPER,2,true)
	if game.drop.active or game.drop.on_islet or not game.side_goal.is_empty() or last.tracking or game.echo.tracking or mission.tracking or delivery or (game.story.tracked() and not game.boats.active):
		var dest: Array = game.navigation_goal(point)
		if not dest.is_empty():
			var wp: Vector3 = dest[1]
			var v := ((Vector2(wp.x,wp.z)-origin)*scale_factor).limit_length(radius-7)
			var diamond := PackedVector2Array([Vector2(0,-7),Vector2(6,0),Vector2(0,7),Vector2(-6,0),Vector2(0,-7)])
			for i in diamond.size():
				diamond[i]+=center+v
			draw_colored_polygon(diamond.slice(0,4),Color("#a3fbec"))
			draw_polyline(diamond,INK,1.8,true)
	var yaw: float = game.plane.rotation.y if game.flying else game.player.rotation.y
	var tip := center + ((here-origin)*scale_factor).limit_length(radius-6)
	var points := PackedVector2Array()
	for p in [Vector2(0,-9),Vector2(6,6),Vector2(0,3),Vector2(-6,6)]:
		points.append(tip+p.rotated(-yaw))
	draw_colored_polygon(points,Color("#fffbea"))
	points.append(points[0])
	draw_polyline(points,INK,1.35,true)
	draw_circle(center+Vector2(0,-radius),8.0,INK)
	draw_string(ThemeDB.fallback_font,center+Vector2(-4,-radius+4),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,11,PAPER)


func _segment(center: Vector2, radius: float, a: Vector2, b: Vector2, color: Color, width: float) -> void:
	var v := b-a
	var length := v.length_squared()
	if length < .00001:
		return
	var t := -a.dot(v)/length
	var closest := a + v*t
	var disc := radius*radius-closest.length_squared()
	if disc<0:
		return
	var scale_delta := sqrt(disc/length)
	var start := maxf(t-scale_delta,0)
	var finish := minf(t+scale_delta,1)
	if finish>start:
		draw_line(center+a+v*start,center+a+v*finish,color,width,true)
