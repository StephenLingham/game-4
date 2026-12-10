# Spellgarden

Spellgarden is a third-person arena game where a wizard casts automatically while you move, dodge, and collect crystals.

Use **WASD** to move. Click to look around with the mouse, or turn with the left and right arrow keys. **Space** jumps, **E** dashes, and **P** pauses.

Take the north door from the **Spell Shop** into the **Portal Hall**. Choose a portal and equip up to four unlocked spells. Survive **5:00** to open the next arena. Defeat the guardian that arrives at **3:45** for extra crystals. Gold XP orbs let you upgrade one spell stat at a time, up to level 10 per spell for that visit.

Zap is free. Stand on a spell tile in the **Spell Shop** to spend the matching crystals. Crystal balances, partial payments, unlocks, and your last loadout save automatically.

| Arena | Crystals | Spell prices |
| --- | --- | --- |
| Verdant Ruins | Green | Fireball 12, Arcane Missile 24, Spinning Orbs 34 |
| Azure Basin | Blue | Frost Bolt 16, Ice Shard 30 |
| Amethyst Court | Violet | Arcane Field 16, Arcane Bolt 26 |
| Cinder Vault | Amber | Fire Blast 16, Tornado 30 |

Build the Web release with `godot --headless --path . --export-release Web docs/index.html`, then run `./tools/export_web.ps1 -StampOnly` to version the pack URL. GitHub Pages serves the complete `docs/` directory.
