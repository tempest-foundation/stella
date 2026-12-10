mod bind.sdl.audio;
import "./sdl.sl";

$[fn.abi(c), link.name]
extern fn SDL_OpenAudioDevice(device u32, spec *bind.sdl.AudioSpec) u32;

$[fn.abi(c), link.name]
extern fn SDL_PauseAudioDevice(device u32) bool;

$[fn.abi(c), link.name]
extern fn SDL_ResumeAudioDevice(device u32) bool;

$[fn.abi(c), link.name]
extern fn SDL_CloseAudioDevice(device u32);

$[fn.abi(c), link.name]
extern fn SDL_CreateAudioStream(
	source *bind.sdl.AudioSpec,
	destination *bind.sdl.AudioSpec
) *opaque;

$[fn.abi(c), link.name]
extern fn SDL_DestroyAudioStream(stream *opaque);

$[fn.abi(c), link.name]
extern fn SDL_PutAudioStreamData(stream *opaque, buffer *opaque, length i32) bool;

$[fn.abi(c), link.name]
extern fn SDL_GetAudioStreamData(stream *opaque, buffer *opaque, length i32) i32;

$[fn.abi(c), link.name]
extern fn SDL_GetAudioStreamAvailable(stream *opaque) i32;

$[fn.abi(c), link.name]
extern fn SDL_ClearAudioStream(stream *opaque) bool;

/// Managed handle wrapping an SDL_AudioStream pointer.
pub struct AudioStream {
	pub handle *opaque
}

impl bind.sdl.Disposable for AudioStream {
	fn destroy(self *Self) {
		SDL_DestroyAudioStream(self.handle);
	}
}

/// Audio device helpers.
pub mod device {
	/// Opens an SDL audio device with the requested specification.
	$!diag.discard("close or use opened audio device")
	pub fn open(device u32, spec *bind.sdl.AudioSpec) u32 {
		SDL_OpenAudioDevice(device, spec)
	}

	/// Pauses an open audio device.
	pub fn pause(device u32) bool {
		SDL_PauseAudioDevice(device)
	}

	/// Resumes a paused audio device.
	pub fn resume(device u32) bool {
		SDL_ResumeAudioDevice(device)
	}

	/// Closes an open audio device.
	pub fn close(device u32) {
		SDL_CloseAudioDevice(device);
	}
}

/// Audio stream helpers.
pub mod stream {
	/// Creates an audio stream converting from one specification to another.
	$!diag.discard("destroy or use created AudioStream")
	pub fn create(source *bind.sdl.AudioSpec, destination *bind.sdl.AudioSpec) AudioStream {
		.{ handle = SDL_CreateAudioStream(source, destination) }
	}

	/// Wraps a raw audio stream pointer in an AudioStream handle.
	pub fn wrap(raw *opaque) AudioStream {
		.{ handle = raw }
	}
}

/// Queues audio samples in an audio stream.
pub fn put(stream *AudioStream, buffer *opaque, length i32) bool {
	SDL_PutAudioStreamData(stream.handle, buffer, length)
}

/// Retrieves converted audio samples from an audio stream.
$!diag.discard("check bytes read from audio stream")
pub fn get(stream *AudioStream, buffer *opaque, length i32) i32 {
	SDL_GetAudioStreamData(stream.handle, buffer, length)
}

/// Returns the number of bytes currently available in an audio stream.
pub fn available(stream *AudioStream) i32 {
	SDL_GetAudioStreamAvailable(stream.handle)
}

/// Clears queued data from an audio stream.
pub fn clear(stream *AudioStream) bool {
	SDL_ClearAudioStream(stream.handle)
}
