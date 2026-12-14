extends Node3D

# The parent controller supplies heading, position and deployment state.
const MODEL := "res://assets/canopy.glb"
const CORD := Color("#f6cf8f")
const WEB := Color("#643228")
const METAL := Color("#fec064")
const TOGGLE := Color("#c14927")
var pilot: CharacterBody3D
var courier: Node3D
var skeleton: Skeleton3D
var animator: AnimationPlayer
var avatar: MeshInstance3D
var walking_mesh: Mesh
var suspended_mesh: Mesh
var wing: MeshInstance3D
var toggles: Array[MeshInstance3D] = []
var palms: Array[Vector3] = []
var ties: Array[Vector3] = []
var rigging := MultiMesh.new()
var used := 0
var elapsed := 0.
var turn := 0.
var braking := 0.
var was_animating := true
var bones: Dictionary = {}
var attached := false
var deployed := false

func setup(player: CharacterBody3D) -> void:
	hide()
	pilot = player
	courier = player.get("adventurer")
	animator = courier.get("animator")
	skeleton = courier.find_children("*", "Skeleton3D", true, false)[0]
	for i in skeleton.get_bone_count():
		bones[skeleton.get_bone_name(i)] = i
	var reader := GLTFDocument.new()
	var state := GLTFState.new()
	if reader.append_from_file(MODEL, state) != OK:
		push_error("Canopy mesh unavailable")
		return
	var art := reader.generate_scene(state) as Node3D
	add_child(art)
	avatar = skeleton.find_children("*","MeshInstance3D",true,false)[0]
	walking_mesh = avatar.mesh
	var template := art.get_node("AdventurerRig/Skeleton3D/HangingCourier") as MeshInstance3D
	suspended_mesh = template.mesh
	suspended_mesh.surface_set_material(0, walking_mesh.surface_get_material(0))
	art.get_node("AdventurerRig").free()
	wing = art.get_node("SunWing")
	var silk := wing.mesh.surface_get_material(0) as StandardMaterial3D
	silk.albedo_color = Color("#f3efea")
	for suffix in ["L", "R"]:
		var palm := Vector3(.327 if suffix=="L" else -.327,.884,.072)
		palms.append(skeleton.get_bone_global_rest(bones["hand."+suffix]).affine_inverse()*palm)
		for row in 3:
			for col in 4:
				ties.append(wing.get_node("Tie%s%d%d" % [suffix,row,col]).position)
	var grip := art.get_node("Toggle") as MeshInstance3D
	toggles.append(grip)
	toggles.append(grip.duplicate() as MeshInstance3D)
	art.add_child(toggles[1])
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .79
	var strand := CylinderMesh.new()
	strand.top_radius = 1.
	strand.bottom_radius = 1.
	strand.height = 1.
	strand.radial_segments = 6
	strand.rings = 0
	strand.material = mat
	rigging.transform_format = MultiMesh.TRANSFORM_3D
	rigging.use_colors = true
	rigging.mesh = strand
	rigging.instance_count = 60
	rigging.visible_instance_count = 0
	var lines := MultiMeshInstance3D.new()
	lines.multimesh = rigging
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lines)

func _line(a: Vector3, b: Vector3, radius: float, pigment: Color) -> void:
	var axis := b-a
	if axis.length_squared() < .000001:return
	var basis3 := Basis(Quaternion(Vector3.UP,axis.normalized())).scaled_local(Vector3(radius,axis.length(),radius))
	rigging.set_instance_transform(used,Transform3D(basis3,(a+b)*.5))
	rigging.set_instance_color(used,pigment)
	used += 1

func _swing(bone: String, child: String, aim: Vector3) -> void:
	var i: int = bones[bone]
	var parent := skeleton.get_bone_parent(i)
	var frame := skeleton.get_bone_global_pose(parent).basis
	var rest := skeleton.get_bone_global_rest(i).basis
	var offset := skeleton.get_bone_rest(bones[child]).origin if child!="" else Vector3.UP
	var src := (rest*offset).normalized()
	# The GLB pilot faces +Z in skeleton space, with the character node rotated by PI.
	var target := Vector3(-aim.x,aim.y,-aim.z).normalized()
	var target_basis := Basis(Quaternion(src,target))*rest
	skeleton.set_bone_pose_rotation(i, (frame.inverse()*target_basis).get_rotation_quaternion())

func _joint(bone: String) -> Vector3:
	var p := skeleton.get_bone_global_pose(bones[bone]).origin
	return courier.transform*Vector3(-p.x,p.y,-p.z)

func pose(dt: float, fill: float, steer: float, brake: float) -> void:
	if not wing:return
	if not attached:
		attached = true
		was_animating = animator.active
		avatar.mesh = suspended_mesh
		animator.active = false
		skeleton.reset_bone_poses()
		courier.show()
		show()
	elapsed += dt
	turn = lerpf(turn,clampf(steer,-1.,1.),1.-exp(-5.5*dt))
	braking = lerpf(braking,clampf(brake,0.,1.),1.-exp(-8.*dt))
	var full := smoothstep(.04,.92,fill)
	if full>.99:deployed = true
	# Guided touchdowns reef the silk. Keep the courier upright until the feet touch.
	var flying := 1. if deployed else full
	var extending := (1.-full) if deployed else 0.
	var sway := sin(2.8*elapsed)
	var lean := lerpf(-.88,.11+.1*braking+.019*sway,flying)*(1.-extending)
	var body := Basis.from_euler(Vector3(lean,0.,-.115*turn+.022*sway))
	var pivot := Vector3(0,.97,0)
	courier.transform = Transform3D(body,pivot-body*pivot)
	var bank := -.142*turn+.014*sin(2.37*elapsed)
	var rise := smoothstep(0.,.7,fill)
	wing.visible = fill>.016
	wing.position = Vector3(.22*turn,1.93+2.435*rise+.036*sway,lerpf(.53,-.04,rise))
	wing.rotation = Vector3(.043+.115*braking,0.,bank)
	wing.scale = Vector3(.07+.93*full,.21+.79*rise,.23+.77*full)
	used = 0
	for index in 2:
		var side := -1. if index==0 else 1.
		var arm := ".L" if index==0 else ".R"
		var pull := clampf(braking+.86*turn*side,0.,1.)
		wing.set_blend_shape_value(index,pull)
		var drift := side*sin(elapsed*2.6)
		var upper := Vector3(.88*side,.02,-.49).lerp(Vector3(.84*side,.37-1.14*pull+.048*drift,-.54),flying)
		var lower := Vector3(.59*side,.18,-.89).lerp(Vector3(-.14*side,.98-.27*pull,-.11-.56*pull),flying)
		upper = upper.lerp(Vector3(.35*side,-.9,-.14),extending)
		lower = lower.lerp(Vector3(.26*side,-.76,-.52),extending)
		_swing("upper_arm"+arm,"forearm"+arm,upper)
		_swing("forearm"+arm,"hand"+arm,lower)
		_swing("hand"+arm,"",lower)
		var thigh := Vector3(side*.27,-.91,.04).lerp(Vector3(.16*side,-.79,-.58-.08*drift-.18*braking),flying)
		var shin := Vector3(.04*side,-.55,.96).lerp(Vector3(.07*side,-.95,.26+.07*drift-.3*braking),flying)
		_swing("thigh"+arm,"shin"+arm,thigh.lerp(Vector3(.13*side,-1,-.12),extending))
		_swing("shin"+arm,"foot"+arm,shin.lerp(Vector3(.1*side,-1,.1),extending))
		_swing("foot"+arm,"toe"+arm,Vector3(side*.12,-.67,-.82))
		var shoulder := _joint("upper_arm"+arm)
		var contact := skeleton.get_bone_global_pose(bones["hand"+arm])*palms[index]
		var hand := courier.transform*Vector3(-contact.x,contact.y,-contact.z)
		var grip := toggles[index]
		grip.visible = fill>.1
		grip.position = hand
		grip.rotation = Vector3(.12,-.14*side,side*.11)
		var chest := courier.transform*Vector3(side*.119,1.18,-.108)
		var back := courier.transform*Vector3(side*.118,1.205,.175)
		var riser := shoulder+body*Vector3(.017*side,.01,-.014)
		_line(back,riser,.024,WEB)
		_line(riser,chest,.022,WEB)
		var hip := courier.transform*Vector3(.103*side,.979,-.105)
		_line(chest,hip,.017,WEB)
		_line(hip,courier.transform*Vector3(.126*side,.98,-.041),.018,WEB)
		_line(hip,courier.transform*Vector3(.055*side,.983,-.14),.015,WEB)
		_line(chest,chest+body*Vector3(0,-.036,-.007),.022,METAL)
		if not wing.visible:continue
		for row in 3:
			var origin := Vector3(side*.314,1.86+.05*full,-.076+.136*row)
			if row==2:
				origin = grip.transform*Vector3(0,.09,0)
			else:
				var joint := riser.lerp(origin,.62)
				_line(riser,joint,.015,WEB)
				_line(joint,origin,.01,CORD)
				_line(joint,joint+Vector3.UP*.047,.019,METAL)
			for col in 4:
				var p := ties[index*12+row*4+col]
				var aft := clampf((p.z-.16)/.98,0.,1.)
				var bend := lerpf(clampf(braking-.86*turn,0.,1.),clampf(braking+.86*turn,0.,1.),clampf(.5+p.x*.63,0.,1.))
				p += Vector3(0,-.36,-.105)*aft*aft*bend
				var dest := wing.transform*p
				_line(origin,dest,.006 if row<2 else .005, CORD if row<2 else TOGGLE)
	rigging.visible_instance_count = used

func stow() -> void:
	hide()
	if not attached:return
	attached = false
	deployed = false
	avatar.mesh = walking_mesh
	skeleton.reset_bone_poses()
	animator.active = was_animating
	courier.transform = Transform3D.IDENTITY
	courier.call("reset_pose",pilot.rotation.y)
	rigging.visible_instance_count = 0
	elapsed = 0.
	turn = 0.
	braking = 0.
