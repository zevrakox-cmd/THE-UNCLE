"""Replace the faceless TV shapes with the generated, aligned actor atlas."""
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
p=ROOT/'scripts/fx/tv_news_screen.gd';text=p.read_text(encoding='utf8')
start=text.index('\t# anchor silhouette (left):')
end=text.index('\t# top bar: LIVE tag',start)
text=text[:start]+'''	# Four aligned stock frames: neutral, two mouth shapes, blink. This is
	# a pre-rendered fictional actor, so mobile pays no extra 3D viewport cost.
	_anchor_frame = AtlasTexture.new()
	_anchor_frame.atlas = load("res://assets/story_art/tv_anchor_atlas.png") as Texture2D
	_anchor_frame.region = Rect2(0, 0, 384, 256)
	var anchor_picture: TextureRect = TextureRect.new()
	anchor_picture.texture = _anchor_frame
	anchor_picture.position = Vector2(8, 30)
	anchor_picture.size = Vector2(348, 232)
	anchor_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	anchor_picture.stretch_mode = TextureRect.STRETCH_SCALE
	anchor_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_news.add_child(anchor_picture)
'''+text[end:]
text=text.replace('const SIZE := Vector2i(640, 360)','const I18N := preload("res://scripts/systems/i18n.gd")\nconst SIZE := Vector2i(640, 360)')
text=text.replace('var _mode: String = "off"','''var _mode: String = "off"
var _anchor_frame: AtlasTexture = null
var _speech_left: float = 0.0
var _speech_time: float = 0.0
const MOUTH_FRAMES: Array[int] = [0, 1, 2, 1, 0, 2, 0, 1]

func speak_for(seconds: float) -> void:
	_speech_left = maxf(seconds, 0.0)
	_speech_time = 0.0''')
text=text.replace('l.text = text','l.text = I18N.t(text)\n\tI18N.apply(l)')
text=text.replace('_head_a.text = String(HEADLINES[_headline_i][0])','_head_a.text = I18N.t(String(HEADLINES[_headline_i][0]))').replace('_head_b.text = String(HEADLINES[_headline_i][1])','_head_b.text = I18N.t(String(HEADLINES[_headline_i][1]))')
text=text.replace('\t_mode = mode','\t_mode = mode\n\tif mode != "news":\n\t\t_speech_left = 0.0',1)
text=text.replace('\t_ticker.position.x -= delta * 70.0','''	_speech_left = maxf(0.0, _speech_left - delta)
	_speech_time += delta
	if _anchor_frame != null:
		var frame_index: int = 0
		if _speech_left > 0.0:
			frame_index = MOUTH_FRAMES[int(_speech_time * 7.0) % MOUTH_FRAMES.size()]
		if fmod(_t, 5.3) < 0.12:
			frame_index = 3
		_anchor_frame.region = Rect2((frame_index % 2) * 384, (frame_index / 2) * 256, 384, 256)
	_ticker.position.x -= delta * 70.0''')
p.write_text(text,encoding='utf8')
print('Installed TV actor atlas and audio-timed mouth/blink frames')
