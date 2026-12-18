# Weapon Trees (design draft, not implemented)

Each hero has a **tree** for the weapon in hand and **roots** for their base stats. Roots stay the same
whichever weapon is equipped. Trees are per weapon: switching weapons switches the tree.

Roots are described in `ROOTS.md`.

## Skill tree screen (decided 2026-12-18)

- **Hero first:** opening the Skill tree tab asks which hero's tree to open.
- **A literal tree:** the weapon's tree grows above the ground and the hero's roots below it. Drawn in
  the game's pixel style, under a dusk or ruined-castle sky, not a bright meadow.
- **Gallery of trees:** swipe left and right to move between the hero's class weapons, one tree per
  screen, snapping like a photo gallery. Each tree is a bit different (trunk shape, leaf colour, weapon
  emblem), but not over the top.
- **Two views, never both:** the screen shows either the tree above ground or the roots below it. Swiping
  up or down snaps between the two, like turning a page. No free scrolling.
- **Locked weapons:** their trees are shown greyed out with a lock. Tapping one says how to get the
  weapon (price, or the challenge). Its nodes can't be opened or bought until the weapon is owned.
- **Unlocking a node:** tap it to select it and see what it does and what it costs, then press Unlock and
  confirm in an "Are you sure?" dialog.
- **Paused runs:** trees and roots can't be changed while the hero has a paused run, the same as gear.
- **Permanent:** no resets and no refunds.
- **Fresh start:** this is a complete overhaul, so all existing heroes start over.
- **Build order (one branch and pull request each):** 1. the screen and saving unlocks, 2. weapon nodes
  changing gameplay, 3. roots and class moves.

## Weapons start basic

A weapon with no upgrades is **basic**. Everything it does today beyond plain attacks (piercing,
knockback, burning, healing, bigger skills) is unlocked on its tree. A fully upgraded tree, without the
crown, plays like the weapon does in the game today. The crown adds one small extra on top.

## Shape of every tree

```
                 [Crown]            needs Attack II AND Skill II
                /       \
       [Attack II]     [Skill II]
           |               |
       [Attack I]      [Skill I]
                \       /
                 [Trunk]            the weapon's core identity
```

- **Trunk:** the one feature that makes this weapon what it is.
- **Left branch (Attack):** upgrades the normal attack combo.
- **Right branch (Skill):** upgrades the weapon's skill (the ability button).
- **Crown:** needs both branches finished. A small extra, not a big power spike.
- 6 nodes per tree, unlocked in order. The prototype gives each node one parent; the crown needs two.

## Rules

- **Currency: Aperon** (kept per hero). Gold is run-only and never buys upgrades.
- **Same cost for every tree** (starter included), so a fully upgraded starter is as strong as any other
  fully upgraded weapon. Suggested costs: Trunk 20, Attack I / Skill I 40 each, Attack II / Skill II 80 each,
  Crown 150. That makes 410 Aperon per tree. These need tuning against the Aperon income.
- **Equal power:** every basic weapon has the same damage per second as its class's basic starter, and every
  full tree the same as its full starter. Weapons differ in feel, not strength. The current +4% damage
  per second per step down the weapon list should go.
- Unlocks are kept per hero, per weapon, saved with the hero in `users/{uid}.heroes`. That is the existing
  document, so no new Firestore path is needed.
- Class moves on the second button (Tumble, Shoulder Charge, Bulwark, Blink, Wisp Form) are not part of
  weapon trees. If they get upgrades, those belong in the roots.
- Node names below are placeholders.

---

## Warrior

### 1. Knight Sword (starter): Whirlwind
- **Basic:** 3 equal hits, no healing. Skill: a single spin.
- **Trunk, Heavy Finisher:** the 3rd hit deals double damage.
- **Attack I, Second Wind:** the finisher heals 3 HP.
- **Attack II, Follow-through:** the finisher hits a wider arc.
- **Skill I, Twin Spin:** Whirlwind spins twice.
- **Skill II, Tempest:** three spins, wider reach.
- **Crown, Knight's Resolve:** Whirlwind heals 2 HP for each enemy hit.

### 2. Outrider Machete: Reaping Cut
- **Basic:** 3 fast, short hits, no finisher. Skill: a wide slash.
- **Trunk, Fourth Cut:** the combo gets a 4th hit, a heavier finisher.
- **Attack I, Long Blade:** +15% reach.
- **Attack II, Outrider's Breath:** the finisher heals 2 HP.
- **Skill I, Open Veins:** Reaping Cut leaves enemies bleeding.
- **Skill II, Reap:** a kill within 3 s readies Reaping Cut again.
- **Crown, Frenzy:** each hit in an unbroken combo is 5% faster than the last.

### 3. Northern Waraxe: Hurl Axe
- **Basic:** 2 slow chops, normal arc, no knockback. Skill: the axe flies out and back, hitting only on the way out.
- **Trunk, Heavy Head:** chops knock enemies back.
- **Attack I, Broad Sweep:** wider arc on both chops.
- **Attack II, Splitting Blow:** the finisher's arc and knockback grow a lot.
- **Skill I, Boomerang:** the axe also hits on the way back.
- **Skill II, Long Throw:** +40% throw range.
- **Crown, Caught Edge:** catching the axe makes your next chop deal double damage.

### 4. Grinmaw: Gnash
- **Basic:** plain 3-hit combo. Skill: grind forward for 1 s.
- **Trunk, Serrated:** hits leave wounds that keep burning.
- **Attack I, Mend:** the finisher heals 3 HP.
- **Attack II, Open Wounds:** burning enemies take +15% damage from your hits.
- **Skill I, Long Grind:** Gnash lasts 2 s.
- **Skill II, Bite Down:** enemies being ground are slowed.
- **Crown, Saw Teeth:** Gnash spreads burning to everything it touches.

### 5. Duelist's Edge: Riposte
- **Basic:** 3 long, narrow thrusts with no lunge. Skill: parry; a counter deals 2x damage.
- **Trunk, Lunge:** thrusts carry you forward.
- **Attack I, Keen Point:** +10% critical chance.
- **Attack II, Long Reach:** the finisher reaches farther and lunges harder.
- **Skill I, Punish:** the counter deals 4x damage.
- **Skill II, Still Moment:** time slows during the counter.
- **Crown, Perfect Parry:** a successful Riposte readies your dodge and makes the next hit critical.

### 6. Crimson Oath: Blood Pact
- **Basic:** plain 3-hit combo. Skill: pay a fifth of your health for +30% damage for 4 s.
- **Trunk, Thirst:** every hit heals you a little.
- **Attack I, Reach:** longer reach on all hits.
- **Attack II, Desperation:** healing from hits doubles below half health.
- **Skill I, Deeper Pact:** +50% damage for 6 s.
- **Skill II, Blood Drinker:** every hit during Blood Pact heals you.
- **Crown, Oathkeeper:** a kill during Blood Pact gives back the health you paid.

### 7. Sunlord Greatsword: Solar Verdict
- **Basic:** 3 broad swings, normal finisher, no burning. Skill: leap onto the nearest enemy and slam down.
- **Trunk, Sunfire:** hits set enemies burning.
- **Attack I, Radiant Finisher:** the finisher hits everything around you.
- **Attack II, Judgement:** the finisher knocks back hard and lunges.
- **Skill I, Ring of Fire:** the slam leaves a ring of fire.
- **Skill II, Blinding Light:** enemies in the middle are blinded.
- **Crown, Zenith:** the leap leaves a trail of fire.

## Tank

### 1. Warden's Maul (starter): Shield Wall
- **Basic:** 2 heavy swings, no lunge, normal finisher. Skill: a shield that blocks shots for a moment.
- **Trunk, Ground Slam:** the finisher hits everything around you.
- **Attack I, Charge:** swings carry you forward.
- **Attack II, Stagger:** swings knock enemies back.
- **Skill I, Mirror Shield:** blocks everything and throws arrows back.
- **Skill II, Shockwave:** a shockwave when the shield drops.
- **Crown, Bulwark:** Shield Wall heals you 10% of your health.

### 2. Bellhammer: Toll
- **Basic:** 3 quick hits, normal finisher. Skill: nearby enemies stop for 1 s.
- **Trunk, Peal:** the finisher hits a wide arc.
- **Attack I, Light Grip:** attacks 10% faster.
- **Attack II, Ringing Blow:** the finisher dazes enemies for 0.5 s.
- **Skill I, Summons:** enemies attack only you for 4 s.
- **Skill II, Iron Nerve:** you take half damage while they do.
- **Crown, Death Knell:** enemies under Toll take +20% damage.

### 3. Gravedigger: Bury
- **Basic:** 2 swings, no knockback, no burning. Skill: enemies in front are stuck for 0.75 s.
- **Trunk, Spiked Head:** hits leave wounds that keep burning.
- **Attack I, Heave:** swings knock enemies back.
- **Attack II, Wide Grave:** the finisher hits a much wider arc.
- **Skill I, Six Feet:** enemies stay stuck for 1.5 s.
- **Skill II, Mass Grave:** wider area in front.
- **Crown, Grave Dirt:** buried enemies burn twice as fast.

### 4. Anvil of the Deep: Drop the Anvil
- **Basic:** 3 hits, small knockback. Skill: an anvil falls on the nearest enemy and vanishes.
- **Trunk, Dead Weight:** hits knock enemies far back.
- **Attack I, Full Circle:** the finisher hits everything around you.
- **Attack II, Send Off:** the finisher's knockback grows a lot.
- **Skill I, Standing Anvil:** the anvil stays for 5 s and stops shots.
- **Skill II, Heavier Iron:** the anvil deals much more damage.
- **Crown, Wall Slam:** enemies knocked into a wall take extra damage.

### 5. Butcher's Cleaver: Devour
- **Basic:** plain 3-hit combo. Skill: grab the nearest enemy for a heavy blow.
- **Trunk, Feed:** every hit heals you a little.
- **Attack I, Wide Chop:** the finisher hits a wide arc.
- **Attack II, Tenderize:** each hit on the same enemy deals +5% more, up to +25%.
- **Skill I, Crush:** non-boss enemies are crushed outright.
- **Skill II, Gorge:** Devour heals you.
- **Crown, Sated:** a Devour kill gives 3 s of 25% damage reduction.

### 6. Twin-Moon Axe: Moonswing
- **Basic:** 2 half-circle swings. Skill: spin for 1.5 s.
- **Trunk, Full Moon:** the finisher is a full circle.
- **Attack I, Twin Moons:** every swing is a full circle.
- **Attack II, Tide:** swings knock back and carry you forward a little.
- **Skill I, Long Night:** Moonswing lasts 3 s.
- **Skill II, Gravity:** Moonswing drags small enemies in.
- **Crown, Eclipse:** take 30% less damage while spinning.

### 7. Worldbreaker: Fault Line
- **Basic:** 2 slams, normal arc, no slow. Skill: a crack runs forward and deals damage.
- **Trunk, Frost Quake:** hits slow enemies.
- **Attack I, Epicentre:** the finisher hits everything around you, with longer reach.
- **Attack II, Upheaval:** the finisher's knockback grows a lot.
- **Skill I, Heave:** the crack throws enemies up and freezes them.
- **Skill II, Open Ground:** the crack stays dangerous for 4 s.
- **Crown, Aftershock:** a smaller quake follows each finisher 1 s later.

## Archer

### 1. Ranger Bow (starter): Multishot
- **Basic:** plain arrows, no piercing, no knockback. Skill: 3 arrows at once.
- **Trunk, Heavy Third:** every 3rd arrow is heavy and deals double damage.
- **Attack I, Broadhead:** the heavy arrow knocks enemies back.
- **Attack II, Bodkin:** the heavy arrow pierces 3 enemies.
- **Skill I, Wider Fan:** Multishot fires 5 arrows.
- **Skill II, Heavy Volley:** Multishot arrows pierce and knock back.
- **Crown, Quickdraw:** after Multishot, the next 3 arrows fire 30% faster.

### 2. Poacher Shortbow: Pinning Shot
- **Basic:** 3 rapid arrows, short range, no heavy arrow. Skill: an arrow that slows the first enemy for 2 s.
- **Trunk, Fourth Arrow:** the combo gets a heavy 4th arrow.
- **Attack I, Through-shot:** the heavy arrow pierces 2 enemies.
- **Attack II, Stopping Power:** the heavy arrow knocks back.
- **Skill I, Pin:** the enemy is nailed in place for 2 s.
- **Skill II, Easy Prey:** pinned enemies take +25% damage from your arrows.
- **Crown, Snare Line:** Pinning Shot pierces and pins up to 3 enemies.

### 3. Yew Longbow: Deadeye
- **Basic:** 2 slow shots at normal range, no piercing. Skill: draw, then one heavy shot at the first enemy.
- **Trunk, Long Range:** much longer range.
- **Attack I, Bodkin:** shots pierce 2 enemies, the finisher 5.
- **Attack II, War Arrow:** the finisher knocks back hard.
- **Skill I, Line Shot:** Deadeye goes through everything in a line.
- **Skill II, Quick Aim:** shorter draw time.
- **Crown, Headhunter:** Deadeye is always critical against enemies at full health.

### 4. Twinstring Bow: Arrow Rain
- **Basic:** 2 arrows at once on every shot. Skill: arrows rain on the nearest group for 1 s.
- **Trunk, Triple Finisher:** the finisher looses 3 arrows.
- **Attack I, Piercing Finisher:** finisher arrows pierce 1 enemy.
- **Attack II, Punch:** finisher arrows knock back.
- **Skill I, Downpour:** Arrow Rain lasts 2 s.
- **Skill II, Wide Sky:** larger rain area.
- **Crown, Pinned Down:** enemies in Arrow Rain are slowed.

### 5. Emberwing Bow: Phoenix Arrow
- **Basic:** plain arrows. Skill: a great arrow that explodes.
- **Trunk, Ember Tips:** arrows set enemies burning.
- **Attack I, Flare:** the finisher explodes.
- **Attack II, Blast Wave:** the finisher's explosion knocks back.
- **Skill I, Scorched Earth:** Phoenix Arrow leaves fire on the floor.
- **Skill II, Inferno:** bigger explosion.
- **Crown, Rebirth:** if Phoenix Arrow kills, it flies on to one more enemy.

### 6. Frostfang Bow: Winter Snare
- **Basic:** plain arrows. Skill: an ice trap that slows the first enemy to step on it.
- **Trunk, Frostbite:** arrows slow enemies.
- **Attack I, Icicle:** arrows pierce 1 enemy, the finisher 6.
- **Attack II, Glacier Shot:** the finisher knocks back.
- **Skill I, Deep Freeze:** the trap freezes the enemy solid.
- **Skill II, Shatter:** the frozen enemy shatters, hurting those nearby.
- **Crown, Twin Snares:** set two traps at once.

### 7. Stormcaller: Thunderhead
- **Basic:** single arrows, the finisher 3 arrows. Skill: a storm cloud strikes nearby enemies for 3 s.
- **Trunk, Static:** arrows jump to a nearby enemy.
- **Attack I, Double Nock:** normal shots loose 2 arrows.
- **Attack II, Storm Volley:** the finisher looses 5 arrows that pierce 2.
- **Skill I, Long Storm:** Thunderhead lasts 5 s.
- **Skill II, Wide Storm:** the cloud strikes farther and more often.
- **Crown, Eye of the Storm:** arrows hitting enemies under the cloud jump twice.

## Mage

### 1. Apprentice's Staff (starter): Fireball
- **Basic:** 3 plain bolts. Skill: a slow fireball with a small explosion.
- **Trunk, Volatile Finisher:** the 3rd bolt explodes.
- **Attack I, Force:** the exploding bolt knocks back.
- **Attack II, Big Bang:** bigger explosion.
- **Skill I, Greater Fireball:** a bigger Fireball explosion.
- **Skill II, Swift Flame:** Fireball flies faster.
- **Crown, Kindling:** Fireball sets enemies burning.

### 2. Willow Wand: Wisp Swarm
- **Basic:** 3 quick small bolts. Skill: 3 wisps hunt enemies.
- **Trunk, Spark:** the combo gets a 4th bolt that explodes.
- **Attack I, Push:** bolts knock back slightly.
- **Attack II, Long Flight:** bolts fly faster and farther.
- **Skill I, Swarm:** 5 wisps.
- **Skill II, Lingering Wisps:** wisps last longer and hit twice.
- **Crown, Mana Wisps:** wisp hits give back MP.

### 3. Emberwood Staff: Wall of Flame
- **Basic:** plain bolts; only the finisher bursts. Skill: a short line of fire for 2 s.
- **Trunk, Embers:** bolts set enemies burning.
- **Attack I, Burst:** every bolt bursts into flames.
- **Attack II, Pyre:** the finisher's blast is bigger and knocks back.
- **Skill I, Firebreak:** the wall stretches across the room.
- **Skill II, Slow Burn:** the wall lasts longer.
- **Crown, Spread:** enemies dying while burning explode.

### 4. Frostglass Rod: Glacial Prison
- **Basic:** plain bolts, no piercing. Skill: freeze one enemy for 1.5 s.
- **Trunk, Chill:** bolts slow enemies.
- **Attack I, Icicles:** bolts pierce 2 enemies.
- **Attack II, Frost Nova:** the finisher explodes.
- **Skill I, Long Winter:** the freeze lasts 3 s.
- **Skill II, Shatter:** your next hit breaks the ice, hurting everything near it.
- **Crown, Permafrost:** shattering leaves ground that slows.

### 5. Twinned Focus: Mirror Self
- **Basic:** 2 bolts per cast, the finisher also 2. Skill: an illusion that draws enemies away for 3 s.
- **Trunk, Third Eye:** the finisher casts 3 bolts.
- **Attack I, Charged Pair:** finisher bolts explode.
- **Attack II, Repel:** finisher bolts knock back.
- **Skill I, Echo:** the illusion casts at enemies.
- **Skill II, Lasting Image:** the illusion lasts 5 s.
- **Crown, Shatter:** the illusion explodes when it ends.

### 6. Staff of Storms: Ball Lightning
- **Basic:** plain bolts. Skill: a slow orb zaps enemies close to it.
- **Trunk, Arc:** bolts jump between enemies.
- **Attack I, Thunderclap:** the finisher explodes.
- **Attack II, Jolt:** the finisher knocks back.
- **Skill I, Wide Field:** the orb zaps from farther away.
- **Skill II, Slow Drift:** the orb drifts slower and lasts longer.
- **Crown, Overcharge:** the orb explodes at the end.

### 7. The Last Star: Starfall
- **Basic:** plain bolts with a small finisher blast. Skill: a small star falls on the target.
- **Trunk, Starfire:** hits set enemies burning.
- **Attack I, Stardust:** every bolt bursts.
- **Attack II, Supernova:** a huge finisher blast that knocks back.
- **Skill I, Heavy Star:** much more Starfall damage.
- **Skill II, Swift Fall:** shorter delay before it lands.
- **Crown, Meteor Shower:** three small stars fall around the big one.

## Healer

### 1. Green Crystal Staff (starter): Healing Aura
- **Basic:** 3 plain bolts. Skill: heal yourself.
- **Trunk, Radiant Finisher:** the 3rd bolt explodes.
- **Attack I, Mercy:** the finisher heals 2 HP per enemy hit.
- **Attack II, Repel:** the finisher knocks back.
- **Skill I, Push:** Healing Aura pushes enemies away.
- **Skill II, Shared Light:** stronger heal, which also heals partners in range.
- **Crown, Purify:** Healing Aura removes poison and slow.

### 2. Reliquary Censer: Incense
- **Basic:** 3 fast bolts. Skill: a cloud that slows enemies.
- **Trunk, Fourth Prayer:** the combo gets a 4th bolt that explodes.
- **Attack I, Blessing:** the finisher heals.
- **Attack II, Rebuke:** the finisher knocks back.
- **Skill I, Confusion:** enemies in the cloud attack each other.
- **Skill II, Thick Smoke:** the cloud is bigger and lasts longer.
- **Crown, Myrrh:** heroes in the cloud regenerate health.

### 3. Lantern Staff: Soul Lantern
- **Basic:** plain bolts. Skill: a lantern whose light heals heroes.
- **Trunk, Flash:** every bolt bursts into light.
- **Attack I, Warmth:** the finisher heals.
- **Attack II, Beacon:** a bigger finisher blast.
- **Skill I, Exposed:** enemies in the light take more damage.
- **Skill II, Long Wick:** the lantern lasts longer and shines wider.
- **Crown, Glare:** enemies entering the light are blinded.

### 4. Thornroot Staff: Overgrowth
- **Basic:** plain bolts. Skill: a ring of vines that slows enemies.
- **Trunk, Thorns:** bolts leave wounds that keep burning.
- **Attack I, Bramble:** bolts pierce 1 enemy.
- **Attack II, Sap:** the finisher heals 3 HP.
- **Skill I, Grasp:** enemies in the ring are held fast.
- **Skill II, Briar:** held enemies bleed.
- **Crown, Wild Growth:** the ring spreads outward over time.

### 5. Dawnbell Scepter: Sanctuary Chime
- **Basic:** plain bolts. Skill: cleanse every hero nearby.
- **Trunk, Morning Bell:** every hit heals you a little.
- **Attack I, Peal:** the finisher heals 4 HP.
- **Attack II, Clangour:** the finisher explodes and knocks back.
- **Skill I, Sanctuary:** heroes are untouchable for a moment.
- **Skill II, Wake:** raises a fallen partner beside you.
- **Crown, Hallowed Ground:** the chime pushes enemies away.

### 6. Cold Mercy: Last Rites
- **Basic:** plain bolts. Skill: a heavy blow.
- **Trunk, Stillness:** bolts slow enemies.
- **Attack I, Piercing Cold:** bolts pierce 2 enemies.
- **Attack II, Solace:** the finisher heals 4 HP.
- **Skill I, Last Rites:** enemies below a quarter of their health die at once (not bosses).
- **Skill II, Offering:** those enemies leave a heart.
- **Crown, Final Mercy:** the threshold rises to a third of their health.

### 7. Halo of the Saints: Choir
- **Basic:** single bolts, the finisher 2. Skill: one saint-light circles you for 5 s, shooting enemies.
- **Trunk, Halo:** bolts jump between enemies.
- **Attack I, Chorus:** normal casts fire 2 bolts, the finisher 3.
- **Attack II, Grace:** the finisher heals 3 HP.
- **Skill I, Trinity:** three saint-lights.
- **Skill II, Hymn:** the lights last 8 s and heal heroes they pass.
- **Crown, Benediction:** the lights also remove poison and slow.

## As built (2026-12-18)
Code: `lib/game/combat/upgrades.dart` (tree data, what each locked node takes away), gates in
`lib/game/skill_caster.dart`, perks in `apeiron_game.dart`, screen in `lib/features/skills/`.
Where the build differs from the design above:
- Locked attack nodes strip the combo back (no finisher, no pierce, smaller arc, shorter reach and so
  on), so a bought tree plays exactly like the weapon did before trees existed.
- The +4% per step between weapons is gone: every weapon is tuned to its class's free weapon.
- Simplified crowns: Anvil stuns where it lands (no wall slam); Butcher's Sated and Twin-Moon's Eclipse
  halve damage taken; Yew's Headhunter marks instead of a sure critical; Emberwing's Rebirth doubles the
  fire on the floor; Stormcaller's eye strikes two enemies; Gravedigger's Grave Dirt sets buried enemies
  burning; wisps' Skill II makes them last longer.
- Toll always stops enemies for 0.5 s; taunt comes with Skill I.
- Co-op partners see each other's skills fully upgraded (their trees are not sent).
