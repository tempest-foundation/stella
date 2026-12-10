mod middle.sema.bounds.octagon;
import "front/aosoa.sl";
import "middle/sema/bounds/domains.sl";
import "middle/types.sl";
import "std/mem.sl";

const let ENV_SLAB_SIZE usize = 1048576;

/// `EnvSlab` data structure.
pub struct EnvSlab {
	/// `next` field.
	pub next ?*mut Self,
	/// `prev` field.
	pub prev ?*mut Self,
	/// `size` field.
	pub size usize,
	/// `used` field.
	pub used usize
}

/// `EnvArenaMark` data structure.
pub struct EnvArenaMark {
	/// `slab` field.
	pub slab ?*mut EnvSlab,
	/// `used` field.
	pub used usize
}

/// `EnvArena` data structure.
pub struct EnvArena {
	/// `pa` field.
	pub pa std.mem.page.Allocator,
	/// `head` field.
	pub head ?*mut EnvSlab
}

/// `slab_arena` namespace.
pub mod slab_arena {
	/// Executes `init`.
	pub fn init() EnvArena {
		return .{
			pa = std.mem.page.Allocator.init(),
			head = null
		};
	}

	fn new_slab(ea *mut EnvArena, min_bytes usize) *mut EnvSlab {
		let hdr usize = (@of.size(EnvSlab) + 15) & (~(15 cast usize));
		let need = hdr + min_bytes;
		let slab_sz usize = if need > ENV_SLAB_SIZE { need } else { ENV_SLAB_SIZE };
		let raw = ea.pa.alloc(slab_sz, 16).unwrap();
		let s *mut EnvSlab = raw cast *mut EnvSlab;
		s.next = null;
		s.prev = ea.head;
		s.size = slab_sz;
		s.used = hdr;
		let prev_head ?*mut EnvSlab = ea.head;
		if prev_head != null {
			prev_head.next = s;
		}
		ea.head = s;
		return s;
	}

	/// Executes `alloc`.
	pub fn alloc(ea *mut EnvArena, size usize) *mut u8 {
		let n usize = if size == 0 { 16 } else { (size + 15) & (~(15 cast usize)) };
		let cur_head ?*mut EnvSlab = ea.head;
		let mut s *mut EnvSlab = if cur_head != null {
			if cur_head.used + n <= cur_head.size {
				cur_head
			} else {
				new_slab(ea, n)
			}
		} else {
			new_slab(ea, n)
		};
		let p *mut u8 = ((s cast [*]mut u8) + s.used) cast *mut u8;
		s.used += n;
		p
	}

	/// Executes `mark`.
	pub fn mark(ea *EnvArena) EnvArenaMark {
		let h ?*mut EnvSlab = ea.head;
		if h == null {
			return .{ slab = null, used = 0 };
		}
		.{ slab = h, used = h.used }
	}

	/// Executes `restore`.
	pub fn restore(ea *mut EnvArena, mark EnvArenaMark) {
		let mark_slab ?*mut EnvSlab = mark.slab;
		if mark_slab == null {
			reset(ea);
			return;
		}
		let mut curr ?*mut EnvSlab = ea.head;
		for {
			let node ?*mut EnvSlab = curr;
			if node != (mark_slab cast ?*mut EnvSlab) && node != null {
				let prev ?*mut EnvSlab = node.prev;
				ea.pa.free(node cast *u8, node.size, 16);
				curr = prev;
			} else {
				break;
			}
		}
		ea.head = mark_slab;
		let h ?*mut EnvSlab = ea.head;
		if h != null {
			h.next = null;
			h.used = mark.used;
		}
	}

	/// Executes `reset`.
	pub fn reset(ea *mut EnvArena) {
		let h ?*mut EnvSlab = ea.head;
		if h == null {
			return;
		}
		let mut curr *mut EnvSlab = h;
		for {
			let prev ?*mut EnvSlab = curr.prev;
			if prev != null {
				ea.pa.free(curr cast *u8, curr.size, 16);
				curr = prev;
			} else {
				break;
			}
		}
		curr.next = null;
		curr.used = (@of.size(EnvSlab) + 15) & (~(15 cast usize));
		ea.head = curr;
	}

	/// Executes `deinit`.
	pub fn deinit(ea *mut EnvArena) {
		let mut curr ?*mut EnvSlab = ea.head;
		for {
			let node ?*mut EnvSlab = curr;
			if node != null {
				let prev ?*mut EnvSlab = node.prev;
				ea.pa.free(node cast *u8, node.size, 16);
				curr = prev;
			} else {
				break;
			}
		}
		ea.head = null;
	}
}

/// Compact entry in an Octagon DBM: +inf, fast 64-bit signed/unsigned integer, or *BigInt fallback.
pub struct OctEntry {
	/// Entry representation tag (0 = +inf, 1 = small i64, 2 = small u64, 3 = *BigInt).
	pub tag u8,
	/// `small` field.
	pub small i64,
	/// `big` field.
	pub big ?*middle.sema.bounds.domains.BigInt
}

/// Difference-Bound Matrix for a pack of `nvars` variables (dimension 2*nvars x 2*nvars).
pub struct OctPack {
	/// `arena` field.
	pub arena *mut EnvArena,
	/// `is_empty` field.
	pub is_empty bool,
	/// `is_closed` field.
	pub is_closed bool,
	/// `is_scalar` field.
	pub is_scalar bool,
	/// `s_iv` field.
	pub s_iv middle.sema.bounds.domains.Interval,
	/// `s_kb` field.
	pub s_kb middle.sema.bounds.domains.KnownBits,
	/// `nvars` field.
	pub nvars usize,
	/// `dim` field.
	pub dim usize,
	/// `m` field.
	pub m [*]mut OctEntry,
	/// `kbs` field.
	pub kbs [*]mut middle.sema.bounds.domains.KnownBits,
	/// `tys` field.
	pub tys [*]mut *mut middle.types.StType
}

/// `oct` namespace.
pub mod oct {
	pub mod pack {
		/// Executes `alloc_pack`.
		pub fn alloc(
			arena *mut EnvArena,
			nvars usize,
			tys [*]*mut middle.types.StType
		) OctPack {
			if nvars == 1 {
				let ty *mut middle.types.StType = tys[0];
				let dummy *mut u8 = slab_arena.alloc(arena, 0);
				return .{
					arena = arena,
					is_empty = false,
					is_closed = true,
					is_scalar = true,
					s_iv = middle.sema.bounds.domains.interval.top(ty),
					s_kb = middle.sema.bounds.domains.kb.top(ty),
					nvars = 1,
					dim = 0,
					m = dummy cast [*]mut OctEntry,
					kbs = dummy cast [*]mut middle.sema.bounds.domains.KnownBits,
					tys = (tys mutcast) cast [*]mut *mut middle.types.StType
				};
			}
			let dim = nvars * 2;
			let total = dim * dim;
			let m_raw *mut u8 = slab_arena.alloc(arena, total * @of.size(OctEntry));
			let kb_raw *mut u8 = slab_arena.alloc(
				arena,
				nvars * @of.size(middle.sema.bounds.domains.KnownBits)
			);
			let ty_raw *mut u8 = slab_arena.alloc(arena, nvars * @of.size(usize));
			let m [*]mut OctEntry = m_raw cast [*]mut OctEntry;
			let kbs [*]mut middle.sema.bounds.domains.KnownBits =
				kb_raw cast [*]mut middle.sema.bounds.domains.KnownBits;
			let ptys [*]mut *mut middle.types.StType = ty_raw cast [*]mut *mut middle.types.StType;

			for let mut i usize = 0; i < total; i += 1 {
				m[i] = inf();
			}
			let zero_e OctEntry = .{ tag = 1, small = 0, big = null };
			for let mut i usize = 0; i < dim; i += 1 {
				m[i * dim + i] = zero_e;
			}
			for let mut v usize = 0; v < nvars; v += 1 {
				ptys[v] = tys[v];
				kbs[v] = middle.sema.bounds.domains.kb.top(tys[v]);
			}
			let mut p OctPack = .{
				arena = arena,
				is_empty = false,
				is_closed = false,
				is_scalar = false,
				s_iv = middle.sema.bounds.domains.interval.empty(),
				s_kb = middle.sema.bounds.domains.kb.empty(),
				nvars = nvars,
				dim = dim,
				m = m,
				kbs = kbs,
				tys = ptys
			};
			for let mut v usize = 0; v < nvars; v += 1 {
				let top_iv middle.sema.bounds.domains.Interval =
					middle.sema.bounds.domains.interval.top(ptys[v]);
				var_interval.set(&p, v, top_iv);
			}
			p.is_closed = true;
			p
		}

		/// Executes `clone_pack`.
		pub fn clone(src *OctPack) OctPack {
			if src.is_scalar {
				return *src;
			}
			let total = src.dim * src.dim;
			let m_raw *mut u8 = slab_arena.alloc(src.arena, total * @of.size(OctEntry));
			let kb_raw *mut u8 = slab_arena.alloc(
				src.arena,
				src.nvars * @of.size(middle.sema.bounds.domains.KnownBits)
			);
			let m [*]mut OctEntry = m_raw cast [*]mut OctEntry;
			let kbs [*]mut middle.sema.bounds.domains.KnownBits =
				kb_raw cast [*]mut middle.sema.bounds.domains.KnownBits;
			if total > 0 {
				std.mem.copy(m cast [*]mut u8, src.m cast [*]u8, total * @of.size(OctEntry));
			}
			if src.nvars > 0 {
				std.mem.copy(
					kbs cast [*]mut u8,
					src.kbs cast [*]u8,
					src.nvars * @of.size(middle.sema.bounds.domains.KnownBits)
				);
			}
			return .{
				arena = src.arena,
				is_empty = src.is_empty,
				is_closed = src.is_closed,
				is_scalar = false,
				s_iv = src.s_iv,
				s_kb = src.s_kb,
				nvars = src.nvars,
				dim = src.dim,
				m = m,
				kbs = kbs,
				tys = src.tys
			};
		}
	}

	pub mod var_interval {
		/// Executes `get_var_interval`.
		pub fn get(p *OctPack, v usize) middle.sema.bounds.domains.Interval {
			if p.is_empty || v >= p.nvars {
				return middle.sema.bounds.domains.interval.empty();
			}
			if p.is_scalar {
				return p.s_iv;
			}
			let d = p.dim;
			let lo_e = p.m[(2 * v) * d + (2 * v + 1)];
			let hi_e = p.m[(2 * v + 1) * d + (2 * v)];
			let lo middle.sema.bounds.domains.BigInt = if lo_e.tag == 0 {
				middle.sema.bounds.domains.bi.type_bound.min(p.tys[v])
			} else {
				middle.sema.bounds.domains.bi.div2.ceil(
					middle.sema.bounds.domains.bi.neg(entry.to_bi(lo_e))
				)
			};
			let hi middle.sema.bounds.domains.BigInt = if hi_e.tag == 0 {
				middle.sema.bounds.domains.bi.type_bound.max(p.tys[v])
			} else {
				middle.sema.bounds.domains.bi.div2.floor(entry.to_bi(hi_e))
			};
			middle.sema.bounds.domains.interval.range(lo, hi)
		}

		/// Executes `set_var_interval`.
		pub fn set(
			p *mut OctPack,
			v usize,
			iv middle.sema.bounds.domains.Interval
		) {
			if p.is_empty || v >= p.nvars {
				return;
			}
			if iv.is_empty {
				p.is_empty = true;
				return;
			}
			if p.is_scalar {
				p.s_iv = iv;
				return;
			}
			let d = p.dim;
			let two = middle.sema.bounds.domains.bi.i64_ops.of(2);
			let lo2 middle.sema.bounds.domains.BigInt = middle.sema.bounds.domains.bi.mul(
				middle.sema.bounds.domains.bi.neg(iv.min),
				two
			);
			let hi2 = middle.sema.bounds.domains.bi.mul(iv.max, two);
			p.m[(2 * v) * d + (2 * v + 1)] = entry.min(
				p.m[(2 * v) * d + (2 * v + 1)],
				val(p.arena, lo2)
			);
			p.m[(2 * v + 1) * d + (2 * v)] = entry.min(
				p.m[(2 * v + 1) * d + (2 * v)],
				val(p.arena, hi2)
			);
			p.is_closed = false;
		}
	}

	pub mod add_le {
		/// Executes `add_diff_le`.
		pub fn diff(
			p *mut OctPack,
			a usize,
			b usize,
			c middle.sema.bounds.domains.BigInt
		) {
			if p.is_empty || a >= p.nvars || b >= p.nvars {
				return;
			}
			let d = p.dim;
			let ce = val(p.arena, c);
			p.m[(2 * b) * d + (2 * a)] = entry.min(p.m[(2 * b) * d + (2 * a)], ce);
			p.m[(2 * a + 1) * d + (2 * b + 1)] = entry.min(p.m[(2 * a + 1) * d + (2 * b + 1)], ce);
			p.is_closed = false;
		}

		/// Executes `add_sum_le`.
		pub fn sum(
			p *mut OctPack,
			a usize,
			b usize,
			c middle.sema.bounds.domains.BigInt
		) {
			if p.is_empty || a >= p.nvars || b >= p.nvars {
				return;
			}
			let d = p.dim;
			let ce = val(p.arena, c);
			p.m[(2 * b + 1) * d + (2 * a)] = entry.min(p.m[(2 * b + 1) * d + (2 * a)], ce);
			p.m[(2 * a + 1) * d + (2 * b)] = entry.min(p.m[(2 * a + 1) * d + (2 * b)], ce);
			p.is_closed = false;
		}
	}

	pub mod query {
		/// Executes `query_diff`.
		pub fn diff(p *mut OctPack, a usize, b usize) middle.sema.bounds.domains.Interval {
			if p.is_empty || a >= p.nvars || b >= p.nvars {
				return middle.sema.bounds.domains.interval.empty();
			}
			close(p);
			if p.is_empty {
				return middle.sema.bounds.domains.interval.empty();
			}
			let d = p.dim;
			let upper OctEntry = entry.min(
				p.m[(2 * b) * d + (2 * a)],
				p.m[(2 * a + 1) * d + (2 * b + 1)]
			);
			let lower_neg OctEntry = entry.min(
				p.m[(2 * a) * d + (2 * b)],
				p.m[(2 * b + 1) * d + (2 * a + 1)]
			);
			let iv_a = var_interval.get(p, a);
			let iv_b = var_interval.get(p, b);
			let mut res middle.sema.bounds.domains.Interval =
				middle.sema.bounds.domains.interval.sub(
				iv_a,
				iv_b
			);
			if upper.tag != 0 {
				res.max = middle.sema.bounds.domains.bi.min(res.max, entry.to_bi(upper));
			}
			if lower_neg.tag != 0 {
				res.min = middle.sema.bounds.domains.bi.max(
					res.min,
					middle.sema.bounds.domains.bi.neg(entry.to_bi(lower_neg))
				);
			}
			middle.sema.bounds.domains.interval.range(res.min, res.max)
		}

		/// Executes `query_sum`.
		pub fn sum(p *mut OctPack, a usize, b usize) middle.sema.bounds.domains.Interval {
			if p.is_empty || a >= p.nvars || b >= p.nvars {
				return middle.sema.bounds.domains.interval.empty();
			}
			close(p);
			if p.is_empty {
				return middle.sema.bounds.domains.interval.empty();
			}
			let d = p.dim;
			let upper OctEntry = entry.min(
				p.m[(2 * b + 1) * d + (2 * a)],
				p.m[(2 * a + 1) * d + (2 * b)]
			);
			let lower_neg OctEntry = entry.min(
				p.m[(2 * b) * d + (2 * a + 1)],
				p.m[(2 * a) * d + (2 * b + 1)]
			);
			let iv_a = var_interval.get(p, a);
			let iv_b = var_interval.get(p, b);
			let mut res middle.sema.bounds.domains.Interval =
				middle.sema.bounds.domains.interval.add(
				iv_a,
				iv_b
			);
			if upper.tag != 0 {
				res.max = middle.sema.bounds.domains.bi.min(res.max, entry.to_bi(upper));
			}
			if lower_neg.tag != 0 {
				res.min = middle.sema.bounds.domains.bi.max(
					res.min,
					middle.sema.bounds.domains.bi.neg(entry.to_bi(lower_neg))
				);
			}
			middle.sema.bounds.domains.interval.range(res.min, res.max)
		}
	}

	pub mod into {
		/// Executes `join_into`.
		pub fn join(dst *mut OctPack, b *mut OctPack) {
			if b.is_empty {
				return;
			}
			if dst.is_empty {
				*dst = pack.clone(b);
				return;
			}
			if dst.is_scalar {
				dst.s_iv = middle.sema.bounds.domains.interval.join(dst.s_iv, b.s_iv);
				dst.s_kb = middle.sema.bounds.domains.kb.join(dst.s_kb, b.s_kb);
				return;
			}
			close(dst);
			close(b);
			if b.is_empty {
				return;
			}
			if dst.is_empty {
				*dst = pack.clone(b);
				return;
			}
			let total = dst.dim * dst.dim;
			for let mut i usize = 0; i < total; i += 1 {
				dst.m[i] = entry.max(dst.m[i], b.m[i]);
			}
			for let mut v usize = 0; v < dst.nvars; v += 1 {
				dst.kbs[v] = middle.sema.bounds.domains.kb.join(dst.kbs[v], b.kbs[v]);
			}
			dst.is_closed = true;
		}

		/// Widens `dst` in-place against `next`, returning `true` if `dst` changed.
		pub fn widen(
			dst *mut OctPack,
			next *mut OctPack,
			thresholds []middle.sema.bounds.domains.BigInt
		) bool {
			if next.is_empty {
				return false;
			}
			if dst.is_empty {
				*dst = pack.clone(next);
				return true;
			}
			if dst.is_scalar {
				let niv middle.sema.bounds.domains.Interval =
					middle.sema.bounds.domains.interval.widen_threshold(
						dst.s_iv,
						next.s_iv,
						thresholds,
						dst.tys[0]
					);
				let jkb middle.sema.bounds.domains.KnownBits =
					middle.sema.bounds.domains.kb.join(dst.s_kb, next.s_kb);
				let nkb middle.sema.bounds.domains.KnownBits =
					if middle.sema.bounds.domains.kb.eq(dst.s_kb, jkb) {
						dst.s_kb
					} else {
						middle.sema.bounds.domains.kb.top(dst.tys[0])
					};
				let changed bool = !middle.sema.bounds.domains.interval.eq(dst.s_iv, niv)
					|| !middle.sema.bounds.domains.kb.eq(dst.s_kb, nkb);
				dst.s_iv = niv;
				dst.s_kb = nkb;
				return changed;
			}
			close(next);
			let mut changed = false;
			let total = dst.dim * dst.dim;
			for let mut i usize = 0; i < total; i += 1 {
				let pe = dst.m[i];
				let ne = next.m[i];
				if pe.tag != 0 && (ne.tag == 0 || entry.gt(ne, pe)) {
					dst.m[i] = inf();
					changed = true;
				}
			}
			for let mut v usize = 0; v < dst.nvars; v += 1 {
				let jkb middle.sema.bounds.domains.KnownBits =
					middle.sema.bounds.domains.kb.join(dst.kbs[v], next.kbs[v]);
				if !middle.sema.bounds.domains.kb.eq(dst.kbs[v], jkb) {
					let top_kb middle.sema.bounds.domains.KnownBits =
						middle.sema.bounds.domains.kb.top(dst.tys[v]);
					if !middle.sema.bounds.domains.kb.eq(dst.kbs[v], top_kb) {
						dst.kbs[v] = top_kb;
						changed = true;
					}
				}
			}
			if changed {
				dst.is_closed = false;
			}
			changed
		}

		/// Executes `narrow_into`.
		pub fn narrow(dst *mut OctPack, next *mut OctPack) {
			if dst.is_empty {
				return;
			}
			if next.is_empty {
				dst.is_empty = true;
				return;
			}
			if dst.is_scalar {
				dst.s_iv = middle.sema.bounds.domains.interval.narrow(dst.s_iv, next.s_iv);
				dst.s_kb = middle.sema.bounds.domains.kb.meet(dst.s_kb, next.s_kb);
				if dst.s_iv.is_empty || dst.s_kb.is_empty {
					dst.is_empty = true;
				}
				return;
			}
			close(dst);
			close(next);
			let total = dst.dim * dst.dim;
			for let mut i usize = 0; i < total; i += 1 {
				if dst.m[i].tag == 0 && next.m[i].tag != 0 {
					dst.m[i] = next.m[i];
				}
			}
			for let mut v usize = 0; v < dst.nvars; v += 1 {
				dst.kbs[v] = middle.sema.bounds.domains.kb.meet(dst.kbs[v], next.kbs[v]);
			}
			dst.is_closed = false;
			close(dst);
		}
	}

	/// `entry` namespace.
	pub mod entry {
		/// Executes `to_bi`.
		pub fn to_bi(e OctEntry) middle.sema.bounds.domains.BigInt {
			if e.tag == 1 {
				return middle.sema.bounds.domains.bi.i64_ops.of(e.small);
			}
			if e.tag == 2 {
				return middle.sema.bounds.domains.bi.u64_ops.of(e.small cast u64);
			}
			let eb ?*middle.sema.bounds.domains.BigInt = e.big;
			if e.tag == 3 && eb != null {
				return *eb;
			}
			middle.sema.bounds.domains.bi.zero()
		}

		/// Executes `min`.
		pub fn min(a OctEntry, b OctEntry) OctEntry {
			if a.tag == 0 {
				return b;
			}
			if b.tag == 0 {
				return a;
			}
			if a.tag == 1 && b.tag == 1 {
				return if a.small <= b.small { a } else { b };
			}
			let ba = to_bi(a);
			let bb = to_bi(b);
			if middle.sema.bounds.domains.bi.le(ba, bb) { a } else { b }
		}

		/// Executes `max`.
		pub fn max(a OctEntry, b OctEntry) OctEntry {
			if a.tag == 0 || b.tag == 0 {
				return oct.inf();
			}
			if a.tag == 1 && b.tag == 1 {
				return if a.small >= b.small { a } else { b };
			}
			let ba = to_bi(a);
			let bb = to_bi(b);
			if middle.sema.bounds.domains.bi.ge(ba, bb) { a } else { b }
		}

		/// Executes `add`.
		pub fn add(ea *mut EnvArena, a OctEntry, b OctEntry) OctEntry {
			if a.tag == 0 || b.tag == 0 {
				return oct.inf();
			}
			if a.tag == 1 && b.tag == 1 {
				let sum = a.small +% b.small;
				// Signed overflow check: (a ^ sum) < 0 && (b ^ sum) < 0
				if ((a.small ^ sum) & (b.small ^ sum)) >= 0 {
					return .{ tag = 1, small = sum, big = null };
				}
			}
			oct.val(ea, middle.sema.bounds.domains.bi.add(to_bi(a), to_bi(b)))
		}

		/// Executes `shift`.
		pub fn shift(
			ea *mut EnvArena,
			a OctEntry,
			delta middle.sema.bounds.domains.BigInt
		) OctEntry {
			if a.tag == 0 {
				return oct.inf();
			}
			oct.val(ea, middle.sema.bounds.domains.bi.add(to_bi(a), delta))
		}

		/// Executes `eq`.
		pub fn eq(a OctEntry, b OctEntry) bool {
			if a.tag == 0 && b.tag == 0 {
				return true;
			}
			if a.tag == 0 || b.tag == 0 {
				return false;
			}
			if a.tag == 1 && b.tag == 1 {
				return a.small == b.small;
			}
			middle.sema.bounds.domains.bi.eq(to_bi(a), to_bi(b))
		}

		/// Executes `gt`.
		pub fn gt(a OctEntry, b OctEntry) bool {
			if a.tag == 0 {
				return b.tag != 0;
			}
			if b.tag == 0 {
				return false;
			}
			if a.tag == 1 && b.tag == 1 {
				return a.small > b.small;
			}
			middle.sema.bounds.domains.bi.gt(to_bi(a), to_bi(b))
		}
	}

	/// Executes `inf`.
	pub fn inf() OctEntry {
		.{ tag = 0, small = 0, big = null }
	}

	/// Executes `val`.
	pub fn val(ea *mut EnvArena, v middle.sema.bounds.domains.BigInt) OctEntry {
		if middle.sema.bounds.domains.bi.i64_ops.fits(v) {
			return .{ tag = 1, small = middle.sema.bounds.domains.bi.i64_ops.into(v), big = null };
		}
		if middle.sema.bounds.domains.bi.u64_ops.fits(v) {
			return .{
				tag = 2,
				small = middle.sema.bounds.domains.bi.u64_ops.into(v) cast i64,
				big = null
			};
		}
		let raw *mut u8 = slab_arena.alloc(ea, @of.size(middle.sema.bounds.domains.BigInt));
		let bp *mut middle.sema.bounds.domains.BigInt =
			raw cast *mut middle.sema.bounds.domains.BigInt;
		*bp = v;
		.{ tag = 3, small = 0, big = bp }
	}

	/// Executes `pack_empty`.
	pub fn pack_empty(src *OctPack) OctPack {
		let mut p = pack.clone(src);
		p.is_empty = true;
		p
	}

	/// Strong closure (Floyd-Warshall + strengthening + KnownBits reduced product).
	pub fn close(p *mut OctPack) {
		if p.is_empty || p.is_closed {
			return;
		}
		if p.nvars <= 1 {
			p.is_closed = true;
			return;
		}
		let d = p.dim;
		let zero_e OctEntry = .{ tag = 1, small = 0, big = null };

		// 1. Shortest-path closure: exact Floyd-Warshall for <=8 vars
		if p.nvars <= 8 {
			for let mut k usize = 0; k < d; k += 1 {
				for let mut i usize = 0; i < d; i += 1 {
					let mik = p.m[i * d + k];
					if mik.tag == 0 {
						continue;
					}
					for let mut j usize = 0; j < d; j += 1 {
						let mkj = p.m[k * d + j];
						if mkj.tag == 0 {
							continue;
						}
						let sum = entry.add(p.arena, mik, mkj);
						p.m[i * d + j] = entry.min(p.m[i * d + j], sum);
					}
				}
			}
		}

		// 2. Check negative self-cycles
		for let mut i usize = 0; i < d; i += 1 {
			let mii = p.m[i * d + i];
			if mii.tag == 1 {
				if mii.small < 0 {
					p.is_empty = true;
					return;
				}
			} else if mii.tag == 3 {
				let mb ?*middle.sema.bounds.domains.BigInt = mii.big;
				if mb != null {
					if middle.sema.bounds.domains.bi.is_neg(*mb) {
						p.is_empty = true;
						return;
					}
				}
			}
			p.m[i * d + i] = zero_e;
		}

		// 3. Strengthening
		for let mut i usize = 0; i < d; i += 1 {
			let mi_bar = p.m[i * d + (i ^ 1)];
			if mi_bar.tag == 0 {
				continue;
			}
			for let mut j usize = 0; j < d; j += 1 {
				let mj_bar = p.m[(j ^ 1) * d + j];
				if mj_bar.tag == 0 {
					continue;
				}
				let s = entry.add(p.arena, mi_bar, mj_bar);
				if s.tag == 1 {
					let half i64 = if s.small < 0 && (s.small & 1) != 0 {
						(s.small / 2) - 1
					} else {
						s.small / 2
					};
					p.m[i * d + j] = entry.min(
						p.m[i * d + j],
						.{ tag = 1, small = half, big = null }
					);
				} else {
					let half_bi middle.sema.bounds.domains.BigInt =
						middle.sema.bounds.domains.bi.div2.floor(entry.to_bi(s));
					p.m[i * d + j] = entry.min(p.m[i * d + j], val(p.arena, half_bi));
				}
			}
		}

		// 4. Reduced product with KnownBits for each variable
		for let mut v usize = 0; v < p.nvars; v += 1 {
			let mut iv = var_interval.get(p, v);
			let mut kb = p.kbs[v];
			middle.sema.bounds.domains.reduce_interval_bits(&iv, &kb, p.tys[v]);
			if iv.is_empty || kb.is_empty {
				p.is_empty = true;
				return;
			}
			p.kbs[v] = kb;
			var_interval.set(p, v, iv);
		}

		p.is_closed = true;
	}

	/// Executes `forget_var`.
	pub fn forget_var(p *mut OctPack, v usize) {
		if p.is_empty || v >= p.nvars {
			return;
		}
		if p.is_scalar {
			p.s_iv = middle.sema.bounds.domains.interval.top(p.tys[0]);
			p.s_kb = middle.sema.bounds.domains.kb.top(p.tys[0]);
			return;
		}
		let d = p.dim;
		let i0 = 2 * v;
		let i1 = 2 * v + 1;
		for let mut j usize = 0; j < d; j += 1 {
			if j != i0 {
				p.m[i0 * d + j] = inf();
				p.m[j * d + i0] = inf();
			}
			if j != i1 {
				p.m[i1 * d + j] = inf();
				p.m[j * d + i1] = inf();
			}
		}
		p.kbs[v] = middle.sema.bounds.domains.kb.top(p.tys[v]);
		var_interval.set(p, v, middle.sema.bounds.domains.interval.top(p.tys[v]));
		p.is_closed = false;
	}

	/// Executes `join`.
	pub fn join(a *mut OctPack, b *mut OctPack) OctPack {
		let mut res = pack.clone(a);
		into.join(&res, b);
		res
	}

	/// Executes `widen_to_top`.
	pub fn widen_to_top(dst *mut OctPack, next *mut OctPack) {
		if next.is_empty {
			return;
		}
		if dst.is_empty {
			*dst = pack.clone(next);
			return;
		}
		if dst.is_scalar {
			dst.s_iv = middle.sema.bounds.domains.interval.top(dst.tys[0]);
			dst.s_kb = middle.sema.bounds.domains.kb.top(dst.tys[0]);
			return;
		}
		let total = dst.dim * dst.dim;
		for let mut i usize = 0; i < total; i += 1 {
			dst.m[i] = inf();
		}
		let zero_e OctEntry = .{ tag = 1, small = 0, big = null };
		for let mut i usize = 0; i < dst.dim; i += 1 {
			dst.m[i * dst.dim + i] = zero_e;
		}
		for let mut v usize = 0; v < dst.nvars; v += 1 {
			dst.kbs[v] = middle.sema.bounds.domains.kb.top(dst.tys[v]);
			var_interval.set(
				dst,
				v,
				middle.sema.bounds.domains.interval.top(dst.tys[v])
			);
		}
		dst.is_closed = true;
	}

	/// Executes `widen`.
	pub fn widen(
		prev *mut OctPack,
		next *mut OctPack,
		thresholds []middle.sema.bounds.domains.BigInt
	) OctPack {
		let mut res = pack.clone(prev);
		let _ = into.widen(&res, next, thresholds);
		res
	}

	/// Executes `narrow`.
	pub fn narrow(prev *mut OctPack, next *mut OctPack) OctPack {
		let mut res = pack.clone(prev);
		into.narrow(&res, next);
		res
	}

	/// Executes `eq`.
	pub fn eq(a *mut OctPack, b *mut OctPack) bool {
		if a.is_empty && b.is_empty {
			return true;
		}
		if a.is_empty != b.is_empty {
			return false;
		}
		if a.is_scalar {
			return middle.sema.bounds.domains.interval.eq(a.s_iv, b.s_iv)
				&& middle.sema.bounds.domains.kb.eq(a.s_kb, b.s_kb);
		}
		let total = a.dim * a.dim;
		for let mut i usize = 0; i < total; i += 1 {
			if !entry.eq(a.m[i], b.m[i]) {
				return false;
			}
		}
		for let mut v usize = 0; v < a.nvars; v += 1 {
			if !middle.sema.bounds.domains.kb.eq(a.kbs[v], b.kbs[v]) {
				return false;
			}
		}
		true
	}
}
