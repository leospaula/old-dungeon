#!/usr/bin/env bash
# Abre o jogo numa tela invisível (Xvfb) para tirar prints: nenhuma janela aparece nem rouba o foco.
# O desenho é feito pelo processador (llvmpipe): igual ao da placa, só um pouco mais lento.
#
# Uso: tools/capturar.sh <argumentos do jogo>
#   ex.: tools/capturar.sh --aventura=aventura-1 --sem-eventos --alvo-porta=P13 --camera=5,30,60 --captura=/tmp/p13.png
# Variável TELA=LxA muda o tamanho (padrão 1280x720). Precisa do pacote xvfb.
set -eu
cd "$(dirname "$0")/.."
command -v xvfb-run >/dev/null || { echo "falta o xvfb: sudo apt install xvfb" >&2; exit 2; }
exec env -u WAYLAND_DISPLAY xvfb-run -a -s "-screen 0 ${TELA:-1280x720}x24" godot --display-driver x11 --path . -- "$@"
