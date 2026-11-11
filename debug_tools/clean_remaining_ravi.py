import os

replacements = [
    ('scripts/enemy/guest_ai.gd', 'Ravi stops at the door', 'Uncle Nadeem stops at the door'),
    ('scripts/ui/credits.gd', "Subject Name: Ravi ('The Uncle')", "Subject Name: Uncle Nadeem ('The Uncle')"),
    ('scripts/ui/ending_card.gd', '"Ravi (the nephew)"', '"Aarav (the nephew)"'),
    ('scripts/systems/puzzles.gd', 'Ravi was a baby', 'Nadeem was a baby'),
    ('scripts/systems/procedural_text.gd', '"This is Ravi. The date is on the box.', '"This is Nadeem. The date is on the box.'),
    ('scripts/visual/dream_sequences.gd', "Ravi's chair is empty", "Uncle Nadeem's chair is empty"),
]

root_dir = 'g:/Games For Playstore/the-uncle'
for rel_path, old_s, new_s in replacements:
    full_path = os.path.join(root_dir, rel_path)
    if os.path.exists(full_path):
        with open(full_path, 'r', encoding='utf-8') as f:
            text = f.read()
        if old_s in text:
            text = text.replace(old_s, new_s)
            with open(full_path, 'w', encoding='utf-8') as f:
                f.write(text)
            print(f"Updated {rel_path}")
        else:
            print(f"Not found in {rel_path}: {old_s}")
