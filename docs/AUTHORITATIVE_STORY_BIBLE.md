# THE UNCLE — Authoritative Story Bible & Narrative Architecture

**Version**: 1.0.0  
**Target Platform**: Godot 4.7.2 GL Compatibility (Windows / Mobile)  
**Genre**: Domestic Psychological Survival Horror (PSX aesthetic, Granny-like physical escape structure)  
**Document Status**: Authoritative / Binding  

---

## 1. Creative Identity & Thematic Vision

*THE UNCLE* is a grounded, atmospheric domestic horror game set in a quiet residential colony in South Asia. Unlike typical supernatural horror games filled with generic monsters, ancient curses, or laboratory viruses, *The Uncle* derives its terror from the gradual corruption of the familiar.

A visit to an aging, beloved relative begins with warmth, home-cooked food, nostalgia, and quiet domestic comfort. Over the course of the night, ordinary routines twist into survival mechanics as Aarav discovers that his uncle is deeply linked to recent local disappearances in the colony.

### Core Pillars
1. **Believable Domestic Grounding**: The house feels lived-in, warm, and ordinary. Interactions are physical (opening a fridge, heating food in an oven, locking a door with a key, sitting at a dining table).
2. **Pacing by Player Action**: Progression advances through completed player actions and authentic environmental cues, never because the player happened to cross a trigger boundary.
3. **No Cheap Tropes**: No full-screen flashing jumpscares, no giant exposition speeches, no artificial keypad puzzle codes.
4. **Understated Psychological Tension**: Dialogue is written in natural English or conversational Hinglish (using Latin script). Silence, ambient house creaks, and domestic appliances carry suspense.

---

## 2. Dramatis Personae

### Aarav (Protagonist)
- **Role**: Playable first-person protagonist.
- **Background**: Young adult visiting his uncle Ravi after several years of absence due to work and life.
- **Personality**: Grounded, polite, slightly sarcastic when comfortable, observant.
- **Voice Style**: Restrained, natural speech. Doesn't talk to himself excessively; his inner monologue highlights genuine observations.

### Uncle Ravi (Antagonist)
- **Role**: Aarav's maternal uncle.
- **Background**: Lives alone in the family home. Polite, unhurried, and initially welcoming.
- **Personality (Chapter 1)**: Believably warm, dry humor, sentimental about family routine ("I like things where they belong").
- **Personality (Chapter 3+)**: Quiet, possessive, cold, and calculating. He treats the locked house as his kingdom where guests are kept from leaving.
- **Key Motive**: Connected to the recent disappearances in Shanti Enclave; uses a hidden maintenance passage and locked storage to hide crimes.

### Sub-Inspector Farhan Ali (Supporting)
- **Role**: Local police officer investigating community disappearances.
- **Background**: Stationed at the Shanti Enclave police post.
- **Personality**: Professional, weary, practical. Visiting houses late at night out of genuine concern for missing residents.

---

## 3. Five-Chapter Narrative Structure

```
+---------------------------------------------------------------------------------------+
| PROLOGUE: ARRIVAL                                                                      |
| P01: Drive along Colony Road (Radio News: Missing Persons in Shanti Enclave)           |
| P02: Car Parks at Briar Lane (Aarav exits car, first-person exterior control)          |
| P03: Front Porch Knock (Uncle Ravi opens door, greets Aarav warmly, invites him in)   |
+---------------------------------------------------------------------------------------+
                                           |
                                           v
+---------------------------------------------------------------------------------------+
| CHAPTER ONE: AN ORDINARY EVENING                                                      |
| E01: Enter House & Welcome (Drop bag in foyer, Ravi prepares dinner)                  |
| E02: Dinner at Table (Dialogue: mother, travel, "I like things where they belong")     |
| E03: Living Room & TV (CRT broadcast mentions missing residents; Ravi brushes it off) |
| E04: Ravi Bedtime (Uncle walks upstairs, enters bedroom, closes door)                 |
| E05: Late-Night Hunger (Aarav visits kitchen, opens fridge, retrieves spaghetti)      |
| E06: Oven Interaction (Place dish in oven, start heating timer ~60-90s)               |
| E07: Police Knock (Knock at front door: Sub-Inspector Farhan Ali warns about night)   |
|      Aarav locks front door with physical key.                                        |
| E08: Oven Dings (Retrieve hot food from kitchen)                                      |
| E09: Hallway Startle (Upstairs hallway: Ravi getting water; innocent startle)         |
| E10: Player Sleeps (Aarav lies in guest bed, lamp off, screen fades to black)         |
+---------------------------------------------------------------------------------------+
                                           |
                                           v
+---------------------------------------------------------------------------------------+
| CHAPTER TWO: THE BLACKOUT                                                             |
| B01: Wake in the Dark (Midnight power outage, pickup flashlight from nightstand)       |
| B02: Downstairs Inspection (Light switches dead, breaker tripped)                      |
| B03: Distant Silhouette (Figure seen outside through front window in the garden)      |
| B04: Check Ravi's Room (Ravi appears asleep in bed; window creak; Ravi is gone!)      |
| B05: Search Bedroom (Bed vacated; hints of concealed route)                           |
| B06: House is Locked (Front door deadbolted from outside; garage door unpowered)      |
| B07: Garage Thumping (Impact behind garage door; investigated)                         |
| B08: Kitchen Window (Rear window latch unlatched, access to enclosed rear yard)       |
+---------------------------------------------------------------------------------------+
                                           |
                                           v
+---------------------------------------------------------------------------------------+
| CHAPTER THREE: THE HOUSE THAT LOCKED                                                  |
| H01: First True Threat (Ravi seen across garden/corridor: "You shouldn't be out here") |
| H02: The Hunt Begins (Stealth, sound lures, crouch, flashlight toggle, hiding)        |
| H03: Evidence of Disappearances (Cassette tapes, personal belongings of victims)       |
| H04: Hidden Service Passage (Concealed corridor between house and basement storage)    |
| H05: Officer Farhan's Dropped Radio (Crucial evidence of outside struggle)            |
+---------------------------------------------------------------------------------------+
                                           |
                                           v
+---------------------------------------------------------------------------------------+
| CHAPTER FOUR: GET OUT                                                                 |
| G01: Garage Power Restoration / Manual Release Bypass                                 |
| G02: Gate Key & Bolt Cutters Collection                                               |
| G03: Final Colony Gate Escape under Pursuit                                           |
| G04: Ending A (Escape without all evidence: mystery unresolved)                       |
| G05: Ending B (Escape with full police evidence: crimes exposed)                       |
+---------------------------------------------------------------------------------------+
```

---

## 4. Narrative State Progression Graph

The game state is managed centrally via `StoryQuestDirector.StoryStage`:

| Stage Enum | Description | Transition Requirement |
| :--- | :--- | :--- |
| `PROLOGUE_DRIVE` | Car moves down colony road with radio news | Drive path completed |
| `PROLOGUE_PARKED` | Car parked, Aarav has first-person control | Player steps onto front porch |
| `PORCH_GREETING` | Player knocks/rings doorbell at front door | Ravi opens door & welcomes Aarav |
| `ENTER_HOUSE` | Aarav enters foyer; front door closes | Player moves toward dining room |
| `DINNER_TABLE` | Aarav & Ravi eat dinner; dialogue plays | Cutlery & conversation complete |
| `TV_EVENING` | Watching TV news in living room | TV segment watched, Ravi yawns |
| `UNCLE_BEDTIME` | Ravi walks upstairs to sleep | Ravi enters bedroom & closes door |
| `KITCHEN_HUNGER` | Aarav decides to get food | Fridge opened, spaghetti retrieved |
| `OVEN_COOKING` | Spaghetti placed in oven; timer running | Cooking timer >= 25s triggers police knock |
| `POLICE_ENCOUNTER` | Knock at front door; Sub-Inspector Ali dialogue | Conversation ends, officer departs |
| `DOOR_LOCKED` | Aarav locks front door with physical deadbolt key | Door locked action performed |
| `OVEN_RETRIEVED` | Oven dings; Aarav retrieves heated food | Dish taken from oven |
| `UPSTAIRS_STARTLE` | Heading upstairs; Ravi steps out for water | Dialogue complete, Ravi returns to bed |
| `PLAYER_SLEEP` | Aarav gets into guest bed; lamp off; fade black | Bed interact -> Sleep sequence |
| `BLACKOUT_ACTIVE` | Aarav wakes to total blackout; flashlight picked up | Power outage initiated |
| `STREET_SILHOUETTE` | Looking through window at distant silhouette | Window inspected |
| `UNCLE_DISAPPEARANCE` | Visiting Ravi's room; bed empty; noise sounds | Service passage discovered |
| `SURVIVAL_MODE` | House locked tight; hostile evasion active | Full survival gameplay |

---

## 5. Dialogue & Script Registry (Romanized Latin)

### Scene P01 (Radio Broadcast)
- **NEWSREADER**: *"Police are still searching for two residents who went missing near Shanti Enclave earlier this week. Anyone with information is asked to contact the local station... Residents are advised to avoid isolated roads after dark."*
- **Aarav**: *"That's comforting."*

### Scene P03 (Front Porch Greeting)
- **Aarav**: *"Uncle? It's Aarav."*
- **Ravi**: *"Aray, Aarav! You made it."*
- **Aarav**: *"Finally. I almost missed the turn."*
- **Ravi**: *"These streets all look the same at night. Come in, beta."*

### Scene E01 (Entering the House)
- **Ravi**: *"Leave your bag there. You must be tired."*
- **Aarav**: *"Long drive. I haven't eaten since afternoon."*
- **Ravi**: *"Good. I was just about to serve dinner."*

### Scene E02 (Dinner Conversation)
- **Ravi**: *"How's your mother doing?"*
- **Aarav**: *"She's alright. Keeps asking why you don't visit."*
- **Ravi**: *"Travel isn't as easy as it used to be."*
- **Aarav**: *"You said that five years ago."*
- **Ravi**: *(laughs dryly)* *"Then I suppose I've been old for five years."*
- **Aarav**: *"Place hasn't changed much."*
- **Ravi**: *"I like things where they belong."*

### Scene E03 (Living Room TV)
- **Aarav**: *"They're still talking about those missing people."*
- **Ravi**: *"People talk. Doesn't mean they know anything."*
- **Aarav**: *"Police came around here?"*
- **Ravi**: *"Once. Asked the same questions they ask everybody... There's tea in the kitchen if you want some."*

### Scene E04 (Ravi Bedtime)
- **Ravi**: *"I'm going upstairs. You should get some sleep too."*
- **Aarav**: *"Yeah. In a bit."*
- **Ravi**: *"Your old room's ready. I changed the sheets."*

### Scene E07 (Sub-Inspector Farhan Ali)
- **Officer**: *"Sorry. Didn't mean to frighten you."*
- **Aarav**: *"Where did you come from?"*
- **Officer**: *"Sub-Inspector Farhan Ali. I'm checking on a few houses in the area."*
- **Aarav**: *"At this hour?"*
- **Officer**: *"I know. Sorry. Two people haven't come home, and their families are worried."*
- **Aarav**: *"I heard something about that on the radio."*
- **Officer**: *"If you see anyone acting strangely, don't approach them. Call the station."*
- **Aarav**: *"I'm staying with my uncle."*
- **Officer**: *"Then just make sure you both stay inside tonight."*
- **Aarav**: *"Alright. Thanks."*
- **Officer**: *"Good night."*

### Scene E09 (Upstairs Hallway Startle)
- **Aarav**: *"God! Uncle, you scared me."*
- **Ravi**: *"Sorry, beta. Couldn't sleep."*
- **Aarav**: *"You alright?"*
- **Ravi**: *"Just getting some water. Go on, get some rest."*

---

## 6. Technical State Contracts

1. **Camera Transitions**: Every cinematic must interpolate smoothly from and back to player `Camera3D`, restoring `Input.MOUSE_MODE_CAPTURED` and mouse look without pitch inversion.
2. **Door & Lock Rigging**: Doors use real physical rotations. The front door key works physically; the lockout during Blackout is an external mechanical deadbolt.
3. **No Magic Teleportation**: Uncle Ravi's movements utilize `NavigationAgent3D` and the concealed service passage behind his wardrobe.
4. **Lighting & Atmosphere**: Warm tungsten incandescent lighting (2700K) throughout Chapter 1, plunging into deep pitch blackout with moonlight rim in Chapter 2.
