with open('scenes/environment/house.tscn') as f:
    text = f.read()

idx = text.find('name="Player"')
if idx != -1:
    print(text[idx-50:idx+400])
else:
    print("Player not found in house.tscn")
