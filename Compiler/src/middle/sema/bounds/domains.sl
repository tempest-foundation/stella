mod middle.sema.bounds.domains;
import "front/aosoa.sl";
import "middle/types.sl";
import "std/mem.sl";

/// Arbitrary-precision signed integer for overflow-free interval & octagon arithmetic
/// across any Stella integer width (i1..iN, u1..uN).
pub struct BigInt {
	/// `neg` field.
	pub neg bool,
	/// `len` field.
	pub len usize,
	/// `inline` field.
	pub inline [4]u64,
	/// `ext` field.
	pub ext ?[*]mut u64
}

/// Integer width and signedness queries.
pub mod type_info {
	/// Executes `int_width`.
	pub fn int_width(ty ?*middle.types.StType) i32 {
		if ty == null {
			return 0;
		}
		let u *middle.types.StType = middle.types.underlying(ty mutcast);
		if u.kind == middle.types.TypeKind.IntLit {
			return 64;
		}
		if u.kind == middle.types.TypeKind.UInt || u.kind == middle.types.TypeKind.SInt
			|| u.kind == middle.types.TypeKind.Enum {
			return u.width;
		}
		0
	}

	/// Executes `is_signed`.
	pub fn is_signed(ty ?*middle.types.StType) bool {
		if ty == null {
			return true;
		}
		let u *middle.types.StType = middle.types.underlying(ty mutcast);
		if u.kind == middle.types.TypeKind.IntLit || u.kind == middle.types.TypeKind.SInt {
			return true;
		}
		if u.kind == middle.types.TypeKind.UInt {
			return false;
		}
		false
	}
}

/// Executes `is_checked_int_type`.
pub fn is_checked_int_type(ty ?*middle.types.StType) bool {
	if ty == null {
		return false;
	}
	let u ?*middle.types.StType = middle.types.underlying(ty mutcast);
	if u == null {
		return false;
	}
	return u.kind == middle.types.TypeKind.UInt || u.kind == middle.types.TypeKind.SInt
		|| u.kind == middle.types.TypeKind.IntLit;
}

/// `bi` namespace.
pub mod bi {
	pub mod u64_ops {
		/// Executes `from_u64`.
		pub fn of(v u64) BigInt {
			if v == 0 {
				return zero();
			}
			.{ neg = false, len = 1, inline = [v, 0, 0, 0], ext = null }
		}

		/// Executes `fits_u64`.
		pub fn fits(a BigInt) bool {
			!a.neg && a.len <= 1
		}

		/// Executes `to_u64`.
		pub fn into(a BigInt) u64 {
			if a.len == 0 {
				return 0;
			}
			let v = limb(&a, 0);
			if a.neg { (0 cast u64) -% v } else { v }
		}
	}

	pub mod i64_ops {
		/// Executes `from_i64`.
		pub fn of(v i64) BigInt {
			if v == 0 {
				return zero();
			}
			if v < 0 {
				let mag = (0 cast u64) -% (v cast u64);
				return .{ neg = true, len = 1, inline = [mag, 0, 0, 0], ext = null };
			}
			.{ neg = false, len = 1, inline = [v cast u64, 0, 0, 0], ext = null }
		}

		/// Executes `fits_i64`.
		pub fn fits(a BigInt) bool {
			if a.len == 0 {
				return true;
			}
			if a.len > 1 {
				return false;
			}
			let v = limb(&a, 0);
			if !a.neg {
				return (v >> 63) == 0;
			}
			v <= ((1 cast u64) << 63)
		}

		/// Executes `to_i64`.
		pub fn into(a BigInt) i64 {
			u64_ops.into(a) cast i64
		}
	}

	pub mod mag {
		pub fn cmp(a BigInt, b BigInt) i32 {
			if a.len < b.len {
				return -1;
			}
			if a.len > b.len {
				return 1;
			}
			let mut i = a.len;
			for i > 0 {
				i -= 1;
				let la = limb(&a, i);
				let lb = limb(&b, i);
				if la < lb {
					return -1;
				}
				if la > lb {
					return 1;
				}
			}
			0
		}

		pub fn add(a BigInt, b BigInt) BigInt {
			let max_len usize = if a.len > b.len { a.len } else { b.len };
			let mut r = zero();
			ensure_cap(&r, max_len + 1);
			let mut carry u64 = 0;
			for let mut i usize = 0; i < max_len; i += 1 {
				let la = limb(&a, i);
				let lb = limb(&b, i);
				let s1 = la +% lb;
				let c1 u64 = if s1 < la { 1 } else { 0 };
				let s2 = s1 +% carry;
				let c2 u64 = if s2 < s1 { 1 } else { 0 };
				set_limb(&r, i, s2);
				carry = c1 + c2;
			}
			r.len = max_len;
			if carry != 0 {
				set_limb(&r, max_len, carry);
				r.len = max_len + 1;
			}
			trim(&r);
			r
		}

		/// Assumes |a| >= |b|
		pub fn sub(a BigInt, b BigInt) BigInt {
			let mut r = zero();
			ensure_cap(&r, a.len);
			let mut borrow u64 = 0;
			for let mut i usize = 0; i < a.len; i += 1 {
				let la = limb(&a, i);
				let lb = limb(&b, i);
				let d1 = la -% lb;
				let b1 u64 = if la < lb { 1 } else { 0 };
				let d2 = d1 -% borrow;
				let b2 u64 = if d1 < borrow { 1 } else { 0 };
				set_limb(&r, i, d2);
				borrow = b1 + b2;
			}
			r.len = a.len;
			trim(&r);
			r
		}

		/// Executes `shr_mag`.
		pub fn shr(a BigInt, shift u64) BigInt {
			if a.len == 0 || shift == 0 {
				return a;
			}
			let word_shift = (shift / 64) cast usize;
			let bit_shift = shift % 64;
			if word_shift >= a.len {
				return zero();
			}
			let new_len = a.len - word_shift;
			let mut r = zero();
			ensure_cap(&r, new_len);
			r.len = new_len;
			for let mut i usize = 0; i < new_len; i += 1 {
				let lo = limb(&a, i + word_shift);
				let hi u64 = if i + word_shift + 1 < a.len && bit_shift != 0 {
					limb(&a, i + word_shift + 1) << (64 - bit_shift)
				} else {
					0
				};
				set_limb(&r, i, (lo >> bit_shift) | hi);
			}
			r.neg = a.neg;
			trim(&r);
			r
		}

		pub fn divmod(a BigInt, b BigInt, q_out *mut BigInt, r_out *mut BigInt) {
			if b.len == 0 {
				*q_out = zero();
				*r_out = zero();
				return;
			}
			if cmp(a, b) < 0 {
				*q_out = zero();
				*r_out = abs(a);
				return;
			}
			let total_bits = a.len * 64;
			let mut q = zero();
			ensure_cap(&q, a.len);
			q.len = a.len;
			let mut rem = zero();
			let mut bit = total_bits;
			for bit > 0 {
				bit -= 1;
				rem = shl(rem, 1);
				let wi = bit / 64;
				let idx = (bit % 64) cast u64;
				if ((limb(&a, wi) >> idx) & 1) != 0 {
					if rem.len == 0 {
						rem = one();
					} else {
						set_limb(&rem, 0, limb(&rem, 0) | 1);
					}
				}
				if cmp(rem, b) >= 0 {
					rem = sub(rem, b);
					set_limb(&q, wi, limb(&q, wi) | ((1 cast u64) << idx));
				}
			}
			trim(&q);
			trim(&rem);
			*q_out = q;
			*r_out = rem;
		}
	}

	pub mod trunc {
		/// Executes `div_trunc`.
		pub fn div(a BigInt, b BigInt) BigInt {
			if b.len == 0 {
				return zero();
			}
			let mut q = zero();
			let mut r = zero();
			mag.divmod(a, b, &q, &r);
			if q.len > 0 {
				q.neg = a.neg != b.neg;
			}
			q
		}

		/// Executes `rem_trunc`.
		pub fn rem(a BigInt, b BigInt) BigInt {
			if b.len == 0 {
				return zero();
			}
			let mut q = zero();
			let mut r = zero();
			mag.divmod(a, b, &q, &r);
			if r.len > 0 {
				r.neg = a.neg;
			}
			r
		}
	}

	pub mod div2 {
		/// Executes `floor_div2`.
		pub fn floor(a BigInt) BigInt {
			let q = mag.shr(a, 1);
			if a.neg && (limb(&a, 0) & 1) != 0 {
				return sub(q, one());
			}
			q
		}

		/// Executes `ceil_div2`.
		pub fn ceil(a BigInt) BigInt {
			let q = mag.shr(a, 1);
			if !a.neg && (limb(&a, 0) & 1) != 0 {
				return add(q, one());
			}
			q
		}
	}

	pub mod type_bound {
		/// Executes `type_min`.
		pub fn min(ty ?*middle.types.StType) BigInt {
			let w = type_info.int_width(ty);
			if w <= 0 {
				return i64_ops.of((-9223372036854775807 cast i64) -% 1);
			}
			if !type_info.is_signed(ty) {
				return zero();
			}
			// -(1 << (w - 1))
			neg(shl(one(), (w - 1) cast u64))
		}

		/// Executes `type_max`.
		pub fn max(ty ?*middle.types.StType) BigInt {
			if ty != null {
				let u *middle.types.StType = middle.types.underlying(ty mutcast);
				if u.kind == middle.types.TypeKind.IntLit {
					return u64_ops.of(0xFFFFFFFFFFFFFFFF);
				}
			}
			let w = type_info.int_width(ty);
			if w <= 0 {
				return i64_ops.of(9223372036854775807);
			}
			if !type_info.is_signed(ty) {
				// (1 << w) - 1
				return sub(shl(one(), w cast u64), one());
			}
			// (1 << (w - 1)) - 1
			sub(shl(one(), (w - 1) cast u64), one())
		}
	}

	fn ensure_cap(b *mut BigInt, need usize) {
		if need <= 4 {
			return;
		}
		if b.ext != null && b.len >= need {
			return;
		}
		let mut pa = std.mem.page.Allocator.init();
		let mut raw *mut u8;
		match pa.alloc(need * @of.size(u64), @of.align(u64)) {
			.Ok(p) => { raw = p; }
			.Err(_) => return
		}
		let buf [*]mut u64 = raw cast [*]mut u64;
		for let mut i usize = 0; i < need; i += 1 {
			buf[i] = 0;
		}
		let copy_n usize = if b.len < need { b.len } else { need };
		for let mut i usize = 0; i < copy_n; i += 1 {
			buf[i] = limb(b, i);
		}
		b.ext = buf;
	}

	/// Executes `limb`.
	pub fn limb(b *BigInt, i usize) u64 {
		if i >= b.len {
			return 0;
		}
		let ext ?[*]u64 = b.ext;
		if ext != null {
			return ext[i];
		}
		if i < 4 {
			return b.inline[i];
		}
		0
	}

	fn set_limb(b *mut BigInt, i usize, v u64) {
		let ext ?[*]mut u64 = b.ext;
		if ext != null {
			ext[i] = v;
		} else if i < 4 {
			b.inline[i] = v;
		}
	}

	fn trim(b *mut BigInt) {
		for b.len > 0 && limb(b, b.len - 1) == 0 {
			b.len -= 1;
		}
		if b.len == 0 {
			b.neg = false;
		}
	}

	/// Executes `zero`.
	pub fn zero() BigInt {
		.{ neg = false, len = 0, inline = [0, 0, 0, 0], ext = null }
	}

	/// Executes `one`.
	pub fn one() BigInt {
		.{ neg = false, len = 1, inline = [1, 0, 0, 0], ext = null }
	}

	/// Executes `neg_one`.
	pub fn neg_one() BigInt {
		.{ neg = true, len = 1, inline = [1, 0, 0, 0], ext = null }
	}

	/// Returns true if `a` is zero.
	pub fn is_zero(a BigInt) bool {
		a.len == 0
	}

	/// Returns true if `a` is strictly negative.
	pub fn is_neg(a BigInt) bool {
		a.len > 0 && a.neg
	}

	/// Executes `neg`.
	pub fn neg(a BigInt) BigInt {
		if a.len == 0 {
			return a;
		}
		let mut r = a;
		r.neg = !r.neg;
		r
	}

	/// Executes `abs`.
	pub fn abs(a BigInt) BigInt {
		let mut r = a;
		r.neg = false;
		r
	}

	/// Executes `cmp`.
	pub fn cmp(a BigInt, b BigInt) i32 {
		if a.len == 0 && b.len == 0 {
			return 0;
		}
		if a.neg != b.neg {
			return if a.neg { -1 } else { 1 };
		}
		let c = mag.cmp(a, b);
		if a.neg { -c } else { c }
	}

	/// Executes `eq`.
	pub fn eq(a BigInt, b BigInt) bool {
		cmp(a, b) == 0
	}

	/// Executes `lt`.
	pub fn lt(a BigInt, b BigInt) bool {
		cmp(a, b) < 0
	}

	/// Executes `le`.
	pub fn le(a BigInt, b BigInt) bool {
		cmp(a, b) <= 0
	}

	/// Executes `gt`.
	pub fn gt(a BigInt, b BigInt) bool {
		cmp(a, b) > 0
	}

	/// Executes `ge`.
	pub fn ge(a BigInt, b BigInt) bool {
		cmp(a, b) >= 0
	}

	/// Executes `min`.
	pub fn min(a BigInt, b BigInt) BigInt {
		if le(a, b) { a } else { b }
	}

	/// Executes `max`.
	pub fn max(a BigInt, b BigInt) BigInt {
		if ge(a, b) { a } else { b }
	}

	/// Executes `add`.
	pub fn add(a BigInt, b BigInt) BigInt {
		if a.len == 0 {
			return b;
		}
		if b.len == 0 {
			return a;
		}
		if a.neg == b.neg {
			let mut r = mag.add(a, b);
			if r.len > 0 {
				r.neg = a.neg;
			}
			return r;
		}
		let c = mag.cmp(a, b);
		if c == 0 {
			return zero();
		}
		if c > 0 {
			let mut r = mag.sub(a, b);
			r.neg = a.neg;
			return r;
		}
		let mut r = mag.sub(b, a);
		r.neg = b.neg;
		r
	}

	/// Executes `sub`.
	pub fn sub(a BigInt, b BigInt) BigInt {
		add(a, neg(b))
	}

	fn mul_u64_full(a u64, b u64, hi_out *mut u64) u64 {
		let mask32 u64 = 0xFFFFFFFF;
		let a0 u64 = a & mask32;
		let a1 = a >> 32;
		let b0 u64 = b & mask32;
		let b1 = b >> 32;
		let p00 = a0 *% b0;
		let p01 = a0 *% b1;
		let p10 = a1 *% b0;
		let p11 = a1 *% b1;
		let mid u64 = (p00 >> 32) +% (p01 & mask32) +% (p10 & mask32);
		*hi_out = p11 +% (p01 >> 32) +% (p10 >> 32) +% (mid >> 32);
		(p00 & mask32) | ((mid & mask32) << 32)
	}

	/// Executes `mul`.
	pub fn mul(a BigInt, b BigInt) BigInt {
		if a.len == 0 || b.len == 0 {
			return zero();
		}
		let rlen = a.len + b.len;
		let mut r = zero();
		ensure_cap(&r, rlen);
		r.len = rlen;
		for let mut i usize = 0; i < a.len; i += 1 {
			let ai = limb(&a, i);
			let mut carry u64 = 0;
			for let mut j usize = 0; j < b.len; j += 1 {
				let bj = limb(&b, j);
				let mut hi u64 = 0;
				let lo = mul_u64_full(ai, bj, &hi);
				let cur = limb(&r, i + j);
				let s1 = cur +% lo;
				let c1 u64 = if s1 < cur { 1 } else { 0 };
				let s2 = s1 +% carry;
				let c2 u64 = if s2 < s1 { 1 } else { 0 };
				set_limb(&r, i + j, s2);
				carry = hi +% c1 +% c2;
			}
			if carry != 0 {
				let prev = limb(&r, i + b.len);
				set_limb(&r, i + b.len, prev +% carry);
			}
		}
		r.neg = a.neg != b.neg;
		trim(&r);
		r
	}

	/// Executes `shl`.
	pub fn shl(a BigInt, shift u64) BigInt {
		if a.len == 0 || shift == 0 {
			return a;
		}
		let word_shift = (shift / 64) cast usize;
		let bit_shift = shift % 64;
		let new_len = a.len + word_shift + 1;
		let mut r = zero();
		ensure_cap(&r, new_len);
		r.len = new_len;
		let mut carry u64 = 0;
		for let mut i usize = 0; i < a.len; i += 1 {
			let w = limb(&a, i);
			let lo = (w << bit_shift) | carry;
			carry = if bit_shift == 0 { 0 } else { w >> (64 - bit_shift) };
			set_limb(&r, i + word_shift, lo);
		}
		set_limb(&r, a.len + word_shift, carry);
		r.neg = a.neg;
		trim(&r);
		r
	}

	/// Executes `shr_arith`.
	pub fn shr_arith(a BigInt, shift u64) BigInt {
		if a.len == 0 || shift == 0 {
			return a;
		}
		if !a.neg {
			return mag.shr(a, shift);
		}
		// Arithmetic right shift for negative: floor(a / 2^shift) = -ceil(|a| / 2^shift)
		let q = mag.shr(abs(a), shift);
		let back = shl(q, shift);
		if mag.cmp(back, a) != 0 {
			return neg(mag.add(q, one()));
		}
		if q.len == 0 { zero() } else { neg(q) }
	}

}

/// Non-relational closed integer interval [min, max].
pub struct Interval {
	/// `is_empty` field.
	pub is_empty bool,
	/// `min` field.
	pub min BigInt,
	/// `max` field.
	pub max BigInt
}

/// `interval` namespace.
pub mod interval {
	/// Executes `empty`.
	pub fn empty() Interval {
		.{ is_empty = true, min = bi.zero(), max = bi.zero() }
	}

	/// Executes `constant`.
	pub fn constant(v BigInt) Interval {
		.{ is_empty = false, min = v, max = v }
	}

	/// Executes `range`.
	pub fn range(lo BigInt, hi BigInt) Interval {
		if bi.gt(lo, hi) {
			return empty();
		}
		.{ is_empty = false, min = lo, max = hi }
	}

	/// Executes `top`.
	pub fn top(ty ?*middle.types.StType) Interval {
		if ty == null {
			return .{
				is_empty = false,
				min = bi.type_bound.min(null),
				max = bi.type_bound.max(null)
			};
		}
		return .{
			is_empty = false,
			min = bi.type_bound.min(ty),
			max = bi.type_bound.max(ty)
		};
	}

	/// Executes `eq`.
	pub fn eq(a Interval, b Interval) bool {
		if a.is_empty && b.is_empty {
			return true;
		}
		if a.is_empty != b.is_empty {
			return false;
		}
		bi.eq(a.min, b.min) && bi.eq(a.max, b.max)
	}

	/// Executes `join`.
	pub fn join(a Interval, b Interval) Interval {
		if a.is_empty {
			return b;
		}
		if b.is_empty {
			return a;
		}
		return .{
			is_empty = false,
			min = bi.min(a.min, b.min),
			max = bi.max(a.max, b.max)
		};
	}

	/// Executes `meet`.
	pub fn meet(a Interval, b Interval) Interval {
		if a.is_empty || b.is_empty {
			return empty();
		}
		range(bi.max(a.min, b.min), bi.min(a.max, b.max))
	}

	/// Executes `widen_threshold`.
	pub fn widen_threshold(
		prev Interval,
		next Interval,
		thresholds []BigInt,
		ty ?*middle.types.StType
	) Interval {
		if prev.is_empty {
			return next;
		}
		if next.is_empty {
			return prev;
		}
		let ty_min = bi.type_bound.min(ty);
		let ty_max = bi.type_bound.max(ty);

		let mut new_min = prev.min;
		if bi.lt(next.min, prev.min) {
			new_min = ty_min;
			for let mut i usize = 0; i < thresholds.len; i += 1 {
				let t = thresholds[i];
				if bi.le(t, next.min) && bi.ge(t, ty_min) && bi.gt(t, new_min) {
					new_min = t;
				}
			}
		}

		let mut new_max = prev.max;
		if bi.gt(next.max, prev.max) {
			new_max = ty_max;
			for let mut i usize = 0; i < thresholds.len; i += 1 {
				let t = thresholds[i];
				if bi.ge(t, next.max) && bi.le(t, ty_max) && bi.lt(t, new_max) {
					new_max = t;
				}
			}
		}

		range(new_min, new_max)
	}

	/// Executes `narrow`.
	pub fn narrow(prev Interval, next Interval) Interval {
		if prev.is_empty || next.is_empty {
			return empty();
		}
		return range(
			if bi.gt(next.min, prev.min) { next.min } else { prev.min },
			if bi.lt(next.max, prev.max) { next.max } else { prev.max }
		);
	}

	/// Executes `add`.
	pub fn add(a Interval, b Interval) Interval {
		if a.is_empty || b.is_empty {
			return empty();
		}
		range(bi.add(a.min, b.min), bi.add(a.max, b.max))
	}

	/// Executes `sub`.
	pub fn sub(a Interval, b Interval) Interval {
		if a.is_empty || b.is_empty {
			return empty();
		}
		range(bi.sub(a.min, b.max), bi.sub(a.max, b.min))
	}

	/// Executes `neg`.
	pub fn neg(a Interval) Interval {
		if a.is_empty {
			return empty();
		}
		range(bi.neg(a.max), bi.neg(a.min))
	}

	/// Executes `mul`.
	pub fn mul(a Interval, b Interval) Interval {
		if a.is_empty || b.is_empty {
			return empty();
		}
		let p1 = bi.mul(a.min, b.min);
		let p2 = bi.mul(a.min, b.max);
		let p3 = bi.mul(a.max, b.min);
		let p4 = bi.mul(a.max, b.max);
		let lo = bi.min(bi.min(p1, p2), bi.min(p3, p4));
		let hi = bi.max(bi.max(p1, p2), bi.max(p3, p4));
		range(lo, hi)
	}

	/// Executes `div`.
	pub fn div(a Interval, b Interval, ty ?*middle.types.StType) Interval {
		if a.is_empty || b.is_empty {
			return empty();
		}
		let zero = bi.zero();
		if bi.eq(b.min, zero) && bi.eq(b.max, zero) {
			return empty();
		}
		let mut blo = b.min;
		let mut bhi = b.max;
		if bi.eq(blo, zero) {
			blo = bi.one();
		} else if bi.eq(bhi, zero) {
			bhi = bi.neg_one();
		}
		if bi.lt(blo, zero) && bi.gt(bhi, zero) {
			let abs_a = bi.max(bi.abs(a.min), bi.abs(a.max));
			return meet(range(bi.neg(abs_a), abs_a), top(ty));
		}
		let q1 = bi.trunc.div(a.min, blo);
		let q2 = bi.trunc.div(a.min, bhi);
		let q3 = bi.trunc.div(a.max, blo);
		let q4 = bi.trunc.div(a.max, bhi);
		let lo = bi.min(bi.min(q1, q2), bi.min(q3, q4));
		let hi = bi.max(bi.max(q1, q2), bi.max(q3, q4));
		meet(range(lo, hi), top(ty))
	}

	/// Executes `rem`.
	pub fn rem(a Interval, b Interval, ty ?*middle.types.StType) Interval {
		if a.is_empty || b.is_empty {
			return empty();
		}
		let zero = bi.zero();
		if bi.eq(b.min, zero) && bi.eq(b.max, zero) {
			return empty();
		}
		let max_b_abs = bi.max(bi.abs(b.min), bi.abs(b.max));
		if bi.is_zero(max_b_abs) {
			return empty();
		}
		let bound = bi.sub(max_b_abs, bi.one());
		let lo BigInt = if bi.ge(a.min, zero) {
			zero
		} else {
			bi.max(a.min, bi.neg(bound))
		};
		let hi BigInt = if bi.le(a.max, zero) {
			zero
		} else {
			bi.min(a.max, bound)
		};
		meet(range(lo, hi), top(ty))
	}

	/// Executes `wrap`.
	pub fn wrap(iv Interval, ty ?*middle.types.StType) Interval {
		if iv.is_empty || !is_checked_int_type(ty) {
			return iv;
		}
		let ty_min = bi.type_bound.min(ty);
		let ty_max = bi.type_bound.max(ty);
		if bi.ge(iv.min, ty_min) && bi.le(iv.max, ty_max) {
			return iv;
		}
		if bi.eq(iv.min, iv.max) {
			let w = type_info.int_width(ty);
			if w > 0 {
				let modulus = bi.shl(bi.one(), w cast u64);
				let mut rem = bi.trunc.rem(iv.min, modulus);
				if bi.is_neg(rem) {
					rem = bi.add(rem, modulus);
				}
				if type_info.is_signed(ty) {
					let half = bi.shl(bi.one(), (w - 1) cast u64);
					if bi.ge(rem, half) {
						rem = bi.sub(rem, modulus);
					}
				}
				return constant(rem);
			}
		}
		top(ty)
	}

	/// Executes `sat`.
	pub fn sat(iv Interval, ty ?*middle.types.StType) Interval {
		if iv.is_empty || !is_checked_int_type(ty) {
			return iv;
		}
		let ty_min = bi.type_bound.min(ty);
		let ty_max = bi.type_bound.max(ty);
		let lo = bi.max(ty_min, bi.min(ty_max, iv.min));
		let hi = bi.max(ty_min, bi.min(ty_max, iv.max));
		range(lo, hi)
	}

	/// Executes `shl`.
	pub fn shl(a Interval, b Interval, ty ?*middle.types.StType) Interval {
		if a.is_empty || b.is_empty {
			return empty();
		}
		let w = type_info.int_width(ty);
		if w <= 0 {
			return top(ty);
		}
		let zero = bi.zero();
		let w_max = bi.i64_ops.of((w - 1) cast i64);
		let sb = meet(b, range(zero, w_max));
		if sb.is_empty {
			return empty();
		}
		if bi.eq(a.min, a.max) && bi.eq(sb.min, sb.max) && bi.u64_ops.fits(sb.min) {
			let v = bi.shl(a.min, bi.u64_ops.into(sb.min));
			return wrap(constant(v), ty);
		}
		top(ty)
	}

	/// Executes `shr`.
	pub fn shr(a Interval, b Interval, ty ?*middle.types.StType) Interval {
		if a.is_empty || b.is_empty {
			return empty();
		}
		let w = type_info.int_width(ty);
		if w <= 0 {
			return top(ty);
		}
		let zero = bi.zero();
		let w_max = bi.i64_ops.of((w - 1) cast i64);
		let sb = meet(b, range(zero, w_max));
		if sb.is_empty {
			return empty();
		}
		if bi.u64_ops.fits(sb.min) && bi.u64_ops.fits(sb.max) {
			let s_min = bi.u64_ops.into(sb.min);
			let s_max = bi.u64_ops.into(sb.max);
			let r1 = bi.shr_arith(a.min, s_min);
			let r2 = bi.shr_arith(a.min, s_max);
			let r3 = bi.shr_arith(a.max, s_min);
			let r4 = bi.shr_arith(a.max, s_max);
			let lo = bi.min(bi.min(r1, r2), bi.min(r3, r4));
			let hi = bi.max(bi.max(r1, r2), bi.max(r3, r4));
			return meet(range(lo, hi), top(ty));
		}
		top(ty)
	}
}

/// Bitwise known-0 and known-1 domain for low 64 bits (and upper bits for <=64-bit types).
pub struct KnownBits {
	/// `is_empty` field.
	pub is_empty bool,
	/// `zeros` field.
	pub zeros u64,
	/// `ones` field.
	pub ones u64
}

/// `kb` namespace.
pub mod kb {
	/// Executes `empty`.
	pub fn empty() KnownBits {
		.{ is_empty = true, zeros = 0, ones = 0 }
	}

	/// Executes `top`.
	pub fn top(ty ?*middle.types.StType) KnownBits {
		if ty == null {
			return .{ is_empty = false, zeros = 0, ones = 0 };
		}
		let w = type_info.int_width(ty);
		if w > 0 && w < 64 && !type_info.is_signed(ty) {
			let mask = ((1 cast u64) << (w cast u64)) - 1;
			return .{ is_empty = false, zeros = ~mask, ones = 0 };
		}
		.{ is_empty = false, zeros = 0, ones = 0 }
	}

	/// Executes `constant`.
	pub fn constant(v u64) KnownBits {
		.{ is_empty = false, zeros = ~v, ones = v }
	}

	/// Executes `normalize`.
	pub fn normalize(kb KnownBits) KnownBits {
		if kb.is_empty || (kb.zeros & kb.ones) != 0 {
			return empty();
		}
		kb
	}

	/// Executes `eq`.
	pub fn eq(a KnownBits, b KnownBits) bool {
		if a.is_empty && b.is_empty {
			return true;
		}
		if a.is_empty != b.is_empty {
			return false;
		}
		a.zeros == b.zeros && a.ones == b.ones
	}

	/// Executes `join`.
	pub fn join(a KnownBits, b KnownBits) KnownBits {
		if a.is_empty {
			return b;
		}
		if b.is_empty {
			return a;
		}
		return .{
			is_empty = false,
			zeros = a.zeros & b.zeros,
			ones = a.ones & b.ones
		};
	}

	/// Executes `meet`.
	pub fn meet(a KnownBits, b KnownBits) KnownBits {
		if a.is_empty || b.is_empty {
			return empty();
		}
		return normalize(.{
			is_empty = false,
			zeros = a.zeros | b.zeros,
			ones = a.ones | b.ones
		});
	}

	/// Executes `and`.
	pub fn and(a KnownBits, b KnownBits) KnownBits {
		if a.is_empty || b.is_empty {
			return empty();
		}
		return .{
			is_empty = false,
			zeros = a.zeros | b.zeros,
			ones = a.ones & b.ones
		};
	}

	/// Executes `or`.
	pub fn or(a KnownBits, b KnownBits) KnownBits {
		if a.is_empty || b.is_empty {
			return empty();
		}
		return .{
			is_empty = false,
			zeros = a.zeros & b.zeros,
			ones = a.ones | b.ones
		};
	}

	/// Executes `xor`.
	pub fn xor(a KnownBits, b KnownBits) KnownBits {
		if a.is_empty || b.is_empty {
			return empty();
		}
		return .{
			is_empty = false,
			zeros = (a.zeros & b.zeros) | (a.ones & b.ones),
			ones = (a.zeros & b.ones) | (a.ones & b.zeros)
		};
	}

	/// Executes `not`.
	pub fn not(a KnownBits) KnownBits {
		if a.is_empty {
			return empty();
		}
		return .{
			is_empty = false,
			zeros = a.ones,
			ones = a.zeros
		};
	}

	/// Executes `shl`.
	pub fn shl(a KnownBits, shift_iv Interval, ty ?*middle.types.StType) KnownBits {
		if a.is_empty || shift_iv.is_empty {
			return empty();
		}
		let w = type_info.int_width(ty);
		if w <= 0 || w > 64 {
			return top(ty);
		}
		if bi.eq(shift_iv.min, shift_iv.max) && bi.ge(shift_iv.min, bi.zero())
			&& bi.lt(shift_iv.min, bi.i64_ops.of(w cast i64)) && bi.u64_ops.fits(shift_iv.min) {
			let s = bi.u64_ops.into(shift_iv.min);
			let low_mask u64 =
				if s == 0 { 0 } else if s >= 64 { ~(0 cast u64) } else { ((1 cast u64) << s) - 1 };
			return .{
				is_empty = false,
				zeros = (a.zeros << s) | low_mask,
				ones = a.ones << s
			};
		}
		top(ty)
	}

	/// Executes `shr`.
	pub fn shr(a KnownBits, shift_iv Interval, ty ?*middle.types.StType) KnownBits {
		if a.is_empty || shift_iv.is_empty {
			return empty();
		}
		let w = type_info.int_width(ty);
		if w <= 0 || w > 64 {
			return top(ty);
		}
		if bi.eq(shift_iv.min, shift_iv.max) && bi.ge(shift_iv.min, bi.zero())
			&& bi.lt(shift_iv.min, bi.i64_ops.of(w cast i64)) && bi.u64_ops.fits(shift_iv.min) {
			let s = bi.u64_ops.into(shift_iv.min);
			if !type_info.is_signed(ty) {
				let hi_mask u64 = if s == 0 { 0 } else { ~((~(0 cast u64)) >> s) };
				return .{
					is_empty = false,
					zeros = (a.zeros >> s) | hi_mask,
					ones = a.ones >> s
				};
			}
			let sa = s cast i64;
			return .{
				is_empty = false,
				zeros = ((a.zeros cast i64) >> sa) cast u64,
				ones = ((a.ones cast i64) >> sa) cast u64
			};
		}
		top(ty)
	}
}

/// Reduced product: refine Interval and KnownBits mutually.
pub fn reduce_interval_bits(
	iv *mut Interval,
	kbits *mut KnownBits,
	ty ?*middle.types.StType
) {
	if iv.is_empty || kbits.is_empty || (kbits.zeros & kbits.ones) != 0 {
		*iv = interval.empty();
		*kbits = kb.empty();
		return;
	}
	if !is_checked_int_type(ty) {
		return;
	}
	let w = type_info.int_width(ty);
	if w <= 0 || w > 64 {
		return;
	}
	let signed = type_info.is_signed(ty);
	let w_mask u64 = if w >= 64 { ~(0 cast u64) } else { ((1 cast u64) << (w cast u64)) - 1 };

	if !signed && bi.u64_ops.fits(iv.min) && bi.u64_ops.fits(iv.max) {
		let lo = bi.u64_ops.into(iv.min);
		let hi = bi.u64_ops.into(iv.max);
		if lo == hi {
			*kbits = kb.meet(*kbits, kb.constant(lo));
		} else {
			let diff = lo ^ hi;
			let mut prefix_mask = ~(0 cast u64);
			if diff != 0 {
				let mut bit i32 = 63;
				for bit >= 0 {
					if ((diff >> (bit cast u64)) & 1) != 0 {
						prefix_mask = if bit == 63 {
							0
						} else {
							(~(0 cast u64)) << ((bit + 1) cast u64)
						};
						break;
					}
					bit -= 1;
				}
			}
			let from_iv KnownBits = .{
				is_empty = false,
				zeros = ((~lo) & prefix_mask) | (~w_mask),
				ones = lo & prefix_mask
			};
			*kbits = kb.meet(*kbits, from_iv);
		}
	} else if signed && bi.i64_ops.fits(iv.min) && bi.i64_ops.fits(iv.max) {
		let lo = bi.i64_ops.into(iv.min);
		let hi = bi.i64_ops.into(iv.max);
		if lo == hi {
			*kbits = kb.meet(*kbits, kb.constant(lo cast u64));
		} else if (lo >= 0 && hi >= 0) || (lo < 0 && hi < 0) {
			let diff = (lo cast u64) ^ (hi cast u64);
			let mut prefix_mask = ~(0 cast u64);
			if diff != 0 {
				let mut bit i32 = 63;
				for bit >= 0 {
					if ((diff >> (bit cast u64)) & 1) != 0 {
						prefix_mask = if bit == 63 {
							0
						} else {
							(~(0 cast u64)) << ((bit + 1) cast u64)
						};
						break;
					}
					bit -= 1;
				}
			}
			let from_iv KnownBits = .{
				is_empty = false,
				zeros = (~(lo cast u64)) & prefix_mask,
				ones = (lo cast u64) & prefix_mask
			};
			*kbits = kb.meet(*kbits, from_iv);
		}
	}

	if kbits.is_empty {
		*iv = interval.empty();
		return;
	}

	if !signed {
		let kb_min BigInt = bi.u64_ops.of(kbits.ones & w_mask);
		let kb_max BigInt = bi.u64_ops.of((~kbits.zeros) & w_mask);
		*iv = interval.meet(*iv, interval.range(kb_min, kb_max));
	} else {
		let sign_bit u64 = if w >= 64 {
			(1 cast u64) << 63
		} else {
			(1 cast u64) << ((w - 1) cast u64)
		};
		let ext_mask = ~w_mask;
		let is_nonneg bool = (kbits.zeros & sign_bit) != 0;
		let is_neg bool = (kbits.ones & sign_bit) != 0;
		let mut min_bits u64 = kbits.ones & w_mask;
		let mut max_bits u64 = (~kbits.zeros) & w_mask;
		if is_nonneg {
			*iv = interval.meet(
				*iv,
				interval.range(bi.i64_ops.of(min_bits cast i64), bi.i64_ops.of(max_bits cast i64))
			);
		} else if is_neg {
			min_bits = min_bits | ext_mask;
			max_bits = max_bits | ext_mask;
			*iv = interval.meet(
				*iv,
				interval.range(bi.i64_ops.of(min_bits cast i64), bi.i64_ops.of(max_bits cast i64))
			);
		} else {
			let lo_b u64 = (kbits.ones & (w_mask ^ sign_bit)) | sign_bit | ext_mask;
			let hi_b u64 = (~kbits.zeros) & (w_mask ^ sign_bit);
			*iv = interval.meet(
				*iv,
				interval.range(bi.i64_ops.of(lo_b cast i64), bi.i64_ops.of(hi_b cast i64))
			);
		}
	}

	if iv.is_empty {
		*kbits = kb.empty();
	}
}
