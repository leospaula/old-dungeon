extends RefCounted
## Aventura carregada por cima da planta base (data/aventuras/<id>/aventura.json, formato em
## data/esquemas/aventura.schema.json): início do grupo, estado das portas, luz e props de cada área,
## leituras ao entrar nas áreas. O resto (PDMs, eventos, monstros) entra aos poucos, sala a sala.

const PROPS_ARQ := "res://data/catalogos/props.json"
const CEL := 1.5
const Cenario = preload("res://scripts/visual/cenario.gd")

var id := ""
var d: Dictionary = {}
var grade: RefCounted
var props_cat: Dictionary = {}
var equipamento_guardado := {}   # id do personagem -> {armas, equipamento, po} tirados no início
var leituras_feitas := {}        # área -> true
var props_em_cena: Array = []    # [{tipo, area, celulas, no}]
var parte_atual := ""            # id da parte em que o grupo está (pacote de download)
var escolhidos: Array = []       # ids escolhidos na tela de escolha, na ordem de marcha
var estado := {}                 # estado do mundo que a aventura muda (dívidas, jogos, conversas…): vai no save

func _init(g: RefCounted, aventura_id: String) -> void:
	grade = g; id = aventura_id
	d = JSON.parse_string(FileAccess.get_file_as_string("res://data/aventuras/%s/aventura.json" % id))
	props_cat = JSON.parse_string(FileAccess.get_file_as_string(PROPS_ARQ)).props

static func existe(aventura_id: String) -> bool:
	return FileAccess.file_exists("res://data/aventuras/%s/aventura.json" % aventura_id)

## Coordenada local "C3" da área -> célula da grade (A1 = canto superior esquerdo da caixa da área).
func cel(area: String, pos: String) -> Vector2i:
	var mn := Vector2i(1 << 20, 1 << 20)
	for c in grade.area:
		if grade.area[c] == area: mn = Vector2i(mini(mn.x, c.x), mini(mn.y, c.y))
	return mn + Vector2i(pos.unicode_at(0) - 65, int(pos.substr(1)) - 1)

func inicio() -> Dictionary: return d.get("inicio", {})
func celula_inicio() -> Vector2i: return cel(str(inicio().area), str(inicio().pos))
func grupo_ids() -> Array: return d.get("grupo", [])
## Parte da aventura que contém a área (cada parte vira um pacote de download).
func parte_de_area(area: String) -> String:
	for p in d.get("partes", []):
		if area in p.get("areas", []): return str(p.id)
	return ""

func nome_parte(id: String) -> String:
	for p in d.get("partes", []):
		if str(p.id) == id: return str(p.get("nome", id))
	return id

func tamanho_grupo() -> int: return int(d.get("tamanho_grupo", 0))

## Ficha do personagem como começa a aventura. Capturados sem equipamento: armas, mochila e moedas
## ficam guardados (inicio.equipamento_em diz onde o grupo vai achá-los).
func ficha_inicial(p: Dictionary) -> Dictionary:
	if not bool(inicio().get("sem_equipamento", false)): return p
	var q := p.duplicate(true)
	equipamento_guardado[str(p.id)] = {"armas": q.get("armas", []), "equipamento": q.get("equipamento", []), "po": q.get("po", 0)}
	q.armas = []; q.equipamento = []; q.po = 0
	return q

## Portas e armadilhas no mesmo formato de data/masmorra/estado-teste.json.
func estado_portas() -> Dictionary:
	return {"portas": d.get("portas", {}), "armadilhas": []}

## Áreas iluminadas por tochas na parede.
func areas_iluminadas() -> Array:
	var out: Array = []
	var A: Dictionary = d.get("areas", {})
	for a in A:
		if str(A[a].get("luz", "")) == "iluminado": out.append(a)
	return out

## Células das áreas em penumbra (sempre visíveis, com luz fraca).
func celulas_penumbra() -> Array:
	var out: Array = []
	var A: Dictionary = d.get("areas", {})
	for c in grade.area:
		var a: String = grade.area[c]
		if A.has(a) and str(A[a].get("luz", "")) == "penumbra": out.append(c)
	return out

func leitura(area: String) -> String:
	if leituras_feitas.has(area): return ""
	var t: String = str(d.get("areas", {}).get(area, {}).get("leitura", ""))
	if t != "": leituras_feitas[area] = true
	return t

## Coloca os props das áreas na cena. Props que bloqueiam ocupam as células do tamanho (girado).
func colocar_props(raiz: Node3D) -> void:
	var A: Dictionary = d.get("areas", {})
	for a in A:
		for pr in A[a].get("props", []):
			var reg := colocar_prop(raiz, str(pr.tipo), str(a), str(pr.pos), int(pr.get("giro", 0)), str(pr.get("nome", "")), pr)
			reg["ocultar"] = true   # só aparece depois que alguém do grupo viu a casa (ver atualizar_props)
	grade._montar_astar()

## Um prop do catálogo na casa `pos` da área (também usado por cenas: passo "prop"). Devolve o registro.
## `pr`: o resto da entrada (lado, desloca, y_m, escala, cor…; ver scripts/visual/cenario.gd).
func colocar_prop(raiz: Node3D, tipo: String, a: String, pos: String, giro := 0, nome := "", pr := {}) -> Dictionary:
	var info: Dictionary = props_cat.get(tipo, {})
	if info.is_empty():
		push_warning("prop sem catálogo: %s" % tipo); return {}
	var tam: Array = info.get("tamanho", [1, 1])
	var w := int(tam[0]); var h := int(tam[1])
	if giro in [90, 270]: var t := w; w = h; h = t
	var c0 := cel(a, pos)
	var cels: Array = []
	for y in h:
		for x in w: cels.append(c0 + Vector2i(x, y))
	if bool(info.get("bloqueia", false)):
		for c in cels: grade.bloqueadas[c] = true
	# Parede interna (entre duas áreas) tem 0,3 m de espessura e avança 0,15 m na casa; a de rocha fica na borda.
	if pr.has("lado"):
		var fora: Vector2i = {"N": Vector2i(0, -1), "S": Vector2i(0, 1), "L": Vector2i(1, 0), "O": Vector2i(-1, 0)}.get(str(pr.lado), Vector2i(0, -1))
		pr = pr.duplicate(); pr["_recuo_parede"] = 0.15 if grade.area.has(c0 + fora) else 0.0
	var no: Node3D = Cenario.montar(info, pr, c0, w, h, giro)
	if no:
		no.name = "Prop_%s_%s" % [tipo, pos]
		if str(info.get("comportamento", "")) == "rato":
			no.set_script(load("res://scripts/visual/rato.gd")); no.set("ex", raiz)
		raiz.add_child(no)
	var reg := {"tipo": tipo, "area": a, "celulas": cels, "no": no, "nome": nome if nome != "" else str(info.get("nome", tipo))}
	props_em_cena.append(reg)
	return reg

## Props de cenário só aparecem depois que alguém do grupo viu uma das casas deles (como as tochas).
func atualizar_props(exploradas: Dictionary, mestre: bool) -> void:
	for r in props_em_cena:
		if not r.get("ocultar", false) or not is_instance_valid(r.no): continue
		var visto := mestre
		for c in r.celulas:
			if exploradas.has(c): visto = true; break
		r.no.visible = visto
