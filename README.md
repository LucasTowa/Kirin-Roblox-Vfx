# Kiro: dragão oriental de raio (Roblox Studio)

![Modelo do Kiro](previa/modelo.png)

Golpe supremo pronto para Roblox: a mão sobe, as nuvens se formam e um dragão de raio cai no alvo.
Inclui modelo, VFX, câmera, dano no servidor e o código que gera tudo no Blender.
[Vídeo de prévia](previa/kiro_previa.mp4) (contém flashes fortes; renderizado no Blender, no Roblox muda um pouco).

> Testado em simulador, ainda não no Roblox Studio. Achou um erro? Abra uma issue.

## Testar rápido
1. Abra `roblox/KiroTeste.rbxlx` no Studio.
2. Aba **Avatar** (ou Home) > **Import 3D** > escolha `roblox/Kiro_Kit.glb`.
   Deixe **Import as Single Mesh desligado**.
3. O modelo aparece no Workspace. Arraste para **ReplicatedStorage** e confira se o nome é `Kiro_Kit`.
4. Play, mire com o mouse no chão e aperte **R** (no celular, botão RAIO).

Escala e rotação do import não importam: o script se calibra sozinho.

## Colocar no seu jogo
Arraste `roblox/Kiro_Scripts.rbxmx` para o Studio e mova o conteúdo de cada pasta para o lugar
que o nome dela diz. Importe o kit como acima.

## Ajustes: `ReplicatedStorage/Kiro/Config`
Tecla, recarga, dano, raio, cores, tamanho, `QuantidadeRaios` (0.5 para celular fraco),
`CameraCinematica`, `FlashesReduzidos` (fotossensibilidade) e `Sons` (vazios; cole seus IDs).

## Chamar pela sua spec
Tire o `CAS:BindAction` do KiroCliente e, no seu script local, use:
`game.ReplicatedStorage.KiroEvento:FireServer(posicaoDoAlvo)`
O servidor confere recarga, distância e dano. Se só quem tem a spec pode usar, ponha essa checagem
no começo do `OnServerEvent` em KiroServidor.

## Linha do tempo (s)
0 mão erguida e nuvens · 1.3 dragão sai · 2.9 rugido · 3.85 olhar · 4.35 mergulho · 5.1 impacto e dano · 7.5 câmera volta

## Gerar o modelo de novo
`pip install bpy` e `python blender/modelar.py <pasta_saida>`. Os `.rbxlx`/`.rbxmx` saem do [Rojo](https://rojo.space).

## Licença
MIT: pode usar, mudar e vender jogos com ele. Só mantenha o arquivo `LICENSE` ao redistribuir.
