from PIL import Image

img = Image.open('evidence/baseline/test_zeroed_door_open.png')
w, h = img.size
# Crop around center bottom
# Uncle is in the middle doorway
crop = img.crop((int(w * 0.40), int(h * 0.50), int(w * 0.60), int(h * 0.90)))
crop.save('evidence/baseline/debug_crop_uncle_doorway.png')
print("Saved debug_crop_uncle_doorway.png")
