mod bind.raylib.audio;
import "./raylib.sl";

/// Uncompressed PCM audio sample buffer stored in CPU memory.
$mem.repr(c)
pub struct Wave {
	pub frame_count u32,
	pub sample_rate u32,
	pub sample_size u32,
	pub channels u32,
	pub data ?*mut opaque
}

/// Custom streaming PCM audio buffer handle.
$mem.repr(c)
pub struct AudioStream {
	pub buffer ?*mut opaque,
	pub processor ?*mut opaque,
	pub sample_rate u32,
	pub sample_size u32,
	pub channels u32
}

/// Playable sound effect backed by an `AudioStream`.
$mem.repr(c)
pub struct Sound {
	pub stream AudioStream,
	pub frame_count u32
}

/// Streamed music track intended for long audio files.
$mem.repr(c)
pub struct Music {
	pub stream AudioStream,
	pub frame_count u32,
	pub looping bool,
	pub ctx_type i32,
	pub ctx_data ?*mut opaque
}

$[fn.abi(c), link.name]
extern fn InitAudioDevice();

$[fn.abi(c), link.name]
extern fn CloseAudioDevice();

$[fn.abi(c), link.name]
extern fn IsAudioDeviceReady() bool;

$[fn.abi(c), link.name]
extern fn SetMasterVolume(volume f32);

$[fn.abi(c), link.name]
extern fn GetMasterVolume() f32;

$[fn.abi(c), link.name]
extern fn LoadWave(file_name [*]u8) Wave;

$[fn.abi(c), link.name]
extern fn LoadWaveFromMemory(file_type [*]u8, file_data [*]u8, data_size i32) Wave;

$[fn.abi(c), link.name]
extern fn IsWaveValid(w Wave) bool;

$[fn.abi(c), link.name]
extern fn LoadSound(file_name [*]u8) Sound;

$[fn.abi(c), link.name]
extern fn LoadSoundFromWave(w Wave) Sound;

$[fn.abi(c), link.name]
extern fn LoadSoundAlias(source Sound) Sound;

$[fn.abi(c), link.name]
extern fn IsSoundValid(s Sound) bool;

$[fn.abi(c), link.name]
extern fn UpdateSound(s Sound, data *opaque, frame_count i32);

$[fn.abi(c), link.name]
extern fn UnloadWave(w Wave);

$[fn.abi(c), link.name]
extern fn UnloadSound(s Sound);

$[fn.abi(c), link.name]
extern fn UnloadSoundAlias(alias Sound);

$[fn.abi(c), link.name]
extern fn ExportWave(w Wave, file_name [*]u8) bool;

$[fn.abi(c), link.name]
extern fn ExportWaveAsCode(w Wave, file_name [*]u8) bool;

$[fn.abi(c), link.name]
extern fn PlaySound(s Sound);

$[fn.abi(c), link.name]
extern fn StopSound(s Sound);

$[fn.abi(c), link.name]
extern fn PauseSound(s Sound);

$[fn.abi(c), link.name]
extern fn ResumeSound(s Sound);

$[fn.abi(c), link.name]
extern fn IsSoundPlaying(s Sound) bool;

$[fn.abi(c), link.name]
extern fn SetSoundVolume(s Sound, volume f32);

$[fn.abi(c), link.name]
extern fn SetSoundPitch(s Sound, pitch f32);

$[fn.abi(c), link.name]
extern fn SetSoundPan(s Sound, pan f32);

$[fn.abi(c), link.name]
extern fn WaveCopy(w Wave) Wave;

$[fn.abi(c), link.name]
extern fn WaveCrop(w *mut Wave, init_frame i32, final_frame i32);

$[fn.abi(c), link.name]
extern fn WaveFormat(w *mut Wave, sample_rate i32, sample_size i32, channels i32);

$[fn.abi(c), link.name]
extern fn LoadWaveSamples(w Wave) ?[*]mut f32;

$[fn.abi(c), link.name]
extern fn UnloadWaveSamples(samples ?[*]mut f32);

$[fn.abi(c), link.name]
extern fn LoadMusicStream(file_name [*]u8) Music;

$[fn.abi(c), link.name]
extern fn LoadMusicStreamFromMemory(file_type [*]u8, data [*]u8, data_size i32) Music;

$[fn.abi(c), link.name]
extern fn IsMusicValid(m Music) bool;

$[fn.abi(c), link.name]
extern fn UnloadMusicStream(m Music);

$[fn.abi(c), link.name]
extern fn PlayMusicStream(m Music);

$[fn.abi(c), link.name]
extern fn IsMusicStreamPlaying(m Music) bool;

$[fn.abi(c), link.name]
extern fn UpdateMusicStream(m Music);

$[fn.abi(c), link.name]
extern fn StopMusicStream(m Music);

$[fn.abi(c), link.name]
extern fn PauseMusicStream(m Music);

$[fn.abi(c), link.name]
extern fn ResumeMusicStream(m Music);

$[fn.abi(c), link.name]
extern fn SeekMusicStream(m Music, position f32);

$[fn.abi(c), link.name]
extern fn SetMusicVolume(m Music, volume f32);

$[fn.abi(c), link.name]
extern fn SetMusicPitch(m Music, pitch f32);

$[fn.abi(c), link.name]
extern fn SetMusicPan(m Music, pan f32);

$[fn.abi(c), link.name]
extern fn GetMusicTimeLength(m Music) f32;

$[fn.abi(c), link.name]
extern fn GetMusicTimePlayed(m Music) f32;

$[fn.abi(c), link.name]
extern fn LoadAudioStream(sample_rate u32, sample_size u32, channels u32) AudioStream;

$[fn.abi(c), link.name]
extern fn IsAudioStreamValid(st AudioStream) bool;

$[fn.abi(c), link.name]
extern fn UnloadAudioStream(st AudioStream);

$[fn.abi(c), link.name]
extern fn UpdateAudioStream(st AudioStream, data *opaque, frame_count i32);

$[fn.abi(c), link.name]
extern fn IsAudioStreamProcessed(st AudioStream) bool;

$[fn.abi(c), link.name]
extern fn PlayAudioStream(st AudioStream);

$[fn.abi(c), link.name]
extern fn PauseAudioStream(st AudioStream);

$[fn.abi(c), link.name]
extern fn ResumeAudioStream(st AudioStream);

$[fn.abi(c), link.name]
extern fn IsAudioStreamPlaying(st AudioStream) bool;

$[fn.abi(c), link.name]
extern fn StopAudioStream(st AudioStream);

$[fn.abi(c), link.name]
extern fn SetAudioStreamVolume(st AudioStream, volume f32);

$[fn.abi(c), link.name]
extern fn SetAudioStreamPitch(st AudioStream, pitch f32);

$[fn.abi(c), link.name]
extern fn SetAudioStreamPan(st AudioStream, pan f32);

$[fn.abi(c), link.name]
extern fn SetAudioStreamBufferSizeDefault(size i32);

$[fn.abi(c), link.name]
extern fn SetAudioStreamCallback(st AudioStream, callback bind.raylib.AudioCallback);

$[fn.abi(c), link.name]
extern fn AttachAudioStreamProcessor(st AudioStream, processor bind.raylib.AudioCallback);

$[fn.abi(c), link.name]
extern fn DetachAudioStreamProcessor(st AudioStream, processor bind.raylib.AudioCallback);

$[fn.abi(c), link.name]
extern fn AttachAudioMixedProcessor(processor bind.raylib.AudioCallback);

$[fn.abi(c), link.name]
extern fn DetachAudioMixedProcessor(processor bind.raylib.AudioCallback);

impl bind.raylib.Disposable for Wave {
	fn destroy(self *Self) {
		UnloadWave(*self);
	}
}

impl bind.raylib.Disposable for AudioStream {
	fn destroy(self *Self) {
		UnloadAudioStream(*self);
	}
}

impl bind.raylib.Disposable for Sound {
	fn destroy(self *Self) {
		UnloadSound(*self);
	}
}

impl bind.raylib.Disposable for Music {
	fn destroy(self *Self) {
		UnloadMusicStream(*self);
	}
}

impl Wave {
	/// Reports whether the wave buffer and parameters are valid.
	pub fn is_valid(self Self) bool {
		IsWaveValid(self)
	}

	/// Unloads the wave buffer from CPU memory.
	pub fn unload(self Self) {
		UnloadWave(self);
	}

	/// Creates a playable `Sound` from `self`.
	$!diag.discard("unload created Sound")
	pub fn to_sound(self Self) Sound {
		LoadSoundFromWave(self)
	}

	/// Exports the wave audio data to `file_name`.
	pub fn export_file(self Self, file_name [*]u8) bool {
		ExportWave(self, file_name)
	}

	/// Exports the wave sample data as a C header file.
	pub fn export_as_code(self Self, file_name [*]u8) bool {
		ExportWaveAsCode(self, file_name)
	}

	/// Returns a deep copy of `self`.
	$!diag.discard("unload copied Wave")
	pub fn copy(self Self) Wave {
		WaveCopy(self)
	}

	/// Crops `self` in-place to the frame range `[init_frame, final_frame]`.
	pub fn crop(self *mut Self, init_frame i32, final_frame i32) {
		WaveCrop(self, init_frame, final_frame);
	}

	/// Converts `self` in-place to the requested sample rate, bit depth, and channels.
	pub fn convert_format(self *mut Self, sample_rate i32, sample_size i32, channels i32) {
		WaveFormat(self, sample_rate, sample_size, channels);
	}

	/// Decodes samples as a 32-bit float array; unload with `wave.unload_samples`.
	$!diag.discard("unload samples with audio.wave.unload_samples")
	pub fn load_samples(self Self) ?[*]mut f32 {
		LoadWaveSamples(self)
	}
}

impl Sound {
	/// Reports whether the sound buffers are initialized and valid.
	pub fn is_valid(self Self) bool {
		IsSoundValid(self)
	}

	/// Creates a lightweight alias sharing sample data with `self`.
	$!diag.discard("unload alias with Sound.unload_alias")
	pub fn alias(self Self) Sound {
		LoadSoundAlias(self)
	}

	/// Updates the sound buffer with `frame_count` frames from `data`.
	pub fn update(self Self, data *opaque, frame_count i32) {
		UpdateSound(self, data, frame_count);
	}

	/// Unloads the sound and its sample buffer.
	pub fn unload(self Self) {
		UnloadSound(self);
	}

	/// Unloads a sound alias without freeing the shared sample data.
	pub fn unload_alias(self Self) {
		UnloadSoundAlias(self);
	}

	/// Starts playing `self`.
	pub fn play(self Self) {
		PlaySound(self);
	}

	/// Stops playing `self`.
	pub fn stop(self Self) {
		StopSound(self);
	}

	/// Pauses playback of `self`.
	pub fn pause(self Self) {
		PauseSound(self);
	}

	/// Resumes paused playback of `self`.
	pub fn resume(self Self) {
		ResumeSound(self);
	}

	/// Reports whether `self` is currently playing.
	pub fn is_playing(self Self) bool {
		IsSoundPlaying(self)
	}

	/// Sets playback volume (`1.0` is base level).
	pub fn set_volume(self Self, volume f32) {
		SetSoundVolume(self, volume);
	}

	/// Sets playback pitch multiplier (`1.0` is base pitch).
	pub fn set_pitch(self Self, pitch f32) {
		SetSoundPitch(self, pitch);
	}

	/// Sets stereo panning (`-1.0` left, `0.0` center, `1.0` right).
	pub fn set_pan(self Self, pan f32) {
		SetSoundPan(self, pan);
	}
}

impl Music {
	/// Reports whether the music stream context and buffers are valid.
	pub fn is_valid(self Self) bool {
		IsMusicValid(self)
	}

	/// Unloads the music stream and its context.
	pub fn unload(self Self) {
		UnloadMusicStream(self);
	}

	/// Starts playing the music stream.
	pub fn play(self Self) {
		PlayMusicStream(self);
	}

	/// Reports whether the music stream is currently playing.
	pub fn is_playing(self Self) bool {
		IsMusicStreamPlaying(self)
	}

	/// Refills internal streaming buffers for `self`; call once per frame.
	pub fn update(self Self) {
		UpdateMusicStream(self);
	}

	/// Stops playing the music stream.
	pub fn stop(self Self) {
		StopMusicStream(self);
	}

	/// Pauses the music stream.
	pub fn pause(self Self) {
		PauseMusicStream(self);
	}

	/// Resumes a paused music stream.
	pub fn resume(self Self) {
		ResumeMusicStream(self);
	}

	/// Seeks playback to `position` seconds.
	pub fn seek(self Self, position f32) {
		SeekMusicStream(self, position);
	}

	/// Sets music volume (`1.0` is base level).
	pub fn set_volume(self Self, volume f32) {
		SetMusicVolume(self, volume);
	}

	/// Sets music pitch multiplier (`1.0` is base pitch).
	pub fn set_pitch(self Self, pitch f32) {
		SetMusicPitch(self, pitch);
	}

	/// Sets stereo panning (`-1.0` left, `0.0` center, `1.0` right).
	pub fn set_pan(self Self, pan f32) {
		SetMusicPan(self, pan);
	}

	/// Returns the total duration of the music track in seconds.
	pub fn time_length(self Self) f32 {
		GetMusicTimeLength(self)
	}

	/// Returns the elapsed playback time in seconds.
	pub fn time_played(self Self) f32 {
		GetMusicTimePlayed(self)
	}
}

impl AudioStream {
	/// Reports whether the audio stream buffers are initialized.
	pub fn is_valid(self Self) bool {
		IsAudioStreamValid(self)
	}

	/// Unloads the audio stream and frees its buffers.
	pub fn unload(self Self) {
		UnloadAudioStream(self);
	}

	/// Pushes `frame_count` frames from `data` into the stream buffer.
	pub fn update(self Self, data *opaque, frame_count i32) {
		UpdateAudioStream(self, data, frame_count);
	}

	/// Reports whether any internal buffer is ready to be refilled.
	pub fn is_processed(self Self) bool {
		IsAudioStreamProcessed(self)
	}

	/// Starts playing the audio stream.
	pub fn play(self Self) {
		PlayAudioStream(self);
	}

	/// Pauses the audio stream.
	pub fn pause(self Self) {
		PauseAudioStream(self);
	}

	/// Resumes a paused audio stream.
	pub fn resume(self Self) {
		ResumeAudioStream(self);
	}

	/// Reports whether the audio stream is currently playing.
	pub fn is_playing(self Self) bool {
		IsAudioStreamPlaying(self)
	}

	/// Stops the audio stream.
	pub fn stop(self Self) {
		StopAudioStream(self);
	}

	/// Sets stream volume (`1.0` is base level).
	pub fn set_volume(self Self, volume f32) {
		SetAudioStreamVolume(self, volume);
	}

	/// Sets stream pitch multiplier (`1.0` is base pitch).
	pub fn set_pitch(self Self, pitch f32) {
		SetAudioStreamPitch(self, pitch);
	}

	/// Sets stereo panning (`-1.0` left, `0.0` center, `1.0` right).
	pub fn set_pan(self Self, pan f32) {
		SetAudioStreamPan(self, pan);
	}

	/// Registers a callback invoked on the audio thread to supply new frames.
	pub fn set_callback(self Self, callback bind.raylib.AudioCallback) {
		SetAudioStreamCallback(self, callback);
	}

	/// Attaches a stereo float DSP processor to `self`.
	pub fn attach_processor(self Self, processor bind.raylib.AudioCallback) {
		AttachAudioStreamProcessor(self, processor);
	}

	/// Detaches a previously attached DSP processor from `self`.
	pub fn detach_processor(self Self, processor bind.raylib.AudioCallback) {
		DetachAudioStreamProcessor(self, processor);
	}
}

/// Audio device lifecycle and master volume helpers.
pub mod device {
	/// Initializes the audio playback device and context.
	pub fn init() {
		InitAudioDevice();
	}

	/// Closes the audio playback device and context.
	pub fn close() {
		CloseAudioDevice();
	}

	/// Reports whether the audio device is initialized.
	pub fn is_ready() bool {
		IsAudioDeviceReady()
	}

	/// Sets the master listener volume (`1.0` is base level).
	pub fn set_master_volume(volume f32) {
		SetMasterVolume(volume);
	}

	/// Returns the current master listener volume.
	pub fn master_volume() f32 {
		GetMasterVolume()
	}
}

/// CPU audio wave loading helpers.
pub mod wave {
	/// Loads wave data from `file_name`.
	$!diag.discard("unload loaded Wave")
	pub fn load(file_name [*]u8) Wave {
		LoadWave(file_name)
	}

	/// Loads wave data from an in-memory buffer (`file_type` is extension such as `c".wav"`).
	$!diag.discard("unload loaded Wave")
	pub fn from_memory(file_type [*]u8, file_data [*]u8, data_size i32) Wave {
		LoadWaveFromMemory(file_type, file_data, data_size)
	}

	/// Frees a float sample buffer returned by `Wave.load_samples`.
	pub fn unload_samples(samples ?[*]mut f32) {
		UnloadWaveSamples(samples);
	}
}

/// Playable sound effect loading helpers.
pub mod sound {
	/// Loads a sound effect from `file_name`.
	$!diag.discard("unload loaded Sound")
	pub fn load(file_name [*]u8) Sound {
		LoadSound(file_name)
	}

	/// Creates a playable `Sound` from a CPU `Wave`.
	$!diag.discard("unload loaded Sound")
	pub fn from_wave(w Wave) Sound {
		LoadSoundFromWave(w)
	}
}

/// Streamed music loading helpers.
pub mod music {
	/// Opens a music stream from `file_name`.
	$!diag.discard("unload loaded Music")
	pub fn load(file_name [*]u8) Music {
		LoadMusicStream(file_name)
	}

	/// Opens a music stream from an in-memory buffer (`file_type` such as `c".ogg"`).
	$!diag.discard("unload loaded Music")
	pub fn from_memory(file_type [*]u8, data [*]u8, data_size i32) Music {
		LoadMusicStreamFromMemory(file_type, data, data_size)
	}
}

/// Custom PCM audio stream creation and default buffer configuration helpers.
pub mod stream {
	/// Creates a raw PCM `AudioStream` with the given format parameters.
	$!diag.discard("unload loaded AudioStream")
	pub fn load(sample_rate u32, sample_size u32, channels u32) AudioStream {
		LoadAudioStream(sample_rate, sample_size, channels)
	}

	/// Sets the default buffer size in frames for newly created audio streams.
	pub fn set_buffer_size_default(size i32) {
		SetAudioStreamBufferSizeDefault(size);
	}
}

/// Global audio mixer DSP processor helpers.
pub mod mixed {
	/// Attaches a stereo float DSP processor to the entire audio mixer output.
	pub fn attach_processor(processor bind.raylib.AudioCallback) {
		AttachAudioMixedProcessor(processor);
	}

	/// Detaches a DSP processor from the audio mixer output.
	pub fn detach_processor(processor bind.raylib.AudioCallback) {
		DetachAudioMixedProcessor(processor);
	}
}
