extends RefCounted
## Dados de mesa: "1d8", "2d4+1", "1d6-1", "3". Sorteador próprio das regras, separado do global
## (que os efeitos visuais e os sons também usam): com --semente=N (Relogio) os resultados se repetem
## de uma rodada para outra, não importa quantos sorteios visuais aconteceram no meio.

## Só para testes: resultados forçados, consumidos em ordem pelo próximo d().
static var forcados: Array[int] = []
static var rng := _novo_rng()

static func _novo_rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new(); r.randomize(); return r

static func semente(n: int) -> void:
	rng.seed = n; rng.state = 0

static func d(lados: int) -> int:
	if not forcados.is_empty(): return forcados.pop_front()
	return rng.randi_range(1, lados)

## Sorteios das regras que não são dados de mesa: chance de 0 a 1 e um índice de 0 a n-1.
static func chance() -> float:
	return rng.randf()

static func indice(n: int) -> int:
	return rng.randi_range(0, maxi(n - 1, 0))

static func rolar(expr: String) -> int:
	return int(detalhar(expr).total)

## Devolve {total, dados: [...], mod, texto} — o texto serve para o registro ("1d8+2: 5+2 = 7").
static func detalhar(expr: String) -> Dictionary:
	var e := expr.replace(" ", "").to_lower()
	var mod := 0
	var i := maxi(e.rfind("+"), e.rfind("-"))
	if i > 0:
		var n := int(e.substr(i + 1))
		mod = -n if e[i] == "-" else n
		e = e.substr(0, i)
	var dados: Array[int] = []
	var total := mod
	if e.contains("d"):
		var p := e.split("d")
		var qtd := 1 if p[0] == "" else int(p[0])
		for k in qtd:
			var r := d(int(p[1])); dados.append(r); total += r
	else:
		total += int(e)
	var txt := "+".join(dados.map(func(x): return str(x)))
	if mod != 0: txt += ("%+d" % mod)
	return {"total": total, "dados": dados, "mod": mod, "texto": txt}
