extends RefCounted
## Regras B/X usadas pelo jogo (Old-School Essentials / Basic Fantasy). Ver Personal Brain: Regras B-X.

const Dados = preload("res://scripts/regras/dados.gd")
const Sistema = preload("res://scripts/regras/sistema.gd")   # os números vêm do perfil de regras ativo

## Modificador de atributo (3: −3 · 4–5: −2 · 6–8: −1 · 9–12: 0 · 13–15: +1 · 16–17: +2 · 18: +3)
static func mod(v: int) -> int:
	return Sistema.mod(v)

## Movimento por turno de exploração (10 min), pela carga: leve 36 m · média 27 m · pesada 18 m.
## Por enquanto só olha a armadura; o catálogo de itens vai somar os espaços ocupados.
static func taxa_exploracao_m(equipamento: Array) -> float:
	var taxa := Sistema.taxa_exploracao_m("leve")
	for it in equipamento:
		var s := str(it).to_lower()
		if s.contains("placas"): return Sistema.taxa_exploracao_m("pesada")
		if s.contains("cota de malha"): taxa = Sistema.taxa_exploracao_m("media")
	return taxa

## Movimento de combate por rodada (10 s) = 1/3 do movimento de exploração.
static func taxa_combate_m(taxa_exploracao: float) -> float:
	return Sistema.taxa_combate_m(taxa_exploracao)

## THAC0 dos monstros pelo dado de vida (tabela do OSE): até 1 → 19 · 1+ e 2 → 18 · 2+ e 3 → 17 …
static func thac0_monstro(dv: String) -> int:
	return Sistema.thac0_monstro(dv)

## PV de um monstro: "1-1" = 1d8−1 (mín. 1) · "2" = 2d8 · "1d4hp" = 1d4.
static func pv_monstro(dv: String) -> int:
	return Sistema.pv_monstro(dv)

## Chance (0–1) de um personagem passar despercebido no modo Cauteloso: tabela por armadura
## (data/regras/movimento.json) e, para o ladrão, o maior entre ela e o Mover em Silêncio.
static func furtividade(p: Dictionary, tabela: Dictionary) -> float:
	var em6 := float(tabela.sem_armadura)
	for it in p.get("equipamento", []):
		var s := str(it).to_lower()
		if s.contains("placas"): em6 = minf(em6, float(tabela.placas))
		elif s.contains("cota de malha"): em6 = minf(em6, float(tabela.cota_de_malha))
		elif s.contains("couro"): em6 = minf(em6, float(tabela.couro))
	var chance := em6 / 6.0
	if str(p.get("classe", "")) == "ladrao" and p.has("habilidades_ladrao"):
		chance = maxf(chance, float(p.habilidades_ladrao.silencio) / 100.0)
	return chance

## Teste de atributo da casa (decidido pelo Leonardo em 30/11): rola 1d20 e consegue com resultado igual ou
## menor que `atributo + (10 - oposto)`. `oposto` é o atributo de quem resiste (teste resistido) ou uma
## dificuldade fixa (o limite de uma tabela do livro: "FOR 14+" = dificuldade 14). Iguais dão 50%; cada
## ponto de diferença vale 5%; sempre entre 5% e 95% (alvo de 1 a 19).
static func alvo_teste(atributo: int, oposto: int) -> int:
	return clampi(atributo + 10 - oposto, 1, 19)

static func chance_teste(atributo: int, oposto: int) -> int:   # em %
	return alvo_teste(atributo, oposto) * 5
