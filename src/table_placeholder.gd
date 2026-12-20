class_name TablePlaceholder
extends RefCounted
## Stand-in for the screenshot of the table until the launcher downloads a release:
## a hexagonal table with six seats, drawn here, with no game assets.

const SIZE := 512


static func make() -> Texture2D:
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var center := Vector2(SIZE, SIZE) / 2.0
	var felt := Color("1f3b2a")
	var rim := Color("3a2a1c")
	for y in SIZE:
		for x in SIZE:
			var p := Vector2(x, y) - center
			if _in_hexagon(p, 200.0):
				image.set_pixel(x, y, felt if _in_hexagon(p, 182.0) else rim)
	for i in 6:
		var seat := center + Vector2.from_angle(TAU * i / 6.0 + PI / 6.0) * 232.0
		for y in range(-18, 19):
			for x in range(-18, 19):
				if Vector2(x, y).length() <= 18.0:
					image.set_pixel(int(seat.x) + x, int(seat.y) + y, Color("c9b79c"))
	return ImageTexture.create_from_image(image)


## Whether p is inside a regular hexagon of circumradius r with flat top and bottom.
static func _in_hexagon(p : Vector2, r : float) -> bool:
	var q := p.abs()
	return q.y <= r * sqrt(3.0) / 2.0 and q.x * sqrt(3.0) / 2.0 + q.y * 0.5 <= r * sqrt(3.0) / 2.0
