# Spellgarden

Spellgarden is a third-person arena game where a wizard casts automatically while you move, dodge, and collect crystals.

Use **WASD** to move. Click to look around with the mouse, or turn with the left and right arrow keys. **Space** jumps, **E** dashes, and **P** pauses.

Follow the aisle from the **Spell Shop** into the **Arena Grounds**, with two arenas on each side of the avenue. Walk through an open arch to start a visit with one random unlocked spell. Gold XP orbs open the **Spell Shop** during the visit. Each level, choose one card to add a spell or upgrade a spell you have. You can carry up to four spells, and each spell can reach rank 10.

You can leave through the same arch at any time and keep the crystals you've collected. Survive **2:00** to open the next arena. The final wave begins at **1:30** with more enemies, fast runners and a guardian that marks the ground before each slam. Defeat the guardian for extra crystals.

Zap is the only spell unlocked on a fresh save. Stand on a spell tile in the **Spell Shop** to spend the matching crystals and unlock it for future visits. Crystal balances, partial payments, and unlocks save automatically. To start over, press **Esc** in the shop or grounds and choose **Reset all progress**.

| Arena | Crystals | Spell prices |
| --- | --- | --- |
| Verdant Ruins | Green | Fireball 12, Arcane Missile 24, Spinning Orbs 34 |
| Azure Basin | Blue | Frost Bolt 16, Ice Shard 30 |
| Amethyst Court | Violet | Arcane Field 16, Arcane Bolt 26 |
| Cinder Vault | Amber | Fire Blast 16, Tornado 30 |

Build the Web release with `godot --headless --path . --export-release Web docs/index.html`, then run `./tools/export_web.ps1 -StampOnly` to version the pack URL. GitHub Pages serves the complete `docs/` directory.
