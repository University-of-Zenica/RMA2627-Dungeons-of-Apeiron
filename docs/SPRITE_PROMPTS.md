# Enemy sprite prompts (Gemini)

How to use, for every mob:
1. New Gemini chat. Paste **Step 1**, then paste the mob's **Design** block below it.
   Attach a game screenshot and the approved Crypt Guard sheet.
2. Fix the design until you like it ("darker", "bigger weapon", ...).
3. In the same chat, paste **Step 2**, then the mob's **Sheet** block below it.
   Attach the approved design.
4. Download as PNG, name it after the mob (e.g. `gnawling.png`).

Do Gnawling, Tomb Hound, Cistern Toad and Soul Lantern first: they test every body type.

---

## Step 1 (same for every mob)

```text
I'm making original enemy sprites for a dark medieval fantasy dungeon crawler
for phones. Attached: (1) a screenshot of the game, (2) the Crypt Guard, an
approved enemy. Match the Crypt Guard's art style EXACTLY: same pixel size,
same chunky low resolution, same outline, same shading, same amount of detail.

WORLD: An endless ancient dungeon beneath a fallen kingdom: crypts, prisons,
flooded cisterns, burned archives, forges, fungal caves. Torch-lit, grim,
decayed. Nothing sci-fi, neon, cute or cartoonish. Creatures look dangerous
and tragic, never funny.

STYLE:
- Chunky low-resolution pixel art, as if drawn on a 24x24 grid and scaled up
- Big square pixels of one consistent size, no anti-aliasing, blur or gradients
- 1px dark outline, at most 8 muted colours, 2 shades per material,
  light from the upper left
- Strong simple silhouette readable at tiny size
- Grounded proportions, not chibi: for humanoids the head is no bigger
  than a quarter of the body height
- High contrast: the character must stand out clearly against dark brown
  and grey stone floors
- Never round, cute or toy-like: gaunt, bloated, sharp or heavy, but
  always menacing

FRAMING:
- One character, full body, centred, neutral pose, facing RIGHT,
  side / slight 3/4 view
- Solid flat #FF00FF background edge to edge
- No magenta, pink or purple anywhere on the character
- No floor, shadow, scenery, text, border, particles or projectiles

```

## Step 2 (same for every mob)

```text
Now make a sprite sheet of this EXACT character. Same design, colours,
proportions, pixel size and style. Do not redesign or add anything.

One square image, a strict 4x4 grid of 16 equal cells, one frame per cell,
read left to right.

Rules:
- The IDLE row MUST show clearly visible movement. Four identical or
  nearly identical frames is WRONG. Frame 1 is the lowest pose, frame 3
  the highest, frames 2 and 4 in between. Between frame 1 and frame 3
  the head and shoulders move at least 2 big pixels up and down, the
  chest expands, and the arms or held item shift too. Someone flipping
  through the 4 frames must see the character breathing
- Facing RIGHT in every frame
- Same scale in every cell; feet (or lowest point) on the same baseline,
  except mid-air frames
- Anything it holds stays in the same hand and is visible in ALL 16 frames
  (except right after it throws something)
- Fully inside its cell with empty space around it
- Moves in place, does not travel across the cell
- Solid flat #FF00FF background everywhere
- No grid lines, numbers, text, shadows, motion blur, slash trails,
  projectiles, magic effects or particles

```

---

# Rooms 1+: The Upper Crypts

## 1. Shroudwalker
Slow, tough, hits hard up close.

Design:
```text
CHARACTER: Shroudwalker
BODY: Tall hunched humanoid, walks on two legs
SIZE: The same height as the Crypt Guard
DESCRIPTION: Bloated corpse wrapped in dirty off-white, yellowed burial linen
with dark brown rot stains, rotten grey-green flesh showing through torn gaps,
one sickly yellow eye glowing through the bandages, bloated belly, long heavy
arms hanging low
HOLDS: Nothing, bare fists
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, shoulders and head visibly rise and fall by 2 pixels
Row 2, MOVE: slow shuffling walk cycle, frame 1 left leg forward, frame 2 legs
passing, frame 3 right leg forward, frame 4 legs passing, arms swing heavily
Row 3, ATTACK: 1 raises both fists, 2 fists fully wound up over its head,
3 smashes both fists down in front of it at full extension, 4 recovering
Row 4, DEATH: 1 flinches from a hit, 2 staggers, 3 collapses, 4 lies dead on the ground
```

## 2. Gnawling
Fast and weak, comes in pairs, claws.

Design:
```text
CHARACTER: Gnawling
BODY: Small hunched humanoid, runs on two legs
SIZE: Smaller than the Crypt Guard, about 0.7x its height
DESCRIPTION: Hairless pale-grey crypt scavenger the size of a child, hunched,
long bony fingers with black claws, oversized ears, milky eyes
HOLDS: Nothing, claws
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, shoulders and head visibly rise and fall by 2 pixels,
ears twitching
Row 2, MOVE: fast hunched run cycle, frame 1 left leg forward, frame 2 legs passing,
frame 3 right leg forward, frame 4 legs passing, arms swing opposite to legs
Row 3, ATTACK: 1 pulls one clawed hand back, 2 fully wound up, 3 quick claw swipe
at full extension, 4 recovering
Row 4, DEATH: 1 flinches from a hit, 2 staggers, 3 collapses, 4 lies dead on the ground
```

## 3. Crypt Guard
Already done (the skeleton). It is the style reference for every other mob.

## 4. Grave Robber
Keeps its distance, fires a crossbow bolt.

Design:
```text
CHARACTER: Grave Robber
BODY: Thin humanoid, walks on two legs
SIZE: The same height as the Crypt Guard
DESCRIPTION: Thin human scavenger in a ragged brown hooded cloak and cloth face
mask, small unlit lantern hanging at the belt
HOLDS: Small wooden crossbow
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, shoulders and head visibly rise and fall by 2 pixels
Row 2, MOVE: run cycle, frame 1 left leg forward, frame 2 legs passing, frame 3
right leg forward, frame 4 legs passing, crossbow held low
Row 3, ATTACK: 1 raises the crossbow, 2 aims steadily at shoulder height,
3 recoils from the shot, 4 lowers it and reloads (no bolt in flight)
Row 4, DEATH: 1 flinches from a hit, 2 staggers, 3 collapses, 4 lies dead on the ground
```

## 5. Candle Wretch
Runs at you and blows up.

Design:
```text
CHARACTER: Candle Wretch
BODY: Small hunched creature, runs on two legs
SIZE: Smaller than the Crypt Guard, about 0.7x its height
DESCRIPTION: Small hunched creature of melted pale tallow, wax dripping down its
body, a thick black wick burning on its head, tiny ember eyes. The small flame
on the wick is part of the character
HOLDS: Nothing
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, body rises and falls by 2 pixels, wick flame flickers
Row 2, MOVE: frantic run cycle, frame 1 left leg forward, frame 2 legs passing,
frame 3 right leg forward, frame 4 legs passing, wax drips swinging
Row 3, ATTACK: 1 shudders, 2 body swells, 3 swells more with glowing orange cracks,
4 bulging fit to burst, wick flame huge
Row 4, DEATH: 1 flinches from a hit, 2 swells, 3 bursting apart into wax chunks,
4 a small smouldering puddle of wax on the ground
```

## 6. Grave Ooze
Slow, splits into Oozelets when it dies.

Design:
```text
CHARACTER: Grave Ooze
BODY: Blob of slime, no legs, wide and low
SIZE: About the Crypt Guard's width, but only 0.6x its height
DESCRIPTION: Murky translucent grey-green ooze with old bones and a small skull
floating inside it
HOLDS: Nothing
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, body pulsing, squashing and stretching slightly
Row 2, MOVE: squelching crawl, 1 squashed flat, 2 stretching forward and up,
3 bulging forward, 4 settling squashed again
Row 3, ATTACK: 1 pulls back into itself, 2 coiled tight, 3 a thick tendril of ooze
lashes forward at full extension, 4 tendril pulls back in
Row 4, DEATH: 1 flinches, 2 wobbles and cracks apart, 3 splits into blobs,
4 a small puddle with bones in it on the ground
```

## 6b. Oozelet
Only appears when a Grave Ooze splits.

Design:
```text
CHARACTER: Oozelet
BODY: Small blob of slime, no legs
SIZE: Much smaller than the Crypt Guard, about 0.5x its height
DESCRIPTION: A small piece of the same murky translucent grey-green ooze as the
Grave Ooze, with a single tooth floating inside
HOLDS: Nothing
```
Attach the Grave Ooze too, so it matches.

Sheet:
```text
Row 1, IDLE: 4 looping frames, body pulsing, squashing and stretching slightly
Row 2, MOVE: hopping, 1 squashed down, 2 stretching up, 3 slightly off the ground,
4 landing squashed
Row 3, ATTACK: 1 pulls back into itself, 2 coiled tight, 3 lunges forward stretched
out, 4 settles back
Row 4, DEATH: 1 flinches, 2 wobbles and cracks, 3 splashes apart, 4 a tiny puddle
on the ground
```

## 7. Ash Acolyte
Fires 3 cursed orbs in a spread that slow you.

Design:
```text
CHARACTER: Ash Acolyte
BODY: Robed humanoid, walks on two legs
SIZE: The same height as the Crypt Guard
DESCRIPTION: Cultist in ash-grey and rust-red hooded robes, face hidden behind
a cracked bone mask
HOLDS: Iron censer hanging on a chain
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, shoulders and head rise and fall by 2 pixels,
censer swaying gently
Row 2, MOVE: run cycle, frame 1 left leg forward, frame 2 legs passing, frame 3
right leg forward, frame 4 legs passing, robe swinging
Row 3, ATTACK: 1 pulls the censer close to the body, 2 swings it back and up,
3 swings it forward at full extension, 4 recovering
Row 4, DEATH: 1 flinches from a hit, 2 staggers, 3 collapses, 4 lies dead on the
ground, censer beside it
```

## 8. Tomb Hound
Dashes at you in a straight line.

Design:
```text
CHARACTER: Tomb Hound
BODY: Four-legged dog, low to the ground
SIZE: About the Crypt Guard's width, but only 0.7x its height
DESCRIPTION: Starved half-skeletal hound, patchy black fur, exposed ribs,
iron collar with a broken chain
HOLDS: Nothing
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, standing on four legs, ribs rising and falling,
head shifting by 2 pixels
Row 2, MOVE: gallop cycle, legs clearly moving, body rising and falling, loops seamlessly
Row 3, ATTACK: 1 crouches low, 2 coiled and leaning forward with teeth bared,
3 lunging bite with the body stretched fully horizontal, 4 skids to a stop
Row 4, DEATH: 1 flinches from a hit, 2 staggers, 3 collapses, 4 lies dead on its side
```

## 9. Shackled Brute
Long charge, knocks itself out if it hits a wall.

Design:
```text
CHARACTER: Shackled Brute
BODY: Huge humanoid, walks on two legs
SIZE: Bigger than the Crypt Guard, about 1.3x its height
DESCRIPTION: Huge escaped prisoner, scarred bare torso, riveted iron mask with
no eye holes, broken shackles and chain ends on both wrists
HOLDS: Nothing, chained fists
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, heavy breathing, shoulders and head rise and fall by 2 pixels
Row 2, MOVE: heavy run cycle, frame 1 left leg forward, frame 2 legs passing,
frame 3 right leg forward, frame 4 legs passing, chains swinging
Row 3, ATTACK: 1 lowers its masked head, 2 coiled and leaning forward like a bull,
3 charging head-first with the body nearly horizontal, 4 skids to a stop
Row 4, DEATH: 1 flinches from a hit, 2 staggers, 3 collapses to its knees,
4 lies dead on the ground
```

## 10. Cistern Toad
Leaps onto your spot, poisons.

Design:
```text
CHARACTER: Cistern Toad
BODY: Four-legged giant toad
SIZE: About the Crypt Guard's width, but only 0.7x its height
DESCRIPTION: Huge warty toad from the flooded cisterns, sickly yellow-green skin
with dark spots, bloated throat, dripping slime
HOLDS: Nothing
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, throat swelling and shrinking, body rising and
falling by 2 pixels
Row 2, MOVE: hopping, 1 squashed down, 2 stretching up, 3 slightly off the ground,
4 landing squashed
Row 3, ATTACK: 1 crouches deep, 2 pushes off, 3 high in the air with legs spread
(near the top of the cell), 4 landing hard, squashed flat
Row 4, DEATH: 1 flinches from a hit, 2 staggers, 3 collapses, 4 lies dead on its back
```

---

# Rooms 11+: The Gaols and Archives

## 11. Gaoler
Blocks hits from the front with a shield.

Design:
```text
CHARACTER: Gaoler
BODY: Heavyset armoured humanoid, walks on two legs
SIZE: The same height as the Crypt Guard
DESCRIPTION: Heavyset jailer in dented iron plate and a closed bucket helm,
ring of keys at the belt
HOLDS: Tower shield in the front hand, flanged mace in the back hand
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, shoulders and head rise and fall by 2 pixels,
shield held in front
Row 2, MOVE: run cycle, frame 1 left leg forward, frame 2 legs passing, frame 3
right leg forward, frame 4 legs passing, shield staying in front
Row 3, ATTACK: 1 draws the mace back, 2 mace fully raised over the shield,
3 mace strike at full extension, 4 recovering behind the shield
Row 4, DEATH: 1 flinches from a hit, 2 staggers, 3 collapses, 4 lies dead on the
ground, shield beside it
```

## 12. Soul Lantern
Floats and fires rings of 8 shots.

Design:
```text
CHARACTER: Soul Lantern
BODY: Floating object, no legs
SIZE: Smaller than the Crypt Guard, about 0.7x its height
DESCRIPTION: Floating black iron lantern on a broken chain, a pale green
trapped soul face visible behind the glass. The soul's light is part of
the character
HOLDS: Nothing
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, bobbing up and down by 3 pixels, chain swaying
Row 2, MOVE: drifting forward, tilting slightly forward, bobbing, chain trailing
behind, loops seamlessly
Row 3, ATTACK: 1 the soul dims and draws in, 2 the soul face contracts tightly,
3 the soul flares bright with its mouth wide open, 4 settles
Row 4, DEATH: 1 flinches, 2 glass cracks and the soul flickers, 3 lantern breaks
apart, 4 a small pile of broken iron and glass on the ground
```

## 13. Ink Shade
Vanishes and strikes from behind.

Design:
```text
CHARACTER: Ink Shade
BODY: Floating humanoid, no legs, lower body is dripping ink
SIZE: The same height as the Crypt Guard
DESCRIPTION: Humanoid shadow of spilled black ink from the burned archives,
dripping, scraps of torn yellowed pages stuck to it, long thin claws,
two white pinprick eyes
HOLDS: Nothing, long claws
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, bobbing up and down by 3 pixels, ink dripping
Row 2, MOVE: drifting forward, leaning slightly forward, bobbing, ink trailing
behind, loops seamlessly
Row 3, ATTACK: 1 draws one clawed arm back, 2 fully wound up, 3 long claw slash
at full extension, 4 recovering
Row 4, DEATH: 1 flinches, 2 flickers and drips apart, 3 collapses into ink,
4 a small ink puddle with page scraps on the ground
```

## 14. Chained Penitent
Double chain lash that slows you.

Design:
```text
CHARACTER: Chained Penitent
BODY: Gaunt humanoid, walks on two legs
SIZE: The same height as the Crypt Guard
DESCRIPTION: Gaunt prisoner wrapped head to toe in heavy rusted chains,
sackcloth hood, bare feet
HOLDS: A loose length of chain with a heavy padlock at the end
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, shoulders and head rise and fall by 2 pixels,
loose chain hanging
Row 2, MOVE: dragging run cycle, frame 1 left leg forward, frame 2 legs passing,
frame 3 right leg forward, frame 4 legs passing, chain dragging behind
Row 3, ATTACK: 1 swings the chain behind it, 2 fully wound up overhead,
3 lashes the chain forward at full extension, 4 pulls it back
Row 4, DEATH: 1 flinches from a hit, 2 staggers, 3 collapses, 4 lies dead in a
heap of chains
```

## 15. Crypt Chaplain
Heals nearby mobs, otherwise throws a hex bolt.

Design:
```text
CHARACTER: Crypt Chaplain
BODY: Old hunched humanoid, walks on two legs
SIZE: The same height as the Crypt Guard
DESCRIPTION: Old hunched priest in a dirty white and brown cassock, long grey
beard, unlit candle stubs on his shoulders
HOLDS: Bone-and-iron staff topped with a holy symbol
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, shoulders and head rise and fall by 2 pixels,
leaning on the staff
Row 2, MOVE: hobbling run cycle, frame 1 left leg forward, frame 2 legs passing,
frame 3 right leg forward, frame 4 legs passing, staff planted forward
Row 3, ATTACK: 1 pulls the staff close to the body, 2 raises it high,
3 thrusts it forward fully extended in blessing, 4 recovers
Row 4, DEATH: 1 flinches from a hit, 2 staggers, 3 collapses, 4 lies dead on the
ground, staff beside him
```

## 16. Rotcap
Lobs spore sacks under you, leaves poison when it dies.

Design:
```text
CHARACTER: Rotcap
BODY: Humanoid corpse, walks on two legs
SIZE: The same height as the Crypt Guard
DESCRIPTION: Corpse overgrown with bloated pale-brown fungus, mushroom caps
sprouting from its head and shoulders, round spore sacs on its back
HOLDS: Nothing
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, shoulders and head rise and fall by 2 pixels,
mushroom caps swaying
Row 2, MOVE: lurching walk cycle, frame 1 left leg forward, frame 2 legs passing,
frame 3 right leg forward, frame 4 legs passing
Row 3, ATTACK: 1 reaches back and tears a spore sac off its shoulder, 2 fully
cocked to throw, 3 throws it high with the arm extended (hand now empty),
4 recovers
Row 4, DEATH: 1 flinches from a hit, 2 staggers, 3 collapses, 4 lies dead on the
ground, overgrown with mushrooms
```

## 17. Mad Scribe
Throws 2 iron quill-knives at once.

Design:
```text
CHARACTER: Mad Scribe
BODY: Thin humanoid, walks on two legs
SIZE: The same height as the Crypt Guard
DESCRIPTION: Thin wild-eyed archivist in an ink-stained grey robe, cracked
spectacles, scrolls tucked into the belt
HOLDS: A fistful of long iron quills
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, shoulders and head rise and fall by 2 pixels,
twitching
Row 2, MOVE: run cycle, frame 1 left leg forward, frame 2 legs passing, frame 3
right leg forward, frame 4 legs passing, robe swinging
Row 3, ATTACK: 1 reaches back with the quills, 2 fully cocked, 3 throws flat and
hard with the arm extended (hand now empty), 4 recovers and grabs new quills
Row 4, DEATH: 1 flinches from a hit, 2 staggers, 3 collapses, 4 lies dead on the
ground among scattered scrolls
```

---

# Rooms 21+: The Drowned and the Damned

## 18. Leechborn
Dashes in and heals itself when it hits.

Design:
```text
CHARACTER: Leechborn
BODY: Pale bloated humanoid, runs on two legs
SIZE: The same height as the Crypt Guard
DESCRIPTION: Pale bloated humanoid with a round leech mouth full of teeth,
wet grey-green skin, ragged clothes, long arms
HOLDS: Nothing
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, shoulders and head rise and fall by 2 pixels,
round mouth pulsing
Row 2, MOVE: loping run cycle, frame 1 left leg forward, frame 2 legs passing,
frame 3 right leg forward, frame 4 legs passing, long arms swinging
Row 3, ATTACK: 1 crouches low, 2 coiled and leaning forward with the mouth opening,
3 lunging with the mouth wide open and the body nearly horizontal, 4 skids to a stop
Row 4, DEATH: 1 flinches from a hit, 2 staggers, 3 collapses, 4 lies dead on the ground
```

## 19. Ossuary Keeper
Rings a bell to raise Crypt Guards.

Design:
```text
CHARACTER: Ossuary Keeper
BODY: Hunched old humanoid, walks on two legs
SIZE: The same height as the Crypt Guard
DESCRIPTION: Hunched old gravedigger in a wide-brimmed hat and long dark coat,
pale face, spade strapped to his back
HOLDS: Large iron hand-bell
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, shoulders and head rise and fall by 2 pixels
Row 2, MOVE: hobbling run cycle, frame 1 left leg forward, frame 2 legs passing,
frame 3 right leg forward, frame 4 legs passing, coat swinging
Row 3, ATTACK: 1 pulls the bell close to the body, 2 raises it high,
3 swings it forward ringing at full extension, 4 lowers it
Row 4, DEATH: 1 flinches from a hit, 2 staggers, 3 collapses, 4 lies dead on the
ground, bell beside him
```

## 20. Cathedral Gargoyle
Heavy leap, can't be staggered.

Design:
```text
CHARACTER: Cathedral Gargoyle
BODY: Hunched four-legged stone creature
SIZE: Bigger than the Crypt Guard, about 1.3x its width
DESCRIPTION: Gargoyle of cracked grey granite, stubby folded wings, horns,
moss in the cracks, heavy claws
HOLDS: Nothing
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, crouched on all fours, shoulders and head rise and
fall by 2 pixels, wings twitching
Row 2, MOVE: prowling gallop cycle, legs clearly moving, body rising and falling,
loops seamlessly
Row 3, ATTACK: 1 crouches deep, 2 pushes off with wings half open, 3 high in the air
with claws spread (near the top of the cell), 4 landing hard
Row 4, DEATH: 1 flinches, 2 cracks spread across the stone, 3 breaks apart,
4 a small pile of rubble on the ground
```

## 21. Drowned Bride
Wails out rings of 12 cold shots that slow you.

Design:
```text
CHARACTER: Drowned Bride
BODY: Floating ghost, no legs, fades into mist below the knees
SIZE: The same height as the Crypt Guard
DESCRIPTION: Ghost of a drowned woman in a soaked, torn grey wedding dress and
veil, long wet dark hair hiding the face, pale blue-white see-through body
HOLDS: Nothing
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, bobbing up and down by 3 pixels, dress and hair swaying
Row 2, MOVE: drifting forward, leaning slightly forward, bobbing, dress and veil
flowing behind, loops seamlessly
Row 3, ATTACK: 1 draws her arms in, 2 curls up tightly, 3 head thrown back
screaming with arms spread wide, 4 settles
Row 4, DEATH: 1 flinches, 2 flickers and fades, 3 breaks apart into mist,
4 a small sodden pile of veil on the ground
```

## 22. Mire Crone
Lobs 3 pots of bile that poison the ground.

Design:
```text
CHARACTER: Mire Crone
BODY: Bent old humanoid, walks on two legs
SIZE: Slightly smaller than the Crypt Guard, about 0.9x its height
DESCRIPTION: Bent old swamp witch in rotting green-brown rags, bone necklace,
a string of clay jars at her belt
HOLDS: Clay pot
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, shoulders and head rise and fall by 2 pixels
Row 2, MOVE: hobbling run cycle, frame 1 left leg forward, frame 2 legs passing,
frame 3 right leg forward, frame 4 legs passing, rags swinging
Row 3, ATTACK: 1 reaches back with the pot, 2 fully cocked, 3 lobs it high with the
arm extended (hand now empty), 4 recovers and takes a new pot from her belt
Row 4, DEATH: 1 flinches from a hit, 2 staggers, 3 collapses, 4 lies dead on the
ground among broken jars
```

## 23. Flayed Stalker
3 rapid lunges in a row.

Design:
```text
CHARACTER: Flayed Stalker
BODY: Long-limbed creature, runs on all fours
SIZE: Bigger than the Crypt Guard, about 1.3x its width
DESCRIPTION: Tall long-limbed skinless predator, raw red-brown muscle and white
tendons, no eyes, wide jaw full of teeth
HOLDS: Nothing
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, crouched on all fours, shoulders and head rise and
fall by 2 pixels, jaw twitching
Row 2, MOVE: fast gallop cycle on all fours, legs clearly moving, body rising and
falling, loops seamlessly
Row 3, ATTACK: 1 crouches low, 2 coiled and leaning forward, 3 lunging with the
jaws open and the body stretched fully horizontal, 4 skids to a stop
Row 4, DEATH: 1 flinches from a hit, 2 staggers, 3 collapses, 4 lies dead on its side
```

## 24. Cinder Monk
Hurls a fan of 4 fireballs.

Design:
```text
CHARACTER: Cinder Monk
BODY: Robed humanoid, walks on two legs
SIZE: The same height as the Crypt Guard
DESCRIPTION: Monk in scorched black and orange robes, body cracked like charcoal
with embers glowing in the cracks, hands always on fire. The flames on the
hands are part of the character
HOLDS: Nothing, burning hands
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, shoulders and head rise and fall by 2 pixels,
hand flames flickering
Row 2, MOVE: run cycle, frame 1 left leg forward, frame 2 legs passing, frame 3
right leg forward, frame 4 legs passing, robe swinging
Row 3, ATTACK: 1 pulls both burning hands close to the chest, 2 raises them,
3 thrusts both hands forward fully extended, 4 recovers
Row 4, DEATH: 1 flinches, 2 cracks glow brighter, 3 crumbles apart,
4 a small pile of ash and embers on the ground
```

---

# Rooms 31+: The Deep Foundry and Below

## 25. Forge Golem
Smashes the ground all around itself.

Design:
```text
CHARACTER: Forge Golem
BODY: Massive humanoid construct, walks on two legs
SIZE: Much bigger than the Crypt Guard, about 1.5x its height
DESCRIPTION: Massive riveted iron construct, glowing orange furnace door in its
chest, chimney pipes on its shoulders, huge fists
HOLDS: Nothing, huge fists
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, shoulders rise and fall by 2 pixels, furnace flickering
Row 2, MOVE: heavy stomping walk cycle, frame 1 left leg forward, frame 2 legs
passing, frame 3 right leg forward, frame 4 legs passing
Row 3, ATTACK: 1 raises both fists, 2 fists high overhead, 3 smashes them into the
ground with the body low, 4 straightens up
Row 4, DEATH: 1 flinches, 2 furnace goes dark and plates crack, 3 falls apart,
4 a small heap of scrap iron on the ground
```

## 26. Black Templar
Double flail swing, blocks from the front.

Design:
```text
CHARACTER: Black Templar
BODY: Armoured knight, walks on two legs
SIZE: Bigger than the Crypt Guard, about 1.3x its height
DESCRIPTION: Fallen holy knight in blackened, battered plate armour, torn grey
tabard with a faded sun sigil, great helm with a narrow slit
HOLDS: Large shield in the front hand, flail in the back hand
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, shoulders and head rise and fall by 2 pixels,
shield held in front, flail head swaying
Row 2, MOVE: heavy run cycle, frame 1 left leg forward, frame 2 legs passing,
frame 3 right leg forward, frame 4 legs passing, shield staying in front
Row 3, ATTACK: 1 draws the flail back, 2 flail fully wound up over the shield,
3 flail strike at full extension, 4 recovering behind the shield
Row 4, DEATH: 1 flinches from a hit, 2 staggers, 3 falls to its knees, 4 lies dead
on the ground, shield beside it
```

## 27. Slag Fiend
Lobs 4 globs of molten slag, explodes when it dies.

Design:
```text
CHARACTER: Slag Fiend
BODY: Lumpy mound with two stumpy legs
SIZE: Bigger than the Crypt Guard, about 1.3x its width
DESCRIPTION: Walking mound of cooling slag, black crust with glowing orange cracks,
dripping molten drops, crude stone face. The glow is part of the character
HOLDS: Nothing
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, body pulsing, squashing and stretching slightly,
cracks flickering
Row 2, MOVE: lumbering walk cycle, frame 1 left leg forward, frame 2 legs passing,
frame 3 right leg forward, frame 4 legs passing
Row 3, ATTACK: 1 tears a glowing glob from its own body, 2 fully cocked to throw,
3 lobs it high with the arm extended (hand now empty), 4 recovers
Row 4, DEATH: 1 flinches, 2 swells with cracks glowing bright, 3 bursting apart,
4 a small smouldering puddle of slag on the ground
```

## 28. Headsman
Fast triple chop.

Design:
```text
CHARACTER: Headsman
BODY: Hulking humanoid, walks on two legs
SIZE: Bigger than the Crypt Guard, about 1.3x its height
DESCRIPTION: Hulking executioner in a black leather hood and bloodstained apron,
bare muscular arms
HOLDS: A butcher's cleaver in each hand
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, shoulders and head rise and fall by 2 pixels
Row 2, MOVE: heavy run cycle, frame 1 left leg forward, frame 2 legs passing,
frame 3 right leg forward, frame 4 legs passing, both cleavers visible
Row 3, ATTACK: 1 raises the front cleaver, 2 chops it down while raising the back
cleaver, 3 chops down with the back cleaver at full extension, 4 recovering
Row 4, DEATH: 1 flinches from a hit, 2 staggers, 3 falls to its knees, 4 lies dead
on the ground, cleavers beside it
```

## 29. Pale Harvester
Vanishes, strikes from behind, heals itself on hit.

Design:
```text
CHARACTER: Pale Harvester
BODY: Very tall thin floating figure, robe hides the legs
SIZE: Taller than the Crypt Guard, about 1.2x its height, but thin
DESCRIPTION: Gaunt, impossibly tall figure in tattered grey-white robes, hollow
face of stretched pale skin, long fingers
HOLDS: Rusted harvest sickle
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, bobbing up and down by 3 pixels, robe swaying
Row 2, MOVE: drifting forward, leaning slightly forward, bobbing, robe trailing
behind, loops seamlessly
Row 3, ATTACK: 1 draws the sickle back, 2 fully wound up, 3 wide sickle sweep at
full extension, 4 recovering
Row 4, DEATH: 1 flinches, 2 flickers and its robe tears, 3 collapses inward,
4 an empty heap of robes with the sickle on the ground
```

## 30. Stone Seer
Very fast single shot that slows you.

Design:
```text
CHARACTER: Stone Seer
BODY: Old humanoid, walks on two legs
SIZE: The same height as the Crypt Guard
DESCRIPTION: Blind ancient seer half turned to stone, cracked grey skin, eyes
sewn shut, a single third eye on the forehead
HOLDS: Cracked stone staff
```

Sheet:
```text
Row 1, IDLE: 4 looping frames, shoulders and head rise and fall by 2 pixels,
third eye blinking
Row 2, MOVE: slow run cycle, frame 1 left leg forward, frame 2 legs passing,
frame 3 right leg forward, frame 4 legs passing, staff planted forward
Row 3, ATTACK: 1 lowers its head, 2 raises the staff, 3 throws its head back as
the third eye opens wide, 4 recovers
Row 4, DEATH: 1 flinches, 2 cracks spread across the body, 3 crumbles apart,
4 a small pile of stone rubble on the ground
```
