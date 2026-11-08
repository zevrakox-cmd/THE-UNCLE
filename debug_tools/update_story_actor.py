path = r"G:\Games For Playstore\the-uncle\scripts\systems\story_quest_director.gd"
with open(path, "rb") as f:
    content = f.read()
target = b'uncle_actor = get_parent().get_node_or_null("UncleRaviActor")'
replacement = b'uncle_actor = get_parent().get_node_or_null("UncleNadeemActor")\r\n\tif uncle_actor == null:\r\n\t\tuncle_actor = get_parent().get_node_or_null("UncleRaviActor")'
if target in content:
    new_content = content.replace(target, replacement)
    with open(path, "wb") as f:
        f.write(new_content)
    print("Updated story_quest_director.gd successfully")
else:
    print("Target not found in story_quest_director.gd")
