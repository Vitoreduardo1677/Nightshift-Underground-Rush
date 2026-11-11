# NIGHTSHIFT: UNDERGROUND RUSH

Corrida arcade 2D isometrica com mundo aberto noturno. Godot 4 + GDScript.

## Rodar

Abra o projeto no Summer/Godot e pressione Play (F5). O jogo abre no menu;
`JOGAR` entra na Night City.

## Controles (InputMap, remapeavel)

| Acao | Teclado | Controle |
|---|---|---|
| Acelerar | `W` / `↑` | `A` / gatilho direito |
| Frear / re | `S` / `↓` | `B` / gatilho esquerdo |
| Virar | `A` `D` / `←` `→` | analógico esquerdo |
| Freio de mao (derrapagem) | `Espaco` | `RB` |
| Nitro | `Shift` | `X` |
| Interagir | `E` | `Y` |
| Pausar | `Esc` / `P` | `Start` |
| Recolocar o carro na rua | `R` | `Back` |

## Estrutura

```
Data/world_nightcity.json   ruas, quarteirao e spawn (editar aqui expande o mapa)
Data/vehicles/*.tres        desempenho e cor de cada carro
Scenes/                     main, world, vehicles, UI
Scripts/Systems/            projecao isometrica, camera, save, marcas de pneu
Scripts/Vehicles/           fisica arcade + desenho isometrico do carro
Scripts/World/              construcao da cidade, predios, props
Scripts/UI/                 HUD, menu, pausa
docs/ARQUITETURA.md         arquitetura tecnica e plano de etapas
```

## Estado atual

Etapas 1 e 2 entregues: fundacao, input, carro arcade (aceleracao, freio, re,
derrapagem, nitro, colisoes), camera isometrica semi-fixa com zoom adaptativo,
quarteiroes da Night City com colisoes, HUD, menu, pausa e save de progresso.

Proximas etapas (ver `docs/ARQUITETURA.md`): trafego NPC, minimapa, corridas,
politica, garagem, audio.
