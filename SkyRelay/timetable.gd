extends RefCounted

# Positions use the same X,Z metres as the walking routes, with intermediate
# points for doorsteps, the fountain, the inn staircase and the east bridge.
const PLACES := {
	"hangar":Vector2(-22.02,-.21), "bakery":Vector2(-9.62,10.26),
	"flower":Vector2(8.05,2.05), "suite":Vector2(10.9,-10.51),
	"boathouse":Vector2(26.94,9.18), "plane":Vector2(-17.28,4.95),
	"watering":Vector2(6.51,2.88), "fresh":Vector2(-7.71,10.42),
	"square":Vector2(-3.42,3.47), "table":Vector2(1.74,3.99),
	"cafe":Vector2(12.46,33.18), "terrace":Vector2(13.76,33.5),
	"well":Vector2(3.13,.25), "fish":Vector2(22.25,14.65),
	"cargo":Vector2(16.46,15.92), "bar":Vector2(76.48,107.65),
	"beacon":Vector2(113.12,92.14), "till":Vector2(9.38,-10.45)
}
const TIMETABLE := [
	[[0.,"hangar","休息"],[7.67,"plane","检查飞机"],[9.,"job0","安排起飞"],[11.43,"square","广场午餐"],[12.76,"job0","安排起飞"],[15.17,"cargo","码头卸货"],[16.84,"job0","整理邮袋"],[21.76,"hangar","休息"]],
	[[0.,"bakery","休息"],[5.85,"fresh","烤面包"],[7.7,"job1","卖面包"],[11.02,"cafe","咖啡馆午餐"],[12.88,"job1","卖面包"],[15.86,"fresh","补货"],[16.92,"job1","收拾面包篮"],[21.32,"bakery","休息"]],
	[[0.,"flower","休息"],[7.82,"watering","浇花"],[9.23,"job2","扎花束"],[11.86,"table","广场午餐"],[12.55,"job2","扎花束"],[15.74,"watering","补货"],[17.12,"job2","整理花架"],[21.09,"flower","休息"]],
	[[0.,"suite","休息"],[6.8,"job3","招待旅客"],[11.6,"well","广场午餐"],[12.52,"job3","招待旅客"],[15.88,"till","清点房间"],[16.68,"job3","招待旅客"],[21.76,"suite","休息"]],
	[[0.,"beacon","灯塔值守"],[4.18,"job4","湖边散步"],[10.82,"terrace","咖啡馆午餐"],[12.49,"job4","修补渔网"],[15.85,"fish","钓鱼"],[16.46,"bar","酒馆晚餐"],[20.28,"beacon","灯塔值守"]]
]
const WORK := ["检查飞机","烤面包","浇花","补货","清点房间","码头卸货","钓鱼","灯塔值守","修补渔网"]
const PACE := [1.43,1.32,1.13,1.25,1.16]
var actors
var network:=AStar2D.new()
var ids:={}
var places:Dictionary
var goal:=["job0","job1","job2","job3","job4"]
var duty:=["安排起飞","卖面包","扎花束","招待旅客","湖边散步"]
var routes:=[[],[],[],[],[]]
var moving:=[false,false,false,false,false]
var yaw:=[0.,0.,0.,0.,0.]
var excluded:Array[RID]=[]
var last_hour:=-1.
var previous_slot:=-1
var route_faults:=0

func _link(line:Array) -> void:
	var prev:=-1
	for key in line:
		var p:Vector2=places[key] if key is String else Vector2(key[0],key[1])
		if not ids.has(p):
			ids[p]=ids.size()
			network.add_point(ids[p],p)
		var here:int=ids[p]
		if prev>=0 and prev!=here and not network.are_points_connected(prev,here):
			network.connect_points(prev,here)
		prev=here


func setup(residents) -> void:
	actors=residents
	places=PLACES.duplicate()
	for i in 5:
		var spot:Vector3=actors.PEOPLE[i][2]
		places["job%d"%i]=Vector2(spot.x,spot.z)
		excluded.append(actors.actors[i].get_parent().get_rid())
	# Pass east of the turning wingtip and the airport mail stop.
	_link(["hangar",[-18.54,1.2],"job0","plane",[-16.14,5.96],[-16.06,8.25],[-16.38,10.95],[-13.4,13.15],[-10.1,14.4],[-7.5,14.65],[-3.55,13],[-3.5,10],[-2.7,7],"square",[-.9,3.3],"table",[3.7,1.9],[4.7,2.9],[5.75,3.35],"watering","job2","flower"])
	_link(["bakery","fresh","job1",[-7.29,12.02],[-4.9,12.3],[-3.55,13]])
	_link(["table","well",[3.95,-3.35],[4.65,-4.85],[5.9,-5.3],[7.75,-5.2],[9.25,-5.15],[9.25,-6.25],[9.25,-9.88],"till","job3","suite"])
	_link([[-3.55,13],[-3.86,19.5],[-3.86,28.13],[.34,34.28],[5,37],[9.4,36.25],[14.94,35.9],"terrace","cafe"])
	_link([[-3.5,10],[-.4,10.6],[4.2,13.1],[8.2,14.2],[12.3,14.35],[14.8,14.62],"cargo",[18.6,16.06],"job4",[23,14],[24.6,14],[29,11],"boathouse"])
	_link(["job4",[21.52,15.1],"fish"])
	_link([[24.6,14],[24.9,17],[36,20],[46,20],[59,20],[72,18],[82,33],[83,58],[71,89],[80,95],[91,99],[105,95],"beacon"])
	_link([[36,20],[32,27],[32.3,31.2],[25.8,31.8],[20.2,34.2],[14.94,35.9]])
	_link([[32.3,31.2],[33,49],[44,49],[57,49],[64,69],[71,89]])
	_link([[71,89],[69.1,96.4],[70.5,101.5],[72.8,104.68],[75.22,105.9],"bar"])


func _choose(i:int,hour:float) -> Array:
	var row:Array=TIMETABLE[i][0]
	for next in TIMETABLE[i]:
		if next[0]>hour:break
		row=next
	# Keep the last handoff at the inn available throughout the reply scene.
	var tale=actors.get_parent().story
	if i==3 and tale.stage in [tale.Stage.RETURN,tale.Stage.INN,tale.Stage.DECISION,tale.Stage.DELIVERY]:
		return [0.,"job3","等候回信"]
	return row


func _elevation(i:int,pt:Vector2,base:float,warp:bool) -> float:
	if pt==places["job%d"%i]:return actors.PEOPLE[i][2].y
	var top:=Vector3(pt.x,base+.54,pt.y)
	if warp:top.y=11.7 if pt.x>100 else (2.06 if pt.y<0 or pt.y>29 else .83)
	var ray:=PhysicsRayQueryParameters3D.create(top,Vector3(pt.x,-4. if warp else base-4.,pt.y),1,excluded)
	var hit=actors.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():return base
	return hit.position.y+.019


func _assign(i:int,row:Array,warp:bool) -> void:
	var person:Node3D=actors.actors[i].get_parent()
	duty[i]=row[2]
	var end:Vector2=places[row[1]]
	if goal[i]==row[1] and not warp:return
	goal[i]=row[1]
	routes[i].clear()
	if warp:
		var y:=_elevation(i,end,person.position.y,true)
		person.position=Vector3(end.x,y,end.y)
		person.reset_physics_interpolation()
		return
	var cur:=Vector2(person.position.x,person.position.z)
	var first:=network.get_closest_point(cur)
	var path:=network.get_point_path(first,ids[end])
	for v in path:
		if cur.distance_squared_to(v)>.001:routes[i].append(v)
	if routes[i].is_empty() and cur.distance_to(end)>.3:route_faults+=1


func activity(i:int) -> String:
	if moving[i]:return "前往"+duty[i]
	return duty[i]


func _pass_visitor(i:int,person:Node3D,at:Vector2,visitor:Vector3) -> void:
	var game=actors.get_parent()
	if game.flying or not game.player.active or absf(person.position.y-visitor.y)>.7:return
	var vel:Vector3=game.player.velocity
	var travel:=Vector2(vel.x,vel.z)
	if travel.length_squared()<1.:return
	var ahead:=travel.normalized()
	var side:=ahead.orthogonal()
	var gap:=at-Vector2(visitor.x,visitor.z)
	var lateral:=side.dot(gap)
	if ahead.dot(gap)<.02 or ahead.dot(gap)>3.1 or absf(lateral)>.75:return
	# A short detour retains the current destination and keeps both colliders live.
	if lateral<0:side=-side
	var dest:Vector2=routes[i][0]
	if (dest-at).normalized().dot(side)>.54:return
	for offset in [side,-side]:
		var shift:Vector2=offset*(.91-offset.dot(gap))
		var goal_pt:=at+shift
		var h:=_elevation(i,goal_pt,person.position.y,false)
		var foot:=Vector3(goal_pt.x,h,goal_pt.y)
		if absf(h-person.position.y)>.21 or game.island.water_at(foot)>h+.1:continue
		var check:=PhysicsRayQueryParameters3D.create(foot+Vector3.UP*.27,foot-Vector3.UP*.28,1,excluded)
		if actors.get_world_3d().direct_space_state.intersect_ray(check).is_empty():continue
		var start:=person.global_transform.translated(Vector3.UP*.22)
		if person.test_move(start,Vector3(shift.x,0,shift.y)):continue
		routes[i].push_front(goal_pt)
		break


func update(dt:float,hour:float,visitor:Vector3) -> void:
	var jump:=last_hour>=0. and absf(wrapf(hour-last_hour,-12.,12.))>.27
	var slot:=floori(hour*120.)
	var changed:=jump or slot!=previous_slot
	previous_slot=slot
	last_hour=hour
	for i in 5:
		moving[i]=false
		if actors.speaking==i:continue
		if changed:_assign(i,_choose(i,hour),jump)
		if routes[i].is_empty():continue
		var person:Node3D=actors.actors[i].get_parent()
		var at:=Vector2(person.position.x,person.position.z)
		if person.position.distance_squared_to(visitor)<11.:
			_pass_visitor(i,person,at,visitor)
		var target:Vector2=routes[i][0]
		var dest:=at.move_toward(target,PACE[i]*dt)
		var next:=Vector3(dest.x,person.position.y,dest.y)
		if next.distance_squared_to(visitor)<.92 and next.distance_squared_to(visitor)<person.position.distance_squared_to(visitor):
			continue
		var h:=_elevation(i,dest,person.position.y,false)
		next.y=move_toward(person.position.y,h,dt*2.85)
		yaw[i]=atan2(target.x-at.x,target.y-at.y)
		person.position=next
		moving[i]=true
		if dest.is_equal_approx(target):
			routes[i].pop_front()
			if routes[i].is_empty():person.position.y=h


func heading(i:int,default_angle:float) -> float:
	if moving[i]:return yaw[i]
	match goal[i]:
		"plane":return -.88
		"watering":return 1.85
		"fish":return PI+.39
		"beacon":return 2.76
		"cargo":return -.44
		"cafe","terrace":return PI
		"square":return 2.45
		"well":return -.9
		"table":return -2.59
	return default_angle
