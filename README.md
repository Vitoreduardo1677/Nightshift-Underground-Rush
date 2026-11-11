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
- Para mudar o layout do mapa edite `Data/world_nightcity.json`; para mudar o carro
  edite `Data/vehicles/*.tres`. A cena e reconstruida ao recarregar o script.

## Controles (InputMap, remapeavel)

| Acao | Teclado | Controle |
|---|---|---|
| Acelerar | `W` / seta cima | `A` / gatilho direito |
| Frear / re | `S` / seta baixo | `B` / gatilho esquerdo |
| Virar | `A` `D` / setas | analogico esquerdo |
| Freio de mao (derrapagem) | `Espaco` | `RB` |
| Nitro | `Shift` | `X` |
| Interagir (corrida/missao) | `E` | `Y` |
| Farois | `H` | botao 4 |
| Pausar | `Esc` / `P` | `Start` |
| Recolocar o carro na rua | `R` | `Back` |

## Estrutura

```
Data/world_nightcity.json   ruas, quarteiroes e spawn (editar aqui expande o mapa)
Data/vehicles/*.tres        desempenho e cor de cada carro (inclui a policia)
Data/races.json             corridas: percurso, voltas, dificuldade e recompensa
Data/missions.json          missoes: entrega, velocidade, drift, fuga, exploracao
Scenes/                     main, world, vehicles, UI
Scripts/Systems/            projecao iso, camera, luz do dia, drift, save, marcas
Scripts/Vehicles/           fisica arcade + desenho isometrico + efeitos
Scripts/World/              construcao da cidade, predios, props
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

Proximas etapas (ver `docs/ARQUITETURA.md`): trafego NPC de rua, garagem e
personalizacao, audio e polimento final.
