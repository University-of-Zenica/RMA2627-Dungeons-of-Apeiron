# Sprites to generate

Every sprite here is optional. The game already draws something for each
one; a PNG dropped at the given path replaces it the next time the app is
built. Nothing else needs changing in the code.

## Rules for every sprite

- **True pixel art on a real grid**: one colour per pixel, no blur, no
  anti-aliasing, no soft shadows. AI generators usually fake it: shrink the
  result to the listed size with *nearest neighbour* and check that it still
  looks right before saving.
- **Save at the listed size** (e.g. 16×16, not 512×512). The game enlarges
  it with hard edges.
- **Transparent background** (PNG with alpha), except where noted.
- **1-pixel dark outline** (near-black brown `#140C08`) around the shape,
  like the dungeon tiles.
- **Palette**: medieval dark fantasy. Warm torch oranges, cold stone greys,
  muted reds, greens and blues. No neon, no sci-fi glow.
- **Light from the top left.**
- **File names** are exact and lower-case as written.

Prompt that works as a base:
`pixel art, 16x16 sprite, <thing>, dark fantasy dungeon style, 1 pixel dark
outline, limited palette, transparent background, no anti-aliasing, crisp
pixels, top-left light`

---

## 1. Weapons (35): `assets/images/gen/weapons/<id>.png`

Size: **16×32** for swords, axes, hammers, staves and crooks; **16×16** for
bows, wands, maces and the censer. Point the weapon **straight up** (blade or
head at the top, handle at the bottom); bows held upright with the string on
the left. Shown in the hero's hand, on the attack button and in the Armory.

| File | Name | Looks like |
|---|---|---|
| `w_knight.png` | Knight Sword | Plain steel arming sword, cross guard |
| `w_machete.png` | Outrider Machete | Short curved chopping blade, leather grip |
| `w_waraxe.png` | Northern Waraxe | Bearded axe, wrapped haft (it is thrown and spins) |
| `w_saw.png` | Grinmaw | Sword with a jagged saw-tooth edge, like teeth |
| `w_duel.png` | Duelist's Edge | Long thin rapier with a swept hilt |
| `w_oath.png` | Crimson Oath | Sword with a blood-red gem and dark red fuller |
| `w_sun.png` | Sunlord Greatsword | Huge golden greatsword, sun emblem on the guard |
| `t_hammer.png` | Warden's Maul | Heavy plain two-handed maul |
| `t_mace.png` | Bellhammer | Hammer whose head is a small bronze bell |
| `t_cudgel.png` | Gravedigger | Spiked club, a bit like a grave spade |
| `t_maul.png` | Anvil of the Deep | Maul whose head is a small anvil |
| `t_cleaver.png` | Butcher's Cleaver | Big square cleaver, stained |
| `t_moon.png` | Twin-Moon Axe | Double-headed axe, two crescent blades |
| `t_world.png` | Worldbreaker | Enormous stone-and-iron hammer with glowing cracks |
| `a_bow.png` | Ranger Bow | Simple wooden recurve bow |
| `a_short.png` | Poacher Shortbow | Small rough bow, rope-wrapped grip |
| `a_long.png` | Yew Longbow | Tall pale longbow |
| `a_twin.png` | Twinstring Bow | Bow with two strings |
| `a_ember.png` | Emberwing Bow | Bow with flame-shaped limbs, orange |
| `a_frost.png` | Frostfang Bow | Pale blue bow, ice fangs at the tips |
| `a_storm.png` | Stormcaller | Dark bow with a crackling yellow-violet string |
| `m_staff.png` | Apprentice's Staff | Plain staff with a red crystal |
| `m_wand.png` | Willow Wand | Twisted willow wand, small green leaves |
| `m_ember.png` | Emberwood Staff | Charred staff, glowing embers at the top |
| `m_frost.png` | Frostglass Rod | Rod of blue glass, icicle tip |
| `m_twin.png` | Twinned Focus | Staff with two orbs side by side |
| `m_storm.png` | Staff of Storms | Iron staff, a storm cloud trapped in a cage |
| `m_star.png` | The Last Star | Staff topped with a white falling star |
| `h_staff.png` | Green Crystal Staff | Staff with a green crystal |
| `h_crook.png` | Reliquary Censer | Swinging incense burner on a chain |
| `h_lantern.png` | Lantern Staff | Staff with a hanging lantern |
| `h_thorn.png` | Thornroot Staff | Root staff with thorns and a rose |
| `h_dawn.png` | Dawnbell Scepter | Golden scepter with a small bell |
| `h_mercy.png` | Cold Mercy | Pale silver crook with a frost-blue gem |
| `h_saint.png` | Halo of the Saints | Staff topped with a golden halo ring |

## 2. Skill button icons (40): `assets/images/gen/skills/<name>_icon.png`

Size **16×16**. Shown on the round ability buttons in the dungeon. A clear
silhouette that reads at a glance; no text.

Weapon skills: `whirlwind_icon`, `reapingCut_icon`, `hurlAxe_icon`,
`gnash_icon`, `riposte_icon`, `bloodPact_icon`, `solarVerdict_icon`,
`shieldWall_icon`, `toll_icon`, `bury_icon`, `dropAnvil_icon`,
`devour_icon`, `moonswing_icon`, `faultLine_icon`, `multishot_icon`,
`pinningShot_icon`, `deadeye_icon`, `arrowRain_icon`, `phoenixArrow_icon`,
`winterSnare_icon`, `thunderhead_icon`, `fireball_icon`, `wispSwarm_icon`,
`wallOfFlame_icon`, `glacialPrison_icon`, `mirrorSelf_icon`,
`ballLightning_icon`, `starfall_icon`, `healingAura_icon`, `incense_icon`,
`soulLantern_icon`, `overgrowth_icon`, `sanctuaryChime_icon`,
`lastRites_icon`, `choir_icon`.

Class moves: `tumble_icon`, `charge_icon`, `bulwark_icon`, `blink_icon`,
`wispForm_icon`.

(What each skill does is in `lib/game/combat/skills.dart` and in the Armory.)

## 3. Skill projectiles: `assets/images/gen/skills/shot_<kind>.png`

Drawn pointing **right** (the game rotates them along the flight path; the
axe spins). Transparent background.

| File | Size | What |
|---|---|---|
| `shot_axe.png` | 16×16 | The thrown waraxe (Hurl Axe) |
| `shot_wisp.png` | 8×8 | A small green-white wisp (Wisp Swarm) |
| `shot_orb.png` | 16×16 | A ball of crackling blue-white lightning (Ball Lightning) |
| `shot_phoenix.png` | 32×16 | A burning arrow with fiery wings (Phoenix Arrow) |
| `shot_fireball.png` | 16×16 | Fireball |
| `shot_arcane.png` | 8×8 | Blue magic bolt (mage attacks, Mirror Self) |
| `shot_holy.png` | 8×8 | Golden light bolt (healer attacks, Choir) |
| `shot_arrow.png` | 16×16 | Arrow |

## 4. Summons: `assets/images/gen/skills/<name>.png`

| File | Size | What |
|---|---|---|
| `thunderhead.png` | 32×16 | Dark storm cloud (floats over the archer) |
| `saint_light.png` | 8×8 | One floating golden saint-light (Choir; three circle the healer) |

Mirror Self uses the mage's own sprite tinted blue, so it needs nothing.

## 5. Ground effects: `assets/images/gen/effects/<look>.png`

Size **32×32**, seen from above at the dungeon's angle, **round**, with soft
transparency at the edge allowed. Stretched to the size of the effect (60 to
210 world units across).

| File | Used by |
|---|---|
| `fire.png` | Wall of Flame, Phoenix Arrow fire, Solar Verdict, burning class moves |
| `frost.png` | (reserved for ice patches) |
| `thorns.png` | Overgrowth: ring of thorny vines |
| `light.png` | Soul Lantern: pool of golden light with a lantern in the middle |
| `incense.png` | Incense: drifting purple-grey smoke |
| `crack.png` | Bury, Fault Line: cracked floor with cold light |
| `rain.png` | Arrow Rain: arrows sticking out of the ground |
| `anvil.png` | Drop the Anvil: the anvil itself, side view, **24×24** |
| `trap.png` | Winter Snare: small ice-crystal trap, **16×16** |

(Bands such as Wall of Flame and Fault Line keep the drawn look; only round
patches use the image.)

## 6. Interface icons (55): `assets/images/gen/icons/<name>.png`

Size **16×16**. Used on menu buttons, currencies, the HUD and dialogs. Each
replaces the built-in icon of the same name everywhere.

`coin`, `coins`, `aperon` (a glowing blue-violet crystal, the kept
currency), `aperonPile`, `pouch`, `chest`, `trophy`, `torches` (two crossed
torches, co-op), `profile`, `door`, `envelope`, `padlock`, `key`, `swords`,
`heart`, `mana`, `sword`, `shield`, `towerShield`, `bow`, `staff`,
`holyCross`, `skull`, `scroll`, `hourglass`, `backpack`, `banner`, `crown`,
`helmet`, `anvil`, `dye`, `palette`, `card`, `ledger`, `plus`, `trash`,
`check`, `close`, `back`, `logout`, `info`, `boot`, `star`, `party`,
`globe`, `flag`, `bolt`, `wind`, `fire`, `person`, `play`, `medal`, `gear`
(settings), `lute` (music), `horn` (sound effects).

## Not needed from Gemini

- Heroes, monsters, floors, walls and doors come from the CC0 dungeon packs
  (`assets/images/dt2/`, `assets/images/tc/`).
- The title text, menu frames and the dungeon backdrop are drawn by the game.
- The launcher icon is made by `tool/gen_icon.dart`.

## Checklist

- [ ] 35 weapons
- [ ] 40 skill icons
- [ ] 8 projectiles
- [ ] 2 summons
- [ ] 9 ground effects
- [ ] 55 interface icons
