extends SceneTree

const Glide=preload("res://glide.gd")
var failures:=0

func check(ok:bool,label:String):
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1

func _initialize():
	for hz in [30,60,120]:
		for guided in [false,true]:
			var pos:=Vector3(0,47,27)
			var model:=Glide.new()
			model.release(pos,Vector3(0,-1,-6),0.,Vector3.ZERO if guided else Vector3.INF)
			var lowest:=0.
			var peak:=0.
			for n in 30*hz:
				model.advance(1./hz,pos,pos.y,Vector2.ZERO,false,Vector3(.64,0,0))
				lowest=minf(lowest,model.velocity.y)
				peak=maxf(peak,model.fill)
				pos+=model.velocity/hz
				if pos.y<=0.:break
			print("RESULT ",hz," guided ",guided," pos ",pos," vel ",model.velocity," time ",model.elapsed)
			check(pos.is_finite() and pos.y<=0. and pos.y>-.15,"finite landing")
			check(peak==1. and model.opening>0. and lowest< -6.,"inflate after descent")
			check(model.velocity.y>=-2.8,"final flare")
			if guided:check(pos.length()<.65 and model.elapsed<12.,"guided arrival")
	var m:=Glide.new()
	m.release(Vector3(0,62,14),Vector3.ZERO,0.,Vector3.ZERO)
	m.deploy()
	for n in 60:m.advance(1./60,Vector3(0,57,12),57,Vector2(1,1),false,Vector3.ZERO)
	check(not m.guided and m.yaw<-.5 and m.brake>.9 and m.fill==1.,"manual steering and brakes override assistance")
	m.deploy()
	check(m.opening==0.,"repeated deploy is idempotent")
	quit(failures)
