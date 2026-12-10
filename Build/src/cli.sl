import "./fs.sl";
import "std/collections.sl";
import "std/io.sl";
import "std/mem.sl";
import "std/proc.sl";
import "std/str.sl";

fn has_prefix(s []u8, prefix []u8) bool {
	s.len >= prefix.len && std.str.eq(s[0..prefix.len], prefix)
}

fn print_usage() {
	std.io.eprint!(
		"Usage: stellabuild [build|test|install|clean] [--build.file=<path>] [--build.dir=<dir>]\n"
	);
	std.io.eprint!(
		"                   [--build.compiler=<path>] [--build.include=<dir>]\n"
	);
	std.io.eprint!(
		"                   [--build.jobs=<N>] [--install.prefix=<path>]\n"
	);
	std.io.eprint!(
		"                   [--tar.arch=<arch>]\n"
	);
	std.io.eprint!(
		"                   [--log.verbose] [--log.dry-run] [--help] [-- <compiler-args>...]\n"
	);
}

/// CLI entry point for `stellabuild`.
pub fn main(argc usize, argv [*][*]u8) u8 {
	let mut alloc = std.mem.page.Allocator.init();
	let mut build_file []u8 = "build.sl";
	let mut build_dir []u8 = "build";
	let mut stellac []u8 = "stellac";
	let mut build_inc []u8 = "";
	let mut verbose = false;
	let mut fwd = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(&alloc);
	defer fwd.deinit();

	for let mut i usize = 1; i < argc; i += 1 {
		let arg = std.str.c.from(argv[i]);
		if std.str.eq(arg, "--") {
			let _ = fwd.push(arg);
			for let mut j = i + 1; j < argc; j += 1 {
				let _ = fwd.push(std.str.c.from(argv[j]));
			}
			break;
		} else if std.str.eq(arg, "--help") {
			print_usage();
			return 0;
		} else if has_prefix(arg, "--build.file=") {
			build_file = arg[13..arg.len];
		} else if has_prefix(arg, "--build.include=") {
			build_inc = arg[16..arg.len];
		} else {
			if has_prefix(arg, "--build.dir=") {
				build_dir = arg[12..arg.len];
			} else if has_prefix(arg, "--build.compiler=") {
				stellac = arg[17..arg.len];
			} else if std.str.eq(arg, "--log.verbose") {
				verbose = true;
			}
			let _ = fwd.push(arg);
		}
	}

	if !build.fs.file.exists(&alloc, build_file) {
		std.io.eprint!("stellabuild: `{}` not found\n", build_file);
		return 1;
	}
	let _ = build.fs.dir.ensure(&alloc, build_dir);
	let runner = build.fs.path.join(&alloc, build_dir, "runner");
	let runner_dep = build_flag(&alloc, runner, ".d");

	if build.fs.file.depfile.needs_rebuild(&alloc, runner_dep, runner) {
		let mut c_args = std.collections.Vector<?[*]u8, std.mem.page.Allocator>.init(&alloc);
		defer c_args.deinit();
		let _ = c_args.push(build.fs.path.cstr(&alloc, stellac));
		let _ = c_args.push(build.fs.path.cstr(&alloc, build_file));
		let out_flag = build_flag(&alloc, "--build.output=", runner);
		let _ = c_args.push(build.fs.path.cstr(&alloc, out_flag));
		let dep_flag = build_flag(&alloc, "--emit.depfile=", runner_dep);
		let _ = c_args.push(build.fs.path.cstr(&alloc, dep_flag));
		if build_inc.len > 0 {
			let inc_flag = build_flag(&alloc, "--src.include=", build_inc);
			let _ = c_args.push(build.fs.path.cstr(&alloc, inc_flag));
		}
		let _ = c_args.push(c"--link.lib=stellabuild");
		let _ = c_args.push(null);
		if verbose {
			std.io.print!("stellabuild: compiling {}\n", build_file);
		}
		let st = std.proc.in_path.exec(stellac, c_args.as_slice().ptr);
		if st != 0 {
			return 1;
		}
	}

	let mut r_args = std.collections.Vector<?[*]u8, std.mem.page.Allocator>.init(&alloc);
	defer r_args.deinit();
	let _ = r_args.push(build.fs.path.cstr(&alloc, runner));
	let fslice = fwd.as_slice();
	for let mut i usize = 0; i < fslice.len; i += 1 {
		let _ = r_args.push(build.fs.path.cstr(&alloc, fslice[i]));
	}
	let _ = r_args.push(null);
	let rc = std.proc.in_path.exec(runner, r_args.as_slice().ptr);
	if rc == 0 { 0 } else { 1 }
}

fn build_flag(alloc *mut std.mem.page.Allocator, prefix []u8, val []u8) []u8 {
	let total = prefix.len + val.len;
	let buf = alloc.alloc(total + 1, 1).unwrap() cast [*]mut u8;
	std.mem.copy(buf, prefix.ptr, prefix.len);
	if val.len > 0 {
		std.mem.copy(buf + prefix.len, val.ptr, val.len);
	}
	buf[total] = 0;
	buf[0..total]
}
