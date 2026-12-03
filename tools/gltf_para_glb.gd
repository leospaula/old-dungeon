extends SceneTree
## Converte .gltf (com .bin e texturas soltas) em um .glb único — o Tripo só aceita bem arquivo único.
## Uso: godot --headless --path . --script tools/gltf_para_glb.gd -- <entrada.gltf> <saida.glb>

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	if doc.append_from_file(a[0], st) != OK: push_error("leitura " + a[0]); quit(1); return
	var cena := doc.generate_scene(st)
	var doc2 := GLTFDocument.new(); var st2 := GLTFState.new()
	doc2.append_from_scene(cena, st2)
	var err := doc2.write_to_filesystem(st2, a[1])
	print("glb ", a[1], " ", err)
	quit(0 if err == OK else 1)
