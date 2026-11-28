# Ilha Sobrevivente — Convenções para Agentes de IA

> GDD completo em [GDD.md](GDD.md). Estrutura do projeto na seção 12 do GDD.

## O que é este projeto

Jogo survivor 3D em **Godot 4.7** (GDScript): coleta de recursos → construção de base → defesa de ondas. Vitória ao sobreviver até o Dia 10 / derrotar o Boss Ninho.

## Estrutura

```
addons/            # gut (testes), proton_scatter (vegetação), terrain_3d (terreno)
assets/            # models, textures, audio, animations, ui (binários via Git LFS quando disponível)
data/              # FONTE DE VERDADE do balanceamento (JSON)
scenes/            # .tscn (world, player, enemies, building, ui)
scripts/           # .gd (player, enemies, building, inventory, world, autoload, utils)
tests/             # testes GUT (prefixo test_)
tools/             # scripts utilitários (validação de JSON etc.)
LICENSES/          # licenças de assets de terceiros (obrigatório antes de commitar asset)
GDD.md             # documento de design (sempre atualizado)
```

## Convenções

- **Arquivos e variáveis:** `snake_case`. **Classes:** `PascalCase`. **Sinais:** `verbo_no_passado` (ex.: `piece_destroyed`).
- **Nunca hardcode números de balanceamento** (dano, vida, custo, tempo, chance). Tudo em `data/*.json`, lido via `GameState`.
- Um sistema por arquivo/PR; seguir o roadmap da seção 13 do GDD **em ordem** — só avance quando o critério de aceite passar.
- Comentário no topo de cada script: o que é + referência do GDD (ex.: `## Máquina de estados do inimigo (GDD §10.2)`).
- Sinais globais só via `EventBus`. Estado de run só via `GameState`. Save só via `SaveSystem`.

## Testes (GUT)

```bash
# headless (sem editor):
godot --headless --path . -s addons/gut/gut_cmdln.gd -gexit
```

- Testes em `tests/test_*.gd` herdam de `GutTest`.
- Antes de commitar: rodar os testes + `python3 tools/validate_json.py`.
- Dados novos em `data/` **sempre** ganham teste em `tests/test_data.gd`.

## Checklist antes de commit

1. `python3 tools/validate_json.py` passa.
2. `godot --headless --path . -s addons/gut/gut_cmdln.gd -gexit` passa.
3. `godot --headless --path . --quit-after 60 scenes/main.tscn` sem erros no stderr.
4. Nenhum número de balanceamento hardcoded em `.gd`.
5. Assets de terceiros com licença registrada em `LICENSES/`.
6. Mensagem de commit em Conventional Commits (pt-BR), ex.: `feat(building): adiciona validação de suporte de parede`.

## Git LFS

O `.gitattributes` já marca binários (`.glb`, `.png`, `.wav`, `.so`…). Para ativar o LFS (obrigatório quando os assets chegarem):

```bash
git lfs install
# então descomentar as linhas filter=lfs no .gitattributes
```

Neste sandbox o `git-lfs` não está disponível (apt bloqueado) — binários pequenos (< 100 MB) vão por git normal.

## Mundo (Etapa 2)

- Ilha **procedural** em `scripts/world/island_generator.gd` (classe `IslandGenerator`): altura, biomas e scatter de props — tudo determinístico por seed e parametrizado por `data/biomes.json` → `generation`.
- Motivo: Terrain3D é GDExtension sem build Web (sem Emscripten aqui) e o jogo é visto via export Web. Addons seguem instalados para uso no editor.
- Props são **MultiMesh** (~2.000 instâncias): nunca instanciar MeshInstance3D um a um.
- Regras de teste: qualquer mudança em `generation` mantém os testes de `tests/test_island.gd` (determinismo, spawn plano, zonas, 80% dos counts).
- **Winding (crítico — já causou bug de ilha invisível/personagem atravessando):** no Godot a **front face é o winding horário** vista de fora, logo `front = −(right-hand)`. Windings escritos com a regra da mão direita (CCW/OpenGL) ficam invertidos: render backface-culled por cima e colisão de face única só funciona de baixo. Ao emitir triângulos na mão, derivar o sinal de `front = −((v1−v0)×(v2−v0))`. `generate_normals()` usa `Plane(v0,v1,v2)` (CLOCKWISE) e, com `smooth_group` default `0`, **suaviza** por posição — para normais por face (flat, o estilo do jogo) chamar `st.set_smooth_group(-1)` logo após `begin()`. Validação: `tools/probe_front.gd` (fronts) e `tools/probe_winding.gd` (raios + queda); regressão em `tests/test_island.gd`.

## Addons e patches locais

- `addons/terrain_3d` veio da tag `v1.1.0-stable` + `.so` compilado via `tools/build_terrain3d.sh`.
- **PATCH aplicado (não remover ao atualizar):** `src/double_slider.gd` e `src/asset_dock_45.gd` usam fallback para as settings renomeadas no Godot 4.7 (`interface/editor/appearance/*`, `interface/editor/display/*`), senão o plugin quebra em instalações novas.
- `addons/proton_scatter` sem `demos/` (removido para economizar 12 MB).

## Ambiente de build do motor (sandbox)

O binário do Godot fica em `.tools/godot` (gitignored), compilado a partir da fonte porque os downloads de release do GitHub estão bloqueados aqui. Para regenerar: ver README.md.

- Ruído conhecido neste sandbox: `ERROR: Godot was compiled without fontconfig...` — é limitação do build custom (sem libs de sistema), **não** é erro do projeto. Builds oficiais do Godot não mostram isso.
