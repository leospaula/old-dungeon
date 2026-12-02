extends RefCounted
## Cenas da aventura: sequências de passos escritas no aventura.json ("cenas"), disparadas pelos eventos
## ("eventos": quando → faz [{cena: id}]). Enquanto a cena roda, o jogador não anda nem abre portas; um
## clique (ou espaço) só pula a fala da vez. Cada passo é um dicionário com "faz" e os parâmetros:
##
##   surgir   {quem, pdm, area, pos}        PdM entra em cena (modelo da criatura "base" do PdM)
##   andar    {quem, area, pos | ate, correr, junto}   anda até a casa (a livre mais perto, se ocupada) ou
##            até o lado de alguém (ate: PdM, "agente", "estado:chave"…);
##                                          junto = não espera chegar
##   andar_grupo {quem: [ids], destinos: [{area,pos}...], correr}   anda em fila como o grupo do jogador:
##                                          o primeiro abre caminho, os outros seguem a casa de quem vai
##                                          à frente; ao chegar, cada um vai para o seu destino (na ordem)
##   guarda   {quem: id | [ids], para, mirar, ate}   saca a arma e fica em guarda (pose de combate do estilo
##                                          da arma); mirar = animação de mira segurada em `ate` s (besta-mirar)
##   esperar  {quem}                        espera quem está andando parar
##   olhar    {quem, para}                  para: "grupo", id de PdM ou {area, pos}
##   fala     {quem, texto}                 balão em cima da cabeça (e no registro)
##   mensagem {texto}                       só no registro
##   pausa    {s}
##   anim     {quem, anim, ate, ritmo}       animação da biblioteca (ate = segura nesse tempo)
##   abrir_porta / fechar_porta {porta, quem, fresta}   fresta = só entreabre (graus), sem liberar a passagem
##   trancar_porta {porta}
##   grupo    {acao: "deitar" | "levantar" | "recuar", porta}
##   pj       {quem: "agente" | "mais_forte", ir: "porta" | {area,pos}, porta, anim, correr}
##   ataque   {quem, alvo: "mais_perto", arma, dano}   ataque de verdade (d20 contra a CA); não derruba (PV mín. 1)
##   escolha  {quem, titulo, texto, opcoes: [{id, texto, dica, faz, fim}], limite, ao_limite}
##            repete até uma opção com fim; depois de `limite` escolhas sem fim, roda ao_limite e só
##            sobram as opções com fim
##   jogo_dados {quem, dado_pdm, dados_grupo, aposta, revela: [...], titulo, texto, falas: {ganha, perde,
##            empate, parar, fim}}   jogo de dados contra um PdM (Seção 3 da aventura 1): a cada rodada o PdM
##            rola o dado dele e cada personagem o seu (um dado diferente para cada um, na ordem de marcha);
##            se alguém do grupo tirar mais, o PdM conta a próxima informação de `revela` (vai para o diário);
##            se ele tirar mais, cada um fica devendo `aposta` po (aventura.estado.dividas). Pode-se parar
##            (roda `ao_parar`); contadas todas, roda `ao_fim`. Com `escolher_dados`, o grupo escolhe quem
##            pega cada dado (uma vez).
##   pose     {quem, pose: "amarrado" | "solto" | "sentado" | "em_pe" | "deitado" | "levantar"}   mãos amarradas na frente (IK) ou
##            soltas; sentado no chão (o "levantar" parado no meio) ou de pé de novo
##   interacao {quem, cena}                 ícone de conversa em cima do PdM; um clique nele roda a cena
##   fim_interacao {quem}                   tira o ícone
##   sumir    {quem}
##   cena     {id}                          roda outra cena
##   evento   {id}                          dispara um evento da aventura (uma vez só); ele roda depois que
##            a cena atual terminar (é assim que uma seção passa para a próxima)
##   atributos {texto}                      registra os seis atributos de cada um do grupo (Seção 4 da
##            aventura 1: o jogo não rola 3d6, valem as fichas prontas)
##   prop     {tipo, area, pos, de}         põe um prop (data/catalogos/props.json) na casa; com "de" (quem),
##            ele joga: anima o arremesso e o prop voa em arco da mão até a casa
##   cada_um  {cena}                        roda a cena uma vez para cada um do grupo, na ordem de marcha;
##            "agente" e {agente} = quem está na vez
##   interromper {}                         encerra o cada_um (ninguém mais tem vez)
##   combate  {monstros: [ids], aliados: [ids], surpresa: n, vitoria: [...], derrota: [...]}   luta de verdade:
##            os PdMs da lista viram monstros, os aliados (e os companheiros) lutam do lado do grupo (o jogo
##            controla); os monstros rolam surpresa (1d6 ≤ n); a cena espera a luta acabar e roda vitoria ou
##            derrota. Opcionais: surpresa_grupo (o grupo rola também, 1d6 ≤ n, se não ouviu os monstros
##            antes), foge_primeiro {quem, para: {area, pos}, chave} (foge se agir antes do grupo; estado
##            chave = 1), sem_grito (o grito de alerta já tocou na cena)
##   companheiro {quem, seguir}             o PdM passa a andar com o grupo (fim da fila) e luta do lado dele
##            em toda luta; seguir: false = fica onde está
##   surpresa {n}                           rola antes da luta a surpresa dos monstros (1d6 ≤ n); o combate
##            seguinte sem "surpresa" usa esse resultado (estado.surpresa_monstros = 1/0 até a luta)
##   algemar  {quem}                        põe algemas (mãos presas na frente); no combate, a primeira vez
##            de quem está algemado é gasta se soltando
##   escolher_pj {quem, titulo, texto, chave}   o grupo escolhe um dos seus (botão com cada nome); vira
##            "agente" dos passos seguintes e o nome fica em aventura.estado[chave] ({estado:chave})
##   estado   {chave, valor | soma}         contador da aventura (aventura.estado); nos textos, {estado:chave}
##   se       {estado: chave, min|max|igual: n}, {atributo: "con", min: n, quem} (só compara) ou
##            {teste: {atributo, contra | dificuldade}} (rola), entao, senao
##   beber    {quem}                        PdM (ou alguém do grupo) bebe uma poção de cura (1d6+1 PV)
##   devolver_equipamento {}               cada um do grupo pega de volta o que lhe tiraram no início
##            (aventura.json inicio.equipamento_em): armas, armadura, mochila e moedas
##   recapturar {area, pos}                 o grupo caiu: acorda ali (a cela) com PV cheios, junto com os
##            companheiros; a luta perdida não é o fim do jogo (seguem fechar_porta/trancar_porta)
##   fim_parte {parte}                      fim de uma parte da aventura: resumo no registro (monstros
##            enfrentados, poções, algemas, quem fugiu) e estado.<parte> = "concluida"
##   item     {quem, item, qtd, de_estado}   dá o item (data/catalogos/itens.json) a alguém do grupo; com
##            de_estado, tira do contador e não dá mais do que ele tem
##   Opção de escolha com "teste": {atributo, contra: id do PdM | dificuldade: n}: teste da casa (Regras.
##            alvo_teste): 1d20 ≤ atributo + 10 − oposto. "contra" usa o atributo do PdM (aventura.json pdms
##            → atributos), teste resistido; "dificuldade" é o limite de uma tabela do livro ("FOR 14+" = 14).
##            O botão mostra os dois valores e a chance; escolhida, rola o d20 em cima de quem age e roda
##            "sucesso" ou "falha" (e depois "faz")
## "quem" é o id de um PdM da cena, "agente" (quem age no grupo), "mais_forte" (maior FOR) ou
## "maior:<atributo>" / "menor:<atributo>" (for, int, sab, des, con, car): quem do grupo tem o maior ou o
## menor valor. Nos textos, {agente}, {mais_forte}, {maior:int}, {menor:for}… viram o nome; {pdm:id} o
## nome do PdM. "olhar" aceita esses mesmos "quem" em "para".

const Sons = preload("res://scripts/visual/sons.gd")
const Dados = preload("res://scripts/regras/dados.gd")
const Ator = preload("res://scripts/exploracao/ator.gd")
const Efeitos = preload("res://scripts/visual/efeitos.gd")
const MaosAmarradas = preload("res://scripts/visual/maos_amarradas.gd")
const ICONE_FALAR := "res://arte/final/interface/icones/falar.png"
const VEL_CENA := 0.72        # ritmo de quem anda numa cena (mais calmo que o do jogador)
const VEL_CENA_CORRER := 1.3
const Sistema = preload("res://scripts/regras/sistema.gd")
const Regras = preload("res://scripts/regras/regras.gd")

var ex: Node
var ativa := false
var _feitos := {}          # id do evento -> true
var _alvo_pj: Node3D = null   # personagem que a última opção escolhida pôs em ação
var _vez: Node3D = null       # no cada_um: de quem é a vez
var _parar_vez := false
var escolhas_auto: Array = []   # testes: respostas prontas para as escolhas, na ordem
var escolhas_teste := false      # veio --escolhas=: se as respostas acabarem, o teste falha em vez de esperar um clique

## Teste sem resposta pronta para uma escolha: falha na hora (sem ninguém para clicar, travaria).
func _sem_resposta(titulo: String) -> void:
	if not escolhas_teste: return
	print("TESTE FALHOU: as respostas de --escolhas acabaram na escolha \"%s\"" % titulo)
	ex.get_tree().quit(2)

func _init(explorar: Node) -> void:
	ex = explorar
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sentado-t="): SENTADO_T = float(a.trim_prefix("--sentado-t="))

func eventos() -> Array:
	return ex.aventura.d.get("eventos", []) if ex.aventura else []

## Gatilho {"porta_aberta": "P13"}: alguém do grupo abriu a porta (abrir, forçar, chave…).
func porta_aberta(id: String) -> void:
	for ev in eventos():
		if str(ev.get("quando", {}).get("porta_aberta", "")) == id and _quando_estado(ev): disparar(ev)

## Gatilho {"entrar_area": "4"}: alguém do grupo pisou na área. Com "estado": {chave: valor} no quando, só
## dispara se o estado da aventura bater (com "uma_vez": false, pode disparar de novo: a revanche).
func area_entrada(area: String) -> void:
	if ativa: return
	for ev in eventos():
		if str(ev.get("quando", {}).get("entrar_area", "")) != area or not _quando_estado(ev): continue
		if bool(ev.get("uma_vez", true)) and _feitos.has(str(ev.get("id", ""))): continue
		for h in ex.vivos() + ex.companheiros_vivos(): h.parar()   # quem entra para ali: a cena começa
		disparar(ev)

func _quando_estado(ev: Dictionary) -> bool:
	var q: Dictionary = ev.get("quando", {}).get("estado", {})
	for k in q:
		if str(ex.aventura.estado.get(k, "")) != str(q[k]): return false
	return true

## Dispara os eventos do gatilho "inicio" (segundos depois de a aventura começar).
func comecar() -> void:
	for ev in eventos():
		var q: Dictionary = ev.get("quando", {})
		if q.has("inicio"):
			ex.get_tree().create_timer(float(q.inicio)).timeout.connect(func(): disparar(ev))

## Começa numa seção (aventura.json "secoes"): roda o "preparar" (o mundo como estaria ali: PdMs, poses,
## portas, estado), marca como feitos os eventos de antes (para não dispararem) e dispara o "evento" da seção.
func comecar_secao(id: String) -> void:
	var lista: Array = ex.aventura.d.get("secoes", [])
	var sec: Dictionary = {}
	for x in lista:
		if str(x.id) == id: sec = x
	if sec.is_empty():
		ex._registrar("[color=#ff7a5a]Seção %s não existe. Seções: %s[/color]" % [id, ", ".join(lista.map(func(x): return str(x.id)))]); return
	for e in sec.get("eventos_feitos", []): _feitos[str(e)] = true
	ex._registrar("[color=#b9a3e3]Teste: começando na seção %s — %s.[/color]" % [id, str(sec.get("nome", ""))])
	print("SECAO ", id, " · ", sec.get("nome", ""))
	await ex.get_tree().create_timer(0.3).timeout
	ativa = true
	await rodar(sec.get("preparar", []))
	ex.aventura.estado.merge(sec.get("estado", {}), true)
	for a in OS.get_cmdline_user_args():   # testes: --estado=goblin_fugiu:1,outra:x muda o estado da seção
		if a.begins_with("--estado="):
			for kv in a.trim_prefix("--estado=").split(","):
				var v := kv.get_slice(":", 1)
				ex.aventura.estado[kv.get_slice(":", 0)] = int(v) if v.is_valid_int() else v
	ativa = false
	await ex.get_tree().create_timer(float(sec.get("atraso", 1.0))).timeout
	var ev_id := str(sec.get("evento", ""))
	for ev in eventos():
		if str(ev.get("id", "")) == ev_id: disparar(ev); return
	if sec.has("cena"): rodar_cena(str(sec.cena))

var _em_curso := {}   # eventos rodando agora (um evento que pode repetir não começa de novo no meio)

func disparar(ev: Dictionary) -> void:
	var id := str(ev.get("id", ""))
	if bool(ev.get("uma_vez", true)) and _feitos.has(id): return
	if _em_curso.has(id): return
	_feitos[id] = true; _em_curso[id] = true
	for f in ev.get("faz", []):
		if (f as Dictionary).has("cena"): await rodar_cena(str(f.cena))
		elif (f as Dictionary).has("mensagem"): ex._registrar(str(f.mensagem))
	_em_curso.erase(id)
	# Eventos encadeados: gatilho {"evento": id} roda depois deste (com "atraso" em segundos, se houver).
	for outro in eventos():
		if str(outro.get("quando", {}).get("evento", "")) == id:
			var atraso := float(outro.get("atraso", 0.0))
			if atraso > 0.0: await ex.get_tree().create_timer(atraso).timeout
			disparar(outro)

func rodar_cena(id: String) -> void:
	var passos: Array = ex.aventura.d.get("cenas", {}).get(id, [])
	if passos.is_empty(): push_warning("cena %s não existe" % id); return
	while ativa: await ex.get_tree().process_frame   # uma cena de cada vez
	while ex.combate.ativo or ex.portas.ocupado or ex.heroi.andando(): await ex.get_tree().process_frame
	ativa = true
	ex.marca_caminho.limpar(); ex.porta_alvo = {}
	for h in ex.vivos(): h.parar()
	var cam := [ex.camera.distancia, ex.camera.inclinacao, ex.camera.guinada]
	var t0 := Relogio.segundos()
	await rodar(passos)
	if Relogio.tempos: print("TEMPO cena %s: %.1f s de jogo" % [id, Relogio.segundos() - t0])
	# A câmera volta ao ângulo do jogador (o alvo fica onde a cena terminou).
	for i in 3:
		ex.create_tween().tween_property(ex.camera, ["distancia", "inclinacao", "guinada"][i], cam[i], 1.0).set_trans(Tween.TRANS_SINE)
	ativa = false
	ex.hud_ui.refazer()

func rodar(passos: Array) -> void:
	for p in passos: await passo(p)

func passo(p: Dictionary) -> void:
	match str(p.get("faz", "")):
		"surgir":
			var c: Vector2i = ex.aventura.cel(str(p.area), str(p.pos))
			ex._criar_pdm(str(p.quem), str(p.get("pdm", p.quem)), _livre_perto(c, null))
		"andar":
			var q := quem(p); if q == null: return
			var destino: Vector2i
			if p.has("ate"):   # até ao lado de alguém (PdM, agente, estado:chave…)
				var o := quem({"quem": str(p.ate)})
				destino = _livre_perto(o.celula, q) if o else q.celula
			else: destino = ex.aventura.cel(str(p.area), str(p.pos))
			await _andar(q, destino, bool(p.get("correr", false)), bool(p.get("junto", false)))
			if p.has("ate"):
				var o2 := quem({"quem": str(p.ate)})
				if o2: q.olhar_para(o2.global_position)
		"andar_grupo":
			await _andar_grupo(p)
		"guarda":
			for id in (p.quem if p.quem is Array else [p.quem]):
				var g: Node3D = ex.pdms.get(str(id), null)
				if g == null: continue
				if p.has("para"): g.olhar_para(_ponto(p.para, g))
				g.empunhar(true)
				if p.has("mirar"): _anim(g, str(p.mirar), float(p.get("ate", 0.9)), 1.0)   # segura a pose de mira
				await ex.get_tree().create_timer(0.12).timeout
		"esperar":
			var q := quem(p)
			if q and q.andando(): await q.parou
		"olhar":
			var q := quem(p); if q == null: return
			q.olhar_para(_ponto(p.get("para", "grupo"), q))
		"fala":
			var q := quem(p)
			var nome: String = q.nome if q else ""
			var fala_txt := _trocar(str(p.texto))
			ex._registrar("[b]%s:[/b] “%s”" % [nome, fala_txt])
			if q and not p.get("muda", false): Sons.criatura(q, str(p.get("voz", "voz")))   # grunhido ou murmúrio curto
			if q: await ex.hud_ui.fala(q, ex.camera, nome, str(q.get_meta("retrato", "")), fala_txt, q.altura_texto() + 0.5)
		"som":   # {som, quem?}: efeito de data/sons.json no lugar de quem (ou sem posição)
			var q := quem(p)
			Sons.tocar(str(p.som), q, float(p.get("volume", 0.0)))
			if p.has("espera"): await ex.get_tree().create_timer(float(p.espera)).timeout
		"mensagem":
			ex._registrar("[i]%s[/i]" % _trocar(str(p.texto)))
		"camera":
			if ex._args().has("--camera-fixa"): return   # capturas: a câmera fica onde a linha de comando pôs
			# Leva a câmera até o ponto da cena (só desliza; o jogador continua podendo girar e afastar).
			var alvo: Vector3 = ex.grade.centro(ex.aventura.cel(str(p.area), str(p.pos))) + Vector3(float(p.get("dx", 0.0)), 0, float(p.get("dz", 0.0)))
			var tw: Tween = ex.create_tween(); tw.tween_property(ex.camera, "alvo", alvo, 1.0).set_trans(Tween.TRANS_SINE)
			for k in ["distancia", "inclinacao", "guinada"]:
				if p.has(k): ex.create_tween().tween_property(ex.camera, k, float(p[k]), 1.2).set_trans(Tween.TRANS_SINE)
		"pausa":
			await ex.get_tree().create_timer(float(p.get("s", 1.0))).timeout
		"anim":
			var q := quem(p); if q == null: return
			_som_da_anim(q, str(p.anim), float(p.get("ritmo", 1.0)), p)
			await _anim(q, str(p.anim), float(p.get("ate", 0.0)), float(p.get("ritmo", 1.0)))
		"abrir_porta":
			var pt: Dictionary = ex.portas.por_id[str(p.porta)]
			var q := quem(p)
			if p.has("fresta"): await ex._entreabrir_porta(pt, float(p.fresta), q)
			else: ex._abrir_porta(pt, q.celula if q else pt_lado(pt, 0), "")
			await ex.get_tree().create_timer(0.5).timeout
		"fechar_porta":
			ex._fechar_porta(ex.portas.por_id[str(p.porta)])
			await ex.get_tree().create_timer(0.45).timeout
		"trancar_porta":
			ex._trancar_porta(ex.portas.por_id[str(p.porta)])
		"grupo":
			await _grupo(p)
		"pj":
			await _pj(p)
		"ataque":
			await _ataque(p)
		"escolha":
			await _escolha(p)
		"jogo_dados":
			await _jogo_dados(p)
		"pose":
			var q := quem(p); if q == null: return
			await pose(q, str(p.pose))
		"interacao":
			var q := quem(p); if q == null: return
			interacao(q, str(p.cena))
		"fim_interacao":
			var q := quem(p); if q == null: return
			interacao(q, "")
		"sumir":
			var q := quem(p); if q == null: return
			ex._remover_pdm(str(p.quem))
		"cena":
			await rodar(ex.aventura.d.get("cenas", {}).get(str(p.id), []))
		"evento":   # sem await: o evento espera esta cena acabar (uma cena de cada vez)
			for ev in eventos():
				if str(ev.get("id", "")) == str(p.id): disparar(ev)
		"prop":
			await _prop(p)
		"cada_um":
			_parar_vez = false
			for h in ex.vivos().duplicate():
				if _parar_vez: break
				_vez = h; _alvo_pj = null
				await rodar(ex.aventura.d.get("cenas", {}).get(str(p.cena), []))
			_vez = null; _parar_vez = false
		"interromper":
			_parar_vez = true
		"surpresa":   # rola a surpresa dos monstros antes da luta (o resultado muda a cena): estado.surpresa_monstros
			var r := Dados.d(6); var n := int(p.get("n", 2)); var ok := r <= n
			ex.aventura.estado["surpresa_monstros"] = 1 if ok else 0
			ex._registrar("Surpresa: os monstros rolam d6 = %d (surpreendidos com 1–%d) → %s" % [r, n,
				"[color=#9ad0ff]surpreendidos: rodada livre do grupo[/color]" if ok else "atentos"])
		"combate":
			ativa = false   # o jogador joga a luta
			var sur := int(p.get("surpresa", 0))
			if not p.has("surpresa") and ex.aventura.estado.has("surpresa_monstros"):   # já rolada no passo "surpresa"
				sur = -1 if int(ex.aventura.estado.surpresa_monstros) == 1 else 0
				ex.aventura.estado.erase("surpresa_monstros")
			var r: String = await ex.combate_de_cena(p.get("monstros", []), p.get("aliados", []), sur, p)
			ativa = true
			await rodar(p.get("vitoria" if r == "vitoria" else "derrota", []))
		"companheiro":
			ex.definir_companheiro(str(p.quem), bool(p.get("seguir", true)))
		"beber":   # com PV cheio, guarda a poção
			var q := quem(p); if q == null: return
			if q.pv >= q.pv_max: ex._registrar("%s guarda a poção dele no bolso." % q.nome); return
			await ex.beber_pocao(q)
		"devolver_equipamento":
			for h in ex.vivos():
				var pegou: Array = ex.devolver_equipamento(h)
				if not pegou.is_empty():
					Sons.tocar("equipar", h)
					ex._registrar("%s pega de volta: %s." % [h.nome, ", ".join(pegou)])
					await ex.get_tree().create_timer(0.6).timeout
			ex.hud_ui.refazer()
		"recapturar":
			await ex.recapturar(str(p.area), str(p.pos))
		"fim_parte":
			await ex.fim_parte(str(p.parte))
		"algemar":
			var q := quem(p); if q == null: return
			Sons.tocar("correntes", q)
			await pose(q, "amarrado")
			q.set_meta("algemado", true)
		"escolher_pj":
			var q := quem(p)
			var ops: Array = ex.vivos().map(func(h): return {"id": h.nome, "texto": h.nome, "dica": ""})
			var id: String
			if not escolhas_auto.is_empty() and str(escolhas_auto[0]).begins_with("pj:"):
				id = str(escolhas_auto.pop_front()).trim_prefix("pj:")
				ex._registrar("[color=#b9a3e3](teste) escolha: %s[/color]" % id)
			else:
				_sem_resposta(str(p.get("titulo", "escolher alguém")))
				ex.hud_ui.dialogo(_trocar(str(p.get("titulo", ""))), _trocar(str(p.get("texto", ""))), ops,
					func(x): _escolheu.emit(x), str(q.get_meta("retrato", "")) if q else "")
				id = await _escolheu
			for h in ex.vivos():
				if h.nome == id: _alvo_pj = h
			if p.has("chave"): ex.aventura.estado[str(p.chave)] = id
		"estado":
			var est: Dictionary = ex.aventura.estado
			if p.has("valor"): est[str(p.chave)] = int(p.valor) if (p.valor is float or p.valor is int) else p.valor   # JSON traz número como float
			else: est[str(p.chave)] = int(est.get(str(p.chave), 0)) + int(p.get("soma", 0))
		"se":
			var ok: bool = (await _teste(p.teste)) if p.has("teste") else _condicao(p)
			await rodar(p.get("entao", []) if ok else p.get("senao", []))
		"item":
			var h := quem(p); if h == null or h.ficha == null: return
			var n := int(p.get("qtd", 1))
			if p.has("de_estado"):
				var est: Dictionary = ex.aventura.estado; var k := str(p.de_estado)
				n = mini(n, int(est.get(k, 0))); est[k] = int(est.get(k, 0)) - n
			if n <= 0: return
			h.ficha.receber(str(p.item), n)
			var nome_it := str(h.ficha.info({"id": str(p.item), "qtd": 1}).get("nome", p.item))
			ex._registrar("[i]%s fica com %d × %s.[/i]" % [h.nome, n, nome_it])
		"atributos":
			if p.has("texto"): ex._registrar("[i]%s[/i]" % _trocar(str(p.texto)))
			for h in ex.vivos():
				var a: Dictionary = h.ficha.p.atributos
				ex._registrar("%s — %s" % [h.nome, " · ".join(ATRIBUTOS.map(func(k): return "%s %d" % [k.to_upper(), int(a.get(k, 0))]))])
		_:
			push_warning("passo de cena desconhecido: %s" % p)

func pt_lado(pt: Dictionary, i: int) -> Vector2i:
	return ex.grade.lados_da_porta(pt)[0][i]

## Ator de um passo: PdM pelo id, ou alguém do grupo.
func quem(p: Dictionary) -> Node3D:
	var id := str(p.get("quem", ""))
	match id:
		"agente": return _alvo_pj if is_instance_valid(_alvo_pj) else (_vez if is_instance_valid(_vez) else ex.agente())
		"mais_forte": return _mais_forte()
		"pj": return _alvo_pj if is_instance_valid(_alvo_pj) else (_vez if is_instance_valid(_vez) else ex.agente())
	if id.begins_with("maior:") or id.begins_with("menor:"): return _extremo(id.get_slice(":", 1), id.begins_with("maior:"))
	if id.begins_with("estado:"):   # o personagem cujo nome está guardado no estado (ex.: estado:plano_isca)
		var nome := str(ex.aventura.estado.get(id.trim_prefix("estado:"), ""))
		for h in ex.vivos():
			if h.nome == nome: return h
		return null
	return ex.pdms.get(id, null)

const ATRIBUTOS := ["for", "int", "sab", "des", "con", "car"]

## Quem do grupo tem o maior (ou o menor) valor no atributo; empate fica com quem vem antes na marcha.
func _extremo(atr: String, maior: bool) -> Node3D:
	var m: Node3D = null
	for h in ex.vivos():
		var v := int(h.ficha.p.atributos.get(atr, 0))
		if m == null: m = h; continue
		var mv := int(m.ficha.p.atributos.get(atr, 0))
		if (maior and v > mv) or (not maior and v < mv): m = h
	return m

# ---------- poses e interação ----------

func _esqueleto(q: Node3D) -> Skeleton3D:
	if q.modelo == null: return null
	var l: Array = q.modelo.find_children("*", "Skeleton3D", true, false)
	return l[0] if not l.is_empty() else null

## Pose do ator: "amarrado"/"solto" (mãos), "sentado"/"em_pe" (corpo).
func pose(q: Node3D, nome: String) -> void:
	var sk := _esqueleto(q)
	match nome:
		"amarrado":
			if sk and sk.get_node_or_null("MaosAmarradas") == null:
				var m := MaosAmarradas.new(); m.name = "MaosAmarradas"; sk.add_child(m)
			q.set_meta("amarrado", true)
		"solto":
			var m: Node = sk.get_node_or_null("MaosAmarradas") if sk else null
			q.set_meta("amarrado", false)
			if m: Sons.tocar("corda", q); await m.soltar()
		"sentado":   # sentado no chão (pose do Mixamo "Male Sitting Pose"); sem ela, o "levantar" parado no meio
			if q.player != null and q.player.has_animation(SENTADO):
				q.tocar_anim(SENTADO, 0.6)
				await ex.get_tree().create_timer(0.6).timeout
				q.set_meta("sentado", true)
				return
			if q.player == null or not q.player.has_animation(LEVANTAR): return
			var dur: float = q.player.get_animation(LEVANTAR).length
			q.player.play_backwards(LEVANTAR, 0.3); q.player.speed_scale = 1.0
			await ex.get_tree().create_timer(dur * (1.0 - SENTADO_T)).timeout
			q.player.seek(dur * SENTADO_T, true); q.player.pause()
			q.set_meta("sentado", true)
		"deitado":   # uma pessoa só (o "deitar" do grupo é passo grupo)
			if not bool(q.get_meta("deitado", false)):
				q.set_meta("deitado", true); _deitar(q)
				await ex.get_tree().create_timer(1.4).timeout
		"levantar":
			if bool(q.get_meta("deitado", false)):
				q.set_meta("deitado", false); _levantar(q)
				await ex.get_tree().create_timer(1.6).timeout
		"em_pe":
			if not bool(q.get_meta("sentado", false)) or q.player == null: return
			q.set_meta("sentado", false)
			if q.player.current_animation == SENTADO:
				q.tocar("parado", 0.7)
				await ex.get_tree().create_timer(0.7).timeout
				return
			var dur2: float = q.player.get_animation(LEVANTAR).length
			q.player.play(LEVANTAR, 0.1); q.player.seek(dur2 * SENTADO_T, true); q.player.speed_scale = 1.3
			await ex.get_tree().create_timer(dur2 * (1.0 - SENTADO_T) / 1.3).timeout
			if q.vivo(): q.tocar("parado", 0.4)

const SENTADO := "sentado"
var SENTADO_T := 0.3   # fração do "levantar" em que a pessoa está sentada no chão (--sentado-t= nos testes)

## Ícone de conversa sobre o PdM e a cena que um clique nele roda ("" tira).
func interacao(q: Node3D, cena_id: String) -> void:
	var ic: Node = q.get_node_or_null("IconeFalar")
	if cena_id == "":
		q.remove_meta("interacao")
		if ic: ic.queue_free()
		return
	q.set_meta("interacao", cena_id)
	if ic == null and ResourceLoader.exists(ICONE_FALAR):
		var sp := Sprite3D.new(); sp.name = "IconeFalar"; sp.texture = load(ICONE_FALAR)
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED; sp.no_depth_test = true; sp.render_priority = 8
		sp.pixel_size = 0.0045; sp.shaded = false
		sp.position = Vector3(0, q.altura_texto() + 0.75, 0)
		q.add_child(sp)
		var t := sp.create_tween().set_loops()   # balança devagar para chamar atenção
		t.tween_property(sp, "position:y", sp.position.y + 0.08, 0.8).set_trans(Tween.TRANS_SINE)
		t.tween_property(sp, "position:y", sp.position.y, 0.8).set_trans(Tween.TRANS_SINE)

## Clique num PdM com conversa: roda a cena dele.
func clicar_pdm(q: Node3D) -> void:
	if ativa or not q.has_meta("interacao"): return
	rodar_cena(str(q.get_meta("interacao")))

func _mais_forte() -> Node3D:
	var m: Node3D = null
	for h in ex.vivos():
		if m == null or int(h.ficha.p.atributos.for) > int(m.ficha.p.atributos.for): m = h
	return m

func _ponto(para, q: Node3D) -> Vector3:
	if para is Dictionary: return ex.grade.centro(ex.aventura.cel(str(para.area), str(para.pos)))
	if str(para) == "grupo":
		var s := Vector3.ZERO; var n := 0
		for h in ex.vivos(): s += h.global_position; n += 1
		return s / maxf(n, 1)
	var o: Node3D = quem({"quem": str(para)})   # PdM, agente, maior:for…
	return o.global_position if o else q.global_position + q.frente_vetor()

## Casa livre mais perto de `c` (a própria, se livre), do mesmo lado das paredes.
func _livre_perto(c: Vector2i, q: Node3D) -> Vector2i:
	var ocup: Dictionary = ex._ocupadas_por([q] if q else [])
	for b in ex.grade.bloqueadas: ocup[b] = true   # props que bloqueiam (mesa, pilha…): ninguém fica em cima
	if not ocup.has(c): return c
	var alc: Dictionary = ex.grade.alcance(c, 6.0, {}, false)
	var melhor := c; var dist := INF
	for x in alc:
		if ocup.has(x) or ex.grade.area_de(x) != ex.grade.area_de(c): continue
		if float(alc[x][0]) < dist: dist = float(alc[x][0]); melhor = x
	return melhor

func _andar(q: Node3D, c: Vector2i, correr: bool, junto: bool) -> void:
	var destino := _livre_perto(c, q)
	if destino == q.celula: return
	var cam: Array[Vector2i] = ex.grade.caminho(q.proxima_celula(), destino, ex._ocupadas_por([q]), true)
	if cam.is_empty(): cam = ex.grade.caminho(q.proxima_celula(), destino, {}, true)
	if cam.is_empty(): return
	q.papel_andar = "correr" if correr else "andar"
	q.velocidade = Ator.VEL_BASE * (VEL_CENA_CORRER if correr else VEL_CENA)
	q.seguir(cam)
	if not junto: await q.parou
	if not junto: q.papel_andar = "andar"; q.velocidade = Ator.VEL_BASE

## Grupo de PdMs andando junto: a mesma fila do grupo do jogador (explorar._puxar_fila). Quem lidera
## vai até o primeiro destino; a cada passo dele, cada um anda até a casa que o da frente acabou de deixar
## (no máximo 3 casas, sem atravessar ninguém). Quando quem lidera chega, os outros vão para os seus
## destinos, um de cada vez, com um pequeno intervalo, e ninguém fica em cima de ninguém.
func _andar_grupo(p: Dictionary) -> void:
	var membros: Array = []
	for id in p.get("quem", []):
		var m: Node3D = ex.pdms.get(str(id), null)
		if m and m.vivo(): membros.append(m)
	if membros.is_empty(): return
	var destinos: Array = p.get("destinos", []).duplicate()
	var correr := bool(p.get("correr", false))
	# Ordem da fila: lidera quem está mais perto dos destinos; o destino mais fundo (mais longe de onde
	# o grupo está) fica para quem lidera, e os mais rasos para quem vem atrás. Assim ninguém precisa
	# passar por cima de ninguém, nem para sair nem para chegar.
	if not destinos.is_empty():
		var cels: Array = destinos.map(func(x): return ex.aventura.cel(str(x.area), str(x.pos)))
		var cd := Vector2.ZERO
		for c in cels: cd += Vector2(c)
		cd /= cels.size()
		var cm := Vector2.ZERO
		for m in membros: cm += Vector2(m.celula)
		cm /= membros.size()
		var dist_cam := func(a: Vector2i, b: Vector2i) -> float:
			var cam: Array[Vector2i] = ex.grade.caminho(a, b, {}, true)
			return float(cam.size()) if not cam.is_empty() else Vector2(a - b).length()
		var alvo_c := Vector2i(roundi(cd.x), roundi(cd.y))
		if not ex.grade.chao(alvo_c): alvo_c = cels[0]
		membros.sort_custom(func(a, b): return dist_cam.call(a.celula, alvo_c) < dist_cam.call(b.celula, alvo_c))
		var orig := Vector2i(roundi(cm.x), roundi(cm.y))
		if not ex.grade.chao(orig): orig = membros[0].celula
		destinos.sort_custom(func(a, b):
			return dist_cam.call(orig, ex.aventura.cel(str(a.area), str(a.pos))) > dist_cam.call(orig, ex.aventura.cel(str(b.area), str(b.pos))))
	for m in membros:
		m.papel_andar = "correr" if correr else "andar"; m.velocidade = Ator.VEL_BASE * (VEL_CENA_CORRER if correr else VEL_CENA)
	_menor_dist = INF
	var lider: Node3D = membros[0]
	var puxar := func(de: Vector2i, _para: Vector2i):
		var alvo := de
		for f in membros.slice(1):
			var atual: Vector2i = f.proxima_celula()
			if atual != alvo:
				var cam: Array[Vector2i] = ex.grade.caminho(atual, alvo, ex._ocupadas_por([f]), true)
				f.seguir(cam.slice(0, mini(3, cam.size())))
			alvo = atual
	lider.passo_iniciado.connect(puxar)
	var d0: Dictionary = destinos[0] if not destinos.is_empty() else {}
	if not d0.is_empty(): await _andar(lider, ex.aventura.cel(str(d0.area), str(d0.pos)), correr, false)
	lider.passo_iniciado.disconnect(puxar)
	for i in range(1, membros.size()):
		if i < destinos.size():
			var d: Dictionary = destinos[i]
			_andar(membros[i], ex.aventura.cel(str(d.area), str(d.pos)), correr, true)
			await ex.get_tree().create_timer(0.25).timeout
	for m in membros:
		if m.andando(): await m.parou
		m.papel_andar = "andar"; m.velocidade = Ator.VEL_BASE
	if ex._args().has("--medir-grupo"): print("GRUPO %s: menor distância entre dois = %.2f m" % [p.quem, _menor_dist])

## Testes (--medir-grupo): menor distância entre quaisquer dois PdMs em cena, medida a cada quadro.
var _menor_dist := INF
func medir_grupo() -> void:
	while true:
		await ex.get_tree().process_frame
		var l: Array = ex.pdms.values().filter(func(x): return is_instance_valid(x))
		for i in l.size():
			for j in range(i + 1, l.size()):
				_menor_dist = minf(_menor_dist, Vector2(l[i].global_position.x - l[j].global_position.x, l[i].global_position.z - l[j].global_position.z).length())

## Anima e espera; `ate` > 0 segura a pose nesse tempo da animação.
## Som automático de uma animação de cena: golpe (no instante do impacto, pelo estilo da arma: chicote
## estala, as outras cortam o ar) e "levar golpe" (a criatura geme de dor). "som": "<evento>" troca;
## "som": "" cala.
const ANIM_DOR := ["levar-golpe", "dano", "cair"]
func _som_da_anim(q: Node3D, nome: String, ritmo: float, p: Dictionary) -> void:
	nome = nome.trim_suffix(":reverso")
	var ev := str(p.get("som", "<auto>"))
	if ev == "": return
	if ev == "<auto>":
		if nome in ANIM_DOR:
			ex.get_tree().create_timer(0.12).timeout.connect(func(): if is_instance_valid(q): Sons.criatura(q, "dor"))
			return
		var imp: Dictionary = q.estilos().impactos
		if not imp.has(nome): return
		ev = "chicote" if str(q.estilo) == "chicote" else "golpe_ar"
		var t := float(imp[nome]) / float(q.estilos().velocidade.get(nome, 1.0)) / maxf(ritmo, 0.1)
		ex.get_tree().create_timer(t).timeout.connect(func(): if is_instance_valid(q): Sons.tocar(ev, q))
		return
	Sons.tocar(ev, q)

func _anim(q: Node3D, nome: String, ate: float, ritmo: float) -> void:
	if nome.ends_with(":reverso"):   # de trás para a frente (ajoelhar:reverso = levantar de joelhos)
		nome = nome.trim_suffix(":reverso")
		if q.player == null or not q.player.has_animation(nome): return
		var dur: float = q.player.get_animation(nome).length
		q.player.play_backwards(nome, 0.1); q.player.speed_scale = ritmo
		await ex.get_tree().create_timer(dur * 0.7 / ritmo).timeout
		if q.vivo(): q.tocar("parado", 0.4)
		return
	var t: float = q.tocar_anim(nome, 0.2)
	if q.player == null: return
	q.player.speed_scale = ritmo
	if ate > 0.0:
		await ex.get_tree().create_timer(ate / ritmo).timeout
		q.player.pause()
	else:
		await ex.get_tree().create_timer(t / ritmo).timeout
		if q.vivo(): q.tocar("parado", 0.3)

# ---------- grupo ----------

## Deitar de cara no chão: o "levantar" (de bruços no chão até ficar de pé) de trás para a frente.
const LEVANTAR := "levantar"
const DEITADO_T := 0.0   # tempo do "levantar" em que o corpo está estendido no chão
func _grupo(p: Dictionary) -> void:
	match str(p.get("acao", "")):
		"deitar":
			for h in ex.vivos():
				if bool(h.get_meta("deitado", false)): continue
				h.set_meta("deitado", true)
				_deitar(h)
				await ex.get_tree().create_timer(0.25).timeout
			await ex.get_tree().create_timer(1.6).timeout
		"levantar":
			for h in ex.vivos():
				if not bool(h.get_meta("deitado", false)): continue
				h.set_meta("deitado", false)
				_levantar(h)
				await ex.get_tree().create_timer(0.2).timeout
			await ex.get_tree().create_timer(1.8).timeout
		"encostar":
			# O contrário de recuar: cada um vai para perto da porta, do lado de dentro, sem tapar a passagem
			# (as casas logo atrás da porta ficam livres). Emboscada.
			var pt: Dictionary = ex.portas.por_id[str(p.porta)]
			var porta := {}
			var area: String = str(ex.grade.area_de(ex.heroi.celula))
			for par in ex.grade.lados_da_porta(pt):
				for c in par:
					if str(ex.grade.area_de(c)) == area: porta[c] = true
			var tomadas := {}
			for h in ex.vivos():
				var alc: Dictionary = ex.grade.alcance(h.celula, 9.0, ex._ocupadas_por([h]), false)
				var melhor: Vector2i = h.celula; var nota := INF
				for c in alc:
					if porta.has(c) or tomadas.has(c) or str(ex.grade.area_de(c)) != area: continue
					var d := 99.0
					for x in porta: d = minf(d, Vector2(c - x).length())
					var n := d * 10.0 + float(alc[c][0]) * 0.1
					if n < nota: nota = n; melhor = c
				tomadas[melhor] = true
				if melhor != h.celula: _andar(h, melhor, false, true)
			await ex.get_tree().create_timer(0.3).timeout
			for h in ex.vivos():
				if h.andando(): await h.parou
		"recuar":
			# Quem está encostado na porta (do lado de dentro) recua uma ou duas casas.
			var pt: Dictionary = ex.portas.por_id[str(p.porta)]
			var perto := {}
			for par in ex.grade.lados_da_porta(pt):
				for c in par: perto[c] = true
			for h in ex.vivos():
				if not perto.has(h.celula): continue
				var alc: Dictionary = ex.grade.alcance(h.celula, 4.5, ex._ocupadas_por([h]), false)
				var melhor: Vector2i = h.celula; var nota := -INF
				for c in alc:
					if ex.grade.area_de(c) != ex.grade.area_de(h.celula) or ex._ocupadas_por([h]).has(c): continue
					var longe := 99.0
					for x in perto: longe = minf(longe, Vector2(c - x).length())
					var n := minf(longe, 2.0) * 10.0 - float(alc[c][0])
					if n > nota: nota = n; melhor = c
				if melhor != h.celula: await _andar(h, melhor, false, true)
			for h in ex.vivos():
				if h.andando(): await h.parou

func _deitar(h: Node3D) -> void:
	if h.player == null or not h.player.has_animation(LEVANTAR):
		h.tocar_anim("ajoelhar"); return
	var dur: float = h.player.get_animation(LEVANTAR).length
	h.tocar_anim(LEVANTAR, 0.3)
	h.player.seek(dur * 0.55, true)
	h.player.play_backwards(LEVANTAR, 0.3)
	h.player.speed_scale = 1.0
	await ex.get_tree().create_timer(dur * 0.55).timeout
	if bool(h.get_meta("deitado", false)):
		h.player.seek(DEITADO_T, true); h.player.pause()

func _levantar(h: Node3D) -> void:
	if h.player == null or not h.player.has_animation(LEVANTAR):
		h.tocar("parado", 0.4); return
	h.player.play(LEVANTAR, 0.1); h.player.seek(0.0, true); h.player.speed_scale = 1.2
	await ex.get_tree().create_timer(h.player.get_animation(LEVANTAR).length / 1.2).timeout
	if not bool(h.get_meta("deitado", false)): h.tocar("parado", 0.4)

## Um personagem age sozinho: vai até a porta (ou a uma casa) e anima.
func _pj(p: Dictionary) -> void:
	var h := quem(p); if h == null: return
	_alvo_pj = h
	if p.has("ir"):
		var c: Vector2i
		if p.ir is String and str(p.ir).begins_with("pdm:"):   # ao lado de um PdM, de frente para ele
			var o: Node3D = ex.pdms.get(str(p.ir).trim_prefix("pdm:"), null)
			c = _livre_perto(o.celula, h) if o else h.celula
			if o: o.set_meta("encontro", h)
		elif str(p.ir) == "porta":
			var pt: Dictionary = ex.portas.por_id[str(p.porta)]
			var dentro: Array = []
			for par in ex.grade.lados_da_porta(pt):
				for x in par:
					if ex.grade.area_de(x) == ex.grade.area_de(h.celula): dentro.append(x)
			dentro.sort_custom(func(a, b): return Vector2(a - h.celula).length() < Vector2(b - h.celula).length())
			c = dentro[0] if not dentro.is_empty() else h.celula
			if p.has("casa"): c = dentro[clampi(int(p.casa), 0, dentro.size() - 1)]
		else: c = ex.aventura.cel(str(p.ir.area), str(p.ir.pos))
		if p.get("modo", "") == "rastejar": h.papel_andar = "andar_furtivo"; h.velocidade = Ator.VEL_BASE * 0.5
		await _andar(h, c, bool(p.get("correr", false)), false)
		h.papel_andar = "andar"; h.velocidade = Ator.VEL_BASE
		if p.ir is String and str(p.ir).begins_with("pdm:"):
			var o2: Node3D = ex.pdms.get(str(p.ir).trim_prefix("pdm:"), null)
			if o2: h.olhar_para(o2.global_position); o2.olhar_para(h.global_position)
		var pt2: Dictionary = ex.portas.por_id.get(str(p.get("porta", "")), {})
		if not pt2.is_empty():
			for par in ex.grade.lados_da_porta(pt2):
				if h.celula in par: h.olhar_para(ex.grade.centro(par[1] if par[0] == h.celula else par[0]))
	if p.has("anim"): await _anim(h, str(p.anim), float(p.get("ate", 0.0)), float(p.get("ritmo", 1.0)))
	if p.has("mensagem"): ex._registrar("[i]%s[/i]" % str(p.mensagem).replace("{nome}", h.nome))

## Ataque de verdade (d20 contra THAC0 − CA), sem derrubar: a cena não mata ninguém (PV mínimo 1).
func _ataque(p: Dictionary) -> void:
	var a := quem(p); if a == null: return
	var alvo: Node3D = null
	for h in ex.vivos():
		if alvo == null or h.global_position.distance_to(a.global_position) < alvo.global_position.distance_to(a.global_position): alvo = h
	if alvo == null: return
	a.olhar_para(alvo.global_position)
	var arma := str(p.get("arma", a.arma))
	var at: Dictionary = Sistema.atacar(a.thac0, alvo.ca, 0)
	var precisa: int = at.precisa
	var r: int = at.r
	var papel := "golpe"
	if p.has("anim"): a.tocar_anim(str(p.anim), 0.15)
	else:
		papel = a.escolher_golpe(false); a.tocar(papel, 0.15)   # golpe do estilo da arma (chicote: de cima)
	await ex.get_tree().create_timer(a.tempo_impacto(papel)).timeout
	if at.acerta:
		var dano := Dados.rolar(str(p.get("dano", a.dano)))
		alvo.pv = maxi(1, alvo.pv - dano)
		Sons.tocar("chicote" if str(a.estilo) == "chicote" else "golpe_impacto", alvo)
		Sons.criatura(alvo, "dor")
		alvo.olhar_para(a.global_position); alvo.animar_dano(); alvo.piscar(Color(1, 0.3, 0.2))
		ex._registrar("%s acerta %s com o %s pelas barras (d20 %d, precisa %d): [color=#ff9a6a]%d de dano[/color]." % [a.nome, alvo.nome, arma, r, precisa, dano])
		ex._ficha_mudou(alvo)
	else:
		Sons.tocar("chicote" if str(a.estilo) == "chicote" else "golpe_ar", a)
		alvo.defender("esquivar", a.global_position, 0.0)
		ex._registrar("%s estala o %s pelas barras, mas %s se esquiva (d20 %d, precisa %d)." % [a.nome, arma, alvo.nome, r, precisa])
	await ex.get_tree().create_timer(0.9).timeout
	if a.vivo(): a.tocar("parado", 0.3)

# ---------- escolha ----------

signal _escolheu(id: String)
func _escolha(p: Dictionary) -> void:
	var sem_fim := 0
	var limite := int(p.get("limite", 0))
	var so_fim := false
	var q := quem(p)
	while true:
		var ops: Array = []
		for o in p.get("opcoes", []):
			if so_fim and not bool(o.get("fim", false)): continue
			var rot := _trocar(str(o.texto))
			if o.has("teste"): rot += " (%s)" % _rotulo_teste(o.teste)
			ops.append({"id": str(o.id), "texto": rot, "dica": _trocar(str(o.get("dica", "")))})
		var texto := _trocar(str(p.get("texto_depois" if sem_fim > 0 and p.has("texto_depois") else "texto", "")))
		var id: String
		if not escolhas_auto.is_empty():
			id = str(escolhas_auto.pop_front())
			if not ops.any(func(o): return o.id == id): id = str(ops[0].id)
			ex._registrar("[color=#b9a3e3](teste) escolha: %s[/color]" % id)
		else:
			_sem_resposta(str(p.get("titulo", "")))
			ex.hud_ui.dialogo(_trocar(str(p.get("titulo", ""))), texto, ops, func(x): _escolheu.emit(x),
				str(q.get_meta("retrato", "")) if q else "")
			id = await _escolheu
		var o: Dictionary = {}
		for x in p.get("opcoes", []):
			if str(x.id) == id: o = x
		ex._diario("evento", "Escolha: %s" % _trocar(str(o.get("texto", id))))
		_alvo_pj = null
		if o.has("teste"): await rodar(o.get("sucesso", []) if (await _teste(o.teste)) else o.get("falha", []))
		await rodar(o.get("faz", []))
		if bool(o.get("fim", false)): return
		sem_fim += 1
		if limite > 0 and sem_fim >= limite and not so_fim:
			await rodar(p.get("ao_limite", []))
			so_fim = true

## Valores de um teste: [quem age, atributo dele, valor oposto, de onde vem o oposto].
func _valores_teste(t: Dictionary) -> Array:
	var h := quem({"quem": str(t.get("quem", "agente"))})
	var atr := str(t.atributo)
	var v := int(h.ficha.p.atributos.get(atr, 0)) if h else 0
	var oposto := int(t.get("dificuldade", t.get("min", 10))); var de := "dificuldade"
	if t.has("contra"):
		var pd: Dictionary = ex.aventura.d.get("pdms", {}).get(str(t.contra), {})
		oposto = int(pd.get("atributos", {}).get(atr, 10)); de = str(pd.get("nome", t.contra))
	return [h, v, oposto, de]

## "FOR 16 × 14 · 60%" (quem está na vez contra o oposto).
func _rotulo_teste(t: Dictionary) -> String:
	var x := _valores_teste(t)
	return "%s %d × %d · %d%%" % [str(t.atributo).to_upper(), x[1], x[2], Regras.chance_teste(x[1], x[2])]

## Teste da casa (Regras.alvo_teste): 1d20 ≤ atributo + 10 − oposto, com o d20 rolando em cima de quem age.
func _teste(t: Dictionary) -> bool:
	var x := _valores_teste(t)
	var h: Node3D = x[0]
	if h == null: return false
	var atr := str(t.atributo).to_upper()
	var alvo := Regras.alvo_teste(x[1], x[2])
	var r := Dados.d(20)
	var ok := r <= alvo
	Efeitos.dado(h, r, ok, 0.7, 20)
	await ex.get_tree().create_timer(1.3).timeout
	var contra := "contra dificuldade %d" % x[2] if str(x[3]) == "dificuldade" else "contra %s %d de %s" % [atr, x[2], x[3]]
	ex._registrar("[i](%s: %s %d %s → precisa %d ou menos no d20 (%d%%); tirou %d → %s)[/i]" % [
		h.nome, atr, x[1], contra, alvo, alvo * 5, r, "consegue" if ok else "não consegue"])
	return ok

func _condicao(p: Dictionary) -> bool:
	var v: int
	if p.has("atributo"):
		var h := quem({"quem": str(p.get("quem", "agente"))})
		if h == null: return false
		v = int(h.ficha.p.atributos.get(str(p.atributo), 0))
	else:
		var bruto = ex.aventura.estado.get(str(p.get("estado", "")), 0)
		if p.has("igual") and p.igual is String: return str(bruto) == str(p.igual)   # texto (ex.: plano = "doente")
		v = int(bruto)
	if p.has("min") and v < int(p.min): return false
	if p.has("max") and v > int(p.max): return false
	if p.has("igual") and v != int(p.igual): return false
	return true

## Põe um prop na casa; com "de", quem joga anima o arremesso e o prop voa em arco até lá.
func _prop(p: Dictionary) -> void:
	var c: Vector2i = ex.aventura.cel(str(p.area), str(p.pos))
	var reg: Dictionary = ex.aventura.colocar_prop(ex, str(p.tipo), str(p.area), str(p.pos), int(p.get("giro", 0)))
	if bool(ex.aventura.props_cat.get(str(p.tipo), {}).get("bloqueia", false)): ex.grade._montar_astar()
	var no: Node3D = reg.get("no", null)
	var q: Node3D = quem({"quem": str(p.de)}) if p.has("de") else null
	if no == null or q == null: return
	var fim := no.position
	no.visible = false
	q.olhar_para(ex.grade.centro(c))
	var t_anim: float = q.tocar_anim("arremessar", 0.2)
	await ex.get_tree().create_timer(minf(0.55, t_anim * 0.45) if t_anim > 0.0 else 0.2).timeout
	var ini: Vector3 = q.global_position + Vector3(0, 1.3, 0) + q.frente_vetor() * 0.3
	no.position = ini; no.visible = true
	var dur := 0.7
	var tw := ex.create_tween()
	tw.tween_method(func(k: float):
		if is_instance_valid(no): no.position = ini.lerp(fim, k) + Vector3(0, 1.0 * 4.0 * k * (1.0 - k), 0), 0.0, 1.0, dur)
	await tw.finished   # sem som: falta um de cesta caindo na pedra (ver Sons por cena)

## {agente} e {mais_forte} viram nomes.
func _trocar(t: String) -> String:
	var mf := _mais_forte()
	var ag := quem({"quem": "agente"})
	t = t.replace("{agente}", ag.nome if ag else "").replace("{mais_forte}", mf.nome if mf else "")
	if t.contains("{estado:"):
		var est: Dictionary = ex.aventura.estado
		for k in est: t = t.replace("{estado:%s}" % k, str(est[k]))
	var pd: Dictionary = ex.aventura.d.get("pdms", {}) if ex.aventura else {}
	for k in pd: t = t.replace("{pdm:%s}" % k, str(pd[k].get("nome", k)))   # nome do PdM num lugar só
	for atr in ATRIBUTOS:
		for lado in ["maior", "menor"]:
			var marca := "{%s:%s}" % [lado, atr]
			if t.contains(marca):
				var h := _extremo(atr, lado == "maior")
				t = t.replace(marca, h.nome if h else "")
	return t

# ---------- jogo de dados contra um PdM ----------

## O grupo escolhe quem fica com cada dado, do maior para o menor (o último sai sozinho). {nome: lados}
func _distribuir_dados(q: Node3D, dados: Array, p: Dictionary) -> Dictionary:
	var livres: Array = ex.vivos().duplicate()
	var out := {}
	var ordem: Array = dados.duplicate(); ordem.sort(); ordem.reverse()
	for lados in ordem:
		if livres.is_empty(): break
		if livres.size() == 1:
			out[livres[0].nome] = int(lados); ex._registrar("%s fica com o d%d." % [livres[0].nome, int(lados)]); break
		var ops: Array = livres.map(func(h): return {"id": h.nome, "texto": h.nome, "dica": ""})
		var id: String
		if not escolhas_auto.is_empty() and str(escolhas_auto[0]).begins_with("dado:"):
			id = str(escolhas_auto.pop_front()).trim_prefix("dado:")
		else:
			_sem_resposta("quem pega o d%d" % int(lados))
			ex.hud_ui.dialogo(_trocar(str(p.get("titulo", "Jogo de dados"))),
				"%s fica com o d%d. Sobram %s.\n\nQuem pega o [b]d%d[/b]?" % [q.nome, int(p.get("dado_pdm", 20)),
				", ".join(ordem.slice(ordem.find(lados)).map(func(x): return "d%d" % x)), int(lados)],
				ops, func(x): _escolheu.emit(x), str(q.get_meta("retrato", "")))
			id = await _escolheu
		var h: Node3D = null
		for x in livres:
			if x.nome == id: h = x
		if h == null: h = livres[0]
		livres.erase(h); out[h.nome] = int(lados)
		ex._registrar("%s pega o d%d." % [h.nome, int(lados)])
	return out

func _falar(q: Node3D, txt: String) -> void:
	await passo({"faz": "fala", "quem": _id_de(q), "texto": txt})

func _id_de(q: Node3D) -> String:
	for k in ex.pdms:
		if ex.pdms[k] == q: return k
	return ""

func _jogo_dados(p: Dictionary) -> void:
	var q := quem(p); if q == null: return
	var dado_pdm := int(p.get("dado_pdm", 20))
	var dados: Array = p.get("dados_grupo", [12, 10, 8, 6, 4])
	var revela: Array = p.get("revela", [])
	var aposta := int(p.get("aposta", 1))
	var falas: Dictionary = p.get("falas", {})
	var est: Dictionary = ex.aventura.estado
	if not est.has("dividas"): est["dividas"] = {}
	var dividas: Dictionary = est.dividas
	var chave := "jogo_%s" % _id_de(q)
	var contadas := int(est.get(chave, 0))   # informações já reveladas (volta de onde parou)
	# O PdM fica com o dado dele; o grupo divide os outros (um por pessoa), uma vez só.
	if bool(p.get("escolher_dados", false)) and not est.has(chave + "_dados"):
		est[chave + "_dados"] = await _distribuir_dados(q, dados, p)
	var rodada := 0
	while contadas < revela.size():
		var vivos: Array = ex.vivos()
		var quem_dado: Array = []
		var dist: Dictionary = est.get(chave + "_dados", {})
		for i in vivos.size():
			quem_dado.append([vivos[i], int(dist.get(vivos[i].nome, dados[mini(i, dados.size() - 1)]))])
		var lista := ", ".join(quem_dado.map(func(x): return "%s d%d" % [x[0].nome, x[1]]))
		var deve := ", ".join(dividas.keys().map(func(k): return "%s %d" % [k, int(dividas[k])])) if not dividas.is_empty() else "nada"
		var texto := "%s\n\n[b]Dados:[/b] %s d%d contra %s.\n[b]Ele já contou:[/b] %d de %d · [b]Vocês devem (po):[/b] %s" % [
			_trocar(str(p.get("texto", ""))) if rodada == 0 else "Mais uma rodada?", q.nome, dado_pdm, lista, contadas, revela.size(), deve]
		var id: String
		if not escolhas_auto.is_empty(): id = str(escolhas_auto.pop_front()); ex._registrar("[color=#b9a3e3](teste) escolha: %s[/color]" % id)
		else:
			_sem_resposta("jogar ou parar")
			ex.hud_ui.dialogo(_trocar(str(p.get("titulo", "Jogo de dados"))), texto, [
				{"id": "jogar", "texto": "Jogar uma rodada"}, {"id": "parar", "texto": "Parar de jogar"}],
				func(x): _escolheu.emit(x), str(q.get_meta("retrato", "")))
			id = await _escolheu
		if id != "jogar":
			if falas.has("parar"): await _falar(q, _trocar(str(falas.parar)))
			await rodar(p.get("ao_parar", []))
			return
		rodada += 1
		# Cada um rola o seu dado; o número gira em cima da cabeça.
		Sons.tocar("dados_mao", q)
		await ex.get_tree().create_timer(0.7).timeout
		var r_pdm := Dados.d(dado_pdm)
		var melhor := 0; var quem_melhor: Node3D = null
		var rolagens: Array = []; var rs: Array = []
		for x in quem_dado:
			var r := Dados.d(int(x[1]))
			rs.append(r); rolagens.append("%s d%d = %d" % [x[0].nome, x[1], r])
			if r > melhor: melhor = r; quem_melhor = x[0]
		Efeitos.dado(q, r_pdm, r_pdm < melhor, 0.7, dado_pdm)
		for i in quem_dado.size():
			var x: Array = quem_dado[i]
			var rx: int = rs[i]
			Efeitos.dado(x[0], rx, rx > r_pdm, 0.7 + 0.12 * i, int(x[1]))
		await ex.get_tree().create_timer(1.4 + 0.12 * quem_dado.size()).timeout
		ex._registrar("Jogo de dados: %s d%d = [b]%d[/b] · %s" % [q.nome, dado_pdm, r_pdm, " · ".join(rolagens)])
		if melhor > r_pdm:
			var info := _trocar(str(revela[contadas]))
			contadas += 1; est[chave] = contadas
			if falas.has("ganha"): await _falar(q, _trocar(str(falas.ganha)).replace("{nome}", quem_melhor.nome))
			await _falar(q, info)
			ex._diario("pista", info)
		elif melhor < r_pdm:
			for x in quem_dado: dividas[x[0].nome] = int(dividas.get(x[0].nome, 0)) + aposta
			Sons.criatura(q, "riso")
			if falas.has("perde"): await _falar(q, _trocar(str(falas.perde)))
		else:
			if falas.has("empate"): await _falar(q, _trocar(str(falas.empate)))
	if falas.has("fim"): await _falar(q, _trocar(str(falas.fim)))
	if not dividas.is_empty():
		ex._registrar("[i]Dívidas com %s: %s.[/i]" % [q.nome, ", ".join(dividas.keys().map(func(k): return "%s %d po" % [k, int(dividas[k])]))])
	await rodar(p.get("ao_fim", []))
