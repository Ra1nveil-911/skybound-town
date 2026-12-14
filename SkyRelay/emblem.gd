extends Control

var ink := Color("#ffda87")

func _draw() -> void:
	var p := size*.5
	for side in [-1,1]:
		for i in 3:
			var width: float = (56.0-12*i)*side
			var at := p+Vector2(12*side,-7+i*6)
			draw_colored_polygon(PackedVector2Array([at,at+Vector2(width,0),at+Vector2(width-6*side,3),at+Vector2(3*side,3)]),ink)
	draw_arc(p,12,0,TAU,40,ink,1.3,true)
	draw_colored_polygon(PackedVector2Array([p+Vector2(0,-9),p+Vector2(3,0),p+Vector2(0,9),p+Vector2(-3,0)]),ink)
	draw_colored_polygon(PackedVector2Array([p+Vector2(-7,0),p+Vector2(0,-2),p+Vector2(7,0),p+Vector2(0,2)]),ink)
