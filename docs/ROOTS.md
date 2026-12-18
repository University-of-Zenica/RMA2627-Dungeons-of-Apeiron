# Roots (design draft, not implemented)

Roots sit under every weapon tree and never change when the weapon does. They hold the hero's base
stats and their class move (the second button). Upgraded with **Aperon**, kept per hero.
Based on Toni's `SKILLTREE.drawio`. The screen and the shared rules (permanent unlocks, locked while a
run is paused, fresh start for all heroes) are in `WEAPON_TREES.md`.

## Shape

Four roots, each a chain read from the surface down. Nodes unlock in order.

| # | HP | Defence | Mana | Special (class move) |
|---|---|---|---|---|
| 1 | Max HP +5% | Defence +5% | Max MP +10% | class node 1 |
| 2 | Max HP +5% | Defence +5% | MP regen +15% | class node 2 |
| 3 ★ | **Second Wind** | **Steadfast** | **Wellspring** | **class key node** |
| 4 | Max HP +10% | Defence +10% | Max MP +15% | class node 4 |
| 5 | Max HP +10% | Defence +10% | MP regen +25% | class node 5 |
| ∞ | Repeat: +1% Max HP | Repeat: +1% Defence | Repeat: +1% Max MP and regen | Repeat (see each class) |

★ = **key node**: the yellow node in the diagram. It unlocks something new instead of a bigger number.

### What changed from the diagram, and why
- **All four roots have the same depth** (5 nodes + Repeat). In the diagram the stat roots have 4 nodes
  and the class chains have 6, so the roots would end at different heights.
- **Key nodes in the stat roots too**, so they aren't four rows of +%. These are suggestions; they can
  be plain +% if that's preferred:
  - **Second Wind:** once per room, a blow that would kill you leaves you at 1 HP instead.
  - **Steadfast:** you can no longer be knocked back, and slows on you last half as long.
  - **Wellspring:** clearing a room refills a third of your MP.
- **Percentages, not flat numbers**, so each class grows from its own base (the tank's +5% HP is
  8 HP, the archer's 4). This keeps the classes as different as they are now.
- **Defence** still runs into the existing 60% damage-reduction cap.

### Repeat
The last node of every root can be bought again and again for a small bonus, getting more expensive
each time. It gives Aperon a use in the endless dungeon after everything else is bought. Caps:
cooldown reduction from the Special root plus gear `dodge` stops at 40%, and damage reduction keeps its
60% cap.

### Costs (to tune)
Per root: 25, 50, 100 (key), 150, 200 Aperon, then Repeat at 250, +50 each time it's bought.
That makes 525 Aperon to finish one root, 2,100 for all four, compared with 410 for a weapon tree.

---

## Special: the class move

Same idea as weapons: every class move starts **basic**. Everything it does today beyond the
basic move is unlocked here. Damage from a class move still takes on the element of the weapon in hand
(burning, chill and so on), as it does now.

### Archer: Tumble (from the diagram)
- **Basic:** a short dash, untouchable while dashing, 1.5 s cooldown (1 s today). No damage.
- **1, Light Feet:** cooldown −20%.
- **2, Long Stride:** +40% dash distance.
- **3 ★ Kick-off:** a damage burst where you land.
- **4, Wide Burst:** +40% burst size.
- **5, Sharp Burst:** +50% burst damage.
- **Repeat:** −1% cooldown and +2% burst damage per level.

### Warrior: Shoulder Charge (diagram, with one change)
- **Basic:** charge forward and push enemies aside. No damage, no stun. 2.4 s cooldown.
- **1, Momentum:** cooldown −20%.
- **2, Long Charge:** +30% charge distance.
- **3 ★ Battering Ram:** enemies you hit take damage.
- **4, Stagger:** enemies you hit are stunned for 0.6 s. *(The diagram had distance+ a second time.
  Today's charge already stuns, so the stun has to be unlocked somewhere, and this spot fits it.)*
- **5, Ram Damage:** +50% charge damage.
- **Repeat:** −1% cooldown and +2% charge damage per level.

### Tank: Bulwark (diagram, with one change)
- **Basic:** plant the shield for 0.6 s; it blocks half the damage coming from the front. 3 s cooldown.
- **1, Thick Shield:** the shield blocks all damage from the front.
- **2, Hold the Line:** the shield stays up for 1 s.
- **3 ★ Shield Bash:** enemies that hit the shield are stunned for 0.5 s and thrown off.
- **4, Ringing Blow:** the stun lasts 1 s.
- **5, Deflect:** arrows and other shots fly back at whoever fired them. *(The diagram had shield
  duration+ a second time. Reflecting shots is something Bulwark does today, so it has to be unlocked
  somewhere too.)*
- **Repeat:** +2% shield duration and +1% stun duration per level.

### Mage: Blink (Toni's order for nodes 1–3, the rest filled in)
- **Basic:** teleport a short way ahead. Nothing happens where you stood. 2 s cooldown.
- **1, Far Step:** +40% teleport distance.
- **2, Quick Step:** cooldown −25%.
- **3 ★ Phase Step:** teleport through things in the room: pillars, props, pits, liquids and spikes.
- **4, Arcane Burst:** a burst of magic where you stood (today's Blink does this already).
- **5, Afterimage:** an illusion stays where you stood for 1 s, and enemies attack it instead of you.
- **Repeat:** +2% distance and −1% cooldown per level.

**Phase Step limits (important for the code):** rooms are closed boxes. The mage must never land
outside the room's outer walls, behind a locked door, or inside a wall or prop. If the target point is
blocked, place them at the nearest free spot along the line. Without Phase Step, the teleport stops in
front of the first obstacle.

### Healer: Wisp Form (filled in)
- **Basic:** turn into a wisp and drift a short way, untouchable. 2.2 s cooldown. No healing.
- **1, Drift:** +40% distance, and you pass through enemies instead of stopping at them.
- **2, Quickening:** cooldown −20%.
- **3 ★ Mending Light:** heal a little where you reappear (today's Wisp Form does this already).
- **4, Shared Light:** the heal also reaches partners near where you reappear, and is a bit stronger.
- **5, Purify:** reappearing removes poison and slow from you and partners nearby.
- **Repeat:** +2% heal and −1% cooldown per level.

---

## Notes for building it
- The prototype (`skilltree.py`) spends Gold. The game must use Aperon, since Gold only lasts for the run.
- Root levels are saved on the hero in `users/{uid}.heroes` next to the weapon-tree unlocks. That is
  the existing document, so no new Firestore path is needed.
- Basic class moves are weaker than today's, so new heroes will feel weaker. Difficulty in the early
  rooms may need to drop a little; the balance bot can check this.
- In co-op, partners already see each other's class moves. The new effects (burst, afterimage, shared
  heal) need to be sent the same way.

## As built (2026-12-18)
- Code: `RootBonus` and `MoveTuning` in `lib/game/combat/upgrades.dart`. A Special root at level 5
  plays exactly like the class moves before roots existed (tested).
- Tumble starts at 1.25 s cooldown (1.0 s after Light Feet), not 1.5 s.
- Basic Bulwark halves damage; Deflect (Special 5) is needed for it to throw shots back. The tank's
  Shield Wall still reflects shots.
- Second Wind leaves you at 1 HP once per room, after gear second chances and phoenix feathers.
- Wellspring refills a third of MP when a room with monsters is cleared.
- Afterimage is a 1 s illusion with a fifth of your health; Shared Light heals partners within 70 px.
