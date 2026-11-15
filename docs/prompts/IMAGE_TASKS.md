# Image tasks for GPT image generation (THE UNCLE)

The game is a PS1-style (low-poly, low-res textures) Pakistani horror game. Every image below is used as a texture, so:
no text inside the image unless the spec asks for it, no watermark, no border unless asked, FICTIONAL people only
(never a real or famous person). Save each as PNG at exactly the path and size given (the game picks them up
automatically - if a file is missing it falls back to a plain placeholder, so nothing breaks).

Folder: `G:\Games For Playstore\the-uncle\assets\story_art\` . After saving, the developer (or Claude) runs a Godot
import; nothing else is needed.

## 1. MISSING-poster photos (3) - 512 x 640, portrait
Grainy black-and-white photocopy of a passport-style ID photo, head and shoulders, plain light background, slightly
uneven toner, a little dirty, looks photocopied many times. South-Asian (Pakistani) people:
- `missing_bilal.png` - Bilal Ahmed, 17, thin teenage boy, short black hair, school-uniform white shirt collar, shy.
- `missing_sana.png` - Sana Riaz, 22, young woman, dupatta over the hair, university student look, neutral face.
- `missing_imran.png` - Imran Shah, 31, man with a short beard, work shirt, electrician; tired eyes.

## 2. Polaroids for Chacha's "family" wall (4) - 512 x 512 (the photo area only, no white Polaroid frame)
Faded, warm, slightly over-exposed instant-photo colours, taken from a little too close, unsettling: the person sits at
a dining table with a plate in front of them, looking at the camera, forced smile. Same three people as above:
- `polaroid_bilal.png`, `polaroid_sana.png`, `polaroid_imran.png`
- `polaroid_room.png` - an EMPTY chair at the same dining table, the plate set, nobody there (the one waiting for Arham).

## 3. Newspaper - 768 x 1024, portrait
`newspaper_daily_awaz.png` - front page of a cheap local Pakistani newspaper "Daily Awaz" (masthead in Urdu script
روزنامہ آواز and small English "DAILY AWAZ"), main headline in English: "SECOND DISAPPEARANCE IN GULSHAN ENCLAVE",
a grainy photo of a dark forest road at night under the headline, columns of small illegible text, slightly yellowed
newsprint, creased. (Text can be imperfect - it is read at low resolution; the readable version is in the game's note.)

## 4. Phone wallpaper - 720 x 1440, portrait
`phone_wallpaper.png` - an old family photograph (1990s colour film look, faded) used as a phone wallpaper: a boy of
about 12 (Arham) standing between his father and his uncle (Chacha Nadeem, 40s, moustache, kind smile) in front of a
two-storey suburban house with a small porch at dusk. Warm, nostalgic, slightly sad. Leave the top 20 % calm (the
clock is drawn over it).

## 5. (Release time only) Store art
`assets/store_assets/feature_graphic_1024x500.png` - dark horror key art: a two-storey house at night, one lit upstairs
window with a man's silhouette watching, a car's headlights on the driveway, title "THE UNCLE" in a serif horror font
on the left. Only when the developer asks for store work.
