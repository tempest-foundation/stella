mod build.scaffold;
import "./fs.sl";
import "std/collections.sl";
import "std/env.sl";
import "std/io.sl";
import "std/mem.sl";
import "std/proc.sl";
import "std/str.sl";

fn append_str(buf *mut std.collections.Vector<u8, std.mem.page.Allocator>, s []u8) {
	if s.len > 0 {
		let _ = buf.extend_from_slice(s);
	}
}

fn strip_trailing_slashes(p []u8) []u8 {
	let mut end = p.len;
	for end > 1 && p[end - 1] == ('/' cast u8) {
		end -= 1;
	}
	p[0..end]
}

fn resolve_project_name(alloc *mut std.mem.page.Allocator, target_dir []u8) []u8 {
	let trimmed = strip_trailing_slashes(target_dir);
	if trimmed.len == 0 || std.str.eq(trimmed, ".") || std.str.eq(trimmed, "..")
		|| std.str.eq(trimmed, "/") {
		let mut pwd_buf [4096]u8;
		match std.env.get("PWD", pwd_buf[..]) {
			.Some(pwd) => {
				let p = strip_trailing_slashes(pwd);
				let base = build.fs.path.basename(p);
				if base.len > 0 && !std.str.eq(base, "/") {
					return build.fs.path.dupe(alloc, base);
				}
			}
			.None => {}
		}
		return "app";
	}
	build.fs.path.dupe(alloc, build.fs.path.basename(trimmed))
}

fn to_snake_ident(alloc *mut std.mem.page.Allocator, raw []u8) []u8 {
	if raw.len == 0 {
		return "";
	}
	let buf = alloc.alloc(raw.len + 1, 1).unwrap() cast [*]mut u8;
	for let mut i usize = 0; i < raw.len; i += 1 {
		let c = raw[i];
		if c >= ('a' cast u8) && c <= ('z' cast u8) {
			buf[i] = c;
		} else if c >= ('A' cast u8) && c <= ('Z' cast u8) {
			buf[i] = c + 32;
		} else if c >= ('0' cast u8) && c <= ('9' cast u8) {
			if i == 0 {
				return "";
			}
			buf[i] = c;
		} else if c == ('_' cast u8) || c == ('-' cast u8) || c == (' ' cast u8) {
			buf[i] = '_' cast u8;
		} else {
			return "";
		}
	}
	buf[raw.len] = 0;
	buf[0..raw.len]
}

fn is_valid_artifact_name(raw []u8) bool {
	if raw.len == 0 {
		return false;
	}
	for let mut i usize = 0; i < raw.len; i += 1 {
		let c = raw[i];
		let ok = (c >= ('a' cast u8) && c <= ('z' cast u8))
			|| (c >= ('A' cast u8) && c <= ('Z' cast u8))
			|| (c >= ('0' cast u8) && c <= ('9' cast u8))
			|| c == ('_' cast u8)
			|| c == ('-' cast u8);
		if !ok {
			return false;
		}
	}
	true
}

fn write_text_file(
	alloc *mut std.mem.page.Allocator,
	path []u8,
	content []u8,
	verbose bool,
	dry_run bool
) bool {
	if verbose || dry_run {
		std.io.print!("create {}\n", path);
	}
	if dry_run {
		return true;
	}
	if !build.fs.dir.ensure(alloc, build.fs.path.dirname(path)) {
		std.io.eprint!("stellabuild: failed to create directory for `{}`\n", path);
		return false;
	}
	let cpath = build.fs.path.cstr(alloc, path);
	let raw_flags = (std.io.file.OpenFlags.Write cast u32)
		| (std.io.file.OpenFlags.Create cast u32)
		| (std.io.file.OpenFlags.Truncate cast u32);
	let flags = raw_flags cast std.io.file.OpenFlags;
	match std.io.file.open(cpath, flags, 420) {
		.Ok(mut f) => {
			let st = std.io.all.write(&f, content);
			let _ = f.close();
			if st != .Success {
				std.io.eprint!("stellabuild: failed to write `{}`\n", path);
				return false;
			}
			true
		}
		.Err(_) => {
			std.io.eprint!("stellabuild: failed to open `{}` for writing\n", path);
			false
		}
	}
}

mod render {
	pub mod bin {
		pub fn build_script(alloc *mut std.mem.page.Allocator, name []u8) []u8 {
			let mut buf = std.collections.Vector<u8, std.mem.page.Allocator>.init(alloc);
			append_str(&buf, "import \"build/build.sl\";\n\n");
			append_str(&buf, "pub fn main(argc usize, argv [*][*]u8) u8 {\n");
			append_str(&buf, "\tlet mut b = build.Builder.init(argc, argv);\n");
			append_str(&buf, "\tdefer b.deinit();\n\n");
			append_str(&buf, "\tlet exe = build.add.executable(&b, \"");
			append_str(&buf, name);
			append_str(&buf, "\", \"src/main.sl\");\n");
			append_str(&buf, "\texe.include(\"src\");\n\n");
			append_str(&buf, "\tbuild.install.artifact(&b, exe, \"bin\");\n");
			append_str(&buf, "\tbuild.run(&b)\n");
			append_str(&buf, "}\n");
			buf.as_slice()
		}

		pub fn main_src(alloc *mut std.mem.page.Allocator) []u8 {
			let mut buf = std.collections.Vector<u8, std.mem.page.Allocator>.init(alloc);
			append_str(&buf, "import \"std/io.sl\";\n\n");
			append_str(&buf, "pub fn main() {\n");
			append_str(&buf, "\tstd.io.print!(\"Hello, world!\\n\");\n");
			append_str(&buf, "}\n");
			buf.as_slice()
		}
	}

	pub mod lib {
		pub fn build_script(alloc *mut std.mem.page.Allocator, ident []u8) []u8 {
			let mut buf = std.collections.Vector<u8, std.mem.page.Allocator>.init(alloc);
			append_str(&buf, "import \"build/build.sl\";\n\n");
			append_str(&buf, "pub fn main(argc usize, argv [*][*]u8) u8 {\n");
			append_str(&buf, "\tlet mut b = build.Builder.init(argc, argv);\n");
			append_str(&buf, "\tdefer b.deinit();\n\n");
			append_str(&buf, "\tlet iface_dir = build.fs.path.join(");
			append_str(&buf, "&b.alloc, b.build_dir, \"interface\");\n\n");
			append_str(&buf, "\tlet static_lib = build.add.lib.archive(&b, \"lib");
			append_str(&buf, ident);
			append_str(&buf, ".a\");\n");
			append_str(&buf, "\tstatic_lib.glob(\"src\", \".sl\");\n");
			append_str(&buf, "\tstatic_lib.include(\"src\");\n");
			append_str(&buf, "\tstatic_lib.opt = .PerfHigh;\n");
			append_str(&buf, "\tstatic_lib.function_sections = true;\n");
			append_str(&buf, "\tstatic_lib.interface_dir = iface_dir;\n");
			append_str(&buf, "\tstatic_lib.interface_base = \"src\";\n\n");
			append_str(&buf, "\tlet shared_lib = build.add.lib.shared(&b, \"lib");
			append_str(&buf, ident);
			append_str(&buf, ".so.0\");\n");
			append_str(&buf, "\tshared_lib.glob(\"src\", \".sl\");\n");
			append_str(&buf, "\tshared_lib.include(\"src\");\n");
			append_str(&buf, "\tshared_lib.opt = .PerfHigh;\n");
			append_str(&buf, "\tshared_lib.lto = .Full;\n");
			append_str(&buf, "\tshared_lib.function_sections = true;\n");
			append_str(&buf, "\tshared_lib.soname = \"lib");
			append_str(&buf, ident);
			append_str(&buf, ".so.0\";\n\n");
			append_str(&buf, "\tlet t = build.add.executable(&b, \"");
			append_str(&buf, ident);
			append_str(&buf, "_test\", \"tests/");
			append_str(&buf, ident);
			append_str(&buf, "_test.sl\");\n");
			append_str(&buf, "\tt.include(\"src\");\n");
			append_str(&buf, "\tbuild.add.test(&b, t);\n\n");
			append_str(&buf, "\tbuild.install.dir(&b, iface_dir, \"share/stella/");
			append_str(&buf, ident);
			append_str(&buf, "\", \".sl\");\n");
			append_str(&buf, "\tbuild.install.artifact(&b, static_lib, \"lib/stella\");\n");
			append_str(&buf, "\tbuild.install.artifact(&b, shared_lib, \"lib/stella\");\n");
			append_str(&buf, "\tbuild.install.symlink(&b, \"lib");
			append_str(&buf, ident);
			append_str(&buf, ".so.0\", \"lib/stella/lib");
			append_str(&buf, ident);
			append_str(&buf, ".so\");\n\n");
			append_str(&buf, "\tbuild.run(&b)\n");
			append_str(&buf, "}\n");
			buf.as_slice()
		}

		pub fn module_src(alloc *mut std.mem.page.Allocator, ident []u8) []u8 {
			let mut buf = std.collections.Vector<u8, std.mem.page.Allocator>.init(alloc);
			append_str(&buf, "mod ");
			append_str(&buf, ident);
			append_str(&buf, ";\n\n");
			append_str(&buf, "/// Returns the sum of `a` and `b`.\n");
			append_str(&buf, "pub fn add(a i32, b i32) i32 {\n");
			append_str(&buf, "\ta + b\n");
			append_str(&buf, "}\n");
			buf.as_slice()
		}

		pub fn test_src(alloc *mut std.mem.page.Allocator, ident []u8) []u8 {
			let mut buf = std.collections.Vector<u8, std.mem.page.Allocator>.init(alloc);
			append_str(&buf, "import \"");
			append_str(&buf, ident);
			append_str(&buf, ".sl\";\n");
			append_str(&buf, "import \"std/io.sl\";\n\n");
			append_str(&buf, "pub fn main() u8 {\n");
			append_str(&buf, "\tif ");
			append_str(&buf, ident);
			append_str(&buf, ".add(2, 3) != 5 {\n");
			append_str(&buf, "\t\tstd.io.eprint!(\"FAIL: add(2, 3) != 5\\n\");\n");
			append_str(&buf, "\t\treturn 1;\n");
			append_str(&buf, "\t}\n");
			append_str(&buf, "\tstd.io.print!(\"all ");
			append_str(&buf, ident);
			append_str(&buf, " tests passed\\n\");\n");
			append_str(&buf, "\t0\n");
			append_str(&buf, "}\n");
			buf.as_slice()
		}
	}
}

fn join_suffix(alloc *mut std.mem.page.Allocator, base []u8, suffix []u8) []u8 {
	let total = base.len + suffix.len;
	let buf = alloc.alloc(total + 1, 1).unwrap() cast [*]mut u8;
	if base.len > 0 {
		std.mem.copy(buf, base.ptr, base.len);
	}
	if suffix.len > 0 {
		std.mem.copy(buf + base.len, suffix.ptr, suffix.len);
	}
	buf[total] = 0;
	buf[0..total]
}

fn init_git(
	alloc *mut std.mem.page.Allocator,
	target_dir []u8,
	verbose bool,
	dry_run bool
) bool {
	if verbose || dry_run {
		std.io.print!("git init {}\n", target_dir);
	}
	if dry_run {
		return true;
	}
	let mut argv [4]?[*]u8;
	argv[0] = c"git";
	argv[1] = c"init";
	argv[2] = build.fs.path.cstr(alloc, target_dir);
	argv[3] = null;
	if std.proc.in_path.exec("git", argv[..].ptr) != 0 {
		std.io.eprint!("stellabuild: failed to initialize git repository\n");
		return false;
	}
	true
}

/// Scaffolds a new Stella executable or library project in `target_dir`.
pub fn create(
	alloc *mut std.mem.page.Allocator,
	target_dir []u8,
	is_lib bool,
	with_git bool,
	verbose bool,
	dry_run bool
) u8 {
	if build.fs.file.exists(alloc, target_dir) {
		std.io.eprint!("stellabuild: `{}` already exists and is not a directory\n", target_dir);
		return 1;
	}
	let raw_name = resolve_project_name(alloc, target_dir);
	let ident = to_snake_ident(alloc, raw_name);
	if ident.len == 0 || !is_valid_artifact_name(raw_name) {
		std.io.eprint!("stellabuild: invalid project name `{}`\n", raw_name);
		return 1;
	}

	let build_path = build.fs.path.join(alloc, target_dir, "build.sl");
	let gitignore_path = build.fs.path.join(alloc, target_dir, ".gitignore");
	if build.fs.file.exists(alloc, build_path) {
		std.io.eprint!("stellabuild: `{}` already exists\n", build_path);
		return 1;
	}

	if is_lib {
		let src_rel = build.fs.path.join(alloc, "src", join_suffix(alloc, ident, ".sl"));
		let test_rel = build.fs.path.join(alloc, "tests", join_suffix(alloc, ident, "_test.sl"));
		let src_path = build.fs.path.join(alloc, target_dir, src_rel);
		let test_path = build.fs.path.join(alloc, target_dir, test_rel);
		if build.fs.file.exists(alloc, src_path) {
			std.io.eprint!("stellabuild: `{}` already exists\n", src_path);
			return 1;
		}
		if build.fs.file.exists(alloc, test_path) {
			std.io.eprint!("stellabuild: `{}` already exists\n", test_path);
			return 1;
		}
		if !write_text_file(
			alloc,
			build_path,
			render.lib.build_script(alloc, ident),
			verbose,
			dry_run
		)
			|| !write_text_file(
				alloc,
				src_path,
				render.lib.module_src(alloc, ident),
				verbose,
				dry_run
			)
			|| !write_text_file(
				alloc,
				test_path,
				render.lib.test_src(alloc, ident),
				verbose,
				dry_run
			) {
			return 1;
		}
	} else {
		let main_path = build.fs.path.join(alloc, target_dir, "src/main.sl");
		if build.fs.file.exists(alloc, main_path) {
			std.io.eprint!("stellabuild: `{}` already exists\n", main_path);
			return 1;
		}
		if !write_text_file(
			alloc,
			build_path,
			render.bin.build_script(alloc, raw_name),
			verbose,
			dry_run
		)
			|| !write_text_file(
				alloc,
				main_path,
				render.bin.main_src(alloc),
				verbose,
				dry_run
			) {
			return 1;
		}
	}

	if !build.fs.file.exists(alloc, gitignore_path) {
		if !write_text_file(alloc, gitignore_path, "build/\n", verbose, dry_run) {
			return 1;
		}
	}
	if with_git && !init_git(alloc, target_dir, verbose, dry_run) {
		return 1;
	}
	if !dry_run {
		let kind = if is_lib { "library" } else { "executable" };
		std.io.print!("Created {} project `{}` in {}\n", kind, raw_name, target_dir);
	}
	0
}
