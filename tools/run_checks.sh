#!/bin/bash
# Roda os checks de tools/check_*.gd em paralelo (cada um com um diretório de usuário próprio, então o save real
# nunca é tocado) e refaz sozinho, em série, os que falharem sob carga.
#
# Uso:
#   tools/run_checks.sh                 # todos (rodada de fechamento de fatia)
#   tools/run_checks.sh chests specials # só os checks cujo nome contém um dos trechos
#   JOBS=4 tools/run_checks.sh ...      # número de processos (padrão: metade dos núcleos, no máximo 8)
# O caminho do Godot vem de $GODOT, ou de /tmp/claude-1000/godotpath, ou de `godot` no PATH.
cd "$(dirname "$0")/.." || exit 1
G="${GODOT:-$(cat /tmp/claude-1000/godotpath 2>/dev/null || command -v godot)}"
JOBS="${JOBS:-$(( $(nproc) / 2 > 8 ? 8 : $(nproc) / 2 ))}"
SAVE_DIR="$HOME/.local/share/godot/app_userdata/Apokelypse2"
WORK="$(mktemp -d)"
export G WORK SAVE_DIR

# Checks que precisam do passo fixo (a simulação deixa de depender do relógio): ver CLAUDE.md, seção 1.6.
FIXED='check_online_economy|check_gacha_iv_t9|check_root_t[2345]|check_lutador_t[23456]|check_pedra_t[23456]|check_dragao_t[1-9]|check_fada_t[1-9]|check_aco_t[1-9]|check_dark_t[1-9]|check_ghost_t[1-9]|check_ice_t[1-9]|check_shiny_s3|check_shiny_s5|check_shiny_s7|check_slots|check_specials_p2|check_actives_a[23]|check_items_b[23]|check_specials_ui_p3|check_mega_ui_m3|check_elite_ui_e3|check_shop_run_pool|check_viridian_k2_run|check_gym_k3_run|check_badges_k4_run|check_gym_k5_run|check_gym_k5b_run|check_gym_k5c_run|check_gym_k5d_run|check_gym_k5e_run|check_gym_k5f_run|check_gym_k5g_run|check_site_k6_moon|check_site_k6_rocket|check_site_k6_tower|check_cerulean_cave_run|check_map_fx|check_boss_true_damage|check_elite_four|check_reactions|check_key_items|check_power_plant|check_key_spot|check_safari|check_seafoam|check_tide_whirl|check_victory|check_mahogany|check_sprout|check_violet|check_ruins_of_alph|check_goldenrod|check_azalea_gym|check_ecruteak|check_cianwood_gym|check_burned_tower|check_intro_burned|check_intro_whirl|check_olivine_gym|check_lake_of_rage|check_whirl_islands|check_blackthorn_gym|check_bell_tower|check_intro_bell|check_mt_silver'
export FIXED

run_one() {
	f="$1"; name="$(basename "$f" .gd)"
	extra=""; if [[ "$name" =~ ^($FIXED) ]]; then extra="--fixed-fps 60"; fi
	home="$WORK/$name"; mkdir -p "$home/godot/app_userdata/Apokelypse2"
	[ -f "$SAVE_DIR/save.json" ] && cp "$SAVE_DIR/save.json" "$home/godot/app_userdata/Apokelypse2/save.json"
	out=$(XDG_DATA_HOME="$home" timeout 200 "$G" --headless $extra --path . --script "res://$f" 2>&1); code=$?
	# Passa só com as três coisas: saída 0, uma linha de sucesso do próprio check (ALGO_OK, "check_x: OK" ou linha que
	# termina em " OK") e nenhuma marca de falha. Um "_ok" no meio de um erro não vale.
	if [ "$code" -eq 0 ] && echo "$out" | grep -qE "^[A-Za-z0-9_]+_OK( |$)|^[A-Za-z0-9_]+: ?(OK|ok)( |$)|^OK( |$)| OK$" \
			&& ! echo "$out" | grep -qE "SCRIPT ERROR|FALHOU|\[FAIL\]|FAIL:"; then
		echo "OK $f"
	else
		echo "FALHOU $f (saída $code)"; echo "$out" | grep -E "ERROR|FALHOU|FAIL" | head -3 | sed 's/^/    /'
	fi
	rm -rf "$home"
}
export -f run_one

if [ $# -gt 0 ]; then
	files=()
	for pat in "$@"; do for f in tools/check_*"$pat"*.gd; do [ -f "$f" ] && files+=("$f"); done; done
	mapfile -t files < <(printf '%s\n' "${files[@]}" | sort -u)
else
	mapfile -t files < <(ls tools/check_*.gd)
fi
start=$(date +%s)
echo "${#files[@]} checks, $JOBS em paralelo"
printf '%s\n' "${files[@]}" | xargs -P "$JOBS" -I{} bash -c 'run_one {}' > "$WORK/result.txt"
fails=$(grep -c '^FALHOU' "$WORK/result.txt")
if [ "$fails" -gt 0 ]; then
	echo "$fails falharam em paralelo; refazendo em série para separar falha real de carga..."
	grep '^FALHOU' "$WORK/result.txt" | awk '{print $2}' | while read -r f; do
		r=$(run_one "$f")
		echo "$r" | head -4
	done > "$WORK/retry.txt"
	cat "$WORK/retry.txt"
	real=$(grep -c '^FALHOU' "$WORK/retry.txt")
else
	real=0
fi
echo "total=${#files[@]} falhas=$real tempo=$(( $(date +%s) - start ))s"
rm -rf "$WORK"
[ "$real" -eq 0 ]
