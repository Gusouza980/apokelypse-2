#!/usr/bin/env bash
set -euo pipefail

# Empacota uma nova release padronizada de Apokelypse 2 para Windows e Linux,
# gera Apokelypse2-Windows.zip, Apokelypse2-Linux.zip e checksums.txt (SHA-256).
#
# Uso:
#   bash tools/make_release.sh 0.1.3
#   GODOT="/caminho/para/godot" bash tools/make_release.sh 0.1.3

if [[ $# -lt 1 ]]; then
	echo "Uso: bash tools/make_release.sh <versao>   (ex.: 0.1.3)" >&2
	exit 1
fi

VERSION="${1#v}"
VERSION="${VERSION#V}"
TAG="v${VERSION}"

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST="${ROOT}/Releases/dist/${TAG}"

if [[ -z "${GODOT:-}" ]]; then
	if command -v godot >/dev/null 2>&1; then
		GODOT="$(command -v godot)"
	elif [[ -x "/home/gustavo/Área de trabalho/Games/Godot/Godot_v4.7.2-stable_linux.x86_64" ]]; then
		GODOT="/home/gustavo/Área de trabalho/Games/Godot/Godot_v4.7.2-stable_linux.x86_64"
	else
		echo "Erro: informe GODOT=/caminho/para/godot" >&2
		exit 1
	fi
fi

echo "[release] Atualizando config/version=\"${VERSION}\" em project.godot..."
python3 - "${ROOT}/project.godot" "${VERSION}" <<'PY'
import re, sys
from pathlib import Path

p = Path(sys.argv[1])
ver = sys.argv[2]
txt = p.read_text(encoding="utf-8")
if re.search(r'^config/version=".*"$', txt, flags=re.M):
    txt = re.sub(r'^config/version=".*"$', f'config/version="{ver}"', txt, count=1, flags=re.M)
else:
    txt = re.sub(r'^(config/name=".*")$', rf'\1\nconfig/version="{ver}"', txt, count=1, flags=re.M)
p.write_text(txt, encoding="utf-8")
PY

mkdir -p "${ROOT}/Releases/Windows" "${DIST}"

echo "[release] Exportando preset 'Windows Desktop'..."
"${GODOT}" --headless --path "${ROOT}" --export-release "Windows Desktop" "${ROOT}/Releases/Windows/Apokelypse2.exe"

echo "[release] Exportando preset 'Linux'..."
"${GODOT}" --headless --path "${ROOT}" --export-release "Linux" "${ROOT}/Releases/Apokelypse2.x86_64"

echo "[release] Gerando ZIPs padronizados em ${DIST}..."
rm -f "${DIST}/Apokelypse2-Windows.zip" "${DIST}/Apokelypse2-Linux.zip" "${DIST}/checksums.txt"

(cd "${ROOT}/Releases/Windows" && zip -q -9 "${DIST}/Apokelypse2-Windows.zip" Apokelypse2.exe)

LINUX_FILES=(Apokelypse2.x86_64 Apokelypse2.pck)
if [[ -f "${ROOT}/Releases/Apokelypse2.sh" ]]; then
	LINUX_FILES+=(Apokelypse2.sh)
fi
(cd "${ROOT}/Releases" && zip -q -9 "${DIST}/Apokelypse2-Linux.zip" "${LINUX_FILES[@]}")

echo "[release] Gerando checksums.txt (SHA-256)..."
(cd "${DIST}" && sha256sum Apokelypse2-Windows.zip Apokelypse2-Linux.zip > checksums.txt)

echo ""
echo "[release] Pacotes prontos em ${DIST}:"
ls -lh "${DIST}"
echo ""
echo "[release] Próximos passos para publicar:"
echo "  git add project.godot && git commit -m \"Release ${TAG}\" && git tag ${TAG} && git push origin main --tags"
echo "  gh release create ${TAG} \"${DIST}/Apokelypse2-Windows.zip\" \"${DIST}/Apokelypse2-Linux.zip\" \"${DIST}/checksums.txt\" --title \"Apokelypse 2 ${TAG}\" --generate-notes"
