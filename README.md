# NIGHTSHIFT: UNDERGROUND RUSH

Corrida arcade 2D isometrica com mundo aberto diurno. Godot 4 + GDScript.

## Rodar

Abra o projeto no Summer/Godot e pressione Play (F5). O jogo abre no menu;
`JOGAR` entra na Night City.

## Ver o jogo no editor

A cidade e o carro sao gerados por codigo, entao as cenas usam scripts `@tool`:
ao abrir `Scenes/World/night_city.tscn` na aba **2D** a cidade inteira ja aparece
(ruas, predios, postes e o carro no ponto de largada) sem rodar o jogo.

- Se a vista abrir muito ampliada: roda do mouse para afastar, ou `Shift+2` (25%).
- Os nos gerados (`Ground`, `Objects`, `Physics`) nao tem owner, entao nunca sao
  salvos no `.tscn`: salvar a cena nao engorda o arquivo.
- O mapa e infinito: as quadras sao geradas por chunks deterministicos ao redor do
  carro. Para mudar o carro
  edite `Data/vehicles/*.tres`. A cena e reconstruida ao recarregar o script.

## Controles (InputMap, remapeavel)

| Acao | Teclado | Controle |
|---|---|---|
| Acelerar | `W` / seta cima | `A` / gatilho direito |
| Frear / re | `S` / seta baixo | `B` / gatilho esquerdo |
| Launch control | `S` + `W` parado, solte o `S` | `B` + `A` parado |
| Virar | `A` `D` / setas | analogico esquerdo |
| Freio de mao (derrapagem) | `Espaco` | `RB` |
| Nitro | `Shift` | `X` |
| Interagir (corrida/missao) | `E` | `Y` |
| Farois | `H` | botao 4 |
| Pausar | `Esc` / `P` | `Start` |
| Recolocar o carro na rua | `R` | `Back` |

## Estrutura

```
Data/world_nightcity.json   spawn e nome do distrito (o mapa e gerado por codigo)
Data/vehicles/*.tres        desempenho e cor de cada carro (inclui a policia)
Data/races.json             corridas: percurso, voltas, dificuldade e recompensa
Data/missions.json          missoes: entrega, velocidade, drift, fuga, exploracao
Scenes/                     main, world, vehicles, UI
Scripts/Systems/            projecao iso, camera, luz do dia, drift, save, marcas
Scripts/Vehicles/           fisica arcade + desenho isometrico + efeitos
Scripts/World/              cidade infinita (chunks), chao, predios, props
Scripts/World/traffic_manager.gd   trafego civil em loop pela malha de ruas
Scripts/Races/              corridas, IA de percurso, portoes e HUD de corrida
Scripts/Missions/           missoes, marcadores e objetivos
Scripts/Police/             procurado, patrulhas e perseguicao
Scripts/UI/                 HUD, minimapa, menus, prompt compartilhado
docs/ARQUITETURA.md         arquitetura tecnica e estado das etapas
```

## Estado atual

Etapas 1 a 6 entregues e testadas em jogo: fundacao, carro arcade com nitro e drift
pontuado, camera isometrica semi-fixa com zoom adaptativo, cidade diurna de 7x7
avenidas com cinco distritos, farois com halo e feixe no chao, corridas com
adversarios de IA, missoes com recompensa, policia com nivel de procurado e
perseguicao, minimapa e save de progresso.

- A policia so persegue quando uma missao pede ou quando voce bate na viatura.
  Perto dela a barra PRENDENDO enche devagar; cheia, voce e preso (-R$ 200).
- Todos os carros colidem entre si (jogador, rivais, policia e trafego).
- Nitro tem chamas, rastro luminoso, clarão e empurrao de camera; o drift ganhou
  mais giro, contra-esterco e marcas de pneu escuras.
- Corridas mostram o percurso como uma fita com setas no chao e no minimapa; o
  proximo checkpoint pulsa. Viaturas liberadas nao deixam mais "fantasmas" parados.

- A cidade agora e infinita: quadras de 120 m sao geradas e liberadas em streaming
  ao redor do carro, com premio de carregamento por frame e sem limite de camera.
- Renderizacao em lote: chao, predios, postes e o carro usam MultiMesh (1 draw call
  por quadra/predio/carro), o minimapa desenha a grade ao redor do jogador e o HUD
  foi reduzido. As sombras antigas de cidade inteira deixaram de ser desenhadas.
- O mapa tem variedade de rua: avenidas curvas, pontes sobre canais, rampas de salto
  e rotatorias aparecem ao acaso entre as quadras (sempre iguais no mesmo lugar).
- Missoes sao geradas por toda a cidade (ate 9 por vez ao redor do carro) e a missao
  ativa desenha a rota de rua tracejada no minimapa, com marcador pulsante no alvo.
- O radar foi refeito: quadras por distrito, agua dos canais, rampas, rotatorias,
  avenidas curvas, distancias no rodape e rumo do carro.
- Velocimetro com ponteiro animado por mola (acompanha aceleracao e frenagem) e
  launch control: segure freio + acelerador parado, espere a barra encher e solte o
  freio para sair com um empurrao extra.
- Colisao entre carros calculada ao vivo: impulso pela massa e pela velocidade
  relativa no contato, com separacao e giro, entao bater de lado roda o carro.

Proximas etapas (ver `docs/ARQUITETURA.md`): trafego NPC de rua, garagem e
personalizacao, audio e polimento final.
