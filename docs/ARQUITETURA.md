# NIGHTSHIFT: UNDERGROUND RUSH - Arquitetura Tecnica

Godot 4.x - GDScript apenas - 2D isometrico - 1280x720 (16:9) - alvo fliperama caseiro.

## 1. Decisao central: duas camadas de espaco

O jogo e 2D, mas separa fisica e imagem:

| Espaco | Conteudo | Onde vive |
|---|---|---|
| Plano (metros) | fisica, colisoes, posicao/velocidade, ruas | `World/Physics` |
| Tela (pixels isometricos) | chao, predios, carros, aderecos, marcadores | `World/Ground`, `World/Objects` |

A projecao ortografica isometrica esta centralizada em `Scripts/Systems/iso_space.gd`
(`IsoSpace`): yaw 45, pitch ~27, `SCALE = 20`. Nada mais calcula projecao.

- `Ground`: Node2D com o transform isometrico. Ruas, faixas, sombras de predios,
  pocas de luz, feixes de farol, marcas de pneu e marcadores de corrida/missao.
- `Objects`: Node2D com `y_sort_enabled`. Predios e carros em `IsoSpace.from_plan`,
  com altura real, entao um carro atras de um predio desaparece corretamente.
- `Physics`: CharacterBody2D/StaticBody2D invisiveis em coordenadas de plano.

## 2. Camera

`Scripts/Systems/chase_camera.gd` num Camera2D de tela.

- Segue a posicao de tela do carro com suavizacao exponencial, sem girar o cenario.
- Look-ahead na direcao da velocidade, com o carro abaixo do centro.
- Zoom adaptativo: `zoom_idle = 0.94` parado, `zoom_fast = 0.76` na velocidade maxima.
- Shake em colisao e tremor leve em derrapagem.
- Sem limites: a cidade e infinita e a camera acompanha o carro para sempre.
- Igual em exploracao, corrida e perseguicao.

## 3. Direcao visual e luz

`Scripts/Systems/day_light.gd` centraliza a ambientacao. O preset ativo e `DAY`;
`DUSK` e `NIGHT` ja existem para eventos futuros.

- Sol, direcao de sombra (alongada 1.55x), luz de fachada/telhado, vidro das janelas,
  chance de janela acesa, intensidade de postes/neon, tint da tela e nivel dos farois.
- `chunk_ground.gd`: asfalto, calcadas, guias, faixas de pedestre, cruzamentos,
  desgaste e sombras dos predios da quadra, tudo em um MultiMesh (1 draw call).
- `iso_building.gd`: fachadas diurnas por estilo (residencial, industrial, porto,
  centro, garagem) com janelas, faixas de vidro e telhados variados.
- Farois: halo no sprite + cone no chao (`car_ground_fx.gd`) com intensidade
  controlada por `DayLight.headlight_level()`; `H` liga/desliga com fade.

## 4. Conducao arcade

`Scripts/Vehicles/vehicle.gd` (CharacterBody2D) + `VehicleSpec` (.tres).

Cada passo decompoe a velocidade em longitudinal/lateral:

1. Motor acelera `v_long` ate `max_speed`; nitro multiplica aceleracao e teto.
2. Freio desacelera; abaixo de ~0.35 m/s entra em re.
3. Arrasto `v^2` + atrito de rolamento.
4. Adesao lateral `v_lat *= exp(-grip*dt)`; freio de mao usa `drift_grip`.
5. Direcao interpolada por velocidade, com autoridade proporcional e invertida em re.
   A autoridade usa a velocidade planar total, entao o carro ainda vira durante a derrapagem.
6. Freio de mao: +60% de giro, aderencia lateral muito baixa e teto de 58 graus;
   contra-esterco recupera aderencia. Sem freio de mao o teto e 22 graus.
7. Launch control (so no carro do jogador): freio + acelerador parado enchem
   `launch_charge` em 1,6 s; soltar o freio dispara `launch_timer` (ate 1,1 s de
   motor a 190%) com fumaca de pneu (`wheelspin`) e um pouco de nitro.
8. Rampa (`hit_ramp`): arco de altura proprio por ~0,6 s, mascara de colisao
   desligada no ar, sombra encolhendo e pouso com perda de aderencia; recarga de 0,7 s.
9. Recomposicao da velocidade e `move_and_slide`; parede usa resposta proporcional
   ao impacto + sinal `crashed`.

Todos os carros usam a camada 2 e colidem com o mundo e entre si (`collision_mask = 3`).
A colisao carro-a-carro e resolvida ao vivo (`_bounce_off_car`): impulso pela massa
(`length * width * 150`) e pela velocidade relativa no normal, restituicao 0,42 em
batidas fortes e 0,16 em encostos, separacao posicional curta e um giro extra quando
o toque e fora do centro. Cada par resolve o contato uma vez por frame fisico, entao
um NPC que bate no carro parado tambem o empurra. O sinal `hit_vehicle` continua
disparando para a policia e para os efeitos.

Sistemas acoplados:

- `CarFx`: chamas do escapamento no nitro (aditivas, pulsando), rastro luminoso,
  clarão de ativacao, fumaca nos pneus e halos dos farois.
- `CarGroundFx`: sombra, cone de farol e underglow no chao.
- `SkidMarks`: anel fixo de marcas de pneu.
- `speed_fx.gd`: linhas radiais azuladas durante o nitro, em CanvasLayer.
- `chase_camera.gd`: pequeno "kick" de zoom ao acionar o nitro.
- `DriftScorer`: pontos por tempo/angulo, multiplicador de sequencia, banco com atraso,
  perda da sequencia em batida. Regras exportadas no proprio node.

## 5. Mundo e mapa modular

O mapa e uma grade infinita de quadras de 120 m (`CityChunks`). Uma quadra e
construida apenas pelas suas coordenadas, entao voltar a um lugar mostra o mesmo
mundo. `Data/world_nightcity.json` guarda somente o spawn e o nome do distrito.

- `city_chunks.gd` gera a quadra (chao, predios, postes, arvores e colisoes) e
  mantem 25 quadras carregadas em raio de 2 chunks, com 1 quadra nova por frame.
- `chunk_ground.gd` desenha o chao e as sombras da quadra em um unico MultiMesh.
- Estilos: `residential`, `commercial`, `downtown`, `industrial`, `port`, `park`,
  `plaza`. Cada um tem paleta, altura e props proprios.
- Postes nos cantos de cada quadra; apagados de dia.
- Recursos de rua por celula (deterministicos, nunca na area de largada): `rotary`
  (ilha redonda com colisao), `bridge` (canal com deck leste-oeste e guarda-corpo),
  `ramp` (Area2D que chama `hit_ramp`) e `curve` (avenida em quarto de circulo
  ligando a avenida oeste a avenida sul, com predios nos tres cantos livres).
- `ground_feature.gd` desenha rotatoria, rampa e curva em poucos draw calls, dentro
  da camada de chao da celula.
- `world._process` esconde a cada 0.2 s os filhos de `Objects` fora da vista (+800 px).
- `city_chunks._cull_grounds` esconde o chao das quadras fora da camera.
- `traffic_manager.gd`: quatro carros civis em loop perto do jogador, com o mesmo
  `AiDriver` das corridas e velocidade reduzida.
- O mesmo build roda no editor (`@tool`) sem owner, entao a cena 2D mostra a cidade.

## 6. Corridas

`Scripts/Races/`:

- `race_event.gd`: modelo e catalogo de `Data/races.json`.
- `event_marker.gd`: marcador no chao; `race_gate.gd`: portao de checkpoint/chegada.
- `race_route.gd`: fita do percurso no chao (tracejado, chevrons de direcao e seta
  pulsante no proximo checkpoint), tambem desenhada no minimapa. Os marcadores de
  largada ficam ocultos enquanto a corrida esta ativa.
- `race_manager.gd`: estados FREE/COUNTDOWN/RUNNING/DONE, prompt, 3-2-1-GO,
  checkpoints sequenciais em raio de 24 m, voltas, cronometro, classificacao por
  progresso (volta + checkpoint + distancia ao proximo), rivais, resultados e
  recompensa proporcional ao lugar. Tempo recorde salvo por evento.
- `ai_driver.gd`: segue o percurso, freia em curva, desatola em re, `skill` por
  dificuldade e `loop_route` para patrulhas.
- `race_hud.gd`: prompt, contagem, painel ao vivo, resultados e toast.

Corridas atuais: circuito de 2 voltas, sprint ao porto, arrancada e contra o relogio.

## 7. Missoes

`Scripts/Missions/`:

- `mission.gd`: modelo e catalogo de `Data/missions.json`.
- `mission_marker.gd`: marcador por categoria (entrega, velocidade, drift, fuga, exploracao).
- `mission_manager.gd`: estados FREE/ACTIVE/DONE, objetivo no HUD, marcador de destino,
  condicoes por categoria, limite de tempo, recompensa, registro em
  `GameState.completed_missions` e auto-fechamento do resultado.

Categorias implementadas: entrega, velocidade sustentada, drift, fuga policial e
exploracao. Missoes concluidas ficam esmaecidas e nao reaparecem.

Missoes geradas: `_make_generated` cria ate 9 jobs por vez nos aneis de celulas ao
redor do carro (semente por coordenada, entao o mesmo canto sempre oferece o mesmo
job), descarta os que ficaram a mais de 5 chunks e ignora os ja concluidos. Cada job
nasce em uma esquina e recebe uma rota em L pelas avenidas (`_street_route`); o
minimapa desenha essa rota tracejada (`map_route`) na cor da missao (`route_tint`).

## 8. Policia

`Scripts/Police/`:

- `police_manager.gd`: nivel de procurado (0-5), patrulhas em loop, geracao de viaturas
  de perseguicao, carencia inicial, fuga apos 6 s longe (>150 m), multa e sinais
  `busted` / `escaped`. A perseguicao so comeca por missao ou quando o jogador
  bate em uma viatura (`hit_vehicle`); ver o jogador passar rapido nao basta.
- `bust_progress`: barra de "prendendo" (0-1). Enche quando uma viatura esta a menos
  de 14 m, mais rapido de perto e mais devagar se o carro estiver em movimento;
  esvazia ao se afastar. Cheia, prende o jogador (-R$ 200).
- `police_chaser.gd`: perseguicao pela malha de ruas (escolhe avenida e esquina),
  desatola em re.
- `Data/vehicles/police_interceptor.tres`: viatura branca/azul; `car_model.gd` desenha
  a barra de luz emissiva.

## 9. HUD e minimapa

- `hud.gd` + `hud_painter.gd`: velocimetro, marcha, nitro, dinheiro, reputacao,
  objetivo ativo, nivel de procurado, barra de prisao, drift e dicas de controle.
  O ponteiro e uma mola subamortecida (`_advance`): acelera suave, passa um pouco do
  valor e assenta, entao frear tambem aparece no movimento. A barra de launch
  (ambar -> verde "PRONTO" -> roxo ao disparar) fica acima do nitro.
- `minimap.gd` (radar): quadras pintadas por distrito e canais em agua, grade de
  ruas, rampas (triangulo ambar), rotatorias, avenidas curvas, marcadores de missao
  (losango), alvo pulsante, viaturas, rota tracejada da missao ativa e da corrida,
  rumo do carro e rodape com a distancia ao objetivo.
- `prompt_hub.gd`: prompt unico; corrida e missao pedem o texto e a mais proxima vence.
- `race_hud.gd` cobre contagem, painel, resultados e avisos.

## 10. Cenas e scripts

```
Scenes/Main/main.tscn            menu -> mundo
Scenes/World/night_city.tscn     mundo gerado (Ground, Objects, Physics, camera, HUD)
Scenes/Vehicles/player_car.tscn  CharacterBody2D + Vehicle
Scenes/UI/hud.tscn               HUD
Scenes/UI/main_menu.tscn         menu inicial
Scenes/UI/pause_menu.tscn        pausa
```

```
Scripts/Systems/   iso_space, chase_camera, day_light, drift_scorer, game_state, skid_marks, fx_textures
Scripts/Vehicles/  vehicle, vehicle_spec, car_model, car_visual, car_ground_fx, car_fx
Scripts/World/     world, city_chunks, chunk_ground, ground_feature, iso_building, street_pole, street_tree, traffic_manager
Scripts/Races/     race_event, race_manager, ai_driver, race_gate, event_marker, race_hud
Scripts/Missions/  mission, mission_manager, mission_marker
Scripts/Police/    police_manager, police_chaser
Scripts/UI/        hud, hud_painter, minimap, prompt_hub, speed_fx, menus
```

## 11. Dados

- `Data/world_nightcity.json`: spawn e nome do distrito; o mapa vem do gerador.
- `Data/vehicles/*.tres`: um `VehicleSpec` por carro (inclui policia).
- `Data/races.json`: id, nome, categoria, largada, heading, checkpoints, voltas,
  limite de tempo, dificuldade, oponentes, recompensas e reputacao minima.
- `Data/missions.json`: id, nome, categoria, descricao, inicio, destino, raio,
  tempo, alvo de velocidade/drift, calor policial e recompensas.
- Save em `user://nightshift_save.json`: dinheiro, reputacao, carro, carros possuidos,
  recordes por corrida e missoes concluidas.

## 12. Otimizacao

- Culling de objetos por vista a cada 0.2 s e de quadras de chao a cada 0.2 s.
- Chao da quadra: 1 MultiMesh (asfalto, calcada, faixas, cruzamento e sombras).
- Cada predio e um MultiMesh de quads: 1 draw call por predio.
- O carro inteiro e um MultiMesh de triangulos, com apenas faces visiveis ordenadas.
- Radar redesenhado a 20 Hz (o rumo do carro acompanha a direcao), com quadras e
  marcadores em MultiMesh (1 draw call cada) e rotas em um unico `draw_multiline`
  tracejado; medidores a 30 Hz.
- Marcas de pneu em anel fixo; particulas limitadas (escapamento e fumaça).
- Sem luzes dinamicas por veiculo: farois sao halo + cone desenhado.
- `gl_compatibility`, 1280x720, vinheta/tint em CanvasLayer barato.

## 13. Estado das etapas

| Etapa | Entrega | Estado |
|---|---|---|
| 1 | Fundacao, input, carro arcade, camera iso | entregue |
| 2 | Ruas, quarteiroes, predios, colisoes | entregue |
| 3 | Mapa 7x7, cinco distritos, minimapa, marcadores | entregue |
| 4 | Corridas, checkpoints, rivais, resultados, recompensas | entregue |
| 5 | Policia, procurado, perseguicao, fuga | entregue |
| 6 | Missoes, economia, reputacao, save | entregue |
| 7 | Cidade infinita por chunks + otimizacao de renderizacao | entregue |
| 8 | Ruas curvas/pontes/rampas/rotatorias, radar, missoes pelo mapa, launch control, colisao ao vivo | entregue |
| 9 | Garagem/personalizacao, audio, polimento final | pendente |

Regra do projeto: nao avancar de etapa sem validar a anterior em jogo.
