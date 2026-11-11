# NIGHTSHIFT: UNDERGROUND RUSH — Arquitetura Técnica

Godot 4.x · GDScript apenas · 2D isométrico · 1280x720 (16:9) · alvo fliperama caseiro.

---

## 1. Decisão central: duas camadas de espaço

O jogo é **2D**, mas separa fisica e imagem:

| Espaço | Conteúdo | Onde vive |
|---|---|---|
| **Plano** (metros) | física, colisões, posição/velocidade dos carros, rede de ruas | `World/Physics` |
| **Tela** (pixels isométricos) | tudo o que é desenhado: chão, prédios, carros, adereços | `World/Ground`, `World/Objects` |

A projeção é **ortográfica isométrica 2:1** (yaw 45°, pitch ~30°), centralizada em
`Scripts/Systems/iso_space.gd` (`IsoSpace`). Nada mais no projeto calcula projeção.

```
screen.x = (plan.x - plan.y) * 0.7071 * SCALE
screen.y = (plan.x + plan.y) * 0.3535 * SCALE - altura * 0.8660 * SCALE
```

- `Ground`: `Node2D` com o transform isométrico aplicado. Desenhar um retângulo em
  coordenadas de plano ali já sai como losango no chão. Ruas, faixas, poças, sombras,
  feixes de farol, marcas de pneu e poças de luz vivem aqui.
- `Objects`: `Node2D` com `y_sort_enabled = true` em espaço de tela (sem squash).
  Prédios e carros se posicionam em `IsoSpace.from_plan(...)` e desenham volume com
  altura real, então se ocultam corretamente (um carro atrás de um prédio desaparece).
- `Physics`: corpos `CharacterBody2D`/`StaticBody2D` em coordenadas de plano, invisíveis.

**Por que não um `Node2D` com `scale(1, 0.5)` no mundo inteiro?** Porque isso achataria
os carros e prédios. A separação acima mantém a leitura isométrica nos volumes.

## 2. Sistema de câmera

`Scripts/Systems/chase_camera.gd` em um `Camera2D` em espaço de tela.

- Segue a posição de tela do carro com suavização exponencial (`1 - exp(-k*dt)`), sem girar o cenário.
- *Look-ahead*: desloca o alvo na direção da velocidade (até ~22% da velocidade de tela), priorizando a estrada à frente.
- *Bias* vertical: câmera fica acima do carro, deixando-o abaixo do centro.
- *Zoom adaptativo*: 1.0 parado → ~0.86 na velocidade máxima.
- *Shake* por colisão (decaimento rápido) e leve tremor em derrapagem.
- Limites (`limit_*`) derivados dos cantos do mapa projetados: nunca aparece vazio.
- Funciona igual em exploração e corrida (não depende de estado de corrida).

## 3. Condução arcade

`Scripts/Vehicles/vehicle.gd` (`Vehicle extends CharacterBody2D`), parâmetros em
`VehicleSpec` (`.tres` em `Data/vehicles/`).

Cada passo de física decompõe a velocidade em longitudinal/lateral:

1. Motor acelera a componente longitudinal; limitador em `max_speed`.
2. Freio desacelera; abaixo de ~0,2 m/s entra em ré até `reverse_max_speed`.
3. Arrasto aerodinâmico (`v²`) + atrito de rolamento.
4. Adesão lateral: `v_lat *= exp(-grip*dt)`; freio de mão troca `grip` por `drift_grip`.
5. Direção: taxa de giro interpolada entre baixa e alta velocidade, com autoridade
   proporcional à velocidade (não gira parado) e invertida em ré.
6. Recomposição `velocity = forward*v_long + right*v_lat` e `move_and_slide()`.

Derrapagem emerge da diferença entre rumo do carro e vetor velocidade (não é scriptada).
Colisões: `get_slide_collision(i)` → reflexão com restituição 0.25, sinal `crashed(strength)`.

Travas de jogabilidade validadas em jogo (telemetria própria):
- **Teto de ângulo de derrapagem** (50° com freio de mão, 17° sem): sem ele o sinal da
  direção invertia e o carro girava até parar. Com o teto, a derrapagem mantém a
  velocidade e o pneu deixa marca contínua.
- **Colisão proporcional**: só perde velocidade proporcionalmente ao quanto bateu de
  frente; raspão em parede continua deslizando.

## 4. Estrutura de cenas

```
Scenes/Main/main.tscn            Menu principal -> mundo
Scenes/World/night_city.tscn     Mundo da cidade (monta camadas, cidade, player, câmera, HUD)
Scenes/Vehicles/player_car.tscn  CharacterBody2D + Vehicle
Scenes/UI/hud.tscn               HUD (velocímetro, marcha, nitro, dinheiro, reputação)
Scenes/UI/main_menu.tscn         Menu inicial
Scenes/UI/pause_menu.tscn        Pausa
```

## 5. Estrutura de scripts

```
Scripts/Systems/iso_space.gd      Projeção isométrica (única fonte de verdade)
Scripts/Systems/game_state.gd     Autoload: dinheiro, reputação, garagem, save/load JSON
Scripts/Systems/chase_camera.gd   Câmera semi-fixa adaptativa
Scripts/Systems/skid_marks.gd     Marcas de derrapagem em anel limitado
Scripts/Vehicles/vehicle_spec.gd  Resource de desempenho/visual do carro
Scripts/Vehicles/vehicle.gd       Física arcade + input
Scripts/Vehicles/car_model.gd     Geometria low-poly isométrica do carro (faces 3D)
Scripts/Vehicles/car_visual.gd    Projeção, sombreamento e desenho do carro
Scripts/Vehicles/car_ground_fx.gd Sombra, feixes de farol, underglow no chão
Scripts/World/city_builder.gd     Constrói cidade a partir de Data/world_nightcity.json
Scripts/World/iso_building.gd     Desenha um prédio isométrico (faces visíveis + janelas + neon)
Scripts/World/props.gd            Postes, poças de luz, adereços de rua
Scripts/World/world.gd            Orquestra o mundo
Scripts/UI/hud.gd, main_menu.gd, pause_menu.gd
Scripts/Main/main.gd              Fluxo de telas
```

## 6. Dados (modularidade)

- `Data/world_nightcity.json`: avenidas, blocos, estilos de bairro, spawn. Adicionar
  uma rua/bairro = editar JSON; nenhum código novo.
- `Data/vehicles/*.tres`: cada carro é um `VehicleSpec`. Novo carro = novo `.tres`.

## 7. Direção de arte (provisória, consistente)

- Paleta: `#08090d` (preto), `#1b1e26` (grafite), `#c8102e`/`#ff2d55` (vermelho),
  `#f2f4f8` (branco), `#2f6bff` (azul neon), `#a44bff` (roxo).
- Volume por polígonos facetados com luz fixa (sem textura) — mesma perspectiva em
  carros, prédios e postes. Zero mistura de perspectivas.
- Neon por quads emissivos + halos translúcidos; poças de luz por gradiente radial aditivo.
- Assets finais futuros (sprites isométricos e áudio) entram em `Assets/`, substituindo
  desenho procedural sem mudar a lógica.

## 8. Otimização

- Geometria estática desenhada uma vez (`_draw` cacheado): ruas, prédios, postes.
- Só faces visíveis são geradas nos carros (culling por normal + ordenação por profundidade).
- Marcas de pneu em anel fixo (300).
- `gl_compatibility`, 1280x720, sem pós-processamento: vinheta e tint em `CanvasLayer` barato.

## 9. Plano de execução

| Etapa | Entrega | Estado |
|---|---|---|
| 1 | Fundação, input, carro arcade, câmera iso | entregue no protótipo |
| 2 | Ruas, quarteirões, prédios, colisões, área explorável | entregue (centro da Night City) |
| 3 | Expansão do mapa, tráfego NPC, marcadores de evento, minimapa | pendente |
| 4 | Corridas (largada, checkpoints, adversários, timer, resultados) | pendente |
| 5 | Polícia, níveis de procurado, fuga | pendente |
| 6 | Garagem, upgrades, economia, reputação, save | base de economia/save pronta |
| 7 | Áudio, efeitos, animações, polimento, otimização fina | pendente |

Regra do projeto: não avançar de etapa sem validar a anterior em jogo.
