extends Node3D
## Rato de cenário (prop com "comportamento": "rato"): fareja parado, às vezes dá uma corridinha curta;
## quando alguém do grupo chega a menos de ~4 m, dispara para longe e some numa fresta. Volta para o
## lugar dele depois de um tempo sem ninguém por perto. Não é criatura: não entra em combate.

const CEL := 1.5
const PERTO_M := 4.2
const VOLTA_S := 45.0

var ex: Node = null          # cena de exploração (vivos(), grade)
var _casa := Vector3.ZERO    # lugar de origem
var _modo := "parado"        # parado | correndo | sumido
var _alvo := Vector3.ZERO
var _vel := 0.0
var _t := 0.0
var _prox_passeio := 3.0
var _sumido_desde := 0.0
var _escala0 := Vector3.ONE

func _ready() -> void:
	_casa = position
	rotation.y = randf() * TAU
	_prox_passeio = randf_range(2.0, 6.0)
	if get_child_count() > 0: _escala0 = (get_child(0) as Node3D).scale

func _process(delta: float) -> void:
	_t += delta
	var mod := get_child(0) as Node3D if get_child_count() > 0 else null
	if mod == null or ex == null: return
	var heroi := _heroi_mais_perto()
	match _modo:
		"parado":
			mod.position.y = absf(sin(_t * 9.0)) * 0.006   # fareja
			if heroi != null and heroi.global_position.distance_to(global_position) < PERTO_M:
				_fugir(heroi.global_position, 3.4, 3.2)
			elif _t > _prox_passeio:
				_prox_passeio = _t + randf_range(4.0, 9.0)
				var ang := randf() * TAU
				_ir(_casa + Vector3(cos(ang), 0, sin(ang)) * randf_range(0.2, 0.5), 1.2)
		"correndo", "voltando":
			var d := _alvo - position; d.y = 0
			var passo := _vel * delta
			mod.position.y = absf(sin(_t * 30.0)) * 0.02
			if d.length() <= passo:
				position = _alvo
				if _modo == "correndo" and _vel > 2.0:   # chegou na fresta: some
					_modo = "sumido"; _sumido_desde = _t
					create_tween().tween_property(mod, "scale", _escala0 * 0.01, 0.15)
				else:
					_modo = "parado"
			else:
				position += d.normalized() * passo
				rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), minf(1.0, delta * 14.0))
		"sumido":
			if _t - _sumido_desde > VOLTA_S and (heroi == null or heroi.global_position.distance_to(_casa) > 9.0):
				position = _casa; _modo = "parado"
				mod.scale = _escala0

func _ir(p: Vector3, vel: float) -> void:
	if not _chao(p): return
	_alvo = p; _vel = vel; _modo = "correndo"

## Corre para longe de `de`, até `dist` metros, pela casa de chão mais distante que achar.
func _fugir(de: Vector3, dist: float, vel: float) -> void:
	var fora := (position - de); fora.y = 0
	if fora.length() < 0.01: fora = Vector3(1, 0, 0)
	fora = fora.normalized()
	var melhor := position
	for k in 7:
		var dir := fora.rotated(Vector3.UP, (k - 3) * 0.35)
		for passo in range(int(dist / 0.3), 0, -1):
			var p := position + dir * passo * 0.3
			if _chao(p) and _caminho_livre(position, p):
				if p.distance_to(de) > melhor.distance_to(de): melhor = p
				break
	_alvo = melhor; _vel = vel; _modo = "correndo"
	if melhor.distance_to(position) < 0.3:   # encurralado: some ali mesmo
		_alvo = position + fora * 0.01

func _chao(p: Vector3) -> bool:
	return ex.grade.chao(Vector2i(floori(p.x / CEL), floori(p.z / CEL)))

func _caminho_livre(a: Vector3, b: Vector3) -> bool:
	var n := int(a.distance_to(b) / 0.3) + 1
	for i in n + 1:
		if not _chao(a.lerp(b, float(i) / n)): return false
	return true

func _heroi_mais_perto() -> Node3D:
	var melhor: Node3D = null; var dm := INF
	for h in ex.vivos():
		var d: float = (h as Node3D).global_position.distance_to(global_position)
		if d < dm: dm = d; melhor = h
	return melhor
