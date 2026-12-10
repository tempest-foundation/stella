mod bind.llvm.bitcode;
import "./core.sl";
import "./llvm.sl";

/// Managed handle wrapping an LLVMMemoryBufferRef.
pub struct MemoryBuffer {
	pub handle *opaque
}

impl bind.llvm.Disposable for MemoryBuffer {
	fn dispose(self *Self) {
		LLVMDisposeMemoryBuffer(self.handle);
	}
}

/// Wraps a raw `LLVMMemoryBufferRef` handle.
pub fn wrap_buffer(raw *opaque) MemoryBuffer {
	.{ handle = raw }
}

/// Returns a pointer to the start of the memory buffer.
pub fn start(mb *MemoryBuffer) [*]u8 {
	LLVMGetBufferStart(mb.handle)
}

/// Returns the byte length of the memory buffer.
pub fn size(mb *MemoryBuffer) usize {
	LLVMGetBufferSize(mb.handle)
}

$[fn.abi(c), link.name]
extern fn LLVMWriteBitcodeToFile(module *opaque, path [*]u8) i32;

$[fn.abi(c), link.name]
extern fn LLVMWriteBitcodeToMemoryBuffer(module *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMParseBitcodeInContext2(context *opaque, buffer *opaque, module *mut ?*opaque) i32;

$[fn.abi(c), link.name]
extern fn LLVMCreateMemoryBufferWithContentsOfFile(
	path [*]u8,
	buffer *mut ?*opaque,
	error_message *mut ?[*]u8
) i32;

$[fn.abi(c), link.name]
extern fn LLVMGetBufferStart(buffer *opaque) [*]u8;

$[fn.abi(c), link.name]
extern fn LLVMGetBufferSize(buffer *opaque) usize;

$[fn.abi(c), link.name]
extern fn LLVMDisposeMemoryBuffer(buffer *opaque);

/// Bitcode writing helpers.
pub mod write {
	/// Bitcode output targets.
	pub mod to {
		/// Writes module bitcode to a file at `path`.
		pub fn file(m *bind.llvm.core.Module, path [*]u8) i32 {
			LLVMWriteBitcodeToFile(m.handle, path)
		}

		/// Writes module bitcode into a newly allocated `MemoryBuffer`.
		pub fn memory(m *bind.llvm.core.Module) MemoryBuffer {
			wrap_buffer(LLVMWriteBitcodeToMemoryBuffer(m.handle))
		}
	}

}

/// Bitcode reading helpers.
pub mod read {
	/// Parses bitcode from `buffer` into `module_out` within `ctx`.
	pub fn in_context(
		ctx *bind.llvm.core.Context,
		buffer *MemoryBuffer,
		module_out *mut bind.llvm.core.Module
	) i32 {
		let mut raw_mod ?*opaque = null;
		let res = LLVMParseBitcodeInContext2(ctx.handle, buffer.handle, &raw_mod);
		if raw_mod != null {
			module_out.handle = raw_mod;
		}
		res
	}
}

/// Memory buffer constructors.
pub mod memory {
	/// Loads a file into a `MemoryBuffer`.
	pub fn from_file(path [*]u8, buffer_out *mut MemoryBuffer, error_message *mut ?[*]u8) i32 {
		let mut raw_buf ?*opaque = null;
		let res = LLVMCreateMemoryBufferWithContentsOfFile(path, &raw_buf, error_message);
		if raw_buf != null {
			buffer_out.handle = raw_buf;
		}
		res
	}
}
