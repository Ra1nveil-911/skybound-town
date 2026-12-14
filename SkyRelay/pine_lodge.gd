extends Node3D

const SITE := Vector3(-101.6,11.85,-61.95)
var glass:StandardMaterial3D

func setup(island:Node3D) -> void:
	name = "PineLodge"
	var art:Node3D = island.load_art("res://assets/pine_lodge.glb")
	glass = art.get_node("LodgeGlass").material_override
	glass.emission_enabled = true
	glass.emission = Color("#ffb350")
	for item:MeshInstance3D in art.get_children():
		if item.name=="LodgeGarden" or item.name=="LodgePath":
			item.visibility_range_end = 78
			item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	island._obstacle("LogCabin",SITE+Vector3(-1.65,3.22,.14),Vector3(3.27,2.03,3.43))
	island._obstacle("ThatchedRoof",SITE+Vector3(-1.56,4.91,.16),Vector3(5.28,.90,5.15))
	island._obstacle("RoofPeak",SITE+Vector3(-1.59,5.933,.19),Vector3(2.55,1.27,2.99))
	island._obstacle("LogDeck",SITE+Vector3(-1.36,1.36,.09),Vector3(4.73,2.33,4.8))
	for s in [-1,1]:
		island._obstacle("LogRail",SITE+Vector3(.38,2.77,s*1.58),Vector3(1.26,.66,1.57))
		island._obstacle("TrailLantern",SITE+Vector3(3.42,1.42,s*1.57),Vector3(.21,1.77,.21))
		island._obstacle("StairRail",SITE+Vector3(2.29,1.95,s*.814),Vector3(3.53,.491,.109),-.57)
	island._obstacle("Woodpile",SITE+Vector3(2.44,.82,2.77),Vector3(.8,.63,.68))
	var wedge:=ConvexPolygonShape3D.new()
	var points:=PackedVector3Array()
	# Fit the smooth walk surface to measured stair nosings and the trail elevation.
	for z in [-.79,.79]:
		for end in [Vector2(.87,2.53),Vector2(1.36,2.53),Vector2(4.033,.449),Vector2(4.033,.121),Vector2(.87,.121)]:
			points.append(Vector3(end.x,end.y,z))
	wedge.points=points
	var slope:=CollisionShape3D.new()
	slope.shape=wedge
	slope.position=SITE
	slope.name="LodgeSteps"
	island.scenery.add_child(slope)

func lighting(weather:Node3D) -> void:
	weather._light(SITE+Vector3(2.96,3.27,0),6.8)

func illuminate(night:float) -> void:
	glass.emission_energy_multiplier = .16+night*2.37
