path = 'g:/Games For Playstore/the-uncle/scripts/systems/story_quest_director.gd'
with open(path, 'r', encoding='utf-8') as f:
    text = f.read()

text = text.replace('visit my uncle, Ravi.', 'visit my uncle, Nadeem.')
text = text.replace('_spawn_uncle_ravi', '_spawn_uncle_nadeem')
text = text.replace('UncleRaviActor', 'UncleNadeemActor')
text = text.replace('plate_ravi', 'plate_nadeem')

with open(path, 'w', encoding='utf-8') as f:
    f.write(text)

print("Replaced all Ravi occurrences in story_quest_director.gd")
