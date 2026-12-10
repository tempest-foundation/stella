mod driver.paths;
import "driver/cli.sl";
import "front/aosoa.sl";
import "std/collections.sl";
import "std/env.sl";
import "std/io.sl";
import "std/mem.sl";
import "std/str.sl";

/// Allocates a NUL-terminated copy of `s` in `arena`.
pub fn to_cstr(arena *mut front.aosoa.NodeArena, s []u8) [*]u8 {
	let p [*]mut u8 = front.aosoa.arena_mem.alloc(arena, s.len + 1) cast [*]mut u8;
	if s.len > 0 {
		std.mem.copy(p, s.ptr, s.len);
	}
	p[s.len] = 0;
	p
}

fn arena_dup_str(arena *mut front.aosoa.NodeArena, s []u8) []u8 {
	let p [*]u8 = to_cstr(arena, s);
	p[0..s.len]
}

/// Path manipulation helpers.
pub mod path {
	/// Joins two path segments with `/` and returns an arena-allocated slice.
	pub fn join(arena *mut front.aosoa.NodeArena, left []u8, right []u8) []u8 {
		if left.len == 0 {
			return arena_dup_str(arena, right);
		}
		if right.len == 0 {
			return arena_dup_str(arena, left);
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
		let needs_sep bool = !(l_end == 1 && left[0] == '/');
		let total usize = l_end + (if needs_sep { 1 } else { 0 }) + r_len;
		let buf [*]mut u8 = front.aosoa.arena_mem.alloc(arena, total + 1) cast [*]mut u8;
		std.mem.copy(buf, left.ptr, l_end);
		let mut at = l_end;
		if needs_sep {
			buf[at] = '/' cast u8;
			at += 1;
		}
		if r_len > 0 {
			std.mem.copy((&buf[at]) cast [*]mut u8, (&right[r_start]) cast [*]u8, r_len);
			at += r_len;
		}
		buf[at] = 0;
		buf[0..at]
	}

	/// Helper `normalize`.
	pub fn normalize(arena *mut front.aosoa.NodeArena, path []u8) []u8 {
		let cpath [*]u8 = to_cstr(arena, path);
		let mut out_buf [4096]u8;
		let mut out_len usize = 0;
		let code std.err.Code = std.io.path.normalize(
			cpath,
			(&out_buf[0]) cast [*]mut u8,
			4096,
			&out_len
		);
		if code != std.err.Code.Success {
			return "";
		}
		arena_dup_str(arena, out_buf[0..out_len])
	}
}

/// Path existence checks.
pub mod exists {
	/// Reports whether `path` exists and is a directory.
	pub fn dir(arena *mut front.aosoa.NodeArena, path []u8) bool {
		if path.len == 0 {
			return false;
		}
		let cpath [*]u8 = to_cstr(arena, path);
		match std.io.dir.stat(cpath, true) {
			.Ok(info) => info.kind == std.io.fs.Kind.Directory,
			.Err(_) => false
		}
	}

	/// Reports whether `path` exists and is not a directory.
	pub fn file(arena *mut front.aosoa.NodeArena, path []u8) bool {
		if path.len == 0 {
			return false;
		}
		let cpath [*]u8 = to_cstr(arena, path);
		match std.io.dir.stat(cpath, true) {
			.Ok(info) => info.kind != std.io.fs.Kind.Directory,
			.Err(_) => false
		}
	}
}

mod add {
	pub fn dir_if_exists(
		arena *mut front.aosoa.NodeArena,
		list *mut std.collections.Vector<[]u8, std.mem.page.Allocator>,
		dir []u8
	) {
		if dir.len > 0 && exists.dir(arena, dir) {
			let _ = driver.cli.push_unique_str(list, dir);
		}
	}

	pub fn prefix_subdirs(
		arena *mut front.aosoa.NodeArena,
		prefixes *std.collections.Vector<[]u8, std.mem.page.Allocator>,
		sub1 []u8,
		sub2 []u8,
		out *mut std.collections.Vector<[]u8, std.mem.page.Allocator>
	) {
		let prefix_slice [][]u8 = prefixes.as_slice();
		for let mut i usize = 0; i < prefix_slice.len; i += 1 {
			if sub1.len > 0 {
				dir_if_exists(arena, out, path.join(arena, prefix_slice[i], sub1));
			}
			if sub2.len > 0 {
				dir_if_exists(arena, out, path.join(arena, prefix_slice[i], sub2));
			}
		}
	}
}

fn split_colon_list(
	arena *mut front.aosoa.NodeArena,
	raw []u8,
	out *mut std.collections.Vector<[]u8, std.mem.page.Allocator>
) {
	let mut start usize = 0;
	for let mut i usize = 0; i <= raw.len; i += 1 {
		if i == raw.len || raw[i] == ':' {
			if i > start {
				let seg []u8 = arena_dup_str(arena, raw[start..i]);
				if seg.len > 0 {
					let _ = out.push(seg);
				}
			}
			start = i + 1;
		}
	}
}

mod env_get {
	pub fn colon(
		arena *mut front.aosoa.NodeArena,
		name []u8,
		out *mut std.collections.Vector<[]u8, std.mem.page.Allocator>
	) {
		let mut buf [8192]u8;
		match std.env.get(name, buf[..]) {
			.Some(val) => split_colon_list(arena, val, out),
			.None => {}
		}
	}

	pub fn str_val(arena *mut front.aosoa.NodeArena, name []u8) []u8 {
		let mut buf [8192]u8;
		match std.env.get(name, buf[..]) {
			.Some(val) => arena_dup_str(arena, val),
			.None => ""
		}
	}
}

fn has_slash(s []u8) bool {
	for let mut i usize = 0; i < s.len; i += 1 {
		if s[i] == '/' {
			return true;
		}
	}
	false
}

fn parent_dir(path []u8) []u8 {
	if path.len == 0 {
		return "";
	}
	let mut end = path.len;
	for end > 1 && path[end - 1] == '/' {
		end -= 1;
	}
	let mut i = end;
	for i > 0 {
		i -= 1;
		if path[i] == '/' {
			if i == 0 {
				return "/";
			}
			return path[0..i];
		}
	}
	"."
}

/// Executable and import root resolution helpers.
pub mod resolve {
	/// Resolves the installation prefix from `argv0` (searching `PATH` if needed).
	pub fn exe_prefix(arena *mut front.aosoa.NodeArena, argv0 []u8) []u8 {
		if argv0.len == 0 {
			return "";
		}
		let mut exe_path []u8 = "";
		if has_slash(argv0) {
			exe_path = argv0;
		} else {
			let mut path_dirs std.collections.Vector<[]u8, std.mem.page.Allocator> =
				std.collections.Vector<[]u8, std.mem.page.Allocator>.init(
					driver.cli.page_allocator()
				);
			env_get.colon(arena, "PATH", &path_dirs);
			let path_slice [][]u8 = path_dirs.as_slice();
			for let mut i usize = 0; i < path_slice.len; i += 1 {
				let cand []u8 = path.join(arena, path_slice[i], argv0);
				if exists.file(arena, cand) {
					exe_path = cand;
					break;
				}
			}
			path_dirs.deinit();
		}
		if exe_path.len == 0 {
			return "";
		}
		let bin_dir []u8 = parent_dir(exe_path);
		let raw_prefix []u8 = path.join(arena, bin_dir, "..");
		path.normalize(arena, raw_prefix)
	}

	/// Appends package import root directories with priority:
	/// CLI (`--src.include`, already present) > Env > Exe-relative > Built-in list.
	pub fn import_roots(
		arena *mut front.aosoa.NodeArena,
		opts *mut driver.cli.CliOptions
	) {
		if !opts.auto_include_packages {
			return;
		}

		// 1. Environment variables (highest priority after explicit CLI --src.include).
		let mut env_imports std.collections.Vector<[]u8, std.mem.page.Allocator> =
			std.collections.Vector<[]u8, std.mem.page.Allocator>.init(driver.cli.page_allocator());
		env_get.colon(arena, "STELLA_IMPORT_PATH", &env_imports);
		let env_imp_slice [][]u8 = env_imports.as_slice();
		for let mut i usize = 0; i < env_imp_slice.len; i += 1 {
			add.dir_if_exists(arena, &opts.import_roots, env_imp_slice[i]);
		}
		env_imports.deinit();

		let mut env_prefixes std.collections.Vector<[]u8, std.mem.page.Allocator> =
			std.collections.Vector<[]u8, std.mem.page.Allocator>.init(driver.cli.page_allocator());
		env_get.colon(arena, "STELLA_PREFIX", &env_prefixes);
		add.prefix_subdirs(arena, &env_prefixes, "share/stella", "", &opts.import_roots);
		env_prefixes.deinit();

		let xdg_data_home []u8 = env_get.str_val(arena, "XDG_DATA_HOME");
		if xdg_data_home.len > 0 {
			add.dir_if_exists(arena, &opts.import_roots, path.join(arena, xdg_data_home, "stella"));
		}

		let mut xdg_data_dirs std.collections.Vector<[]u8, std.mem.page.Allocator> =
			std.collections.Vector<[]u8, std.mem.page.Allocator>.init(driver.cli.page_allocator());
		env_get.colon(arena, "XDG_DATA_DIRS", &xdg_data_dirs);
		let xdg_slice [][]u8 = xdg_data_dirs.as_slice();
		for let mut i usize = 0; i < xdg_slice.len; i += 1 {
			add.dir_if_exists(
				arena,
				&opts.import_roots,
				path.join(arena, xdg_slice[i], "stella")
			);
		}
		xdg_data_dirs.deinit();

		// 2. Executable-relative prefix.
		let exe_prefix []u8 = exe_prefix(arena, opts.argv0);
		if exe_prefix.len > 0 {
			add.dir_if_exists(
				arena,
				&opts.import_roots,
				path.join(arena, exe_prefix, "share/stella")
			);
		}

		// 3. Built-in fallback directory list.
		if xdg_data_home.len == 0 {
			let home []u8 = env_get.str_val(arena, "HOME");
			if home.len > 0 {
				add.dir_if_exists(
					arena,
					&opts.import_roots,
					path.join(arena, home, ".local/share/stella")
				);
			}
		}
		add.dir_if_exists(arena, &opts.import_roots, "/usr/local/share/stella");
		add.dir_if_exists(arena, &opts.import_roots, "/usr/share/stella");
		add.dir_if_exists(arena, &opts.import_roots, "/opt/stella/share/stella");
	}
}

/// Runtime and library directory collection helpers.
pub mod collect {
	/// Directory collection helpers.
	pub mod dirs {
		/// Collects Stella runtime directories (`start.o`, `stellalib.*`) with priority:
		/// Env > Exe-relative > Built-in list.
		pub fn runtime(
		arena *mut front.aosoa.NodeArena,
		argv0 []u8,
		out *mut std.collections.Vector<[]u8, std.mem.page.Allocator>
	) {
		// 1. Environment variables.
		let mut env_rt std.collections.Vector<[]u8, std.mem.page.Allocator> =
			std.collections.Vector<[]u8, std.mem.page.Allocator>.init(driver.cli.page_allocator());
		env_get.colon(arena, "STELLA_RUNTIME_PATH", &env_rt);
		let env_rt_slice [][]u8 = env_rt.as_slice();
		for let mut i usize = 0; i < env_rt_slice.len; i += 1 {
			add.dir_if_exists(arena, out, env_rt_slice[i]);
		}
		env_rt.deinit();

		let mut env_prefixes std.collections.Vector<[]u8, std.mem.page.Allocator> =
			std.collections.Vector<[]u8, std.mem.page.Allocator>.init(driver.cli.page_allocator());
		env_get.colon(arena, "STELLA_PREFIX", &env_prefixes);
		add.prefix_subdirs(arena, &env_prefixes, "lib/stella", "lib64/stella", out);
		env_prefixes.deinit();

		// 2. Executable-relative prefix.
		let exe_prefix []u8 = resolve.exe_prefix(arena, argv0);
		if exe_prefix.len > 0 {
			add.dir_if_exists(arena, out, path.join(arena, exe_prefix, "lib/stella"));
			add.dir_if_exists(arena, out, path.join(arena, exe_prefix, "lib64/stella"));
		}

		// 3. Built-in fallback directory list.
		let home []u8 = env_get.str_val(arena, "HOME");
		if home.len > 0 {
			add.dir_if_exists(arena, out, path.join(arena, home, ".local/lib/stella"));
		}
		add.dir_if_exists(arena, out, "/usr/local/lib/stella");
		add.dir_if_exists(arena, out, "/usr/local/lib64/stella");
		add.dir_if_exists(arena, out, "/usr/lib/stella");
		add.dir_if_exists(arena, out, "/usr/lib64/stella");
		add.dir_if_exists(arena, out, "/opt/stella/lib/stella");
		add.dir_if_exists(arena, out, "/opt/stella/lib64/stella");
	}

		/// Collects native library search directories (`-L`) with priority:
		/// Env > Exe-relative > Built-in list.
		pub fn lib(
		arena *mut front.aosoa.NodeArena,
		argv0 []u8,
		out *mut std.collections.Vector<[]u8, std.mem.page.Allocator>
	) {
		// 1. Environment variables.
		let mut env_libs std.collections.Vector<[]u8, std.mem.page.Allocator> =
			std.collections.Vector<[]u8, std.mem.page.Allocator>.init(driver.cli.page_allocator());
		env_get.colon(arena, "LIBRARY_PATH", &env_libs);
		let env_lib_slice [][]u8 = env_libs.as_slice();
		for let mut i usize = 0; i < env_lib_slice.len; i += 1 {
			add.dir_if_exists(arena, out, env_lib_slice[i]);
		}
		env_libs.deinit();

		let mut env_prefixes std.collections.Vector<[]u8, std.mem.page.Allocator> =
			std.collections.Vector<[]u8, std.mem.page.Allocator>.init(driver.cli.page_allocator());
		env_get.colon(arena, "STELLA_PREFIX", &env_prefixes);
		add.prefix_subdirs(arena, &env_prefixes, "lib", "lib64", out);
		env_prefixes.deinit();

		// 2. Executable-relative prefix.
		let exe_prefix []u8 = resolve.exe_prefix(arena, argv0);
		if exe_prefix.len > 0 {
			add.dir_if_exists(arena, out, path.join(arena, exe_prefix, "lib"));
			add.dir_if_exists(arena, out, path.join(arena, exe_prefix, "lib64"));
		}

		// 3. Built-in fallback directory list.
		let home []u8 = env_get.str_val(arena, "HOME");
		if home.len > 0 {
			add.dir_if_exists(arena, out, path.join(arena, home, ".local/lib"));
		}
		add.dir_if_exists(arena, out, "/usr/local/lib");
		add.dir_if_exists(arena, out, "/usr/local/lib64");
		add.dir_if_exists(arena, out, "/usr/lib");
		add.dir_if_exists(arena, out, "/usr/lib64");
		add.dir_if_exists(arena, out, "/lib");
		add.dir_if_exists(arena, out, "/lib64");
		}
	}
}

/// Returns the first directory in `dirs` containing `filename`, or `""` if none matches.
pub fn find_dir_with_file(
	arena *mut front.aosoa.NodeArena,
	dirs *std.collections.Vector<[]u8, std.mem.page.Allocator>,
	filename []u8
) []u8 {
	let dir_slice [][]u8 = dirs.as_slice();
	for let mut i usize = 0; i < dir_slice.len; i += 1 {
		let cand []u8 = path.join(arena, dir_slice[i], filename);
		if exists.file(arena, cand) {
			return dir_slice[i];
		}
	}
	""
}
