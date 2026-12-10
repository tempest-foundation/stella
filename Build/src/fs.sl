mod build.fs;
import "std/collections.sl";
import "std/env.sl";
import "std/err.sl";
import "std/io.sl";
import "std/mem.sl";
import "std/proc.sl";
import "std/str.sl";

/// Path manipulation and arena-like string helpers backed by `PageAllocator`.
pub mod path {
	/// Allocates a copy of `s` on `alloc`.
	pub fn dupe(alloc *mut std.mem.page.Allocator, s []u8) []u8 {
		if s.len == 0 {
			return "";
		}
		match alloc.alloc(s.len, 1) {
			.Ok(raw) => {
				let dst = raw cast [*]mut u8;
				std.mem.copy(dst, s.ptr, s.len);
				dst[0..s.len]
			}
			.Err(_) => ""
		}
	}

	/// Allocates a NUL-terminated C string copy of `s` on `alloc`.
	pub fn cstr(alloc *mut std.mem.page.Allocator, s []u8) [*]u8 {
		let raw = alloc.alloc(s.len + 1, 1).unwrap() cast [*]mut u8;
		if s.len > 0 {
			std.mem.copy(raw, s.ptr, s.len);
		}
		raw[s.len] = 0;
		raw
	}

	/// Joins `left` and `right` with a single `/` separator.
	pub fn join(alloc *mut std.mem.page.Allocator, left []u8, right []u8) []u8 {
		if left.len == 0 {
			return dupe(alloc, right);
		}
		if right.len == 0 {
			return dupe(alloc, left);
		}
		let mut l_end = left.len;
		for l_end > 1 && left[l_end - 1] == '/' {
			l_end -= 1;
		}
		let mut r_start usize = 0;
		for r_start < right.len && right[r_start] == '/' {
			r_start += 1;
		}
		let r_len = right.len - r_start;
		let sep usize = if l_end == 1 && left[0] == '/' { 0 } else { 1 };
		let total = l_end + sep + r_len;
		let buf = alloc.alloc(total + 1, 1).unwrap() cast [*]mut u8;
		std.mem.copy(buf, left.ptr, l_end);
		if sep == 1 {
			buf[l_end] = '/';
		}
		if r_len > 0 {
			std.mem.copy(buf + l_end + sep, right.ptr + r_start, r_len);
		}
		buf[total] = 0;
		buf[0..total]
	}

	/// Returns the parent directory of `p`, or `"."` if none.
	pub fn dirname(p []u8) []u8 {
		let mut i = p.len;
		for i > 0 {
			i -= 1;
			if p[i] == '/' {
				if i == 0 {
					return "/";
				}
				return p[0..i];
			}
		}
		"."
	}

	/// Returns the final path component of `p`.
	pub fn basename(p []u8) []u8 {
		let mut i = p.len;
		for i > 0 {
			i -= 1;
			if p[i] == '/' {
				return p[(i + 1)..p.len];
			}
		}
		p
	}

	/// Replaces the extension of `p` (or appends `new_ext` if none).
	pub fn replace_ext(alloc *mut std.mem.page.Allocator, p []u8, new_ext []u8) []u8 {
		let mut dot = p.len;
		let mut i = p.len;
		for i > 0 {
			i -= 1;
			if p[i] == '/' {
				break;
			}
			if p[i] == '.' {
				dot = i;
				break;
			}
		}
		let total = dot + new_ext.len;
		let buf = alloc.alloc(total + 1, 1).unwrap() cast [*]mut u8;
		if dot > 0 {
			std.mem.copy(buf, p.ptr, dot);
		}
		if new_ext.len > 0 {
			std.mem.copy(buf + dot, new_ext.ptr, new_ext.len);
		}
		buf[total] = 0;
		buf[0..total]
	}

	/// Returns true when `s` ends with `suffix`.
	pub fn ends_with(s []u8, suffix []u8) bool {
		if s.len < suffix.len {
			return false;
		}
		std.str.eq(s[(s.len - suffix.len)..s.len], suffix)
	}

	/// Resolves `program` against `PATH` if it contains no `/`.
	pub fn resolve_in_path(alloc *mut std.mem.page.Allocator, program []u8) []u8 {
		for let mut i usize = 0; i < program.len; i += 1 {
			if program[i] == ('/' cast u8) {
				return dupe(alloc, program);
			}
		}
		let mut path_buf [4096]u8;
		let mut path_val []u8 = "";
		match std.env.get("PATH", path_buf[..]) {
			.Some(v) => path_val = v,
			.None => return dupe(alloc, program)
		}
		let mut start usize = 0;
		for start <= path_val.len {
			let mut end = start;
			for end < path_val.len && path_val[end] != (':' cast u8) {
				end += 1;
			}
			let dir_part = if end == start { "." } else { path_val[start..end] };
			let cand = join(alloc, dir_part, program);
			let ccand = cstr(alloc, cand);
			match std.io.dir.stat(ccand, true) {
				.Ok(info) => {
					if info.kind == .Regular {
						return cand;
					}
				}
				.Err(_) => {}
			}
			start = end + 1;
		}
		dupe(alloc, program)
	}
}

/// Directory creation and recursive globbing helpers.
pub mod dir {
	/// Ensures directory `d` and all its parent directories exist.
	pub fn ensure(alloc *mut std.mem.page.Allocator, d []u8) bool {
		if d.len == 0 || std.str.eq(d, ".") || std.str.eq(d, "/") {
			return true;
		}
		let cpath = path.cstr(alloc, d);
		match std.io.dir.stat(cpath, true) {
			.Ok(info) => return info.kind == .Directory,
			.Err(_) => {}
		}
		let parent = path.dirname(d);
		if !std.str.eq(parent, d) && !ensure(alloc, parent) {
			return false;
		}
		let code = std.io.dir.create(cpath, 493);
		code == .Success || code == .FileExists
	}

	/// Recursively collects files under `root` ending with `suffix` into `out`.
	pub fn glob<A Allocator>(
		alloc *mut std.mem.page.Allocator,
		root []u8,
		suffix []u8,
		out *mut std.collections.Vector<[]u8, A>
	) bool {
		let cdir = path.cstr(alloc, root);
		match std.io.dir.open(cdir) {
			.Ok(mut handle) => {
				let mut name_buf [512]u8;
				for {
					let mut ent std.io.dir.Entry;
					let code = std.io.dir.next(
						&handle,
						(&name_buf[0]) cast [*]mut u8,
						512,
						&ent
					);
					if code != .Success || ent.name_length == 0 {
						break;
					}
					let ename = name_buf[0..ent.name_length];
					if std.str.eq(ename, ".") || std.str.eq(ename, "..") {
						continue;
					}
					let full = path.join(alloc, root, ename);
					if ent.kind == .Directory {
						if !glob(alloc, full, suffix, out) {
							let _ = handle.close();
							return false;
						}
					} else if suffix.len == 0 || path.ends_with(ename, suffix) {
						let _ = out.push(full);
					}
				}
				let _ = handle.close();
				true
			}
			.Err(_) => false
		}
	}
}

/// File metadata and copy helpers.
pub mod file {
	/// Returns true when `p` exists and is not a directory.
	pub fn exists(alloc *mut std.mem.page.Allocator, p []u8) bool {
		if p.len == 0 {
			return false;
		}
		let cpath = path.cstr(alloc, p);
		match std.io.dir.stat(cpath, true) {
			.Ok(info) => info.kind != .Directory,
			.Err(_) => false
		}
	}

	/// Returns modification time in nanoseconds, or `0` if `p` does not exist.
	pub fn mtime_ns(alloc *mut std.mem.page.Allocator, p []u8) u64 {
		if p.len == 0 {
			return 0;
		}
		let cpath = path.cstr(alloc, p);
		match std.io.dir.stat(cpath, true) {
			.Ok(info) => info.modified_ns,
			.Err(_) => 0
		}
	}

	/// Returns true when `dst` is missing or older than `src`.
	pub fn needs_rebuild(alloc *mut std.mem.page.Allocator, src []u8, dst []u8) bool {
		if !exists(alloc, dst) {
			return true;
		}
		mtime_ns(alloc, src) > mtime_ns(alloc, dst)
	}

	/// Open-addressing cache of `path -> mtime_ns` (or `-1` if missing).
	pub struct MtimeCache {
		pub keys std.collections.Vector<[]u8, std.mem.page.Allocator>,
		pub vals std.collections.Vector<i64, std.mem.page.Allocator>,
		pub scratch std.collections.Vector<u8, std.mem.page.Allocator>,
		pub mask usize
	}

	fn hash_bytes(s []u8) usize {
		let mut h usize = 14695981039346656037;
		for let mut i usize = 0; i < s.len; i += 1 {
			h ^= s[i] cast usize;
			h *= 1099511628211;
		}
		h
	}

	impl MtimeCache {
		/// Initializes a fixed-capacity mtime cache (`cap` must be a power of 2).
		pub fn init(alloc *mut std.mem.page.Allocator, cap usize) MtimeCache {
			let mut keys = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(alloc);
			let mut vals = std.collections.Vector<i64, std.mem.page.Allocator>.init(alloc);
			let scratch = std.collections.Vector<u8, std.mem.page.Allocator>.init(alloc);
			let _ = keys.resize(cap, "");
			let _ = vals.resize(cap, -2);
			.{
				keys = keys,
				vals = vals,
				scratch = scratch,
				mask = cap - 1
			}
		}

		/// Releases cache storage.
		pub fn deinit(self *mut Self) {
			self.keys.deinit();
			self.vals.deinit();
			self.scratch.deinit();
		}

		/// Returns cached `mtime_ns` for `p`, or `-1` if missing.
		pub fn get_mtime(self *mut Self, alloc *mut std.mem.page.Allocator, p []u8) i64 {
			let kslice = self.keys.as_mut_slice();
			let vslice = self.vals.as_mut_slice();
			let mut idx = hash_bytes(p) & self.mask;
			for let mut probe usize = 0; probe <= self.mask; probe += 1 {
				let cur = kslice[idx];
				if cur.len == 0 {
					let cp = path.cstr(alloc, p);
					let mut mt i64 = -1;
					match std.io.dir.stat(cp, true) {
						.Ok(info) => {
							mt = info.modified_ns cast i64;
						}
						.Err(_) => {}
					}
					kslice[idx] = path.dupe(alloc, p);
					vslice[idx] = mt;
					return mt;
				}
				if std.str.eq(cur, p) {
					return vslice[idx];
				}
				idx = (idx + 1) & self.mask;
			}
			mtime_ns(alloc, p) cast i64
		}
	}

	/// Dependency-file rebuild checks.
	pub mod depfile {
		/// Returns true when `dst` is missing, `depfile` is missing, or any dependency
		/// listed in `depfile` is missing or newer than `dst`, using `cache`.
			pub fn needs_rebuild_cached(
			alloc *mut std.mem.page.Allocator,
			cache *mut MtimeCache,
			depfile []u8,
			dst []u8
		) bool {
			let dst_mt = cache.get_mtime(alloc, dst);
			if dst_mt < 0 {
				return true;
			}
			if !exists(alloc, depfile) {
				return true;
			}
			cache.scratch.clear();
			let cdep = path.cstr(alloc, depfile);
			match std.io.file.open(cdep, .Read, 0) {
				.Ok(mut f) => {
					let mut buf [4096]u8;
					for {
						match f.read(buf[..]) {
							.Ok(n) => {
								if n == 0 {
									break;
								}
								let _ = cache.scratch.extend_from_slice(buf[0..n]);
							}
							.Err(_) => {
								let _ = f.close();
								return true;
							}
						}
					}
					let _ = f.close();
				}
				.Err(_) => return true
			}
			let data = cache.scratch.as_slice();
			let mut pos usize = 0;
			for pos < data.len && data[pos] != (':' cast u8) {
				pos += 1;
			}
			if pos >= data.len {
				return true;
			}
			pos += 1;
			for pos < data.len {
				for pos < data.len {
					let c = data[pos];
					if c == (' ' cast u8) || c == ('\t' cast u8)
						|| c == ('\n' cast u8) || c == ('\r' cast u8)
						|| c == ('\\' cast u8) {
						pos += 1;
					} else {
						break;
					}
				}
				if pos >= data.len {
					break;
				}
				let start = pos;
				for pos < data.len {
					let c = data[pos];
					if c == (' ' cast u8) || c == ('\t' cast u8)
						|| c == ('\n' cast u8) || c == ('\r' cast u8) {
						break;
					}
					pos += 1;
				}
				let dep = data[start..pos];
				if dep.len > 0 {
					let dep_mt = cache.get_mtime(alloc, dep);
					if dep_mt < 0 || dep_mt > dst_mt {
						return true;
					}
				}
			}
			false
	}

		/// Returns true when `dst` is missing, `depfile` is missing, or any dependency
		/// listed in `depfile` is missing or newer than `dst`.
		pub fn needs_rebuild(
		alloc *mut std.mem.page.Allocator,
		depfile []u8,
		dst []u8
	) bool {
		if !exists(alloc, dst) || !exists(alloc, depfile) {
			return true;
		}
		let dst_mt = mtime_ns(alloc, dst);
		let cdep = path.cstr(alloc, depfile);
		let mut content = std.collections.Vector<u8, std.mem.page.Allocator>.init(alloc);
		defer content.deinit();
		match std.io.file.open(cdep, .Read, 0) {
			.Ok(mut f) => {
				let mut buf [4096]u8;
				for {
					match f.read(buf[..]) {
						.Ok(n) => {
							if n == 0 {
								break;
							}
							for let mut i usize = 0; i < n; i += 1 {
								let _ = content.push(buf[i]);
							}
						}
						.Err(_) => {
							let _ = f.close();
							return true;
						}
					}
				}
				let _ = f.close();
			}
			.Err(_) => return true
		}
		let data = content.as_slice();
		let mut pos usize = 0;
		for pos < data.len && data[pos] != (':' cast u8) {
			pos += 1;
		}
		if pos >= data.len {
			return true;
		}
		pos += 1;
		for pos < data.len {
			for pos < data.len {
				let c = data[pos];
				if c == (' ' cast u8) || c == ('\t' cast u8)
					|| c == ('\n' cast u8) || c == ('\r' cast u8)
					|| c == ('\\' cast u8) {
					pos += 1;
				} else {
					break;
				}
			}
			if pos >= data.len {
				break;
			}
			let start = pos;
			for pos < data.len {
				let c = data[pos];
				if c == (' ' cast u8) || c == ('\t' cast u8)
					|| c == ('\n' cast u8) || c == ('\r' cast u8) {
					break;
				}
				pos += 1;
			}
			let dep = data[start..pos];
			if dep.len > 0 && (!exists(alloc, dep) || mtime_ns(alloc, dep) > dst_mt) {
				return true;
			}
		}
		false
	}
	}

	/// Copies `src` to `dst`, creating parent directories as needed.
	pub fn copy(alloc *mut std.mem.page.Allocator, src []u8, dst []u8) bool {
		let _ = dir.ensure(alloc, path.dirname(dst));
		let csrc = path.cstr(alloc, src);
		let cdst = path.cstr(alloc, dst);
		let mut mode u32 = 420;
		match std.io.dir.stat(csrc, true) {
			.Ok(info) => mode = info.permissions & 511,
			.Err(_) => return false
		}
		match std.io.file.open(csrc, .Read, 0) {
			.Ok(mut fin) => {
				let raw_flags = (std.io.file.OpenFlags.Write cast u32)
					| (std.io.file.OpenFlags.Create cast u32)
					| (std.io.file.OpenFlags.Truncate cast u32);
				let flags = raw_flags cast std.io.file.OpenFlags;
				let _ = std.io.dir.remove(cdst);
				match std.io.file.open(cdst, flags, mode) {
					.Ok(mut fout) => {
						let mut buf [8192]u8;
						for {
							match fin.read(buf[0..8192]) {
								.Ok(n) => {
									if n == 0 {
										break;
									}
									if std.io.all.write(&fout, buf[0..n]) != .Success {
										let _ = fout.close();
										let _ = fin.close();
										return false;
									}
								}
								.Err(_) => {
									let _ = fout.close();
									let _ = fin.close();
									return false;
								}
							}
						}
						let _ = fout.close();
						let _ = fin.close();
						true
					}
					.Err(_) => {
						let _ = fin.close();
						false
					}
				}
			}
			.Err(_) => false
		}
	}

	/// Creates or replaces a symbolic link at `link_path` pointing to `target`.
	pub fn symlink(
		alloc *mut std.mem.page.Allocator,
		target []u8,
		link_path []u8
	) bool {
		let _ = dir.ensure(alloc, path.dirname(link_path));
		let mut argv [5]?[*]u8;
		argv[0] = c"ln";
		argv[1] = c"-sfn";
		argv[2] = path.cstr(alloc, target);
		argv[3] = path.cstr(alloc, link_path);
		argv[4] = null;
		std.proc.in_path.exec("ln", argv[..].ptr) == 0
	}
}

/// Detects the host CPU architecture (`x86_64`, `aarch64`, or `riscv64`) from `/proc/self/exe`.
pub fn host_arch() []u8 {
	match std.io.file.open(c"/proc/self/exe", .Read, 0) {
		.Ok(mut f) => {
			let mut hdr [20]u8;
			let mut ok = false;
			match f.read(hdr[..]) {
				.Ok(n) => {
					ok = n >= 20;
				}
				.Err(_) => {}
			}
			let _ = f.close();
			if ok && hdr[0] == 127 && hdr[1] == ('E' cast u8)
				&& hdr[2] == ('L' cast u8) && hdr[3] == ('F' cast u8) {
				let machine = (hdr[18] cast u16) | ((hdr[19] cast u16) << 8);
				if machine == 183 {
					return "aarch64";
				} else if machine == 243 {
					return "riscv64";
				}
			}
		}
		.Err(_) => {}
	}
	"x86_64"
}

/// Returns the number of online logical CPUs from `/proc/cpuinfo` (at least 1).
pub fn cpu_count() usize {
	match std.io.file.open(c"/proc/cpuinfo", .Read, 0) {
		.Ok(mut f) => {
			let mut count usize = 0;
			let mut buf [4096]u8;
			let mut at_line_start = true;
			let key = "processor";
			let mut key_pos usize = 0;
			let mut matched = true;
			for {
				match f.read(buf[..]) {
					.Ok(n) => {
						if n == 0 {
							break;
						}
						for let mut i usize = 0; i < n; i += 1 {
							let c = buf[i];
							if c == ('\n' cast u8) {
								at_line_start = true;
								key_pos = 0;
								matched = true;
								continue;
							}
							if at_line_start && matched {
								if key_pos < key.len {
									if c == key[key_pos] {
										key_pos += 1;
									} else {
										matched = false;
									}
								} else {
									if c == ('\t' cast u8) || c == (' ' cast u8)
										|| c == (':' cast u8) {
										count += 1;
									}
									at_line_start = false;
								}
							} else {
								at_line_start = false;
							}
						}
					}
					.Err(_) => break
				}
			}
			let _ = f.close();
			if count > 0 {
				return count;
			}
		}
		.Err(_) => {}
	}
	1
}
