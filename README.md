# Pirate Notoriety — core-loop prototype

A 3D pixel-art single-player naval pursuit game in Godot 4.3. Raid merchants, collect cargo, evade the Royal Navy, and bank your treasure at harbour.

## Play

Download the Windows artifact from the latest successful [Actions run](https://github.com/sugnauk/PirateNotoriety/actions). Unzip and launch PirateNotoriety.exe. For development, import project.godot in Godot 4.3 and press F5. The web artifact needs static HTTP hosting; it will not work by double-clicking index.html.

| Control | Action |
|---|---|
| W / S | Raise / lower sail throttle |
| A / D | Steer |
| Q / E | Independent port / starboard broadsides |
| F | Dock inside gold ring, at low speed, when clear of pursuit |
| R | Restart voyage |

## Core design priorities

1. Sailing: acceleration, deceleration, turning radius, readable controls.
2. Cannons: independent reloads, visible shots, impact debris, recoil and original synthesized effects.
3. Pursuit: six threat levels, reinforcement waves, faster hunters at higher levels, escape by opening distance, cargo loss on sinking.
4. Test the loop before building progression, walkable islands, quests or new ship classes.

## CI

On pushes to main, GitHub Actions imports and checks scripts, runs a headless startup smoke test and exports Windows and single-threaded Web builds. Artifacts are downloadable after a successful run. No Pages deployment is enabled here. No credentials or third-party assets are bundled.

## Prototype limitations

Procedural primitive artwork, arcade steering and simple pursuit AI. Headless smoke testing is not a graphical playtest. The prototype is deliberately narrow; report feedback on handling, cannon hits, enemy escalation and escape first.
