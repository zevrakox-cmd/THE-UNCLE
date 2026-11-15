# Claude's engine / 3D plan (2026-11-15, developer's latest asks) - Codex does voices v2 in parallel

| # | Item | How | Status |
|---|---|---|---|
| 1 | Car stop: real dash clock + glance, exit camera without a jump | wagon_model DashClock, intro_director _dash_look, live glide target | done |
| 2 | Modern interaction prompt | game_manager prompt pill (key badge + verb, fade/scale in, no key on touch) | done |
| 3 | Dinner: player actually eats (bites), better food dishes | supplied plate2 / pot models, bite interaction shrinking the portion, spoon clink, then the story continues | doing |
| 4 | Other houses' windows opaque + reflective; only Chachu's house glass see-through | material pass over the colony glass outside Chachu's house AABB | next |
| 5 | Farhan arrives by police car: drives up, parks (light bar), gets out, walks to the door, knocks, talks | police car model (GGBot PSX pack if present), officer_actor walk, at the police-knock beat | next |
| 6 | Fridge: open the door, light inside, look at / examine things (RE-style) | fridge door hinge + interior light + examinable items (Game.open_note / inspect) | next |
| 7 | Chachu: animation / detail pass | check clips, idle variety, face | later |
| 8 | Codex brief: dialogue choices (ask Chachu questions), slower horror pacing | docs/prompts/CODEX_DIALOGUE_CHOICES.md after voices v2 | later |
| 9 | Verify: parsecheck after each, one looks/station run per batch, full run at the end | | ongoing |
