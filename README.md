# Kirin: Lightning Dragon Ultimate for Roblox

![Kirin Bootleg model](previa/modelo.png)

**An ultimate move inspired by Sasuke's Kirin from *Naruto*.** Raise your hand, storm clouds gather, and a lightning dragon dives onto the target.

Kiro is an original dragon with its own name and design. This is an unofficial fan-inspired project, not affiliated with or endorsed by the creators or rights holders of *Naruto*. It contains no assets from the series.

Includes the 3D model, VFX, cinematic camera, server-side damage and the Blender script that generates the model.
[Preview video](previa/kiro_previa.mp4) (**warning: strong flashes**; rendered in Blender, so Roblox will look a little different).

> Tested in a simulator, not yet in Roblox Studio. Found a bug? Open an issue.

## Quick test
1. Open `roblox/KiroTeste.rbxlx` in Studio.
2. Use **Import 3D** and pick `roblox/Kiro_Kit.glb`. Keep **Import as Single Mesh off**.
3. Drag the imported model into **ReplicatedStorage** and make sure it is named `Kiro_Kit`.
4. Press Play, aim at the ground and press **R** (on mobile, tap the RAIO button).

Import scale and rotation don't matter: the script calibrates itself.

## Add it to your game
Drag `roblox/Kiro_Scripts.rbxmx` into Studio and move the contents of each folder to the service in its name. Then import the kit as above.

## Settings
Edit `ReplicatedStorage/Kiro/Config`. The names are in Portuguese:

| Setting | Meaning |
|---|---|
| `Tecla` | Key |
| `Recarga` | Cooldown (seconds) |
| `Dano`, `RaioDano` | Damage, damage radius |
| `AcertaJogadores` | Hits players (`false` = NPCs only) |
| `EscalaCriatura` | Dragon size |
| `QuantidadeRaios` | Lightning amount (use 0.5 on weak phones) |
| `CameraCinematica` | Cinematic camera |
| `FlashesReduzidos` | Reduced flashes (photosensitivity) |
| `Cores`, `Sons` | Colors, sounds (empty: add your own IDs) |

## Trigger it from your own script
Remove `CAS:BindAction` from `KiroCliente`, then call this from a LocalScript:

```lua
game.ReplicatedStorage.KiroEvento:FireServer(targetPosition)
```

The server checks cooldown, range and damage. To restrict who can use it, add your check at the start of `OnServerEvent` in `KiroServidor`.

## Timeline (seconds)
0 hand raised, clouds form · 1.3 dragon emerges · 2.9 roar · 3.85 stare · 4.35 dive · 5.1 impact and damage · 7.5 camera returns

## Rebuild
Run `pip install bpy`, then `python blender/modelar.py <output_folder>`. The `.rbxlx` and `.rbxmx` files are built with [Rojo](https://rojo.space).

## License
MIT: use it, modify it and sell games with it. Keep the `LICENSE` file when redistributing. The license covers this project's original work only and grants no rights to *Naruto*.
