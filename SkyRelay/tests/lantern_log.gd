extends SceneTree
const Log=preload("res://lantern_log.gd")
var failed:=0

func expect(value,label):
	if not value:failed+=1
	print("PASS " if value else "FAIL ",label)

func _initialize():
	var log=Log.new()
	log.load_page({})
	expect(not log.tracking and log.previous<0,"new journal")
	for first in [0,1]:
		log.start()
		expect(log.advance(Log.Step.LETTER) and not log.advance(Log.Step.LETTER),"one opening")
		if first:expect(log.trace(Log.FOREST),"cabin first")
		expect(log.expose(first) and not log.expose(first),"two distinct sightlines")
		log.load_page(log.data.duplicate())
		expect(log.expose(1-first) and log.data.traces & Log.WIND,"resume in basket route")
		if not first:expect(log.trace(Log.FOREST),"cabin second")
		expect(not log.trace(Log.FOREST) and log.trace(Log.MILL) and log.step==Log.Step.BEACON,"free order")
		log.data.reverse=first==1
		log.advance(Log.Step.BEACON)
		expect(not log.strike(Log.FORK) and log.data.notes==0,"wrong chime leaves clue")
		for i in log.order():
			expect(log.strike(i),"chime "+str(i))
			log.load_page(log.data.duplicate())
		expect(log.sound_mask()==7 and log.step==Log.Step.BUOYS,"all voices")
		expect(log.recover(2) and not log.recover(2) and not log.dock(),"one buoy is insufficient")
		log.data.follow=false
		expect(not log.recover(0),"inactive chapter")
		log.start()
		expect(log.recover(1) and log.recover(0) and log.dock(),"moor after salvage")
		expect(not log.advance(Log.Step.POST) and not log.finish(first),"cannot skip summit")
		for step in [Log.Step.ASCENT,Log.Step.POST,Log.Step.RETURN]:
			expect(log.advance(step),"flight milestone "+str(step))
		expect(log.finish(first) and not log.finish(first),"single ending commit")
	expect(log.data.endings==3 and log.data.runs==2,"both endings retained")
	log.load_page({"step":4,"ending":"bad","buoys":-3,"traces":1024})
	expect(log.previous==-1 and log.data.traces==7 and log.data.buoys==0,"invalid values")
	quit(failed)
