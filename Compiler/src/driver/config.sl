mod driver.config;
import "driver/cli.sl";
import "driver/paths.sl";
import "front/aosoa.sl";
import "front/log.sl";
import "std/collections.sl";
import "std/io.sl";
import "std/mem.sl";
import "toml/toml.sl";

/// Resolved runtime configuration loaded from `stellac.toml`.
pub struct RuntimeConfig {
	/// Optional startup source file to compile into executables.
	pub entry []u8,
	/// Candidate shared runtime library filenames.
	pub shared_names std.collections.Vector<[]u8, std.mem.page.Allocator>,
	/// Static runtime archive filename.
	pub static_name []u8,
	/// Default ELF dynamic linker path when linking dynamically.
	pub dynamic_linker []u8,
	/// Library search directories (used for `-L` and `-rpath`).
	pub lib_dirs std.collections.Vector<[]u8, std.mem.page.Allocator>
}

impl RuntimeConfig {
	/// Returns an empty `RuntimeConfig` with no defaults.
	pub fn empty() RuntimeConfig {
		.{
			entry = "",
			shared_names = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(
				driver.cli.page_allocator()
			),
			static_name = "",
			dynamic_linker = "",
			lib_dirs = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(
				driver.cli.page_allocator()
			)
		}
	}

	/// Releases heap storage owned by `shared_names` and `lib_dirs`.
	pub fn deinit(self *mut Self) {
		self.shared_names.deinit();
		self.lib_dirs.deinit();
	}
}

fn dupe_to_arena(arena *mut front.aosoa.NodeArena, s []u8) []u8 {
	if s.len == 0 {
		return "";
	}
	let raw ?*mut u8 = front.aosoa.arena_mem.try_alloc(arena, s.len);
	if raw == null {
		return "";
	}
	let dst = raw cast [*]mut u8;
	std.mem.copy(dst, s.ptr, s.len);
	dst[0..s.len]
}

fn read_string_array(
	arena *mut front.aosoa.NodeArena,
	tbl *toml.Table,
	key []u8,
	out *mut std.collections.Vector<[]u8, std.mem.page.Allocator>
) {
	let arr = tbl.array(key);
	if arr == null {
		return;
	}
	for let mut i usize = 0; i < arr.len; i += 1 {
		let elem = arr.at(i);
		if elem == null {
			continue;
		}
		match *elem {
			.String(s) => {
				let _ = out.push(dupe_to_arena(arena, s));
			}
			_ => {}
		}
	}
}

fn read_file_bytes(arena *mut front.aosoa.NodeArena, path []u8, out *mut []u8) bool {
	let cpath = driver.paths.to_cstr(arena, path);
	match std.io.file.open(cpath, .Read, 0) {
		.Ok(mut f) => {
			let mut buf = std.collections.Vector<u8, std.mem.page.Allocator>.init(
				driver.cli.page_allocator()
			);
			defer buf.deinit();
			let mut chunk [4096]u8;
			for {
				match f.read(chunk[0..4096]) {
					.Ok(n) => {
						if n == 0 {
							break;
						}
						let _ = buf.extend_from_slice(chunk[0..n]);
					}
					.Err(_) => {
						let _ = f.close();
						return false;
					}
				}
			}
			let _ = f.close();
			*out = dupe_to_arena(arena, buf.as_slice());
			true
		}
		.Err(_) => false
	}
}

fn find_config_path(
	arena *mut front.aosoa.NodeArena,
	opts *driver.cli.CliOptions
) []u8 {
	if opts.config_path.len > 0 {
		return opts.config_path;
	}
	let exe_prefix = driver.paths.resolve.exe_prefix(arena, opts.argv0);
	if exe_prefix.len > 0 {
		let p1 = driver.paths.path.join(arena, exe_prefix, "share/stella/stellac.toml");
		if driver.paths.exists.file(arena, p1) {
			return p1;
		}
	}
	let roots = opts.import_roots.as_slice();
	for let mut i usize = 0; i < roots.len; i += 1 {
		let cand = driver.paths.path.join(arena, roots[i], "stellac.toml");
		if driver.paths.exists.file(arena, cand) {
			return cand;
		}
	}
	""
}

/// Loads `RuntimeConfig` for `opts.startup` from `stellac.toml` without built-in defaults.
pub fn load(
	arena *mut front.aosoa.NodeArena,
	opts *driver.cli.CliOptions,
	diag *mut front.log.DiagState,
	out *mut RuntimeConfig
) bool {
	let cfg_path = find_config_path(arena, opts);
	if cfg_path.len == 0 {
		front.log.report(
			diag,
			.Error,
			front.log.SourceLoc.empty(),
			"stellac.toml not found (pass --rt.config=<path>)",
			.RuntimeNotFound
		);
		return false;
	}
	let mut raw_toml []u8 = "";
	if !read_file_bytes(arena, cfg_path, &raw_toml) {
		front.log.report(
			diag,
			.Error,
			front.log.SourceLoc.empty(),
			"could not read stellac.toml",
			.InputRead
		);
		return false;
	}
	let mut alloc = std.mem.page.Allocator.init();
	let mut doc = match toml.parse(&alloc, raw_toml) {
		.Ok(d) => d,
		.Err(e) => {
			front.log.report(
				diag,
				.Error,
				front.log.SourceLoc.empty(),
				e.message,
				.CliInvalidOption
			);
			return false;
		}
	};
	defer doc.deinit();
	let rt_root = doc.table("runtime");
	if rt_root == null {
		front.log.report(
			diag,
			.Error,
			front.log.SourceLoc.empty(),
			"missing [runtime] table in stellac.toml",
			.RuntimeNotFound
		);
		return false;
	}
	let rt_tbl = rt_root.table(opts.startup);
	if rt_tbl == null {
		front.log.report(
			diag,
			.Error,
			front.log.SourceLoc.empty(),
			"missing [runtime.<startup>] section in stellac.toml",
			.RuntimeNotFound
		);
		return false;
	}
	match rt_tbl.str("entry") {
		.Some(v) => out.entry = dupe_to_arena(arena, v),
		.None => {}
	}
	match rt_tbl.str("static") {
		.Some(v) => out.static_name = dupe_to_arena(arena, v),
		.None => {}
	}
	match rt_tbl.str("dynamic_linker") {
		.Some(v) => out.dynamic_linker = dupe_to_arena(arena, v),
		.None => {}
	}
	read_string_array(arena, rt_tbl, "shared", &out.shared_names);
	read_string_array(arena, rt_tbl, "lib_dirs", &out.lib_dirs);
	true
}
