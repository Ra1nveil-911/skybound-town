extends Node3D

var needles: Array[Node3D] = []
var stick: Node3D
var windscreen: Array[Node3D] = []
var fuselage: MeshInstance3D
var exterior:Material
var inner:=ShaderMaterial.new()


func fit(frame: Node3D) -> void:
	name = "Instruments"
	position = Vector3(0,2.157,-.65)
	fuselage=frame.mount.find_child("Fuselage",true,false) as MeshInstance3D
	exterior=fuselage.material_override
	inner.shader=preload("res://shaders/cowl.gdshader")
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file("res://assets/skylark_instruments.glb",state)!=OK:
		push_error("Instrument panel could not be loaded")
		return
	var art := doc.generate_scene(state)
	add_child(art)
	for j in 4:
		needles.append(art.get_node("Pointer%d"%j))
	stick = art.get_node("Column")
	for part in art.find_children("*","MeshInstance3D",true,false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in part.mesh.get_surface_count():
			var face := part.mesh.surface_get_material(i) as StandardMaterial3D
			if face:
				face.emission_enabled = true
				face.emission = face.albedo_color
				face.emission_energy_multiplier = .51
	for label in ["Screen","ScreenRim"]:
		var pane = frame.mount.find_child(label,true,false)
		if pane:windscreen.append(pane)
	hide()


func set_seated(inside: bool) -> void:
	visible = inside
	fuselage.material_override=inner if inside else exterior
	for pane in windscreen:
		pane.visible = not inside


func update_panel(plane, delta:float, elevator:float) -> void:
	if not visible or not stick:return
	var readings := [plane.speed*3.6/150.,plane.altitude/180.,0.,plane.propeller_speed*60.0/(TAU*3000.)]
	for i in 4:
		var angle:float = plane.rotation.y if i==2 else (0.5-clampf(readings[i],0.,1.))*PI*1.5
		needles[i].rotation.z = angle
	stick.rotation.z=lerpf(stick.rotation.z,plane.steering*.41,1.-exp(-delta*12.))
	stick.rotation.x=lerpf(stick.rotation.x,elevator*.28,1.-exp(-delta*12.))
