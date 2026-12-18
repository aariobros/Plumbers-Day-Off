#credit goes to Rodrick.tscn for this(it isnt necesary to credit me, but its greatly appreacited)
extends Node
var Music : AudioStreamPlayer
var music_bus = AudioServer.get_bus_index("Music")

signal beat(beat_number: int)

@export var bpm: float = 120.0
@export var first_beat_offset: float = 0.0 # Seconds of silence before beat 1

var _last_beat: int = -1
var _last_song_time: float = 0.0

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Music = AudioStreamPlayer.new()
	add_child(Music)
	Music.bus = "Music"
	get_tree().scene_changed.connect(update_music)
	update_music()

func update_music():
	var scene = get_tree().current_scene

	if scene == null:
		return

	# Check if the scene has the variable
	if "current_theme" in scene:
		var theme = scene.current_theme
		print(theme)
	

		# Don't restart same music
		if  Music.stream == theme and Music.playing:
			print("no theme")
			
			return
	

		Music.stream = theme
		Music.play()
	else:
		print("no themes")
# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if Music.stream == null:
		return
	if not Music.playing :
		_last_beat = -1
		_last_song_time = 0.0
		Music.play()
	else:
		# 1. Calculate raw latency-compensated playback position
		var raw_time: float = Music.get_playback_position() + AudioServer.get_time_since_last_mix()
		raw_time -= AudioServer.get_output_latency()

		# 2. Detect an actual song loop (a large drop in playback position, e.g., > 1 second)
		if raw_time < _last_song_time - 1.0:
			_last_beat = -1
			_last_song_time = 0.0

		# 3. Prevent micro-jitters from moving song_time backward
		var song_time: float = maxf(raw_time, _last_song_time)
		_last_song_time = song_time

		var adjusted_time: float = song_time - first_beat_offset

		# 4. Convert seconds into the current beat index
		var seconds_per_beat: float = 60.0 / bpm
		var current_beat: int = floori(adjusted_time / seconds_per_beat)

		# 5. Emit strictly once per beat
		if current_beat > _last_beat and current_beat >= 0:
			_last_beat = current_beat
			beat.emit(current_beat)
			#print("beat: ", current_beat)
