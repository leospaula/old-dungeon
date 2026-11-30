# Testes e capturas

## Relógio do jogo e velocidade

Todo tempo do jogo passa pelo autoload `Relogio` (`scripts/nucleo/relogio.gd`): animações, tweens, timers,
duração das falas, dados 3D, hit-stop e sons. Nada mede tempo com `Time.get_ticks_msec()`; use
`Relogio.ms()` ou `Relogio.segundos()`. Assim a velocidade do jogo acelera tudo na mesma proporção.

| Argumento | O que faz |
|---|---|
| `--velocidade=2` | o jogo inteiro a 2× (também o áudio): o ritmo entre falas, animações e dados é o mesmo, só mais rápido |
| `--semente=7` | sorteios repetíveis: as regras (`scripts/regras/dados.gd`) têm sorteador próprio, separado do visual |
| `--tempos` | imprime `TEMPO cena X: N s de jogo` ao fim de cada cena |
| `--dados=1,1,20` | os próximos dados de regra saem nesta ordem: testa um caminho certo (todos conseguem, ninguém consegue) |

O tempo de jogo de uma cena é o mesmo a 1×, 2× ou 4× (diferença de ~2% pelo tamanho do quadro). Para
conferir se uma cena ficou longa ou curta, olhe o `TEMPO` em vez de cronometrar.

## Testes de regra: `tools/testar.sh`

```
tools/testar.sh            # todos, em paralelo (~8 s)
tools/testar.sh fosso vao  # só alguns
tools/testar.sh -v         # com os tempos de cena
tools/testar.sh -s 123     # outra semente
```

Rodam sem janela (`--headless`) e com `--fixed-fps 60`: cada quadro avança 1/60 s de jogo e o Godot roda os
quadros o mais rápido que pode. As 100 s de cena da aventura 1 levam ~6 s de relógio.

A lista fica em `tools/testes.txt` (uma linha por teste: nome, argumentos e o que tem que aparecer na saída).
Um teste falha se der erro de script, travar, imprimir `TESTE FALHOU` ou faltar uma linha esperada. Com
`--escolhas=`, se as respostas acabarem o teste falha na hora (sem ninguém para clicar, travaria).

**Quando rodar:** mudança de regra, cena, aventura ou script de jogo. Mudança só visual (shader, textura,
modelo, gerador da planta sem mexer em portas/casas) não precisa: basta a captura.

## Capturas: `tools/capturar.sh`

Abre o jogo numa tela invisível (Xvfb): nenhuma janela aparece nem rouba o foco. O desenho é feito pelo
processador (llvmpipe), igual ao da placa, um pouco mais lento (~13 s por captura).

```
tools/capturar.sh --aventura=aventura-1 --sem-eventos --alvo-porta=P13 --camera=5,30,60 --captura=/tmp/p13.png
```

Os testes de captura (`--teste=combate`, `secreta`, `frente`, …) montam uma cena e tiram a foto; sem janela
(`--headless`) as fotos são puladas e só a lógica roda.
