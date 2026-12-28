extends SceneTree
## Makes images/title.png: the background with the rider of the game as a silhouette on the
## ridge, and the name. Run it again after changing the rider or the background. Needs a window:
## godot --path <project> --script res://tools/make_title_image.gd

const BACKGROUND := "res://images/title_background.svg"
const RESULT := "res://images/title.png"
const SIZE := Vector2i(1920, 1080)
const ON_RIDGE := Vector2(1290, 712)  # px, below the bike
const PIXELS_PER_M := 235.0
const SHADE := Color("06292b")
const FONT := preload("res://fonts/DejaVuSans-Bold.ttf")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var canvas := _viewport()
	var picture := Image.new()
	picture.load_svg_from_string(FileAccess.get_file_as_string(BACKGROUND))
	canvas.add_child(_image(picture))
	canvas.add_child(_image(await _rider()))
	_write(canvas, "SpokeRealms", 104, Vector2(96, 90))
	_write(canvas, "Choose your realm. Ride your route. Beat your record.", 30, Vector2(104, 226))
	await _draw()
	canvas.get_texture().get_image().save_png(RESULT)
	quit()


## Side view without any light, so only the shape is left. The picture is made larger and
## then smaller, for smooth edges.
func _rider() -> Image:
	const LARGER := 2
	var stage := _viewport()
	stage.size = SIZE * LARGER
	stage.transparent_bg = true
	stage.own_world_3d = true
	var bike := BikeModel.new()
	stage.add_child(bike)
	bike.animate(3.0, 200.0, 0.10)  # one foot forward
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = SHADE
	for part: MeshInstance3D in bike.find_children("*", "MeshInstance3D", true, false):
		part.material_override = material
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = SIZE.y / PIXELS_PER_M
	stage.add_child(camera)
	# From the left side of the bike, so it rides to the left, towards the name.
	var middle := (Vector2(SIZE) / 2.0 - ON_RIDGE) / PIXELS_PER_M
	camera.basis = Basis(Vector3.UP, -PI / 2.0)
	camera.position = Vector3(-10.0, -middle.y, middle.x)
	await _draw()
	var picture := stage.get_texture().get_image()
	stage.queue_free()
	picture.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
	return picture


func _viewport() -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = SIZE
	viewport.msaa_2d = Viewport.MSAA_4X
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	return viewport


func _image(picture: Image) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = ImageTexture.create_from_image(picture)
	return rect


func _write(canvas: Node, text: String, size: int, at: Vector2) -> void:
	var label := HexTheme.make_label(text, size, Color.WHITE)
	label.add_theme_font_override("font", FONT)
	label.position = at
	canvas.add_child(label)


func _draw() -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
