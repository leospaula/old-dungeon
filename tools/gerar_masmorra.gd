extends SceneTree
## Gera a masmorra 3D (voxel) a partir da planta (data/masmorra/layout.json).
## Uso: godot --path . --script tools/gerar_masmorra.gd -- <layout.json> <saida.scn> [pasta_renders] [exportar.glb]
##
## Convenções: 1 célula = 1,5 m; x da grade → X, y da grade → Z; chão em Y = 0.
## Rocha = blocos sólidos (só os que encostam em chão). Paredes finas separam áreas vizinhas,
## exceto nas aberturas; portas ficam no vão da parede.

const CEL := 1.5
const ALT := 3.0
const ESP := 0.3
const ALT_PORTA := 2.2   # portas e grades (escala E4, 27/11): acima vem verga de pedra ou grade fixa
const COR_CHAO := {"sala": Color(0.47, 0.44, 0.39), "corredor": Color(0.42, 0.40, 0.36), "cela": Color(0.36, 0.34, 0.31),
	"prisao": Color(0.40, 0.38, 0.34), "caverna": Color(0.38, 0.32, 0.25), "mina": Color(0.42, 0.35, 0.27)}
const COR_ROCHA := Color(0.33, 0.33, 0.35)
const COR_PAREDE := Color(0.42, 0.41, 0.40)
const COR_MADEIRA := Color(0.45, 0.29, 0.15)
const COR_FERRO := Color(0.22, 0.23, 0.25)
const COR_GRADE := Color(0.46, 0.31, 0.2)   # ferro do portão (modelo portao.glb)
const COR_ESTEIRA := Color(0.42, 0.36, 0.28)
const COR_CRISTAL := Color(0.45, 0.75, 1.0)

var L: Dictionary
var W: int
var H: int
var cel := []           # id da área por célula (ou "")
var tipos := {}
var abertas := {}       # "a|b" -> "hv"
var portas_borda := {}  # "v:x:y" / "h:x:y" -> porta
var grades_fixas := {}  # "a|b" -> true: a borda entre essas áreas é grade de ferro fixa (não pedra)
var fixas: Array = []   # [eixo, x, y] de cada trecho de grade fixa
var rnd := RandomNumberGenerator.new()

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	L = JSON.parse_string(FileAccess.get_file_as_string(a[0]))
	rnd.seed = 42
	W = int(L.grade.largura); H = int(L.grade.altura)
	for y in H:
		var linha := []; linha.resize(W); linha.fill("")
		cel.append(linha)
	for ar in L.areas:
		tipos[ar.id] = ar.tipo
		for r in ar.retangulos:
			for y in range(int(r[1]), int(r[3])):
				for x in range(int(r[0]), int(r[2])):
					cel[y][x] = ar.id
	for p in L.aberturas:
		var par: Array = p if p is Array else p.entre
		var bordas: String = "hv" if p is Array else p.get("bordas", "hv")
		abertas[_par(par[0], par[1])] = bordas
	for pt in L.portas:
		for k in int(pt.largura):
			var chave := "v:%d:%d" % [pt.x, pt.y + k] if pt.orient == "v" else "h:%d:%d" % [pt.x + k, pt.y]
			portas_borda[chave] = pt
	for g in L.get("grades_fixas", []):
		grades_fixas[_par(str(g.entre[0]), str(g.entre[1]))] = true
	_calcular_deslocamentos()

	var raiz := Node3D.new(); raiz.name = "MasmorraBase"
	var chao := {}; var rocha := {}; var paredes := {}; var madeira := _St.new()
	var ferro := _St.new(); var esteira := _St.new(); var cristal := _St.new()

	# Chão
	for y in H:
		for x in W:
			var id: String = cel[y][x]
			if id == "": continue
			var c: Color = COR_CHAO.get(tipos[id], Color(0.6, 0.6, 0.6))
			c = c.lightened(rnd.randf_range(-0.06, 0.06)) if rnd.randf() < 0.5 else c.darkened(rnd.randf_range(0, 0.08))
			_bloco(chao, x, y).caixa(Vector3(x * CEL, -0.25, y * CEL), Vector3((x + 1) * CEL, 0.0, (y + 1) * CEL), c)
			if tipos[id] in ["caverna", "mina"]:   # chão por baixo da rocha deformada (sem frestas na base)
				_bloco(chao, x, y).caixa(Vector3(x * CEL - 0.4, -0.25, y * CEL - 0.4), Vector3((x + 1) * CEL + 0.4, -0.012, (y + 1) * CEL + 0.4), c.darkened(0.15))

	# Rocha: blocos que encostam em chão (8 vizinhos). Perto de caverna, altura irregular.
	for y in range(-1, H + 1):
		for x in range(-1, W + 1):
			if _id(x, y) != "": continue
			var perto := false; var natural := false
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var v := _id(x + dx, y + dy)
					if v != "":
						perto = true
						if tipos[v] in ["caverna", "mina"]: natural = true
			var dentro := x >= 0 and y >= 0 and x < W and y < H
			if not perto and not dentro: continue
			var alt := ALT + (rnd.randf_range(-0.6, 0.9) if natural else rnd.randf_range(0.0, 0.15))
			var c := COR_ROCHA.lightened(rnd.randf_range(0.0, 0.1)) if not natural else Color(0.36, 0.31, 0.27).lightened(rnd.randf_range(0, 0.12))
			if natural: _bloco(rocha, x, y).caixa_rugosa(Vector3(x * CEL, -0.25, y * CEL), Vector3((x + 1) * CEL, alt, (y + 1) * CEL), c, _campo_rocha)
			else: _bloco(rocha, x, y).caixa(Vector3(x * CEL, -0.25, y * CEL), Vector3((x + 1) * CEL, alt, (y + 1) * CEL), c)

	# Paredes finas entre áreas diferentes (bordas verticais e horizontais da grade)
	for y in H:
		for x in range(1, W):
			_borda("v", x, y, _id(x - 1, y), _id(x, y), paredes, madeira, ferro)
	for y in range(1, H):
		for x in W:
			_borda("h", x, y, _id(x, y - 1), _id(x, y), paredes, madeira, ferro)
	# Portas (uma peça por porta, não por célula)
	var portas := Node3D.new(); portas.name = "Portas"
	for pt in L.portas:
		_porta(pt, portas, paredes, ferro)
	# Grades fixas: um painel do portão (metade fixa) por trecho, com a grade de cima até o teto.
	var gf := Node3D.new(); gf.name = "Barras"
	for f in fixas: _grade(f[0], f[1], f[2], 1, ferro)   # barras redondas do chão ao teto

	# Esteiras
	for e in L.get("esteiras", []):
		var x0: float = e.coluna * CEL + 0.15; var x1: float = (e.coluna + 1) * CEL - 0.15
		esteira.caixa(Vector3(x0, 0.0, e.de_y * CEL), Vector3(x1, 0.55, e.ate_y * CEL), COR_ESTEIRA)
		var z: float = e.de_y * CEL
		while z < e.ate_y * CEL:
			esteira.caixa(Vector3(x0 - 0.05, 0.55, z), Vector3(x1 + 0.05, 0.62, z + 0.12), COR_FERRO)
			z += 0.5
	# Cristais na gruta 33
	for ar in L.areas:
		if ar.id != "33": continue
		for r in ar.retangulos:
			for i in 40:
				var cx := rnd.randf_range(r[0] + 0.5, r[2] - 0.5) * CEL
				var cz := rnd.randf_range(r[1] + 1.0, r[3] - 0.3) * CEL
				var t := rnd.randf_range(0.12, 0.3); var h := rnd.randf_range(0.4, 1.4)
				cristal.caixa(Vector3(cx - t, 0, cz - t), Vector3(cx + t, h, cz + t), COR_CRISTAL.lightened(rnd.randf_range(0, 0.25)))

	_instanciar_blocos(raiz, "Chao", chao)
	_instanciar_blocos(raiz, "Rocha", rocha)
	_instanciar_blocos(raiz, "Paredes", paredes)
	raiz.add_child(portas)
	var arcos_no := Node3D.new(); arcos_no.name = "Arcos"; raiz.add_child(arcos_no)
	for id in arcos: _instanciar(arcos_no, id, arcos[id], false)
	for b in barras:
		var m := Node3D.new(); m.name = "B%d" % gf.get_child_count(); gf.add_child(m)
		m.set_meta("de", b[0]); m.set_meta("ate", b[1]); m.set_meta("y0", b[2]); m.set_meta("y1", b[3])
	raiz.add_child(gf)
	_instanciar(raiz, "Ferro", ferro, false)
	_instanciar(raiz, "Esteiras", esteira, false)
	_instanciar(raiz, "Cristais", cristal, true)

	# Números das áreas (Label3D, só para conferência)
	var rotulos := Node3D.new(); rotulos.name = "Rotulos"; raiz.add_child(rotulos)
	for ar in L.areas:
		if ar.tipo == "cela" and (ar.id as String).begins_with("19c"): continue
		if ar.id in ["24p", "fenda34"]: continue
		var maior: Array = ar.retangulos[0]
		for r in ar.retangulos:
			if (r[2] - r[0]) * (r[3] - r[1]) > (maior[2] - maior[0]) * (maior[3] - maior[1]): maior = r
		var lb := Label3D.new(); lb.text = ar.id; lb.font_size = 160; lb.pixel_size = 0.01
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED; lb.outline_size = 30; lb.modulate = Color(1, 0.95, 0.75)
		lb.position = Vector3((maior[0] + maior[2]) / 2.0 * CEL, 1.2, (maior[1] + maior[3]) / 2.0 * CEL)
		rotulos.add_child(lb)

	for n in _todos(raiz):
		if n != raiz: n.owner = raiz
	var cena := PackedScene.new(); cena.pack(raiz)
	var err := ResourceSaver.save(cena, a[1])
	print("cena=%s erro=%d" % [a[1], err])

	if a.size() > 3:
		rotulos.visible = false
		var doc := GLTFDocument.new(); var st := GLTFState.new()
		err = doc.append_from_scene(raiz, st)
		if err == OK: err = doc.write_to_filesystem(st, a[3])
		print("glb=%s erro=%d" % [a[3], err])
		rotulos.visible = true
	if a.size() > 2:
		await _renders(raiz, a[2])
	quit()

## No Compatibility (WebGL) cada malha recebe no máximo 8 luzes: dividir chão, rocha e paredes
## em blocos de BLOCO × BLOCO células faz cada pedaço receber só as tochas próximas.
const BLOCO := 8

## Campo de deformação da rocha natural: empurra cada ponto da superfície (vizinhos andam igual).
var _ruido: Array = []
func _campo_rocha(q: Vector3) -> Vector3:
	if _ruido.is_empty():
		for k in 3:
			var nz := FastNoiseLite.new(); nz.seed = 70 + k; nz.frequency = 0.45; nz.fractal_octaves = 4
			_ruido.append(nz)
	var alt := clampf((q.y + 0.25) / 0.6, 0.0, 1.0)   # rente ao chão mexe pouco
	return Vector3(_ruido[0].get_noise_3dv(q) * 0.5, _ruido[1].get_noise_3dv(q) * 0.45 * alt, _ruido[2].get_noise_3dv(q) * 0.5) * (0.35 + 0.65 * alt)

func _bloco(d: Dictionary, x: int, y: int) -> _St:
	var k := Vector2i(floori(float(x) / BLOCO), floori(float(y) / BLOCO))
	if not d.has(k): d[k] = _St.new()
	return d[k]

func _instanciar_blocos(raiz: Node3D, nome: String, d: Dictionary) -> void:
	var pai := Node3D.new(); pai.name = nome; raiz.add_child(pai)
	for k in d:
		_instanciar(pai, "%s_%d_%d" % [nome, k.x, k.y], d[k], false)

func _par(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a

func _id(x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= W or y >= H: return ""
	return cel[y][x]

func _borda(eixo: String, x: int, y: int, a: String, b: String, paredes: Dictionary, madeira: _St, ferro: _St) -> void:
	if a == b or a == "" or b == "": return
	var ab := _par(a, b)
	if abertas.has(ab) and (abertas[ab] as String).contains(eixo): return
	if portas_borda.has("%s:%d:%d" % [eixo, x, y]): return
	var cela: bool = (tipos[a] == "cela" and b.begins_with("19")) or (tipos[b] == "cela" and a.begins_with("19"))
	var so_celas: bool = tipos[a] == "cela" and tipos[b] == "cela"
	if grades_fixas.has(ab):
		fixas.append([eixo, x, y])
		return
	if cela and not so_celas and (a == "19" or b == "19"):
		_grade(eixo, x, y, 1, ferro)
		return
	var p0: Vector3; var p1: Vector3
	if eixo == "v":
		p0 = Vector3(x * CEL - ESP / 2, 0, y * CEL - ESP / 2); p1 = Vector3(x * CEL + ESP / 2, ALT, (y + 1) * CEL + ESP / 2)
	else:
		p0 = Vector3(x * CEL - ESP / 2, 0, y * CEL - ESP / 2); p1 = Vector3((x + 1) * CEL + ESP / 2, ALT, y * CEL + ESP / 2)
	var corte: Array = cortes.get("%s:%d:%d" % [eixo, x, y], [0.0, 0.0])
	var ao_longo := Vector3(0, 0, 1) if eixo == "v" else Vector3(1, 0, 0)
	p0 += ao_longo * float(corte[0]); p1 -= ao_longo * float(corte[1])
	_bloco(paredes, x, y).caixa(p0, p1, COR_PAREDE.lightened(rnd.randf_range(-0.04, 0.06)))

## Trecho de barras redondas (o jogo monta os cilindros com o ferro do portão): marcador em "Barras" com
## o começo e o fim do trecho no chão e as alturas de baixo e de cima.
var barras: Array = []   # [de: Vector3, ate: Vector3, y0, y1]
func _grade(eixo: String, x: int, y: int, n: int, _ferro: _St, y0 := 0.0, y1 := ALT) -> void:
	var a0 := Vector3(x * CEL, 0, y * CEL)
	barras.append([a0, a0 + (Vector3(n * CEL, 0, 0) if eixo == "h" else Vector3(0, 0, n * CEL)), y0, y1])

## Bandeira: barras redondas do alto do portão (ALT_PORTA) até o teto, no lugar da verga de pedra.
func _bandeira(pt: Dictionary, ferro: _St) -> void:
	_grade(str(pt.orient), int(pt.x), int(pt.y), int(pt.largura), ferro, ALT_PORTA, ALT)

## Grade de cela: metade fixa ("Fixa") e uma folha com dobradiça na parede ("Folha1"), cada uma com
## uma caixa fina ("Malha") que o jogo troca pelo modelo do portão (arte/final/3d/portao.glb).
func _grade_pecas(pt: Dictionary, no: Node3D, so_fixa := false) -> void:
	var comp := int(pt.largura) * CEL
	var base := Vector3(pt.x * CEL, 0, pt.y * CEL)
	var eixo := Vector3(0, 0, 1) if pt.orient == "v" else Vector3(1, 0, 0)
	var lado := Vector3(1, 0, 0) if pt.orient == "v" else Vector3(0, 0, 1)
	var partes := [["Fixa", 0.0, comp / 2.0, 0.0], ["Folha1", comp / 2.0, comp, comp]] if int(pt.largura) > 1 else [["Folha1", 0.0, comp, comp]]
	if so_fixa: partes = [["Fixa", 0.0, comp, 0.0]]
	for p in partes:
		var i0: float = p[1] + 0.005; var i1: float = p[2] - 0.005; var dob: float = p[3]   # quase encostadas
		var piv := Node3D.new(); piv.name = p[0]; piv.position = base + eixo * dob; no.add_child(piv)
		var st := _St.new()
		var a := -lado * 0.05 + eixo * (i0 - dob); var b := lado * 0.05 + Vector3(0, ALT_PORTA, 0) + eixo * (i1 - dob)
		st.caixa(Vector3(minf(a.x, b.x), 0, minf(a.z, b.z)), Vector3(maxf(a.x, b.x), ALT_PORTA, maxf(a.z, b.z)), COR_FERRO)
		_instanciar(piv, "Malha", st, false)

## Cada porta de madeira vira um nó próprio (Portas/P01…) com uma dobradiça por folha,
## para o jogo poder abri-la. A verga de pedra vai junto com as paredes.
func _porta(pt: Dictionary, portas: Node3D, paredes: Dictionary, ferro: _St) -> void:
	var n := int(pt.largura)
	var no := Node3D.new(); no.name = pt.id; portas.add_child(no)
	no.set_meta("orient", pt.orient); no.set_meta("tipo", pt.tipo)
	if pt.tipo in ["grade", "cela"]:
		_grade_pecas(pt, no)
		_bandeira(pt, ferro)
		return
	var folhas := 2 if pt.tipo == "dupla" else 1
	var comp := n * CEL
	var eixo := Vector3(0, 0, 1) if pt.orient == "v" else Vector3(1, 0, 0)
	var lado := Vector3(1, 0, 0) if pt.orient == "v" else Vector3(0, 0, 1)
	var d: float = desloca.get(str(pt.id), 0.0)
	var base := Vector3(pt.x * CEL, 0, pt.y * CEL) + eixo * d
	no.set_meta("desloca", d)
	if d != 0.0:   # parede tapando o pedaço do vão que ficou para trás
		var u0 := -0.01 if d > 0.0 else comp - ESP * 0.5 + d
		var u1 := ESP * 0.5 + d if d > 0.0 else comp + 0.01
		var b0 := Vector3(pt.x * CEL, 0, pt.y * CEL)
		var q0 := b0 + eixo * u0 - lado * ESP * 0.5; var q1 := b0 + eixo * u1 + lado * ESP * 0.5 + Vector3(0, ALT, 0)
		_bloco(paredes, int(pt.x), int(pt.y)).caixa(Vector3(minf(q0.x, q1.x), 0, minf(q0.z, q1.z)), Vector3(maxf(q0.x, q1.x), ALT, maxf(q0.z, q1.z)), COR_PAREDE)
	for f in folhas:
		var i0 := comp * f / folhas + 0.06; var i1 := comp * (f + 1) / folhas - 0.06
		var dobradica := i0 if f == 0 else i1
		var sentido := 1.0 if f == 0 else -1.0
		var piv := Node3D.new(); piv.name = "Folha%d" % f; piv.position = base + eixo * dobradica; no.add_child(piv)
		var st := _St.new()
		var a := -lado * 0.08; var b := lado * 0.08 + Vector3(0, ALT_PORTA, 0) + eixo * (i1 - i0) * sentido
		st.caixa(Vector3(minf(a.x, b.x), 0, minf(a.z, b.z)), Vector3(maxf(a.x, b.x), ALT_PORTA, maxf(a.z, b.z)), COR_MADEIRA.lightened(rnd.randf_range(0, 0.08)))
		_instanciar(piv, "Malha", st, false)
	_arco(pt, no, paredes)

## Arco da porta (escolha do Leonardo, 27/11: PS1 e PS2 nas simples, PD1 abatido nas duplas): anel de
## pedras grandes e irregulares que saem da parede, batentes de pedra até o chão e parede fechando por
## cima. A folha da porta é alongada e recortada em arco pelo jogo (porta_luz.gdshader), com os dados
## guardados no nó da porta (meta arco_*). Estilo por porta: sorteio fixo pelo id.
const MOLA_SIMPLES := 1.95   # onde o arco nasce (porta de 1 casa: semicírculo)
const MOLA_DUPLA := 2.05     # porta larga: arco abatido
const FLECHA_DUPLA := 0.55
var arcos := {}              # id -> _St
func _arco(pt: Dictionary, no: Node3D, paredes: Dictionary) -> void:
	var n := int(pt.largura); var comp := n * CEL
	var v := str(pt.orient) == "v"
	var u_dir := Vector3(0, 0, 1) if v else Vector3(1, 0, 0)
	var nrm := Vector3(1, 0, 0) if v else Vector3(0, 0, 1)
	var d: float = desloca.get(str(pt.id), 0.0)
	var base := Vector3(pt.x * CEL, 0, pt.y * CEL) + u_dir * d
	var meia := comp / 2.0
	var vao := meia - ESP * 0.5   # meia largura do vão visível (as paredes vizinhas entram ESP/2 nele)
	var mola: float; var cy: float; var r: float
	if n == 1: mola = MOLA_SIMPLES; cy = mola; r = vao
	else:
		mola = MOLA_DUPLA; r = (FLECHA_DUPLA * FLECHA_DUPLA + vao * vao) / (2.0 * FLECHA_DUPLA); cy = mola + FLECHA_DUPLA - r
	var rr := RandomNumberGenerator.new(); rr.seed = hash(str(pt.id))
	var estilo := "PS2" if rr.randi() % 2 == 1 else "PS1"
	if n > 1: estilo = "PD1"
	no.set_meta("arco_mola", mola); no.set_meta("arco_cy", cy); no.set_meta("arco_r", r); no.set_meta("arco_estilo", estilo)
	var grosso := estilo == "PS2"
	# Ponta encostada numa parede ou rocha perpendicular (porta no canto que não dá para mover): as pedras
	# desse lado ficam dentro da espessura da parede, sem atravessar para o outro lado.
	# Ponta encostada: com o desenho deslocado, as pedras vão até a folga; sem deslocar, ficam dentro da parede.
	var preso := {}; var lims := {}
	for lado in [-1.0, 1.0]:
		var e := _encostada(pt, 0 if lado < 0 else n)
		preso[lado] = e > 0
		var espaco := maxf(-lado * d, 0.0) + (ESP * 0.5 if e == 1 else 0.0)
		lims[lado] = vao + (espaco - FOLGA_CANTO if absf(d) > 0.001 else ESP - 0.03)
	var st := _St.new()
	var P := func(u: float, h: float) -> Vector3: return base + u_dir * (meia + u) + Vector3(0, h, 0)
	var cor_pedra := func() -> Color:
		var g := rr.randf_range(0.42, 0.58)
		var c := Color(g, g * 0.98, g * 0.95)
		return c.lerp(Color(0.3, 0.36, 0.22), rr.randf_range(0.0, 0.35 if grosso else 0.15))
	# anel do arco
	var a0 := 0.0; var a1 := PI
	if n > 1: var th := asin(clampf(vao / r, 0.0, 1.0)); a0 = PI / 2.0 - th; a1 = PI / 2.0 + th
	var qtd := (7 if grosso else 9) if n == 1 else (9 if grosso else 11)
	var t_min := 99.0
	for i in qtd:
		var b0 := a0 + (a1 - a0) * float(i) / qtd + 0.016; var b1 := a0 + (a1 - a0) * float(i + 1) / qtd - 0.016
		var chave := i == qtd / 2
		var t := rr.randf_range(0.28, 0.4) if grosso else rr.randf_range(0.24, 0.3)
		if chave: t += 0.07
		t_min = minf(t_min, t)
		var j := 0.05 if grosso else 0.02
		var ro0 := r + t + rr.randf_range(-j, j); var ro1 := r + t + rr.randf_range(-j, j)
		var dirb0 := Vector2(cos(b0), sin(b0)); var dirb1 := Vector2(cos(b1), sin(b1))
		if absf(dirb0.x) > 0.01 and preso[signf(dirb0.x)]: ro0 = maxf(minf(ro0, lims[signf(dirb0.x)] / absf(dirb0.x)), r + 0.08)
		if absf(dirb1.x) > 0.01 and preso[signf(dirb1.x)]: ro1 = maxf(minf(ro1, lims[signf(dirb1.x)] / absf(dirb1.x)), r + 0.08)
		var f := [P.call(dirb0.x * r, cy + dirb0.y * r), P.call(dirb1.x * r, cy + dirb1.y * r),
			P.call(dirb1.x * ro1, cy + dirb1.y * ro1), P.call(dirb0.x * ro0, cy + dirb0.y * ro0)]
		var sai := (0.07 if grosso else 0.045) + rr.randf_range(0.0, 0.025) + (0.02 if chave else 0.0)
		st.prisma(f, nrm, ESP + sai * 2.0, cor_pedra.call())
	# batentes: pedras alternando longa e curta, do chão até onde o arco nasce
	var mola_lado := cy + sin(a0) * r if n > 1 else mola
	for lado in [-1.0, 1.0]:
		var h := 0.0; var k := 0
		while h < mola_lado - 0.05:
			var alt := minf(rr.randf_range(0.36, 0.5) if grosso else rr.randf_range(0.32, 0.42), mola_lado - h)
			var larg := (0.46 if k % 2 == 0 else 0.26) if grosso else (0.34 if k % 2 == 0 else 0.24)
			larg += rr.randf_range(-0.03, 0.03)
			if preso[lado]: larg = minf(larg, lims[lado] - vao)
			var u_in: float = lado * (vao - (0.01 if preso[lado] else 0.0)); var u_out: float = lado * (vao + larg)
			var f := [P.call(u_in, h + 0.012), P.call(u_out, h + 0.012), P.call(u_out, h + alt - 0.012), P.call(u_in, h + alt - 0.012)]
			var sai := (0.06 if grosso else 0.04) + rr.randf_range(0.0, 0.02)
			st.prisma(f, nrm, ESP + sai * 2.0, cor_pedra.call())
			h += alt; k += 1
	arcos[str(pt.id)] = st
	# parede por cima do arco (faixas verticais que começam por fora do anel)
	var faixas := 14
	for i in faixas:
		var u0 := -meia + comp * float(i) / faixas; var u1 := -meia + comp * float(i + 1) / faixas
		var du := maxf(absf(u0), absf(u1)) if signf(u0) == signf(u1) else 0.0
		var ro := r + t_min - 0.03
		var y0 := cy + sqrt(maxf(ro * ro - du * du, 0.0)) if du < ro else mola
		y0 = maxf(y0, mola)
		if y0 >= ALT: continue
		var q0 := base + u_dir * (meia + u0) - nrm * ESP * 0.5 + Vector3(0, y0, 0)
		var q1 := base + u_dir * (meia + u1) + nrm * ESP * 0.5 + Vector3(0, ALT, 0)
		_bloco(paredes, int(pt.x), int(pt.y)).caixa(Vector3(minf(q0.x, q1.x), q0.y, minf(q0.z, q1.z)), Vector3(maxf(q0.x, q1.x), q1.y, maxf(q0.z, q1.z)), COR_PAREDE)

## A ponta `k` (0 = começo, largura = fim) da porta encosta em parede, porta ou rocha perpendicular?
func _encostada(pt: Dictionary, k: int) -> int:   # 0 livre, 1 rocha, 2 parede ou porta
	var x := int(pt.x); var y := int(pt.y); var res := 0
	for lado in [-1, 0]:
		var a: String; var b: String; var eixo: String
		if str(pt.orient) == "v":
			eixo = "h"; a = _id(x + lado, y + k - 1); b = _id(x + lado, y + k)
		else:
			eixo = "v"; a = _id(x + k - 1, y + lado); b = _id(x + k, y + lado)
		if a == b: continue
		if a == "" or b == "": res = maxi(res, 1); continue
		var ab := _par(a, b)
		if abertas.has(ab) and (abertas[ab] as String).contains(eixo): continue
		res = 2
	return res

## A borda da mesma linha da porta, logo antes (k = -1) ou logo depois (k = largura), é parede comum?
func _parede_na_linha(pt: Dictionary, k: int) -> bool:
	var x := int(pt.x); var y := int(pt.y)
	var a: String; var b: String; var chave: String
	if str(pt.orient) == "v": a = _id(x - 1, y + k); b = _id(x, y + k); chave = "v:%d:%d" % [x, y + k]
	else: a = _id(x + k, y - 1); b = _id(x + k, y); chave = "h:%d:%d" % [x + k, y]
	if a == b or a == "" or b == "" or portas_borda.has(chave) or grades_fixas.has(_par(a, b)): return false
	return not (abertas.has(_par(a, b)) and (abertas[_par(a, b)] as String).contains(str(pt.orient)))

## Porta de madeira com só uma ponta encostada em parede/rocha perpendicular (30/11, pedido do Leonardo):
## o desenho desliza ao longo da parede, para longe do canto, só o bastante para as pedras do arco
## caberem com uma folga pequena. A casa da porta (regras, movimento) não muda. "desloca" no layout
## (metros, + = para o fim da porta) força um valor.
const FOLGA_CANTO := 0.04
var desloca := {}      # id -> metros ao longo da parede
var cortes := {}       # "v:x:y" -> [corta no começo, corta no fim] (parede vizinha encurtada)
func _calcular_deslocamentos() -> void:
	for pt in L.portas:
		if pt.tipo in ["grade", "cela"]: continue
		var n := int(pt.largura)
		var e0 := _encostada(pt, 0); var e1 := _encostada(pt, n)
		var d := 0.0
		var pedra := 0.5 if n == 1 else 0.38     # o quanto as pedras saem do vão (estilo mais largo)
		if pt.has("desloca"): d = float(pt.desloca)
		elif e0 > 0 and e1 == 0 and _parede_na_linha(pt, n): d = pedra + FOLGA_CANTO - (ESP * 0.5 if e0 == 1 else 0.0)
		elif e1 > 0 and e0 == 0 and _parede_na_linha(pt, -1): d = -(pedra + FOLGA_CANTO - (ESP * 0.5 if e1 == 1 else 0.0))
		if absf(d) < 0.001: continue
		desloca[str(pt.id)] = d
		var o := str(pt.orient)
		if d > 0.0:
			var c := "%s:%d:%d" % [o, pt.x, int(pt.y) + n] if o == "v" else "%s:%d:%d" % [o, int(pt.x) + n, pt.y]
			cortes[c] = [d, 0.0]
		else:
			var c := "%s:%d:%d" % [o, pt.x, int(pt.y) - 1] if o == "v" else "%s:%d:%d" % [o, int(pt.x) - 1, pt.y]
			cortes[c] = [0.0, -d]

func _instanciar(raiz: Node3D, nome: String, st: _St, brilho: bool) -> void:
	if st.vazio(): return
	var mi := MeshInstance3D.new(); mi.name = nome
	var mat := StandardMaterial3D.new(); mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9; mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if brilho:
		mat.emission_enabled = true; mat.emission = COR_CRISTAL; mat.emission_energy_multiplier = 0.6
	mi.mesh = st.malha(mat)
	raiz.add_child(mi)

func _todos(n: Node) -> Array:
	var out := [n]
	for c in n.get_children(): out.append_array(_todos(c))
	return out

func _renders(raiz: Node3D, pasta: String) -> void:
	DirAccess.make_dir_recursive_absolute(pasta)
	var vp := SubViewport.new(); vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp); vp.add_child(raiz)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.08, 0.09, 0.11)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.9, 0.9, 1.0)
	env.environment.ambient_light_energy = 0.35; vp.add_child(env)
	var sol := DirectionalLight3D.new(); sol.rotation_degrees = Vector3(-55, -35, 0); sol.light_energy = 1.1; sol.shadow_enabled = true
	vp.add_child(sol)
	var cam := Camera3D.new(); vp.add_child(cam); cam.current = true
	var cx := W * CEL / 2.0; var cz := H * CEL / 2.0
	var vistas := [
		["topo", Vector2i(1860, 1140), true, Vector3(cx, 80, cz + 0.01), Vector3(cx, 0, cz), 0.0],
		["perspectiva", Vector2i(1600, 900), false, Vector3(cx - 10, 62, cz + 70), Vector3(cx, 0, cz + 2), 40.0],
		["centro-e-prisao", Vector2i(1600, 900), false, Vector3(30, 26, 62), Vector3(30, 0, 36), 50.0],
		["salao-esteiras", Vector2i(1600, 900), false, Vector3(70, 22, 58), Vector3(80, 0, 30), 55.0],
	]
	for v in vistas:
		vp.size = v[1]
		if v[2]:
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = H * CEL + 4
		else:
			cam.projection = Camera3D.PROJECTION_PERSPECTIVE; cam.fov = v[5]
		cam.position = v[3]; cam.look_at(v[4], Vector3.FORWARD if v[2] else Vector3.UP)
		for _f in 4: await process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.save_png(pasta.path_join(v[0] + ".png"))
		print("render ", v[0])

## Acumulador de caixas com cor por vértice.
class _St:
	var st := SurfaceTool.new()
	var n := 0
	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	func vazio() -> bool:
		return n == 0
	func caixa(a: Vector3, b: Vector3, c: Color) -> void:
		n += 1
		var v := [Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z),
			Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z)]
		var faces := [[4, 5, 6, 7, Vector3.UP, 1.0], [0, 3, 2, 1, Vector3.DOWN, 0.5], [0, 1, 5, 4, Vector3.FORWARD, 0.8],
			[2, 3, 7, 6, Vector3.BACK, 0.8], [1, 2, 6, 5, Vector3.RIGHT, 0.7], [3, 0, 4, 7, Vector3.LEFT, 0.7]]
		for f in faces:
			var cor := c * Color(f[5], f[5], f[5], 1.0)
			for idx in [0, 1, 2, 0, 2, 3]:
				st.set_color(cor); st.set_normal(f[4]); st.add_vertex(v[f[idx]])
	## Quadrilátero com a frente para fora (`fora`: ponto de dentro do sólido). Godot: frente = sentido horário.
	func quad(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, c: Color, dentro: Vector3) -> void:
		var nn := (p1 - p0).cross(p2 - p0).normalized()
		var meio := (p0 + p1 + p2 + p3) * 0.25
		if nn.dot(meio - dentro) > 0.0:   # a ordem dada aponta para fora: inverte para ficar horário visto de fora
			var t := p1; p1 = p3; p3 = t; nn = -nn
		for q in [p0, p1, p2, p0, p2, p3]:
			st.set_color(c); st.set_normal(-nn); st.add_vertex(q)
	## Prisma: face do meio com 4 pontos, extrudada ±`prof`/2 na direção `n`.
	func prisma(f: Array, n_: Vector3, prof: float, c: Color) -> void:
		n += 1
		var a: Array = []; var b: Array = []; var centro := Vector3.ZERO
		for q in f: a.append(q + n_ * prof * 0.5); b.append(q - n_ * prof * 0.5); centro += q * 0.25
		quad(a[0], a[1], a[2], a[3], c, centro); quad(b[0], b[1], b[2], b[3], c, centro)
		for i in 4:
			var j := (i + 1) % 4
			quad(a[i], a[j], b[j], b[i], c.darkened(0.08), centro)
	## Caixa de rocha natural: faces subdivididas e deformadas por um campo de ruído no espaço do mundo
	## (o mesmo ponto anda igual em blocos vizinhos: sem frestas). Normais por triângulo (rocha facetada).
	func caixa_rugosa(a: Vector3, b: Vector3, c: Color, campo: Callable) -> void:
		n += 1
		var v := [Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z),
			Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z)]
		var faces := [[4, 5, 6, 7, 1.0], [0, 1, 5, 4, 0.8], [2, 3, 7, 6, 0.8], [1, 2, 6, 5, 0.7], [3, 0, 4, 7, 0.7]]
		for f in faces:
			var c0: Vector3 = v[f[0]]; var c1: Vector3 = v[f[1]]; var c3: Vector3 = v[f[3]]
			var ns := maxi(2, ceili(c0.distance_to(c1) / 0.38)); var nt := maxi(2, ceili(c0.distance_to(c3) / 0.38))
			var cor := c * Color(f[4], f[4], f[4], 1.0)
			var g := []
			for j in nt + 1:
				var lin := []
				for i in ns + 1:
					var q: Vector3 = c0 + (c1 - c0) * (float(i) / ns) + (c3 - c0) * (float(j) / nt)
					lin.append(q + campo.call(q))
				g.append(lin)
			for j in nt:
				for i in ns:
					var p0: Vector3 = g[j][i]; var p1: Vector3 = g[j][i + 1]; var p2: Vector3 = g[j + 1][i + 1]; var p3: Vector3 = g[j + 1][i]
					for tri in [[p0, p1, p2], [p0, p2, p3]]:
						var nn: Vector3 = -(tri[1] - tri[0]).cross(tri[2] - tri[0]).normalized()
						for q in tri: st.set_color(cor); st.set_normal(nn); st.add_vertex(q)
	func malha(mat: Material) -> ArrayMesh:
		st.set_material(mat)
		return st.commit()
