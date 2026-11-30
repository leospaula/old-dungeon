#!/usr/bin/env bash
# Roda os testes de regra de tools/testes.txt em paralelo, sem janela, e mostra um resumo.
#
# Uso: tools/testar.sh [nome ...]           só os testes com esses nomes (sem nome: todos)
#      -s N   semente (padrão 7; a mesma semente dá sempre o mesmo resultado)
#      -j N   quantos ao mesmo tempo (padrão 6)
#      -t S   tempo limite de cada um, em segundos de relógio (padrão 120)
#      -v     mostra os tempos de cena (tempo de jogo) de cada teste
# Sai com 0 se todos passaram. Logs em $TMPDIR/masmorra-testes/<nome>.log.
set -u
cd "$(dirname "$0")/.."
SEMENTE=7; JOBS=6; LIMITE=120; VERBOSO=0
while getopts "s:j:t:v" o; do
	case $o in s) SEMENTE=$OPTARG ;; j) JOBS=$OPTARG ;; t) LIMITE=$OPTARG ;; v) VERBOSO=1 ;; *) exit 2 ;; esac
done
shift $((OPTIND - 1))
SAIDA="${TMPDIR:-/tmp}/masmorra-testes"; mkdir -p "$SAIDA"; rm -f "$SAIDA"/*.log "$SAIDA"/*.res

rodar() {   # nome | args | esperados
	local nome="$1" args="$2" esperados="$3" log="$SAIDA/$1.log" ini fim rc motivo=""
	ini=$(date +%s.%N)
	# shellcheck disable=SC2086
	timeout "$LIMITE" godot --headless --path . --fixed-fps 60 -- $args --semente="$SEMENTE" --tempos > "$log" 2>&1
	rc=$?; fim=$(date +%s.%N)
	if [ $rc -eq 124 ]; then motivo="travou (passou de ${LIMITE}s)"
	elif grep -q "SCRIPT ERROR" "$log"; then motivo="erro de script: $(grep -m1 -A1 'SCRIPT ERROR' "$log" | tail -1 | sed 's/^ *//')"
	elif grep -q "TESTE FALHOU" "$log"; then motivo="$(grep -m1 'TESTE FALHOU' "$log")"
	elif [ $rc -ne 0 ]; then motivo="saiu com código $rc"
	else
		local IFS=$'\n'
		for e in $(echo "$esperados" | sed 's/ *;; */\n/g'); do
			e="$(echo "$e" | sed 's/^ *//; s/ *$//')"; [ -z "$e" ] && continue
			if [ "${e:0:1}" = "!" ]; then
				grep -qE -- "${e:1}" "$log" && { motivo="apareceu o proibido: ${e:1}"; break; }
			else
				grep -qE -- "$e" "$log" || { motivo="faltou: $e"; break; }
			fi
		done
	fi
	printf "%s\t%.1f\t%s\n" "$nome" "$(echo "$fim - $ini" | bc)" "${motivo:-ok}" > "$SAIDA/$nome.res"
}
export -f rodar; export SAIDA LIMITE SEMENTE

inicio=$(date +%s.%N)
grep -vE '^\s*(#|$)' tools/testes.txt | while IFS='|' read -r nome args esperados; do
	nome="$(echo "$nome" | xargs)"
	if [ $# -gt 0 ] && ! printf '%s\n' "$@" | grep -qx "$nome"; then continue; fi
	printf '%s\0%s\0%s\0' "$nome" "$(echo "$args" | xargs)" "$esperados"
done | xargs -0 -n 3 -P "$JOBS" bash -c 'rodar "$0" "$1" "$2"'
total=$(echo "$(date +%s.%N) - $inicio" | bc)

falhas=0; n=0
echo
for r in "$SAIDA"/*.res; do
	[ -e "$r" ] || { echo "nenhum teste rodou"; exit 2; }
	IFS=$'\t' read -r nome seg res < "$r"; n=$((n + 1))
	if [ "$res" = "ok" ]; then printf "  ✓ %-14s %5.1fs\n" "$nome" "$seg"
	else printf "  ✗ %-14s %5.1fs  %s\n" "$nome" "$seg" "$res"; falhas=$((falhas + 1)); fi
	if [ $VERBOSO -eq 1 ]; then grep -h "^TEMPO" "$SAIDA/$nome.log" | sed 's/^/        /'; fi
done
printf "\n%d de %d passaram em %.1fs (semente %s). Logs: %s\n" $((n - falhas)) "$n" "$total" "$SEMENTE" "$SAIDA"
[ $falhas -eq 0 ]
