extends RefCounted
## Monta o nó 3D de um prop do catálogo (data/catalogos/props.json) numa casa da grade.
##
## `montagem` no catálogo:
##   "chao" (padrão)    modelo no chão, centrado nas casas que ocupa.
##   "parede"           modelo com as costas na parede do `lado` da casa (como as tochas).
##   "decalque_parede"  imagem chapada (com transparência) colada na parede do `lado`.
##   "decalque_chao"    imagem chapada deitada no chão.
##   "efeito"           só partículas/luz (poeira, goteira), sem modelo.
##
## modelo3d: {arquivo, escala} (escala direta, como os props antigos) ou {arquivo, altura_m | largura_m}
##   (o modelo é medido e escalado para essa altura/maior largura). `giro_modelo` corrige a frente.
##   Nos de parede, `costas` diz de que lado do modelo fica a parte chata ("+z" padrão, "-z", "+x", "-x").
## decalque: {textura, largura_m, y_m (centro, na parede)}.
##
## No uso (props de uma área no aventura.json): pos, giro, lado (N/S/L/O: parede da casa), desloca [x, z]
## em metros, y_m (altura do centro, parede), escala (multiplica), cor (só decalque, [r,g,b,a]).

const CEL := 1.5
const LADOS := {"N": Vector3(0, 0, 1), "S": Vector3(0, 0, -1), "O": Vector3(1, 0, 0), "L": Vector3(-1, 0, 0)}
const Luz = preload("res://scripts/visual/luz.gd")

static func montar(info: Dictionary, pr: Dictionary, c0: Vector2i, w: int, h: int, giro: int) -> Node3D:
	var mont := str(info.get("montagem", "chao"))
	var centro := Vector3((c0.x + w * 0.5) * CEL, 0.0, (c0.y + h * 0.5) * CEL)
	var dz: Array = pr.get("desloca", [0, 0])
	centro += Vector3(float(dz[0]), 0.0, float(dz[1]))
	var dentro: Vector3 = LADOS.get(str(pr.get("lado", "N")), Vector3(0, 0, 1))
	var raiz := Node3D.new()
	match mont:
		"parede":
			var mod := _modelo(info, pr)
			if mod == null: return null
			# Encosta: a face chata do modelo vai para a parede; frente para dentro da sala.
			var costas := str(info.get("modelo3d", {}).get("costas", "+z"))
			var caixa := Luz.caixa_local(mod)
			var placa := caixa.get_center()
			match costas:
				"+z": placa.z = caixa.end.z
				"-z": placa.z = caixa.position.z
				"+x": placa.x = caixa.end.x
				"-x": placa.x = caixa.position.x
			var ref := {"+z": Vector3(0, 0, -1), "-z": Vector3(0, 0, 1), "+x": Vector3(-1, 0, 0), "-x": Vector3(1, 0, 0)}[costas] as Vector3
			# Gira o modelo para a frente dele (ref) apontar para `dentro`.
			var ang := atan2(ref.x, ref.z) - atan2(dentro.x, dentro.z)
			var b := Basis(Vector3.UP, -ang) * mod.transform.basis
			var y := float(pr.get("y_m", info.get("y_m", 1.4)))
			var recuo := float(pr.get("_recuo_parede", 0.0))   # face da parede interna (aventura.gd)
			var na_parede := centro - dentro * (CEL * 0.5 - recuo - 0.03)
			na_parede.y = y
			raiz.position = na_parede
			mod.transform = Transform3D(b, -(b * placa))
			raiz.add_child(mod)
		"decalque_parede", "decalque_chao":
			var q := _decalque(info, pr)
			if q == null: return null
			if mont == "decalque_chao":
				q.rotation_degrees = Vector3(-90, -float(giro), 0)
				raiz.position = centro + Vector3(0, 0.012 + 0.002 * (c0.x % 3), 0)
			else:
				var y := float(pr.get("y_m", info.get("decalque", {}).get("y_m", 1.4)))
				var p := centro - dentro * (CEL * 0.5 - float(pr.get("_recuo_parede", 0.0)) - 0.06)   # um pouco à frente da face
				p.y = y
				raiz.position = p
				raiz.basis = Basis(Vector3.UP.cross(dentro), Vector3.UP, dentro)   # o quad olha para +z: para dentro da sala
				q.rotation_degrees.z = float(pr.get("inclina", 0))
			raiz.add_child(q)
		"efeito":
			raiz.position = centro
			_efeito(raiz, str(info.get("efeito", "")), pr)
		_:
			var mod := _modelo(info, pr)
			if mod == null: return null
			mod.rotation_degrees.y += float(info.get("modelo3d", {}).get("giro_modelo", 0.0)) - giro
			raiz.position = centro + Vector3(0, float(pr.get("y_m", 0.0)), 0)
			raiz.add_child(mod)
	if info.has("efeito") and mont != "efeito": _efeito(raiz, str(info.efeito), info.merged(pr, true))
	return raiz

## Modelo do catálogo, já na escala certa (escala direta ou medida pela altura/largura desejada).
static func _modelo(info: Dictionary, pr: Dictionary) -> Node3D:
	var m: Dictionary = info.get("modelo3d", {})
	if not m.has("arquivo") or not ResourceLoader.exists(str(m.arquivo)): return null
	var mod: Node3D = load(str(m.arquivo)).instantiate()
	var e := float(pr.get("escala", 1.0))
	var sv := Vector3.ONE * float(m.get("escala", 1.0)) * e
	var medir := m.has("altura_m") or m.has("largura_m")
	var cx := Luz.caixa_local(mod)   # também nos de escala direta: todo modelo fica apoiado no chão
	if m.has("altura_m") and m.has("largura_m"):
		# Os dois: altura certa e o eixo comprido esticado até a largura (mesa, banco).
		var sa := float(m.altura_m) / cx.size.y
		sv = Vector3.ONE * sa
		if cx.size.x >= cx.size.z: sv.x = float(m.largura_m) / cx.size.x
		else: sv.z = float(m.largura_m) / cx.size.z
		sv *= e
	elif medir:
		var s := float(m.altura_m) / cx.size.y if m.has("altura_m") else float(m.largura_m) / maxf(cx.size.x, cx.size.z)
		sv = Vector3.ONE * s * e
	mod.scale = sv
	# Centrado e apoiado no chão (base do modelo em y = 0); o giro vira no centro do modelo.
	mod.position = -Vector3(cx.get_center().x, cx.position.y, cx.get_center().z) * sv
	var piv := Node3D.new(); piv.add_child(mod)
	return piv

## Quadro com a imagem (transparência por recorte suave), recebe a luz das tochas.
static func _decalque(info: Dictionary, pr: Dictionary) -> MeshInstance3D:
	var dec: Dictionary = info.get("decalque", {})
	if not ResourceLoader.exists(str(dec.get("textura", ""))): return null
	var tex: Texture2D = load(str(dec.textura))
	var larg := float(dec.get("largura_m", 1.0)) * float(pr.get("escala", 1.0))
	var q := MeshInstance3D.new(); var qm := QuadMesh.new()
	qm.size = Vector2(larg, larg * tex.get_height() / float(tex.get_width()))
	q.mesh = qm
	var mt := StandardMaterial3D.new()
	mt.albedo_texture = tex
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	mt.roughness = 1.0
	var cor: Array = pr.get("cor", dec.get("cor", [1, 1, 1, 1]))
	mt.albedo_color = Color(float(cor[0]), float(cor[1]), float(cor[2]), float(cor[3]))
	mt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	q.material_override = mt
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return q

## Efeitos sem modelo: poeira no ar, goteira com poça, fumaça (tocha apagada).
static func _efeito(raiz: Node3D, nome: String, pr: Dictionary) -> void:
	match nome:
		"poeira":
			var p := CPUParticles3D.new()
			p.amount = 40; p.lifetime = 9.0; p.preprocess = 9.0
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			var tam: Array = pr.get("tamanho_m", [4.0, 4.0])
			p.emission_box_extents = Vector3(float(tam[0]) * 0.5, 1.1, float(tam[1]) * 0.5)
			p.position.y = 1.3
			p.direction = Vector3(0.3, 0.2, 0.1); p.spread = 180.0
			p.initial_velocity_min = 0.01; p.initial_velocity_max = 0.05; p.gravity = Vector3(0, -0.003, 0)
			p.scale_amount_min = 0.6; p.scale_amount_max = 1.4
			var qm := QuadMesh.new(); qm.size = Vector2(0.012, 0.012)
			var m := StandardMaterial3D.new(); m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color = Color(1.0, 0.9, 0.75, 0.55)
			m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
			qm.material = m; p.mesh = qm
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			raiz.add_child(p)
		"goteira":
			var poca := MeshInstance3D.new(); var pm := QuadMesh.new(); pm.size = Vector2(0.7, 0.55)
			poca.mesh = pm; poca.rotation_degrees.x = -90; poca.position.y = 0.01
			var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/poca.gdshader"); poca.material_override = sm
			poca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			raiz.add_child(poca)
			var g := CPUParticles3D.new(); g.amount = 2; g.lifetime = 1.4; g.position.y = 2.9
			g.direction = Vector3.DOWN; g.spread = 0.0; g.initial_velocity_min = 0.0; g.initial_velocity_max = 0.0
			g.gravity = Vector3(0, -2.9, 0)
			var gm := SphereMesh.new(); gm.radius = 0.012; gm.height = 0.04
			var mg := StandardMaterial3D.new(); mg.albedo_color = Color(0.7, 0.8, 0.9, 0.7); mg.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mg.roughness = 0.1; gm.material = mg; g.mesh = gm
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			raiz.add_child(g)
		"vela":   # chama(s) pequenas + luz quente fraca que tremula (luz.gd). Pontos em "chamas" [[x,y,z]...]
			var pts: Array = pr.get("chamas", [[0.0, 0.2, 0.0]])
			var meio := Vector3.ZERO
			for c in pts:
				var ch := MeshInstance3D.new(); var cq := QuadMesh.new(); cq.size = Vector2(0.04, 0.07)
				var cm := StandardMaterial3D.new(); cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				cm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y; cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				cm.albedo_texture = _bolinha(); cm.albedo_color = Color(1.0, 0.78, 0.4)
				cq.material = cm; ch.mesh = cq; ch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				ch.position = Vector3(float(c[0]), float(c[1]), float(c[2])); raiz.add_child(ch)
				meio += ch.position / pts.size()
			var l := OmniLight3D.new(); l.position = meio + Vector3(0, 0.08, 0)
			l.light_color = Color(1.0, 0.7, 0.4); l.omni_range = float(pr.get("alcance_m", 4.0)); l.omni_attenuation = 1.3
			l.light_energy = float(pr.get("energia", 1.0)) * pts.size()
			l.set_meta("base", l.light_energy); l.set_meta("fase", randf() * 100.0); l.set_meta("rapida", true)
			l.add_to_group("vela_luz"); raiz.add_child(l)
		"fumaca":
			var f := CPUParticles3D.new(); f.amount = 10; f.lifetime = 3.5; f.preprocess = 3.5
			f.position = Vector3(0, float(pr.get("fumaca_y", 0.45)), 0) + LADOS.get(str(pr.get("lado", "N")), Vector3.ZERO) * 0.12
			f.direction = Vector3.UP; f.spread = 12.0; f.initial_velocity_min = 0.08; f.initial_velocity_max = 0.16
			f.gravity = Vector3(0.02, 0.03, 0)
			var crescer := Curve.new(); crescer.add_point(Vector2(0, 0.4)); crescer.add_point(Vector2(1, 1.8)); f.scale_amount_curve = crescer
			var some := Gradient.new(); some.set_color(0, Color(0.5, 0.48, 0.45, 0.28)); some.set_color(1, Color(0.5, 0.48, 0.45, 0.0)); f.color_ramp = some
			var qm := QuadMesh.new(); qm.size = Vector2(0.09, 0.09)
			var m := StandardMaterial3D.new(); m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.vertex_color_use_as_albedo = true
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_texture = _bolinha()
			qm.material = m; f.mesh = qm
			f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			raiz.add_child(f)

## Textura redonda e suave para fumaça (gerada uma vez).
static var _tex_bolinha: ImageTexture
static func _bolinha() -> ImageTexture:
	if _tex_bolinha: return _tex_bolinha
	var im := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 16.0
			im.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0) ** 2))
	_tex_bolinha = ImageTexture.create_from_image(im)
	return _tex_bolinha
