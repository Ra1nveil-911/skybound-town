extends RefCounted

# All positions are in world metres. Lift and steering are blended in only as
# the cells inflate. A drop has no authority over the aircraft or story flags.
const AUTO_HEIGHT := 22.0
const MINIMUM_EXIT := 28.0
const OPEN_TIME := .82
var yaw := 0.0
var elapsed := 0.0
var velocity := Vector3.ZERO
var opening := -1.
var fill := 0.
var steer := 0.
var brake := 0.
var guided := false
var goal := Vector3.ZERO
var clearance := 0.

func release(at:Vector3, speed:Vector3, heading:float, pad:Vector3) -> void:
	yaw=heading
	elapsed=0.
	velocity=speed
	opening=-1.
	fill=0.
	steer=0.
	brake=0.
	guided=pad.is_finite()
	goal=pad
	clearance=at.y-(pad.y if guided else 0.)

func deploy() -> void:
	if opening<0.:opening=elapsed

func advance(dt:float, pos:Vector3, agl:float, controls:Vector2, dive:bool, wind:Vector3) -> void:
	elapsed+=dt
	clearance=maxf(0.,agl)
	if controls.length_squared()>.001 or dive:guided=false
	if clearance<=AUTO_HEIGHT or (guided and elapsed>=.56):deploy()
	if opening>=0.:fill=smoothstep(0.,OPEN_TIME,elapsed-opening)
	var offset:=goal-pos if guided else Vector3.ZERO
	offset.y=0.
	var sink:=maxf(0.,-velocity.y)
	var flare:=1.-smoothstep(1.,5.5,clearance)
	var input_turn:=controls.x
	var running:=maxf(0.,-controls.y)
	var slow:=maxf(0.,controls.y)
	if guided:
		if offset.length()>1.5:
			var angle:=atan2(-offset.x,-offset.z)
			input_turn=clampf(-angle_difference(yaw,angle)*2.,-1.,1.)
		slow=1.-smoothstep(.5,6.0,offset.length())
	steer=move_toward(steer,input_turn,dt*4.0)
	brake=move_toward(brake,maxf(slow,flare),dt*3.6)
	yaw=wrapf(yaw-steer*dt*lerpf(1.15,1.56,fill),-PI,PI)
	var forward:=Vector3(-sin(yaw),0,-cos(yaw))
	var speed:=lerpf(7.+running*3.,1.3,brake)
	var drift:=forward*speed+wind*fill
	var drop:=lerpf(4.25+1.15*running,2.72,brake)
	if dive:drop+=4.2
	if guided:
		# Estimate time to touchdown from height, then control horizontal
		# velocity. Never warp the character to a station through scenery.
		var above:=maxf(.05,pos.y-goal.y)
		drop=5.75
		drift=offset/maxf(.32,above/drop-.35)
		drift=drift.limit_length(8.4)
	var horizontal:=Vector3(velocity.x,0,velocity.z)
	horizontal=horizontal.move_toward(drift,dt*lerpf(4.7,14.0,fill))
	var down:=lerpf(drop,1.42,flare)
	var gravity:=13.6*(1.-minf(1.,pow(sink/26.,2.)))
	velocity.y=lerpf(velocity.y-dt*gravity,move_toward(velocity.y,-down,dt*25.),fill)
	velocity.x=horizontal.x
	velocity.z=horizontal.z
