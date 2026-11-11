path = 'g:/Games For Playstore/the-uncle/scripts/systems/story_quest_director.gd'
with open(path, 'r', encoding='utf-8') as f:
    text = f.read()

crlf = '\r\n' in text
norm = text.replace('\r\n', '\n')
old_s = '\t\ttw.tween_property(head, "position:y", 0.85, 0.65)\\\n\t\t\t.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)'
new_s = '\t\ttw.tween_property(head, "position:y", 1.20, 0.65)\\\n\t\t\t.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)'

if old_s in norm:
    norm = norm.replace(old_s, new_s, 1)
    out = norm.replace('\n', '\r\n') if crlf else norm
    with open(path, 'w', encoding='utf-8') as f:
        f.write(out)
    print('Updated head.position:y to 1.20m successfully.')
else:
    print('Failed to find old_s!')
