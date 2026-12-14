extends SceneTree
const Journal=preload("res://journal.gd")
var failed:=false

func _initialize():
	run.call_deferred()

func check(ok:bool, label:String):
	print("PASS " if ok else "FAIL ",label)
	failed=failed or not ok

func load_slot(dir:String):
	var j=Journal.new()
	j.save_file=dir.path_join(j.SAVE_NAME)
	root.add_child(j)
	j.restore()
	return j

func run():
	for suffix in ["",".next",".bak"]:
		var sandbox=DirAccess.create_temp("windrose_migration")
		var dir=sandbox.get_current_dir()
		var home=dir.path_join("skybound-homeward.cfg")
		var old=ConfigFile.new()
		old.set_value("journal","edition","homeward")
		old.set_value("journal","daily",{"coins":76,"turn":3})
		old.set_value("journal","waypoints",{1:true,13:true})
		old.set_value("story","tomorrow",{"stage":2})
		old.set_value("story","gale",{"rescued":3})
		old.set_value("story","echo",{"plates":2})
		old.set_value("story","lantern",{"step":9,"ending":1})
		check(old.save(home+suffix)==OK,"stage prior journal "+suffix)
		if suffix!="":
			FileAccess.open(home,FileAccess.WRITE).close()
		var sha=FileAccess.get_sha256(home+suffix)
		var new=load_slot(dir)
		check(new.lantern.get("ending")==1 and new.letter.get("stage")==2 and new.gale.get("rescued")==3 and new.echo.get("plates")==2,"import four chapters "+suffix)
		check(new.waypoints.has(13) and new.daily.coins==76 and not new.travel.found and new.travel.cards==0,"default travel without losing destinations "+suffix)
		check(not FileAccess.file_exists(new.save_file) and new.SAVE_NAME!="skybound-homeward.cfg","read-only restore "+suffix)
		new.travel={"found":true,"landings":21,"splashes":7,"cards":9}
		new.daily.coins=82
		new.save_progress()
		new.travel.cards=15
		new.save_progress()
		new.free()
		var loaded=load_slot(dir)
		check(loaded.travel.cards==15 and loaded.travel.splashes==7 and loaded.travel.landings==21 and loaded.daily.coins==82,"prefer the new profile "+suffix)
		FileAccess.open(loaded.save_file,FileAccess.WRITE).close()
		loaded.free()
		var backup=load_slot(dir)
		check(backup.travel.cards==9 and backup.daily.coins==82,"new backup takes priority over previous edition "+suffix)
		check(FileAccess.get_sha256(home+suffix)==sha,"no writes to prior journal "+suffix)
		backup.free()
	var invalid=DirAccess.create_temp("windrose_corrupt")
	var slot=load_slot(invalid.get_current_dir())
	slot.travel={"cards":123,"landings":-19,"splashes":"7","found":false}
	slot.save_progress()
	slot.free()
	slot=load_slot(invalid.get_current_dir())
	check(slot.travel.cards==15 and slot.travel.found and slot.travel.splashes==0 and slot.travel.landings==0,"safe limits for damaged travel fields")
	slot.free()
	quit(1 if failed else 0)
