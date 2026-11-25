# Batocera Linux e gabinete de fliperama

Alvo: 1 jogador, 1 joystick (direcao do carro), 6 botoes de acao e um botao
separado, usado apenas para pausar e despausar.

## Estado da verificacao

- O jogo roda sem erros de script e sem erros de runtime (testado no editor).
- Renderizador `gl_compatibility` (OpenGL 3.3): nada de Vulkan, nada de D3D. O
  mesmo renderizador que o jogo usa no Windows e o que ele usa no Linux.
- Janela fixa de 1280x720 com `stretch/mode="canvas_items"` e `aspect="expand"`:
  a HUD se adapta a telas 4:3 e 16:9 e a qualquer resolucao do gabinete.
- `run/max_fps=60`: a fisica do carro roda igual em maquina fraca ou forte.
- Nenhuma dependencia de Windows, .NET, plugins nativos ou arquivos externos:
  so GDScript e recursos do proprio projeto.
- Todo o controle passa por acoes do InputMap (`accelerate`, `brake`,
  `steer_left`, `steer_right`, `nitro`, `handbrake`, `interact`, `reset_car`,
  `pause_menu`). Nenhum script le tecla fixa, entao o gabinete funciona sem
  mexer em codigo.

## Gerar a build Linux (falta um passo nesta maquina)

Os presets de exportacao ja existem em `export_presets.cfg`:

- `Batocera Linux` -> `build/linux/nightshift_underground_rush.x86_64`
- `Linux` -> `build/linux/NIGHTSHIFT.x86_64`
- `Windows Desktop` -> `build/windows/NIGHTSHIFT.exe`

Os dois presets Linux usam `binary_format/embed_pck=true`, x86_64 e textura
S3TC/BPTC: sai **um unico arquivo** `.x86_64`, sem pasta de `.pck` ao lado.

Este computador so tem os templates de exportacao **Windows** e **Web** do
Summer/Godot 4.7.2. Para gerar o binario Linux e preciso instalar antes o
template de exportacao Linux 4.7.2 (no Summer: menu do editor > gerenciar
templates de exportacao; no Godot: Editor > Manage Export Templates). Com o
template instalado:

1. Projeto > Exportar
2. escolha o preset `Batocera Linux`
3. Exportar projeto -> `build/linux/nightshift_underground_rush.x86_64`

Sem esse template o botao de exportar recusa o preset Linux; nao existe
contorno (nao da para usar o binario do Windows nem um template de outra
versao do Godot).

## Instalar no Batocera

Copie a build para o cartao/pendrive do Batocera:

```
/userdata/roms/ports/Nightshift.sh                         <- launcher (aparece no EmulationStation)
/userdata/roms/ports/nightshift/nightshift_underground_rush.x86_64
/userdata/roms/ports/images/nightshift.png                 <- opcional (capa)
```

O launcher de exemplo esta em `docs/batocera/Nightshift.sh`. Ele entra na pasta
do jogo e chama o binario em tela cheia. Depois de copiar, de permissao de
execucao nos dois arquivos:

```
chmod +x /userdata/roms/ports/Nightshift.sh
chmod +x /userdata/roms/ports/nightshift/nightshift_underground_rush.x86_64
```

Reinicie o EmulationStation (ou `Update Gamelists`) e o jogo aparece em
**Ports**. O botao de acelerar (B1) ja inicia a corrida no menu.

## Mapeamento dos botoes

| Botao do gabinete | Indice no Godot | Acao no jogo |
|---|---|---|
| Joystick (esquerda/direita) | eixo 0 | direcao do carro |
| B1 | botao 0 | acelerar (e iniciar no menu) |
| B2 | botao 1 | frear / dar re |
| B3 | botao 2 | nitro |
| B4 | botao 3 | interagir (corrida / missao) |
| B5 | botao 4 | freio de mao (derrapagem) |
| B6 | botao 5 | recolocar o carro na rua |
| PAUSA (botao separado) | botao 6 **ou** 7 | pausar / despausar |

Observacoes:

- Os gatilhos analogicos tambem aceleram e freiam (eixos 5 e 4), mas nao sao
  necessarios no gabinete.
- O botao de pausa e exclusivo: nenhuma outra acao usa os botoes 6/7, entao
  ele nunca acelera, freia ou troca de arma ao pausar. Estao ligados os dois
  numeros porque encoders de fliperama entregam o Start em 6 ou em 7.
- Nao sobrou botao para os farois (`H` no teclado). Se o gabinete tiver um
  setimo botao livre, eu ligo os farois nele.
- Se o seu encoder numerar os botoes em outra ordem (ou estiver no "modo
  teclado", que emite teclas em vez de eventos de joystick), me diga qual botao
  sai em qual numero/tecla e eu ajusto o `[input]` do `project.godot`.

## Cuidados no gabinete

- OpenGL 3.3 ou mais novo. Placas muito antigas (OpenGL 2.1) nao abrem o jogo.
- Audio: o jogo usa o driver padrao do sistema (PulseAudio/ALSA no Batocera).
  Se nao houver som, confira o mixer do Batocera antes de culpar o jogo.
- Launcher sempre com `cd` para a pasta do binario: o jogo le `Data/*.json` do
  pacote embutido, mas evita caminhos relativos quebrados.
- Para sair do jogo no gabinete: pausa > SAIR PARA O MENU (o jogo volta ao
  titulo; feche com o botao de sair do Batocera/ES).
