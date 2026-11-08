extends Interactable

## Kitchen radio. Cycling through stations: static, 1987 news, lullaby, prayer.
## Each click of E advances the station index. Wrap-around at the end.

const STATIONS := [
	"static",
	"news1987",
	"lullaby",
	"prayer",
]

const STATION_TEXT := {
	"static": "[ static ]",
	"news1987": """[ ...KFBK news at the hour... ]

The year is 1987. The President has asked Congress to consider new sanctions. Locally, a woman was found safe after going missing on the way home from her shift at the cannery.

In weather: rain through Tuesday.

...the rest fades to static...""",
	"lullaby": """[ a song, very faint ]

Someone humming — the same melody that plays upstairs, from the music box.

It's slower here. Older. Like a record spinning down.

The dial settles. The song ends. The static returns.""",
	"prayer": """[ a voice, low, sincere ]

'...and we ask you, Lord, to keep watch over those who cannot keep watch over themselves. To bring them home. To forgive what was done in your name, and what was done against it. Amen.'

A long breath. The signal cuts.""",
}

var _station_idx: int = 0

func _ready() -> void:
	super._ready()
	add_to_group("radio")
	prompt = "Change Station"

func interact() -> void:
	_station_idx = (_station_idx + 1) % STATIONS.size()
	var station: String = STATIONS[_station_idx]
	match station:
		"static":
			Game.show_message("[ static ]", 1.4)
		"news1987":
			Game.open_note("RADIO — KFBK 1987", STATION_TEXT["news1987"])
		"lullaby":
			Game.open_note("RADIO — lullaby", STATION_TEXT["lullaby"])
		"prayer":
			Game.open_note("RADIO — prayer", STATION_TEXT["prayer"])
	# Click sound
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_sfx"):
		var click := AudioStreamGenerator.new()
		click.mix_rate = 22050.0
		click.buffer_length = 0.04
		audio.call("play_sfx", click, -12.0)