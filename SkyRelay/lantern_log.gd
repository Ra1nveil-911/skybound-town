extends RefCounted

# Only durable milestones live here. Vehicles, timers and panel state never survive a reload.
enum Step { IDLE, LETTER, TRAILS, BEACON, CAVE, BUOYS, ASCENT, POST, RETURN, REPLY, COMPLETE }
const SHELL := 0
const FORK := 1
const HORN := 2
const TONES := ["海螺", "音叉", "铜号"]
const BANDS := ["晨雾","松林","晚潮"]
const TARGETS := [3, 5, 2]
const WIND := 1
const FOREST := 2
const MILL := 4
const ALL := WIND | FOREST | MILL
var data:Dictionary
var step:int:
	get:return data.step
var tracking:bool:
	get:return step>Step.IDLE and step<Step.COMPLETE and data.follow
var previous:int:
	get:return data.ending

func load_page(source: Dictionary) -> void:
	data=source
	for item in [["step",0,Step.COMPLETE],["ending",-1,1],["endings",0,3],["traces",0,7],["views",0,3],["notes",0,3],["buoys",0,7],["choice",-1,1],["ink",0,31],["runs",0,999999],["pinned",0,2],["letters",0,31],["saved_lamps",0,7]]:
		var value=data.get(item[0],item[1])
		data[item[0]]=clampi(value if value is int else item[1],item[1],item[2])
	data.follow=data.get("follow",false)==true
	if data.has("roam") and data.roam not in [0,1,2,3]:data.erase("roam")
	if not data.get("visiting",0) is int:data.erase("visiting")
	if data.ending>=0:data.endings|=1<<data.ending
	if data.views==3:data.traces|=WIND
	if step==Step.TRAILS and data.traces==ALL:data.step=Step.BEACON
	if step==Step.CAVE and data.notes==3:data.step=Step.BUOYS
	if step==Step.COMPLETE and previous<0:data.step=Step.REPLY
	if step==Step.COMPLETE:data.follow=false

func start() -> void:
	if step in [Step.IDLE,Step.COMPLETE]:
		for key in ["traces","views","notes","buoys","pinned","saved_lamps"]:
			data[key]=0
		data.choice=-1
		data.step=Step.LETTER
		data.reverse=false
	data.follow=true

func advance(expected:int) -> bool:
	if not tracking or step!=expected or step>=Step.REPLY:return false
	data.step+=1
	return true

func trace(bit:int) -> bool:
	if not tracking or step!=Step.TRAILS or bit not in [WIND,FOREST,MILL] or data.traces & bit:return false
	data.traces|=bit
	if data.traces==ALL:advance(Step.TRAILS)
	return true

func expose(index:int) -> bool:
	if not tracking or step!=Step.TRAILS or index not in [0,1] or data.views & (1<<index):return false
	data.views|=1<<index
	if data.views==3:trace(WIND)
	return true

func order() -> Array:
	return [HORN,SHELL,FORK] if data.get("reverse",false) else [SHELL,HORN,FORK]

func sound_mask() -> int:
	var mask:=0
	for i in data.notes:mask|=1<<order()[i]
	return mask

func strike(index:int) -> bool:
	if not tracking or step!=Step.CAVE or data.notes>=3 or index!=order()[data.notes]:return false
	data.notes+=1
	if data.notes==3:advance(Step.CAVE)
	return true

func recover(index:int) -> bool:
	if not tracking or step!=Step.BUOYS or index<0 or index>2 or data.buoys & (1<<index):return false
	data.buoys|=1<<index
	return true

func dock() -> bool:
	return data.buoys==7 and advance(Step.BUOYS)

func finish(choice:int) -> bool:
	if not tracking or step!=Step.REPLY or choice not in [0,1]:return false
	data.ending=choice
	data.endings|=1<<choice
	data.runs+=1
	data.step=Step.COMPLETE
	data.follow=false
	return true
