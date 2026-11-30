class_name Lighting25D
extends RefCounted
## Shared Eastward / Core Keeper 2.5D pixel-art lighting utilities for Ortobio:
## - CanvasTexture pairing (diffuse + sculpted/tile-safe Sobel normal map)
## - Smooth circular radial PointLight2D texture (zero square clipping artifacts)
## - Unified outdoor time-of-day lighting palette across Field, House, and Village


static func build_lit_texture(diffuse: Texture2D, normal: Texture2D) -> Texture2D:
	if diffuse != null and normal != null:
		var ct := CanvasTexture.new()
		ct.diffuse_texture = diffuse
		ct.normal_texture = normal
		ct.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		return ct
	return diffuse


static func build_auto_lit_texture(diffuse: Texture2D, strength: float = 1.6, shape: String = "bevel", frame_w: int = 0, tile_size: int = 16) -> Texture2D:
	## Wraps a pixel-art diffuse Texture2D in a CanvasTexture with a generated 2.5D normal map.
	## When shape == "bevel" and tile_size > 0, Sobel sampling stays strictly inside each tile
	## (wrapping cleanly at tile edges) so tiled grass/floors NEVER show grid seams!
	if diffuse == null:
		return null
	var img: Image = diffuse.get_image()
	if img == null or img.is_empty():
		return diffuse
	var w: int = img.get_width()
	var h: int = img.get_height()
	var nimg := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var lum := PackedFloat32Array()
	lum.resize(w * h)
	for y: int in range(h):
		for x: int in range(w):
			var c: Color = img.get_pixel(x, y)
			lum[y * w + x] = (c.r * 0.299 + c.g * 0.587 + c.b * 0.114) * c.a

	var fw: int = frame_w if frame_w > 0 else w
	var use_tile_wrap: bool = (shape == "bevel" and tile_size > 0)
	for y: int in range(h):
		var ty0: int = (y / tile_size) * tile_size if use_tile_wrap else 0
		var ty_h: int = mini(tile_size, h - ty0) if use_tile_wrap else h
		var ym: int = ty0 + ((y - ty0 - 1 + ty_h) % ty_h) if use_tile_wrap else maxi(0, y - 1)
		var yp: int = ty0 + ((y - ty0 + 1) % ty_h) if use_tile_wrap else mini(h - 1, y + 1)
		for x: int in range(w):
			var c: Color = img.get_pixel(x, y)
			if c.a <= 0.08:
				nimg.set_pixel(x, y, Color(0.5, 0.5, 1.0, 0.0))
				continue
			var xm: int
			var xp: int
			if use_tile_wrap:
				var tx0: int = (x / tile_size) * tile_size
				var tx_w: int = mini(tile_size, w - tx0)
				xm = tx0 + ((x - tx0 - 1 + tx_w) % tx_w)
				xp = tx0 + ((x - tx0 + 1) % tx_w)
			else:
				xm = maxi(0, x - 1)
				xp = mini(w - 1, x + 1)
			var dx: float = (lum[y * w + xm] - lum[y * w + xp]) * strength
			var dy: float = (lum[ym * w + x] - lum[yp * w + x]) * strength
			var nx: float = clampf(dx, -0.72, 0.72)
			var ny: float = clampf(dy, -0.72, 0.72)
			if shape == "cylindrical":
				var lx: float = float(x % fw)
				var cx_n: float = clampf(((lx - float(fw) * 0.5) / maxf(1.0, float(fw) * 0.42)) * 0.65, -0.70, 0.70)
				nx = clampf(nx * 0.40 + cx_n, -0.80, 0.80)
				ny = clampf(ny * 0.40 - 0.12, -0.72, 0.72)
			var nz: float = sqrt(maxf(0.16, 1.0 - minf(0.84, nx * nx + ny * ny)))
			nimg.set_pixel(x, y, Color(nx * 0.5 + 0.5, ny * 0.5 + 0.5, nz * 0.5 + 0.5, 1.0))

	return build_lit_texture(diffuse, ImageTexture.create_from_image(nimg))


static func build_radial_light_texture(size_px: int = 128) -> Texture2D:
	## Smooth circular radial light falloff reaching exact 0.0 well before the texture border
	## (eliminates any visible square bounding box on PointLight2D).
	var img := Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	var half: float = float(size_px - 1) * 0.5
	var max_r: float = half * 0.92
	for y: int in range(size_px):
		var dy: float = float(y) - half
		for x: int in range(size_px):
			var dx: float = float(x) - half
			var r: float = sqrt(dx * dx + dy * dy) / max_r
			if r >= 1.0:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.0))
			else:
				var t: float = 1.0 - r * r
				var a: float = t * t * t
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)


static func compute_outdoor_lighting(hour: float) -> Dictionary:
	if hour < 10.5:
		return {
			"ambient": Color(0.68, 0.74, 0.86, 1.0),
			"sun_color": Color(1.0, 0.88, 0.64, 1.0),
			"sun_energy": 0.78,
			"sun_height": 0.28,
			"sun_rot_deg": -52.0,
			"lamp_energy": 0.22,
			"window_energy": 0.12,
			"phase_label": "Mattina",
		}
	elif hour < 16.5:
		return {
			"ambient": Color(0.74, 0.78, 0.86, 1.0),
			"sun_color": Color(1.0, 0.96, 0.84, 1.0),
			"sun_energy": 0.66,
			"sun_height": 0.56,
			"sun_rot_deg": -18.0,
			"lamp_energy": 0.08,
			"window_energy": 0.05,
			"phase_label": "Giorno",
		}
	elif hour < 20.5:
		return {
			"ambient": Color(0.46, 0.40, 0.58, 1.0),
			"sun_color": Color(1.0, 0.56, 0.26, 1.0),
			"sun_energy": 0.92,
			"sun_height": 0.20,
			"sun_rot_deg": 54.0,
			"lamp_energy": 0.95,
			"window_energy": 0.75,
			"phase_label": "Tramonto",
		}
	else:
		return {
			"ambient": Color(0.22, 0.26, 0.42, 1.0),
			"sun_color": Color(0.52, 0.68, 0.98, 1.0),
			"sun_energy": 0.34,
			"sun_height": 0.38,
			"sun_rot_deg": 32.0,
			"lamp_energy": 1.45,
			"window_energy": 1.15,
			"phase_label": "Notte",
		}
