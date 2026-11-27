#!/usr/bin/env bash
# Compila o addon Terrain3D (GDExtension) e instala o .so em addons/terrain_3d/bin/.
# Uso: bash tools/build_terrain3d.sh [target]
#   target: editor (padrão) | template_debug | template_release
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TARGET="${1:-editor}"
SRC="$ROOT/.tools/src/Terrain3D-1.1.0-stable"
OUT_BIN="$ROOT/addons/terrain_3d/bin"

if [[ ! -d "$SRC" ]]; then
  echo "Fonte do Terrain3D não encontrada em $SRC" >&2
  echo "Baixe: https://codeload.github.com/TokisanGames/Terrain3D/tar.gz/refs/tags/v1.1.0-stable" >&2
  exit 1
fi
if [[ ! -f "$SRC/godot-cpp/SConstruct" ]]; then
  echo "godot-cpp ausente em $SRC/godot-cpp (submodule) — clonar lá antes." >&2
  exit 1
fi

export PATH="$ROOT/.tools/bin:${HOME}/.local/bin:${PATH}"  # stub pkg-config + scons

cd "$SRC"
scons target="$TARGET" -j"$(nproc)"

mkdir -p "$OUT_BIN"
cp -v "$SRC"/project/addons/terrain_3d/bin/libterrain.* "$OUT_BIN"/ 2>/dev/null || true
echo "✓ Terrain3D ($TARGET) instalado em $OUT_BIN"
