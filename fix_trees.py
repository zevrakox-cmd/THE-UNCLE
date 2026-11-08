path = r"G:\Games For Playstore\the-uncle\scenes\environment\house.tscn"
with open(path, "r", encoding="utf-8") as f:
    text = f.read()

# Fix Tree_Porch to actual front yard (-1.5, 0, 3.5)
text = text.replace(
    'transform = Transform3D(1.4, 0, 0, 0, 1.4, 0, 0, 0, 1.4, 2.5, 0, -3.5)',
    'transform = Transform3D(1.4, 0, 0, 0, 1.4, 0, 0, 0, 1.4, -1.5, 0, 3.5)'
)

# Fix Tree_FrontYard to front yard (5.5, 0, 3.8)
text = text.replace(
    'transform = Transform3D(1.2, 0, 0.7, 0, 1.4, 0, -0.7, 0, 1.2, 10.0, 0, -4.5)',
    'transform = Transform3D(1.2, 0, 0.7, 0, 1.4, 0, -0.7, 0, 1.2, 5.5, 0, 3.8)'
)

with open(path, "w", encoding="utf-8") as f:
    f.write(text)

print("Exterior trees moved outside the house!")
