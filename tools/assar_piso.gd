extends SceneTree
## "Assa" um modelo 3D de ladrilho de piso (ex.: do Tripo Studio, milhões de triângulos) em texturas planas
## para o shader do chão: vista ortográfica de cima → cor (sem luz) e altura (16 bits em R+G).
## Depois, `tools/assar_piso.py` gera a normal a partir da altura e deixa tudo em 1024 px.
## Uso: godot --path . --script tools/assar_piso.gd -- <entrada.glb> <pasta-saida> [px=2048]
## Precisa de janela (xvfb-run), como o render_glb.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var px := int(a[2]) if a.size() > 2 else 2048
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	if doc.append_from_file(a[0], st) != OK: push_error("glb"); quit(1); return
	var cena := doc.generate_scene(st) as Node3D
	var vp := SubViewport.new(); vp.size = Vector2i(px, px); vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = true
	root.add_child(vp); vp.add_child(cena)
	# Caixa do modelo, para enquadrar e normalizar a altura
	var mi: MeshInstance3D = cena.find_children("*", "MeshInstance3D", true, false)[0]
	var cx := mi.get_aabb()
	print("caixa ", cx)
	var mat_orig := mi.mesh.surface_get_material(0) as StandardMaterial3D
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(cx.size.x, cx.size.z); cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.position = Vector3(cx.get_center().x, cx.end.y + 1.0, cx.get_center().z)
	cam.rotation_degrees = Vector3(-90, 0, 0)
	cam.near = 0.01; cam.far = 5.0
	vp.add_child(cam)
	var cor := ShaderMaterial.new(); cor.shader = Shader.new()
	cor.shader.code = "shader_type spatial; render_mode unshaded, cull_disabled;
uniform sampler2D t : source_color, filter_linear_mipmap; void fragment(){ ALBEDO = texture(t, UV).rgb; }"
	cor.set_shader_parameter("t", mat_orig.albedo_texture)
	var alt := ShaderMaterial.new(); alt.shader = Shader.new()
	alt.shader.code = "shader_type spatial; render_mode unshaded, cull_disabled; uniform float y0; uniform float y1;
varying float h; void vertex(){ h = clamp((VERTEX.y - y0) / (y1 - y0), 0.0, 1.0); }
void fragment(){ float v = h * 255.0; ALBEDO = vec3(floor(v) / 255.0, fract(v), 0.0); }"
	alt.set_shader_parameter("y0", cx.position.y); alt.set_shader_parameter("y1", cx.end.y)
	for par in [["cor", cor], ["altura", alt]]:
		mi.material_override = par[1]
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image()
		im.save_png(a[1] + "/" + par[0] + ".png")
		print("salvo ", par[0])
	quit()
