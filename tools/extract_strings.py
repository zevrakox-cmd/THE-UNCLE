import re, os
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = ""
for f in ("story_quest_director.gd", "captive_chapter.gd"):
    src += open(os.path.join(ROOT, "scripts", "systems", f), encoding="utf-8").read() + "\n"
obj = sorted(set(re.findall(r'set_objective\("((?:[^"\\]|\\.)+)"', src)))
sub = sorted(set(re.findall(r'show_subtitle\("([^"]+)",\s*"((?:[^"\\]|\\.)+)"', src)))
pr = sorted(set(re.findall(r'_create_interactable\("[A-Za-z0-9_]+",.*?,\s*"((?:[^"\\]|\\.)+)",\s*func', src)))
print(len(obj), "objectives")
for o in obj: print(" O|" + o)
print(len(sub), "subtitles")
for s in sub: print(" S|%s|%s" % s)
print(len(pr), "prompts")
for p in pr: print(" P|" + p)
