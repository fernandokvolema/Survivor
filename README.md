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
```

## Estrutura

```
addons/      gut · proton_scatter · terrain_3d
data/        itens, receitas, inimigos, ondas, peças de construção, biomas (fonte da verdade)
scenes/      main.tscn + world/player/enemies/building/ui
scripts/     player, enemies, building, inventory, world, autoload (EventBus/GameState/SaveSystem)
tests/       testes GUT (test_data, test_game_state)
tools/       validate_json.py
LICENSES/    registro de licenças de assets de terceiros
```

## Roadmap (GDD §13)

| Etapa | Status |
|---|---|
| 0. Setup (projeto, addons, testes) | ✅ |
| 1–14. jogador, mundo, coleta, inventário, crafting, construção, inimigos, ondas, boss, polimento, export | ⏳ |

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
