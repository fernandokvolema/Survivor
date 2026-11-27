# Ilha Sobrevivente (Survivor Base 3D)

Jogo **survivor 3D** de coleta de recursos, montagem de base e ondas de inimigos — *Vampire Survivors* × *Valheim* em escala menor. Feito em **Godot 4.7 (GDScript)**.

📄 **Design completo:** [GDD.md](GDD.md) · 🤖 **Convenções para IA:** [CLAUDE.md](CLAUDE.md)

## Requisitos

- Godot **4.7.x** (editor normal na sua máquina; binário local em `.tools/godot` neste ambiente).
- Sem dependências externas para rodar testes: os addons (`gut`, `proton_scatter`, `terrain_3d`) já estão em `addons/`.

## Como rodar

```bash
# Editor gráfico:
godot -e --path .

# Rodar o jogo (cena principal de teste):
godot --path .

# Importar/recursos headless (CI):
godot --headless --path . --import

# Testes GUT (headless):
godot --headless --path . -s addons/gut/gut_cmdln.gd -gexit

# Validar data/*.json sem Godot:
python3 tools/validate_json.py

# Exportar para Web/HTML5 (requer export templates 4.7.2 instalados):
godot --headless --path . --export-release "Web" build/web/index.html
```

### ▶ Jogar no navegador

```bash
godot --headless --path . --export-release "Web" build/web/index.html
python3 tools/project_viewer.py 8000   # abre em http://localhost:8000 → botão ▶ JOGAR
```

Controles: **WASD** mover · **Shift** correr (gasta stamina) · **Espaço** pular ·
**Clique** na tela captura o mouse (olhar) e ataca com a espada · **Esc** solta o mouse.
O visualizador também tem um **preview ao vivo** na barra lateral esquerda (iframe do jogo).

## Estrutura

```
addons/      gut · proton_scatter · terrain_3d
data/        itens, receitas, inimigos, ondas, peças de construção, biomas (fonte da verdade)
scenes/      main.tscn + world/player/enemies/building/ui
scripts/     player, enemies, building, inventory, world, autoload (EventBus/GameState/SaveSystem)
tests/       testes GUT (test_data, test_game_state)
tools/       validate_json.py · build_terrain3d.sh · project_viewer.py (visualizador+jogo)
LICENSES/    registro de licenças de assets de terceiros
```

## Roadmap (GDD §13)

| Etapa | Status |
|---|---|
| 0. Setup (projeto, addons, testes) | ✅ |
| 1. Jogador (movimento, câmera de ombro, pulo, stamina, HUD) | ✅ |
| 2. Mundo (ilha procedural 800 m, 4 biomas, ~2.000 props em MultiMesh, água) | ✅ |
| Exportação Web (HTML5) — build jogável no navegador | ✅ |
| 3–14. coleta, inventário, crafting, construção, inimigos, ondas, boss, polimento | ⏳ |

> **Nota (Etapa 2):** o GDD sugere Terrain3D + Proton Scatter, mas o Terrain3D é
> GDExtension sem build Web (exige Emscripten) e o scatter é ferramenta de editor.
> Como o jogo é visualizado via export Web, a ilha é gerada **proceduralmente em
> GDScript** (`scripts/world/island_generator.gd`) com os parâmetros de
> `data/biomes.json` → `generation`. Os addons seguem instalados para uso no editor.

## Notas de ambiente (sandbox)

Este checkout roda num sandbox sem acesso aos CDNs de release do GitHub, então o Godot **4.7.2** foi compilado a partir da fonte oficial e fica em `.tools/godot` (ignorado pelo git):

```bash
# regenerar o binário (se apagado):
export PATH="$PWD/.tools/bin:$HOME/.local/bin:$PATH"   # inclui stub de pkg-config
cd .tools/src/godot-4.7.2-stable
scons platform=linuxbsd target=editor x11=no wayland=no libdecor=no \
  alsa=no pulseaudio=no dbus=no speechd=no fontconfig=no udev=no \
  sdl=no accesskit=no debug_symbols=no -j$(nproc)
```

`Terrain3D` é GDExtension: o `.so` é gerado em `addons/terrain_3d/bin/` (ver `tools/build_terrain3d.sh`).

## Licença

Código do projeto: a definir. Assets de terceiros: ver [LICENSES/](LICENSES/).
