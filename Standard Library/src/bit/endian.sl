mod std.bit.endian;
import "./ops.sl";

/// Reports whether the target machine uses little-endian byte order.
$[opt.inline, fn.pure]
pub export fn is_little() bool {
	let marker u16 = 1;
	let first *u8 = (&marker) cast _;
	*first == 1
}

/// Converts `x` from native byte order to little-endian.
$[opt.inline, fn.pure]
pub fn to_le<T u>(x T) T {
	if is_little() { x } else { std.bit.swap_bytes(x) }
}

/// Converts `x` from little-endian to native byte order.
$[opt.inline, fn.pure]
pub fn from_le<T u>(x T) T {
	if is_little() { x } else { std.bit.swap_bytes(x) }
}

/// Converts `x` from native byte order to big-endian.
$[opt.inline, fn.pure]
pub fn to_be<T u>(x T) T {
	if is_little() { std.bit.swap_bytes(x) } else { x }
}

/// Converts `x` from big-endian to native byte order.
$[opt.inline, fn.pure]
pub fn from_be<T u>(x T) T {
	if is_little() { std.bit.swap_bytes(x) } else { x }
}

/// Byte-order-independent decoders from unaligned byte slices.
pub mod read {
	/// Decodes a little-endian unsigned integer from the first `@of.size(T)` bytes of `src`.
	$opt.inline
	pub fn le<T u>(src []u8) T {
		const if @of.size(T) == 1 {
			src[0] cast T
		} else {
			let n usize = @of.size(T);
			let mut out T = 0;
			for let mut i usize = 0; i < n; i += 1 {
				out |= (src[i] cast T) << ((i * 8) cast T);
			}
			out
		}
	}

	/// Decodes a big-endian unsigned integer from the first `@of.size(T)` bytes of `src`.
	$opt.inline
	pub fn be<T u>(src []u8) T {
		const if @of.size(T) == 1 {
			src[0] cast T
		} else {
			let n usize = @of.size(T);
			let mut out T = 0;
			for let mut i usize = 0; i < n; i += 1 {
				out = (out << (8 cast T)) | (src[i] cast T);
			}
			out
		}
	}
}

/// Byte-order-independent encoders into unaligned byte slices.
pub mod write {
	/// Encodes `val` in little-endian order into the first `@of.size(T)` bytes of `dst`.
	$opt.inline
	pub fn le<T u>(dst []mut u8, val T) {
		const if @of.size(T) == 1 {
			dst[0] = val cast u8;
		} else {
			let n usize = @of.size(T);
			for let mut i usize = 0; i < n; i += 1 {
				dst[i] = ((val >> ((i * 8) cast T)) & 0xff) cast u8;
			}
		}
	}

	/// Encodes `val` in big-endian order into the first `@of.size(T)` bytes of `dst`.
	$opt.inline
	pub fn be<T u>(dst []mut u8, val T) {
		const if @of.size(T) == 1 {
			dst[0] = val cast u8;
		} else {
			let n usize = @of.size(T);
			for let mut i usize = 0; i < n; i += 1 {
				dst[i] = ((val >> (((n - 1 - i) * 8) cast T)) & 0xff) cast u8;
			}
		}
	}
}
