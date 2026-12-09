# game-4

Third-person arena shooter with automatic targeting and an Armory hub.

Use **WASD** to move and click the game to look around with the mouse. The left and right arrow keys also turn the camera. **Space** jumps, **E** dashes, and **P** pauses.

Take the north gate from the Armory to enter Verdant Ruins. Pick up gold XP orbs to earn upgrades for the current visit. Defeat the arena boss to open the next gate back in the Armory. You can leave through the arena's return gate or through the pause menu. Each visit starts at level 1.

Verdant Ruins drops green crystals. Azure Basin and later arenas drop blue crystals. Stand on a weapon square to pay towards its cost. Fireball and Arcane Bolt cost green crystals, and Frost Shard costs blue crystals. Choose an unlocked weapon when you enter an arena. Crystal balances, partial payments and unlocks save automatically.

Build the Web release with `godot --headless --path . --export-release Web docs/index.html`, then run `./tools/export_web.ps1 -StampOnly` to version the pack URL. GitHub Pages serves the complete `docs/` directory.
