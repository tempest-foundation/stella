mod tests.bit;
import "harness.sl";
import "std/bit.sl";

/// Runs unit tests for `std.bit` rotations, bit counts, byte/bit swaps, and endian helpers.
pub fn run(s *mut tests.harness.Suite) {
	// Rotations (power-of-two widths including 0 and >= bitwidth shifts, plus non-power-of-two).
	s.check(std.bit.rotate.left<u8>(0x81, 0) == 0x81, "bit: rotl u8 by 0");
	s.check(std.bit.rotate.left<u8>(0x81, 1) == 0x03, "bit: rotl u8 by 1");
	s.check(std.bit.rotate.left<u8>(0x81, 9) == 0x03, "bit: rotl u8 wraps >= 8");
	s.check(std.bit.rotate.right<u8>(0x81, 1) == 0xc0, "bit: rotr u8 by 1");
	s.check(std.bit.rotate.right<u8>(0x81, 8) == 0x81, "bit: rotr u8 by 8");

	s.check(std.bit.rotate.left<u32>(0x12345678, 8) == 0x34567812, "bit: rotl u32");
	s.check(std.bit.rotate.right<u32>(0x12345678, 8) == 0x78123456, "bit: rotr u32");
	s.check(
		std.bit.rotate.left<u64>(0x0123456789abcdef, 16) == 0x456789abcdef0123,
		"bit: rotl u64"
	);
	s.check(
		std.bit.rotate.right<u64>(0x0123456789abcdef, 16) == 0xcdef0123456789ab,
		"bit: rotr u64"
	);
	let v128 u128 = ((0x1234 cast u128) << 112) | (0x5678 cast u128);
	s.check(
		std.bit.rotate.left<u128>(v128, 16) == (((0x5678 cast u128) << 16) | 0x1234),
		"bit: rotl u128"
	);
	s.check(std.bit.rotate.left<u12>(0xabc, 4) == 0xbca, "bit: rotl u12 non-pow2");
	s.check(std.bit.rotate.right<u12>(0xabc, 4) == 0xcab, "bit: rotr u12 non-pow2");
	s.check(std.bit.rotate.left<u12>(0xabc, 12) == 0xabc, "bit: rotl u12 by 12");

	// count_ones / count_zeros.
	s.check(std.bit.count_ones<u8>(0) == 0, "bit: popcnt u8(0)");
	s.check(std.bit.count_ones<u8>(0xff) == 8, "bit: popcnt u8(0xff)");
	s.check(std.bit.count_zeros<u8>(0x0f) == 4, "bit: count_zeros u8");
	s.check(std.bit.count_ones<u64>(0xaaaaaaaaaaaaaaaa) == 32, "bit: popcnt u64");
	s.check(std.bit.count_ones<u128>(~(0 cast u128)) == 128, "bit: popcnt u128(~0)");
	s.check(std.bit.count_ones<u12>(0xaaa) == 6, "bit: popcnt u12");

	// leading_zeros / trailing_zeros / leading_ones / trailing_ones / bit_width.
	s.check(std.bit.leading_zeros<u8>(0) == 8, "bit: clz u8(0)");
	s.check(std.bit.leading_zeros<u8>(1) == 7, "bit: clz u8(1)");
	s.check(std.bit.leading_zeros<u8>(0x80) == 0, "bit: clz u8(0x80)");
	s.check(std.bit.leading_zeros<u64>(0) == 64, "bit: clz u64(0)");
	s.check(std.bit.leading_zeros<u64>(1) == 63, "bit: clz u64(1)");
	s.check(std.bit.leading_zeros<u64>(1 cast u64 << 63) == 0, "bit: clz u64(msb)");
	s.check(std.bit.leading_zeros<u128>(0) == 128, "bit: clz u128(0)");
	s.check(std.bit.leading_zeros<u128>(1) == 127, "bit: clz u128(1)");
	s.check(std.bit.leading_zeros<u128>((1 cast u128) << 100) == 27, "bit: clz u128(1<<100)");

	s.check(std.bit.trailing_zeros<u8>(0) == 8, "bit: ctz u8(0)");
	s.check(std.bit.trailing_zeros<u8>(0x80) == 7, "bit: ctz u8(0x80)");
	s.check(std.bit.trailing_zeros<u64>(0) == 64, "bit: ctz u64(0)");
	s.check(std.bit.trailing_zeros<u64>(0x1000) == 12, "bit: ctz u64(0x1000)");
	s.check(std.bit.trailing_zeros<u128>((1 cast u128) << 70) == 70, "bit: ctz u128(1<<70)");
	s.check(std.bit.leading_ones<u8>(0xf0) == 4, "bit: leading_ones u8");
	s.check(std.bit.trailing_ones<u8>(0x07) == 3, "bit: trailing_ones u8");
	s.check(std.bit.bit_width<u32>(0) == 0 && std.bit.bit_width<u32>(1) == 1, "bit: bit_width 0/1");
	s.check(
		std.bit.bit_width<u32>(255) == 8 && std.bit.bit_width<u32>(256) == 9,
		"bit: bit_width 255/256"
	);

	// is_power_of_two / next_power_of_two.
	s.check(!std.bit.is_power_of_two<u32>(0), "bit: 0 not pow2");
	s.check(std.bit.is_power_of_two<u32>(1) && std.bit.is_power_of_two<u32>(64), "bit: 1,64 pow2");
	s.check(!std.bit.is_power_of_two<u32>(63), "bit: 63 not pow2");
	s.check(std.bit.next_power_of_two<u8>(0).unwrap() == 1, "bit: next_pow2 u8(0)");
	s.check(std.bit.next_power_of_two<u8>(1).unwrap() == 1, "bit: next_pow2 u8(1)");
	s.check(std.bit.next_power_of_two<u8>(5).unwrap() == 8, "bit: next_pow2 u8(5)");
	s.check(std.bit.next_power_of_two<u8>(128).unwrap() == 128, "bit: next_pow2 u8(128)");
	s.check(std.bit.next_power_of_two<u8>(129).is_none(), "bit: next_pow2 u8(129) overflow");
	s.check(std.bit.next_power_of_two<u8>(255).is_none(), "bit: next_pow2 u8(255) overflow");

	// swap_bytes / reverse_bits.
	s.check(std.bit.swap_bytes<u8>(0xab) == 0xab, "bit: swap_bytes u8");
	s.check(std.bit.swap_bytes<u16>(0x1234) == 0x3412, "bit: swap_bytes u16");
	s.check(std.bit.swap_bytes<u32>(0x12345678) == 0x78563412, "bit: swap_bytes u32");
	s.check(
		std.bit.swap_bytes<u64>(0x0123456789abcdef) == 0xefcdab8967452301,
		"bit: swap_bytes u64"
	);
	s.check(std.bit.swap_bytes<u24>(0x123456) == 0x563412, "bit: swap_bytes u24");
	s.check(std.bit.reverse_bits<u8>(0b10110000) == 0b00001101, "bit: reverse_bits u8");
	s.check(std.bit.reverse_bits<u32>(0x80000001) == 0x80000001, "bit: reverse_bits u32 sym");
	s.check(std.bit.reverse_bits<u32>(0x12345678) == 0x1e6a2c48, "bit: reverse_bits u32");
	s.check(
		std.bit.reverse_bits<u12>(0b1010_0000_0001) == 0b1000_0000_0101,
		"bit: reverse_bits u12"
	);

	// Endian read/write & conversion.
	let mut buf [16]u8;
	std.bit.endian.write.le<u8>(buf[0..1], 0x5a);
	s.check(std.bit.endian.read.le<u8>(buf[0..1]) == 0x5a, "bit: endian le u8");
	std.bit.endian.write.be<u8>(buf[0..1], 0xa5);
	s.check(std.bit.endian.read.be<u8>(buf[0..1]) == 0xa5, "bit: endian be u8");

	std.bit.endian.write.le<u32>(buf[0..4], 0x12345678);
	s.check(
		buf[0] == 0x78 && buf[1] == 0x56 && buf[2] == 0x34 && buf[3] == 0x12,
		"bit: endian write.le u32 bytes"
	);
	s.check(std.bit.endian.read.le<u32>(buf[0..4]) == 0x12345678, "bit: endian read.le u32");

	std.bit.endian.write.be<u64>(buf[0..8], 0x0102030405060708);
	s.check(buf[0] == 0x01 && buf[7] == 0x08, "bit: endian write.be u64 bytes");
	s.check(
		std.bit.endian.read.be<u64>(buf[0..8]) == 0x0102030405060708,
		"bit: endian read.be u64"
	);

	let orig u32 = 0xdeadbeef;
	s.check(std.bit.endian.from_le(std.bit.endian.to_le(orig)) == orig, "bit: to_le/from_le");
	s.check(std.bit.endian.from_be(std.bit.endian.to_be(orig)) == orig, "bit: to_be/from_be");
}
