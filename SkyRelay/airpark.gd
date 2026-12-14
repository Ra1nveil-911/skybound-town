extends Node

var glass: StandardMaterial3D
var weather

static func install(island:Node3D) -> void:
	var field:Node3D = island.load_art("res://assets/airpark.glb")
	island.coast.get_node("Runway").hide()
	island.town.get_node("Aircraft apron").hide()
	field.name = "WillowAirfield"
	var controller = new()
	island.add_child(controller)
	controller.weather = island.get_parent().weather
	controller.glass = field.get_node("AirfieldGlass").material_override
	controller.glass.emission_enabled = true
	controller.glass.emission = Color("#ffc463")
	for mesh:MeshInstance3D in field.get_children():
		if mesh.name != "DocksAndSignals":
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mesh.name == "MeadowMargins":
			mesh.visibility_range_end = 113
			mesh.visibility_range_end_margin = 12

func _process(_delta:float) -> void:
	glass.emission_energy_multiplier = .14 + 3.32 * (1. - weather.daylight)
