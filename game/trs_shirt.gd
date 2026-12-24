extends RefCounted

# Five columns per glyph, low bit at the top. Stamps deform with the shirt, not a floating label.
const ALPHABET := "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ.-'"
const GLYPHS := [
	[62,65,65,65,62], [0,66,127,64,0], [98,81,73,73,70], [34,65,73,73,54], [24,20,18,127,16],
	[39,69,69,69,57], [62,73,73,73,50], [1,1,113,9,7], [54,73,73,73,54], [38,73,73,73,62],
	[126,9,9,9,126], [127,73,73,73,54], [62,65,65,65,34], [127,65,65,65,62], [127,73,73,73,65],
	[127,9,9,9,1], [62,65,73,73,122], [127,8,8,8,127], [0,65,127,65,0], [32,64,64,64,63],
	[127,8,20,34,65], [127,64,64,64,64], [127,2,12,2,127], [127,2,12,16,127], [62,65,65,65,62],
	[127,9,9,9,6], [62,65,81,33,94], [127,9,25,41,70], [38,73,73,73,50], [1,1,127,1,1],
	[63,64,64,64,63], [31,32,64,32,31], [127,32,24,32,127], [99,20,8,20,99], [3,4,120,4,3],
	[97,81,73,69,67], [0,0,96,96,0], [8,8,8,8,8], [0,0,3,0,0],
]

static func _stamp(image: Image, text: String, center: Vector2i, size: Vector2i, color: Color) -> void:
	var start := center - Vector2i((text.length() * 6 - 1) * size.x / 2, 0)
	var outline := Color("#111721") if color.get_luminance() > 0.5 else Color.WHITE
	for border in ([maxi(1, size.x / 4), 0] if size.x > 1 else [0]):
		for j in text.length():
			var glyph := ALPHABET.find(text[j])
			if glyph < 0:
				continue
			for col in 5:
				for row in 7:
					if GLYPHS[glyph][col] & (1 << row):
						var origin := start + Vector2i(j * 6 + col, row) * size
						image.fill_rect(Rect2i(origin, size).grow(border), outline if border else color)

static func print_kit(image: Image, kit: Dictionary, actor: Dictionary, club: Dictionary) -> void:
	var light := Color(kit.primary).get_luminance() > 0.56
	var ink := Color.from_string(kit.get("numberColor", ""), Color("#101924") if light else Color.WHITE)
	var number := str(int(actor.num))
	_stamp(image, number, Vector2i(384, 102), Vector2i(9 if number.length() > 2 else 14, 18), ink)
	if kit.get("showName", true):
		var text := str(actor.data.get("shirtName", actor.name)).strip_edges().to_upper().left(15)
		for letters in ["AÁÀÂÃÄ", "EÉÊÈË", "IÍÌÎÏ", "OÓÔÕÒÖ", "UÚÙÛÜ", "CÇ", "NÑ"]:
			for letter in letters.substr(1):
				text = text.replace(letter, letters[0])
		_stamp(image, text, Vector2i(384, 59), Vector2i(3 if text.length() <= 10 else 2, 4), ink)
	if kit.get("showCrest", true):
		var main := Color(club.primary)
		var trim := Color(club.secondary)
		var lettering := Color("#101924") if main.get_luminance() > 0.56 else Color.WHITE
		for row in 39:
			var width := 16 - maxi(0, row - 23)
			image.fill_rect(Rect2i(180 - width, 63 + row, width * 2, 1), Color("#101924") if light else Color.WHITE)
			if row >= 2 and width > 3:
				var fill := trim if row < 7 or row in [26, 27, 28] else main
				image.fill_rect(Rect2i(182 - width, 63 + row, width * 2 - 4, 1), fill)
		_stamp(image, str(club.short).to_upper().left(3), Vector2i(180, 72), Vector2i(1, 2), lettering)
