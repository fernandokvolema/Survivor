# GDD — [Nome provisório: "Ilha Sobrevivente"] 

> Jogo survivor 3D de coleta de recursos e montagem de base, com ondas de inimigos, crafting e progressão. Documento pensado para ser lido e executado por uma IA de código (Claude, Copilot, Cursor etc.): cada sistema tem regras objetivas, dados em JSON/tabelas e critérios de aceite.

---

## 1. Visão geral

- **Gênero:** Survivor 3D + coleta + construção de base (mistura de *Vampire Survivors*, *Valheim*, *Enshrouded* e *Rust*, em escala menor).
- **Plataforma inicial:** PC (Windows/Linux), depois Web (export HTML5) e Android.
- **Câmera:** terceira pessoa com ombro sobre o personagem, ou isométrica com rotação (escolha no protótipo; recomendado: terceira pessoa).
- **Sessão:** 15 a 25 minutos por run. Dia/noite a cada 3 minutos.
- **Objetivo da run:** sobreviver até o **Dia 10** (ou derrotar o **Boss Ninho** no Dia 10) para vencer.
- **Pilares de design:**
  1. Coletar → construir → defender (ciclo claro).
  2. Base é a arma: quanto mais bem construída, mais segura a run.
  3. Ondas legíveis: o jogador sempre sabe de onde vem a ameaça.

---

## 2. Stack técnica recomendada (tudo gratuito)

| Área | Ferramenta | Licença | Observação |
|---|---|---|---|
| Engine | **Godot 4.x** (GDScript) | MIT | Gratuita, open source, ótima para IA gerar código GDScript e cenas `.tscn` em texto. |
| Modelagem 3D | **Blender** | GPL | Árvores, rochas, itens, props. |
| Terreno | **Terrain3D** (addon Godot) | MIT | Terreno editável com pintura de texturas. Repo: github.com/TokisanGames/Terrain3D |
| Vegetação/props | **Proton Scatter** (addon Godot) | MIT | Espalha árvores, pedras e grama sobre o terreno. Repo: github.com/HungryProton/scatter |
| Árvores procedurais | **Sapling Tree Gen** (addon Blender) | GPL | Gera árvores paramétricas, exporta FBX/glTF. |
| Construção modular | **GridMap** (nativo Godot) | MIT | Paredes, pisos, tetos e telhados em grade. |
| Animação | **Mixamo** | Gratuito com conta Adobe | Animações de personagem e inimigos (idle, run, attack, die). |
| Áudio | **Freesound.org** (filtrar CC0) e **Sonniss GDC bundle** | CC0 / royalty-free | SFX de coleta, golpe, construção. |
| Controle de versão | **Git + GitHub** com **Git LFS** | Gratuito (1 GB LFS grátis) | Ver seção 12. |

---

## 3. Fontes de assets gratuitos (CC0 preferencialmente)

Use sempre a licença registrada em `LICENSES/` no repositório.

- **Kenney.nl** (CC0): *Survival Kit*, *Nature Kit*, *Fantasy Town Kit*, *Prototype Textures*, *Particle Pack*. Ótimo para protótipo e itens.
- **Quaternius** (quaternius.com, CC0): personagens, inimigos e props low poly, com versões animadas.
- **Poly Haven** (polyhaven.com, CC0): texturas PBR de terreno, madeira, pedra, telhado, modelos de rocha.
- **ambientCG** (ambientcg.com, CC0): materiais PBR (grama, terra, areia, concreto, metal).
- **OpenGameArt.org**: revise a licença de cada item (CC0, CC-BY, GPL).
- **Mixamo**: animações humanoides (rig compatível com Godot via importação FBX).
- **Sketchfab**: filtre por "Downloadable" + licença CC0 ou CC-BY.

---

## 4. Loop de jogo

```
Início da run
  └─> Dia (3 min): coletar recursos, construir, explorar, ativar estações
        └─> Anoitecer (aviso 20s antes): inimigos começam a surgir
              └─> Noite (1 min): ondas de inimigos; base sob ataque
                    └─> Amanhecer: recompensas, reparo automático parcial
                          └─> repete até Dia 10 ou morte
```

Ao morrer: o jogador perde itens da mochila (mantém 30% do inventário da base). A base persiste na run.

---

## 5. Personagem do jogador

**Atributos base:**

| Atributo | Valor inicial | Máximo (com upgrades) |
|---|---|---|
| Vida | 100 | 250 |
| Stamina | 100 | 200 |
| Velocidade de movimento | 5 m/s | 7.5 m/s |
| Velocidade de coleta | 1.0x | 2.0x |
| Dano corpo a corpo | 10 | 40 |
| Alcance de construção | 6 m | 12 m |
| Capacidade de mochila | 20 slots | 40 slots |

**Ações:** andar, correr (gasta stamina), pular, coletar (segurar E ou clique), atacar (clique), construir (Tab abre menu de construção), interagir (E), inventário (I), mapa (M).

**Estados:** normal, correndo, coletando, atacando, ferido (vida < 30%: animação e som de respiração), morto.

**Ferramentas (troca com 1–4):**
1. Machado: madeira (dano em árvores).
2. Picareta: pedra e minérios.
3. Foice: fibra e grama.
4. Arma (espada, arco, lança): combate.

---

## 6. Recursos

| Recurso | Fonte | Uso | Raridade |
|---|---|---|---|
| Madeira | Árvores (Machado) | Paredes, pisos, ferramentas | Comum |
| Pedra | Rochas (Picareta) | Muros, fundações, forja | Comum |
| Fibra | Grama alta (Foice) | Cordas, tetos de palha, curativos | Comum |
| Minério de ferro | Veios de ferro (Picareta) | Armas, armadilhas, portas | Incomum |
| Cristal | Cristais raros (Picareta, dia/noite) | Estações avançadas, upgrades | Raro |
| Carne | Inimigos pequenos, animais | Comida (cura) | Comum |
| Essência | Drop de inimigos noturnos | Upgrades de personagem | Raro |

**Regras de nó de recurso:**
- Árvore: 5 a 8 golpes de machado; dá 3–6 madeira e cai no chão (física simples).
- Rocha: 4 a 6 golpes de picareta; dá 2–5 pedra.
- Veio de ferro: 8 golpes; dá 2–4 minério. Respawn em 5 minutos.
- Grama: coleta instantânea, respawn em 60 s.
- Todos os nós respawnam após o amanhecer, exceto cristais (uma vez por run).

---

## 7. Inventário e crafting

- **Mochila:** grade 4x5 (20 slots) com empilhamento (madeira/pedra até 50 por slot).
- **Base:** baús de armazenamento compartilham itens com a mochila quando perto (raio de 10 m).
- **Crafting:** receitas em tabela (ver `data/recipes.json`). Exemplo:
  - Machado de pedra = 2 pedra + 1 madeira + 1 fibra.
  - Parede de madeira = 4 madeira.
  - Parede de pedra = 4 pedra.
  - Porta de madeira = 3 madeira + 1 fibra.
  - Armadilha de espinho = 3 madeira + 2 ferro.
  - Forja = 5 pedra + 3 ferro (desbloqueia armas).
  - Poção de cura = 1 carne + 2 fibra (fogueira).

---

## 8. Sistema de construção de base

### 8.1 Grade e peças
- Grid de **2 m × 2 m** para piso e **2 m × 2 m × 2 m** para paredes/tetos (GridMap do Godot, cell size 2).
- Modo construção: fantasma (wireframe azul = válido, vermelho = inválido), rotação com R, cancelar com Esc.

### 8.2 Peças
| Categoria | Peças | Material |
|---|---|---|
| Fundação | Piso, base de pedra | Madeira, pedra |
| Paredes | Parede inteira, meia-parede, janela, porta | Madeira, pedra, ferro |
| Tetos | Telhado inclinado, teto plano, telhado de palha | Madeira, fibra, pedra |
| Móveis | Cama, baú, bancada, fogueira, forja | Variados |
| Defesa | Torre de vigia, armadilha, muro de espinhos | Madeira, ferro |

### 8.3 Regras de validade
- Toda peça precisa de **suporte**: paredes sobre piso ou outra parede; teto precisa de parede ou viga em 3 lados.
- Sem fundação no chão, peça não pode ser colocada.
- **Vedação:** a base é "fechada" se não houver brechas no perímetro (flood fill na grade). Base fechada dá bônus de defesa e reparo passivo.
- Limite de **400 peças** por base (performance).

### 8.4 Durabilidade
- Cada peça tem vida. Madeira 200, pedra 500, ferro 800.
- Peças danificadas podem ser reparadas com o mesmo material (50% do custo).
- Quando destruída, deixa 50% do material.

### 8.5 Terreno
- Base deve estar em **solo plano** (inclinação máxima 20°, verificada por raycast). Terrain3D permite aplanar área ao colocar fundação (ação "nivelar").

---

## 9. Mundo e terreno

- **Tamanho:** ilha de 800 m × 800 m (Terrain3D, região 1024 px de heightmap).
- **Biomas:** 4 zonas concêntricas:
  1. **Praia** (bordas): areia, pedras pequenas, recursos básicos.
  2. **Floresta** (anel médio): árvores densas, grama, fibra, madeira.
  3. **Pântano** (norte): água rasa, cogumelos, inimigos lentos.
  4. **Montanha** (centro): rochas, ferro, cristais, inimigos fortes.
- **Vegetação:** Proton Scatter com regras por bioma (densidade, escala, rotação aleatória, alinhamento à normal do terreno).
- **Ciclo dia/noite:** luz direcional com rotação, céu procedural (Godot Sky), fog aumenta à noite.
- **Água:** plano com shader simples (ondas por UV scrolling).

### 9.1 Geração de árvores (Sapling + Blender)
- Gerar 5 variações de árvore por tipo (pinheiro, carvalho, palmeira).
- Tronco com LOD: 3 níveis (alto, médio, baixo), trocados por distância (20 m, 60 m).
- Exportar como `.glb` para `assets/models/trees/`.

---

## 10. Inimigos

### 10.1 Tipos
| Inimigo | Aparece | Vida | Dano | Velocidade | Comportamento |
|---|---|---|---|---|---|
| **Slime** | Dia e noite | 20 | 5 | 2.5 m/s | Persegue; ignora base; drop: gosma |
| **Esqueleto** | Noite | 60 | 12 | 3.5 m/s | Ataque corpo a corpo; ataca paredes se bloqueado |
| **Lobo** | Noite (dia 1–5) | 40 | 10 | 6 m/s | Rápido, ataca em grupo de 3–6 |
| **Arqueiro** | Noite (dia 4+) | 50 | 15 (à distância) | 3 m/s | Mantém distância, atira em peças da base |
| **Golem de pedra** | Noite (dia 7+) | 300 | 30 | 2 m/s | Quebra paredes; lento |
| **Tanque (Ogro)** | Dia 9+, elite | 600 | 40 | 2.5 m/s | Ataque em área; dropa ferro |
| **Boss Ninho** | Dia 10 | 2500 | 50 / 25 AoE | variável | 3 fases: solta slimes, investe, invoca esqueletos |

### 10.2 IA (máquina de estados)
Estados: `Idle` → `Patrol` → `Chase` → `Attack` → `Stunned` → `Dead`.
- **Visão:** cone de 90°, alcance 15 m. Ouve barulho de construção/combate (raio 20 m).
- **Alvo:** prioridade: jogador próximo > peça de base que bloqueia o caminho > peça mais próxima.
- **Navegação:** NavigationRegion3D do Godot (Navigation Agent 3D). Recalcular rota a cada 0.5 s. Peças da base são obstáculos dinâmicos (NavigationObstacle3D).
- **Pathfinding falhou (base fechada):** inimigo ataca a parede mais próxima do caminho.

### 10.3 Spawn
- Spawners de noite nos limites da ilha (pontos marcados com `EnemySpawnPoint`).
- Quantidade por noite: `2 + dia * 1.5` inimigos, com limite de 60 simultâneos.
- Pesos de spawn por dia: definidos em `data/waves.json`.

### 10.4 Drops
- Slime: 1 gosma (5%: cristal).
- Esqueleto: 1–2 pedra/fibra + 20% ferro.
- Lobo: 1 carne.
- Golem: 3–5 pedra + 2 ferro.
- Ogro: 3 ferro + 1 essência.

---

## 11. Progressão

### 11.1 Dentro da run
- **Nível do jogador:** XP por inimigo e recurso. Cada nível dá escolha de 1 de 3 melhorias (estilo Vampire Survivors): +dano, +vida, +velocidade de coleta, nova receita, nova arma.
- **Tech tree da base:** estações desbloqueiam receitas (Mesa → Forja → Laboratório de Cristal → Torre Avançada).

### 11.2 Meta-progressão (entre runs, opcional, v2)
- Essência acumulada desbloqueia personagens e biomas.

---

## 12. Git e organização do repositório

### 12.1 Repositório principal
```
survivor-base-3d/
├── .gitignore              # ignora .godot/, export/, *.import temporários
├── .gitattributes          # configura Git LFS para *.glb, *.png, *.wav, *.ogg, *.blend
├── README.md               # como rodar o projeto
├── GDD.md                  # este documento (sempre atualizado)
├── LICENSES/               # licenças dos assets de terceiros
├── addons/                 # Terrain3D, Proton Scatter (via submódulo ou cópia)
├── assets/
│   ├── models/             # .glb exportados (trees, props, enemies, items)
│   ├── textures/           # PBR (Poly Haven, ambientCG)
│   ├── audio/
│   ├── animations/
│   └── ui/
├── data/                   # JSON com regras (IA lê e edita daqui)
│   ├── items.json
│   ├── recipes.json
│   ├── enemies.json
│   ├── waves.json
│   ├── building_pieces.json
│   └── biomes.json
├── scenes/
│   ├── main.tscn
│   ├── world/
│   ├── player/
│   ├── enemies/
│   ├── building/
│   └── ui/
├── scripts/
│   ├── player/
│   ├── enemies/
│   ├── building/
│   ├── inventory/
│   ├── world/
│   ├── autoload/           # GameState, EventBus, SaveSystem
│   └── utils/
├── tests/                  # GUT (Godot Unit Test), testes de receita e grade
└── tools/                  # scripts de geração (ex.: gerar receitas, validar JSON)
```

### 12.2 Git
- **Git LFS** para binários (modelos, texturas, áudio). Free tier do GitHub: 1 GB de armazenamento e 1 GB/mês de banda; se passar, usar Git LFS apenas para `.blend` e `.glb` finais.
- **Branches:** `main` (estável), `dev` (integração), `feat/<sistema>` (ex.: `feat/building-grid`).
- **Commits:** Conventional Commits em português ou inglês, consistente. Ex.: `feat(building): adiciona validação de suporte de parede`.
- **Tags:** `v0.1-prototipo`, `v0.2-vertical-slice`, `v1.0`.
- **Pull requests:** cada sistema da seção 13 vira um PR, com checklist de aceite.
- **Repositórios de referência (estudar, copiar padrões):**
  - `godotengine/godot-demo-projects` (exemplos oficiais em GDScript).
  - `TokisanGames/Terrain3D` (terreno).
  - `HungryProton/scatter` (vegetação).
  - `GUT` (Godot Unit Test) para testes.
  - Procurar no GitHub por `godot 4 survival`, `godot base building`, `godot grid building` para exemplos open source (verifique a licença de cada um antes de copiar código).

### 12.3 Convenções para a IA
- Um arquivo `CLAUDE.md` (ou `AGENTS.md`) na raiz, com: estrutura, convenções de nomes (snake_case em arquivos e variáveis GDScript, PascalCase em classes), regras de dados (sempre ler `data/`, nunca hardcode de número de balanceamento), e checklist antes de commit.

---

## 13. Roadmap de desenvolvimento (para IA executar em ordem)

Cada etapa tem um **critério de aceite**. A IA só avança quando o critério passa.

| Etapa | Entrega | Critério de aceite |
|---|---|---|
| **0. Setup** | Projeto Godot 4, git, LFS, estrutura de pastas, GUT | `godot --headless` roda sem erro; teste de exemplo passa |
| **1. Jogador** | Movimento 3D, câmera de ombro, pulo, stamina | Anda em terreno plano e em rampa; câmera não atravessa paredes |
| **2. Mundo** | Terrain3D com heightmap, Proton Scatter com árvores e pedras | Ilha gerada; 60 FPS no PC médio com 2000 instâncias |
| **3. Coleta** | Nós de árvore/rocha/grama, ferramentas, drops físicos | Golpe com machado gera madeira; drop cai e pode ser coletado |
| **4. Inventário** | Grade, empilhamento, persistência na run | Itens somam até limite; troca de slots funciona |
| **5. Crafting** | Receitas via `recipes.json`, UI | Receita sem material é bloqueada; com material cria o item |
| **6. Construção** | GridMap, fantasma, rotação, validade de suporte | Parede sem suporte não pode ser colocada; grade alinhada |
| **7. Vedação e durabilidade** | Flood fill de base fechada, reparo | Base aberta não dá bônus; peça destruída solta material |
| **8. Inimigos básicos** | Slime e esqueleto com máquina de estados e NavMesh | Slime persegue; esqueleto ataca parede se bloqueado |
| **9. Dia/noite e ondas** | Ciclo de 6 min, spawns por `waves.json` | Noite começa com aviso; número de inimigos segue a fórmula |
| **10. Mais inimigos** | Lobo, arqueiro, golem, ogro | Cada tipo segue a tabela da seção 10.1 |
| **11. Progressão** | XP, escolha de upgrade, tech tree | Level up mostra 3 opções; upgrade aplica o efeito |
| **12. Boss** | Boss Ninho em 3 fases | Fase muda em 75%, 50%, 25% de vida |
| **13. Polimento** | Áudio, partículas, UI final, menu, save | Vertical slice jogável do início ao boss |
| **14. Exportação** | Build Windows e Web (HTML5) | Build roda fora do editor |

---

## 14. Interface (UI)

- **HUD:** barra de vida, stamina, hotbar (1–4), contador de dia e hora, minimapa simples (desenhado com viewport).
- **Menus:** inventário (I), crafting (C), construção (Tab), mapa (M), pausa (Esc).
- **Feedback:** números de dano flutuantes, ícone de recurso ao coletar, aviso de anoitecer, alerta quando base é atacada.
- **Acessibilidade:** tamanho de fonte ajustável, daltonismo (cores de validade com ícone além de cor), legenda de SFX.

---

## 15. Áudio e arte (diretrizes)

- **Estilo visual:** low poly estilizado, paleta quente de dia e fria de noite.
- **Cores:** verde-musgo, marrom madeira, cinza pedra, azul-noite. Vermelho só para perigo.
- **Música:** loop ambiente (dia), tensão (noite), boss (fase 3).
- **SFX:** golpe em madeira/pedra diferente; colocação de peça com "clique" de encaixe; alerta de noite.

---

## 16. Dados (exemplos para `data/`)

**`data/items.json`**
```json
[
  { "id": "wood", "name": "Madeira", "stack": 50, "category": "resource" },
  { "id": "stone", "name": "Pedra", "stack": 50, "category": "resource" },
  { "id": "fiber", "name": "Fibra", "stack": 50, "category": "resource" },
  { "id": "iron_ore", "name": "Minério de ferro", "stack": 30, "category": "resource" },
  { "id": "axe_stone", "name": "Machado de pedra", "stack": 1, "category": "tool", "tool_type": "axe", "damage_to_trees": 8 }
]
```

**`data/recipes.json`**
```json
[
  { "id": "wall_wood", "output": "building_wall_wood", "output_count": 1, "inputs": { "wood": 4 }, "station": null },
  { "id": "axe_stone", "output": "axe_stone", "output_count": 1, "inputs": { "stone": 2, "wood": 1, "fiber": 1 }, "station": null }
]
```

**`data/enemies.json`**
```json
[
  { "id": "slime", "hp": 20, "damage": 5, "speed": 2.5, "spawn": ["day", "night"], "drops": [{ "item": "slime_goo", "chance": 1.0 }] },
  { "id": "skeleton", "hp": 60, "damage": 12, "speed": 3.5, "spawn": ["night"], "min_day": 1, "drops": [{ "item": "stone", "chance": 0.8, "count": [1, 2] }] }
]
```

---

## 17. Prompts de execução para IA (modelo)

Use uma etapa por vez. Exemplo:

> Leia `GDD.md` seção 13, etapa 6 (Construção). Implemente em `scripts/building/` o sistema de grade com GridMap (cell size 2). Regras: seção 8.3. Escreva testes GUT em `tests/building/` para validade de suporte. Rode os testes com `godot --headless`. Não altere `data/` sem registrar o motivo no commit. Ao final, atualize o GDD se alguma regra mudar.

---

## 18. Riscos e mitigação

| Risco | Mitigação |
|---|---|
| Performance com muitas árvores | Proton Scatter com LOD e instancing; MultiMesh |
| IA cria código inconsistente | `CLAUDE.md`, testes GUT, etapas pequenas, `data/` como fonte de verdade |
| Pathfinding com base fechada | Fallback: inimigo ataca a parede mais próxima |
| Escopo grande | Vertical slice na etapa 13; cortar Boss e meta-progressão se necessário |
| Licenças de assets | Pasta `LICENSES/`, preferir CC0, checar antes de commitar |
| Repositório pesado | Git LFS e `.gitignore` estrito; não versionar `.godot/` |

---

## 19. Glossário

- **GridMap:** nó do Godot para peças em grade 3D.
- **NavMesh:** malha de navegação usada pela IA dos inimigos.
- **Flood fill:** algoritmo que checa se a base está fechada.
- **LOD:** nível de detalhe por distância.
- **PBR:** material com albedo, normal, roughness, etc.
