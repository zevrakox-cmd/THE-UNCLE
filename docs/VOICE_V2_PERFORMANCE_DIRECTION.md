# Voice v2: scene-based performance direction

Authoring direction only. The full dialogue audit and script rewrite are not
complete. No new text or audition in this document is published in the game.
Human listening, the user's casting decisions, exact-word checks and all hard
audio gates remain required before any production batch.

## Casting and delivery

- English Chachu: Deepgram `flux-conor-en`, user-preferred capture pace 0.90.
  The 0.90 default-expression capture is the positive reference. The user
  requested a little more depth, but Deepgram has no documented pitch control;
  do not pitch-shift or assume calmer expression gives a deeper voice. The
  expressivity -1 sample sounded robotic to the user and is rejected.
- Hindi Chachu: Deepgram `flux-rajesh-hi`, preferred voice, still to be reviewed
  across moods. The proposed Urdu-script captions must match the spoken Hindi.
- Noor should sound like an 18–19-year-old young man; this is a casting target,
  not a change to his established age. English voices must be British or
  American. Farhan and the rest of the cast are not yet finally cast.
- Keep the same voice ID per character and language through all scenes. The
  English and Hindi actors are separate language performances; similarity of
  perceived identity across languages remains a listening requirement.

## Scene intent

These are acting targets, not text to send as dialogue. Do not assume a provider
can actually follow them. Any settings change must be tested and recorded.

| Scene / state | Performance and breath | Timing and action |
|---|---|---|
| Opening drive and station | Noor is tired and ordinary, polite to the attendant; curiosity shifts to unease when he learns the fuel was prepaid. No fear before the clue. | Respect the drive, phone and station exchange; wait for spoken lines, then preserve action gaps. |
| Porch welcome | Chachu recognizes family and speaks with familiar warmth; Noor apologizes, slightly embarrassed. Easy conversational breath. No overt menace. | Preserve the knock, footsteps, latch, door, gesture, camera, and step aside. |
| Dinner | Ordinary conversation and concern about Noor's mother; Chachu's possessive thinking shows only gradually. Avoid a horror-trailer delivery. | Keep the three separate bites, serving, cutlery, pauses and camera changes. Do not speak over a bite. |
| Television and police | A factual broadcaster; Chachu dismisses the news. Farhan is a tired, restrained officer; Noor is puzzled by his warning. | Device processing only after clean voice QA. Preserve the patrol, knock and interaction beats. |
| Night, hallway and blackout | Tiredness changes into surprise and then unease as events occur. No breathlessness before exertion. | Preserve door and camera beats; wait for speech safely before the next line. |
| Hiding and searching | Noor is quiet only when he has reason to avoid being heard. Chachu searches in a controlled, natural voice. No artificial growl. | Allow breathing and player action; don't add spoken stage directions or cut off barks. |
| Chase and escape | Urgency and effort reflect the action actually underway; short breaths may follow running, not every scary sentence. | Preserve gameplay timing and cancellation; audio must not force a camera or movement change. |
| Capture | The same Chachu identity has found Noor. Controlled authority, firm and close; he does not need to shout or sound monstrous. | Preserve the capture and camera beats, with time for the complete utterance. |

## Provider controls and audition plan

Deepgram Flux's native `expressivity` setting is a beta calm-to-animated
control, not a guarantee of a particular emotion or a pitch adjustment. Its
non-default values may increase pronunciation or hallucination errors. Keep
the chosen voice fixed, use restrained settings, and compare a candidate against
default output from the same voice and scene. Never insert instructions into
the spoken script. No offline pitch shifting, stretching, atempo or tightening.

Initial comparison: `evidence/voice_v2/chachu_scene_performance.html` contains
English Conor welcome at 0.90 speed with default and +1 expression, the selected
default capture, and Hindi Rajesh welcome and capture. The +1 welcome passed
automated checks but measured 3.46 words/sec versus 2.71 for the default; the
default welcome failed WER when ASR heard `newer` for Noor. The Hindi capture
failed primary WER at 18.75%; the transcript differs in spellings and words,
which require native listening and independent review. None is approved for
publication. Do not silently normalize the failures or assume +1 is warmer.

Test a small number of representative revised lines before batching. Check
warmth, anger, fear, hiding and exertion only when each is justified by the
actual scene; compare identity and performance across the same character's
lines. Retain raw WAV, request parameters, hash, transcript, WER, measured
timing and failed gates. A native Hindi/Urdu listener must check words and
captions. Display time after acceptance is actual audio length + 0.35 seconds;
sequential dialogue needs cancellation-safe completion waits. Preserve the
existing action gaps after the voice. Regenerate envelopes only from approved
final audio; apply radio/TV/phone effects only after clean audio passes QA.
