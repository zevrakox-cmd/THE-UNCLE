extends SceneTree
func _init():
	var s_mp3 = load('res://assets/audio/voice/aarav_comforting.mp3')
	print('aarav_comforting.mp3: ', s_mp3 != null)
	var s_wav = load('res://assets/audio/voice/aarav_comforting.wav')
	print('aarav_comforting.wav: ', s_wav != null)
	quit(0)
