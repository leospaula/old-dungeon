extends Node
## Relógio do jogo (autoload "Relogio"). Tudo que mede tempo passa por aqui, para a velocidade do jogo
## acelerar ou desacelerar tudo na mesma proporção: animações, tweens, timers, falas, dados, sons.
##
## Linha de comando:
##   --velocidade=2   o jogo inteiro a 2× (Engine.time_scale e a velocidade do áudio): o ritmo entre
##                    as coisas fica o mesmo, só mais rápido; dá para conferir tempos sem esperar.
##   --semente=42     sorteios repetíveis (dados, errantes…): o mesmo teste dá sempre o mesmo resultado.
##   --tempos         imprime quanto tempo de jogo levou cada cena (ver cena.gd).
##   --dados=1,1,20   os próximos dados de regra saem nesta ordem (testes de um caminho certo).
##
## Testes rápidos (tools/testar.sh): sem janela e com --fixed-fps 60, cada quadro avança 1/60 s de
## jogo e o Godot roda os quadros o mais rápido que der. O tempo de jogo é o mesmo de uma partida
## normal; só o relógio de parede passa mais depressa. Medir sempre com Relogio.ms()/segundos().

var velocidade := 1.0
var tempos := false
var _seg := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000   # soma o tempo antes de todo mundo no quadro
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--velocidade="): definir_velocidade(float(a.trim_prefix("--velocidade=")))
		if a.begins_with("--semente="):   # regras (dados.gd) e o resto (global), cada um com a sua sequência
			var n := int(a.trim_prefix("--semente=")); seed(n); load("res://scripts/regras/dados.gd").semente(n)
		if a == "--tempos": tempos = true
		if a.begins_with("--dados="):   # testes: os próximos dados de regra saem nesta ordem (ex.: 1,1,20)
			var D = load("res://scripts/regras/dados.gd")
			for x in a.trim_prefix("--dados=").split(","): D.forcados.append(int(x))

func _process(delta: float) -> void:
	_seg += delta   # delta já vem escalado pelo Engine.time_scale

## Tempo de jogo desde o começo, em segundos e em milissegundos (no lugar de Time.get_ticks_msec).
func segundos() -> float:
	return _seg

func ms() -> int:
	return int(_seg * 1000.0)

func definir_velocidade(v: float) -> void:
	velocidade = clampf(v, 0.05, 50.0)
	Engine.time_scale = velocidade
	AudioServer.playback_speed_scale = velocidade

## Hit-stop: o jogo quase para por `dur` segundos (de jogo a 1×) e volta à velocidade escolhida.
func congelar(no: Node, dur: float) -> void:
	Engine.time_scale = velocidade * 0.02
	await no.get_tree().create_timer(dur / velocidade, true, false, true).timeout
	Engine.time_scale = velocidade
