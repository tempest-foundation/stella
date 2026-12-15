import "./fs.sl";
import "./scaffold.sl";
import "std/collections.sl";
import "std/env.sl";
import "std/io.sl";
import "std/mem.sl";
import "std/proc.sl";
import "std/str.sl";

fn has_prefix(s []u8, prefix []u8) bool {
	s.len >= prefix.len && std.str.eq(s[0..prefix.len], prefix)
}

fn print_usage() {
	std.io.eprint!(
		"Usage: stellabuild [build|run|test|install|clean|new|init] [<target>|<file.sl>|<path>]\n"
	);
	std.io.eprint!(
		"                   [--build.file=<path>] [--build.dir=<dir>]\n"
	);
	std.io.eprint!(
		"                   [--build.compiler=<path>] [--build.include=<dir>]\n"
	);
	std.io.eprint!(
		"                   [--build.jobs=<N>] [--install.prefix=<path>]\n"
	);
	std.io.eprint!(
		"                   [--run.target=<name>] [--new.lib] [--new.git]\n"
	);
	std.io.eprint!(
		"                   [--tar.arch=<arch>]\n"
	);
	std.io.eprint!(
		"                   [--log.verbose] [--log.dry-run] [--help] [-- <args>...]\n"
	);
}

fn fnv_update(h u64, data []u8) u64 {
	let mut acc = h;
	for let mut i usize = 0; i < data.len; i += 1 {
		acc ^= data[i] cast u64;
		acc *= 1099511628211;
	}
	acc ^= 0;
	acc *= 1099511628211;
	acc
}

fn format_hex_u64(alloc *mut std.mem.page.Allocator, val u64) []u8 {
	let hex = "0123456789abcdef";
	let buf = alloc.alloc(17, 1).unwrap() cast [*]mut u8;
	let mut v = val;
	let mut i usize = 16;
	for i > 0 {
		i -= 1;
		buf[i] = hex[(v & 15) cast usize];
		v >>= 4;
	}
	buf[16] = 0;
	buf[0..16]
}

fn default_run_cache_dir(alloc *mut std.mem.page.Allocator) []u8 {
	let mut buf [4096]u8;
	match std.env.get("XDG_CACHE_HOME", buf[..]) {
		.Some(v) => {
			if v.len > 0 {
				return build.fs.path.join(alloc, v, "stellabuild/run");
			}
		}
		.None => {}
	}
	match std.env.get("HOME", buf[..]) {
		.Some(v) => {
			if v.len > 0 {
				return build.fs.path.join(alloc, v, ".cache/stellabuild/run");
			}
		}
		.None => {}
	}
	"/tmp/stellabuild-run"
}

fn print_cmd(args [][]u8) {
	for let mut i usize = 0; i < args.len; i += 1 {
		if i > 0 {
			std.io.print!(" ");
		}
		std.io.print!("{}", args[i]);
	}
	std.io.print!("\n");
}

fn run_single_file(
	alloc *mut std.mem.page.Allocator,
	run_file []u8,
	stellac []u8,
	build_dir []u8,
	has_build_dir bool,
	build_incs [][]u8,
	extra_flags [][]u8,
	run_args [][]u8,
	verbose bool,
	dry_run bool
) u8 {
	if !build.fs.file.exists(alloc, run_file) {
		std.io.eprint!("stellabuild: `{}` not found\n", run_file);
		return 1;
	}
	let out_dir = if has_build_dir {
		build_dir
	} else {
		default_run_cache_dir(alloc)
	};
	let mut h u64 = 14695981039346656037;
	if run_file.len == 0 || run_file[0] != ('/' cast u8) {
		let mut pwd_buf [4096]u8;
		match std.env.get("PWD", pwd_buf[..]) {
			.Some(pwd) => {
				h = fnv_update(h, pwd);
			}
			.None => {}
		}
	}
	h = fnv_update(h, run_file);
	h = fnv_update(h, stellac);
	for let mut i usize = 0; i < build_incs.len; i += 1 {
		h = fnv_update(h, build_incs[i]);
	}
	for let mut i usize = 0; i < extra_flags.len; i += 1 {
		h = fnv_update(h, extra_flags[i]);
	}
	let base = build.fs.path.basename(run_file);
	let stem = if build.fs.path.ends_with(base, ".sl") && base.len > 3 {
		base[0..(base.len - 3)]
	} else {
		base
	};
	let hash_str = format_hex_u64(alloc, h);
	let bin_name = build_flag(alloc, build_flag(alloc, stem, "-"), hash_str);
	let bin_path = build.fs.path.join(alloc, out_dir, bin_name);
	let dep_path = build_flag(alloc, bin_path, ".d");

	if !dry_run {
		let _ = build.fs.dir.ensure(alloc, out_dir);
	}
	if build.fs.file.depfile.needs_rebuild(alloc, dep_path, bin_path) {
		let mut c_str_args = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(alloc);
		defer c_str_args.deinit();
		let _ = c_str_args.push(stellac);
		let _ = c_str_args.push(run_file);
		let _ = c_str_args.push(build_flag(alloc, "--build.output=", bin_path));
		let _ = c_str_args.push(build_flag(alloc, "--emit.depfile=", dep_path));
		for let mut i usize = 0; i < build_incs.len; i += 1 {
			let _ = c_str_args.push(build_flag(alloc, "--src.include=", build_incs[i]));
		}
		for let mut i usize = 0; i < extra_flags.len; i += 1 {
			let _ = c_str_args.push(extra_flags[i]);
		}
		if verbose || dry_run {
			print_cmd(c_str_args.as_slice());
		}
		if !dry_run {
			let mut c_args = std.collections.Vector<?[*]u8, std.mem.page.Allocator>.init(alloc);
			defer c_args.deinit();
			let cslice = c_str_args.as_slice();
			for let mut i usize = 0; i < cslice.len; i += 1 {
				let _ = c_args.push(build.fs.path.cstr(alloc, cslice[i]));
			}
			let _ = c_args.push(null);
			let st = std.proc.in_path.exec(stellac, c_args.as_slice().ptr);
			if st != 0 {
				return 1;
			}
		}
	}

	let mut r_str_args = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(alloc);
	defer r_str_args.deinit();
	let _ = r_str_args.push(bin_path);
	for let mut i usize = 0; i < run_args.len; i += 1 {
		let _ = r_str_args.push(run_args[i]);
	}
	if verbose || dry_run {
		print_cmd(r_str_args.as_slice());
	}
	if dry_run {
		return 0;
	}
	let mut r_args = std.collections.Vector<?[*]u8, std.mem.page.Allocator>.init(alloc);
	defer r_args.deinit();
	let rslice = r_str_args.as_slice();
	for let mut i usize = 0; i < rslice.len; i += 1 {
		let _ = r_args.push(build.fs.path.cstr(alloc, rslice[i]));
	}
	let _ = r_args.push(null);
	let rc = std.proc.exec(build.fs.path.cstr(alloc, bin_path), r_args.as_slice().ptr);
	if rc < 0 { 1 } else { (rc & 0xff) cast u8 }
}

/// CLI entry point for `stellabuild`.
pub fn main(argc usize, argv [*][*]u8) u8 {
	let mut alloc = std.mem.page.Allocator.init();
	let mut build_file []u8 = "build.sl";
	let mut build_dir []u8 = "build";
	let mut has_build_dir = false;
	let mut stellac []u8 = "stellac";
	let mut verbose = false;
	let mut dry_run = false;
	let mut new_lib = false;
	let mut new_git = false;
	let mut command []u8 = "";
	let mut run_file []u8 = "";
	let mut new_path []u8 = "";
	let mut build_incs = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(&alloc);
	defer build_incs.deinit();
	let mut extra_flags = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(&alloc);
	defer extra_flags.deinit();
	let mut run_args = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(&alloc);
	defer run_args.deinit();
	let mut fwd = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(&alloc);
	defer fwd.deinit();

	for let mut i usize = 1; i < argc; i += 1 {
		let arg = std.str.c.from(argv[i]);
		if std.str.eq(arg, "--") {
			let _ = fwd.push(arg);
			for let mut j = i + 1; j < argc; j += 1 {
				let pa = std.str.c.from(argv[j]);
				let _ = fwd.push(pa);
				let _ = run_args.push(pa);
			}
			break;
		} else if std.str.eq(arg, "--help") {
			print_usage();
			return 0;
		} else if has_prefix(arg, "--build.file=") {
			build_file = arg[13..arg.len];
		} else if has_prefix(arg, "--build.include=") {
			let _ = build_incs.push(arg[16..arg.len]);
		} else if has_prefix(arg, "--build.dir=") {
			build_dir = arg[12..arg.len];
			has_build_dir = true;
			let _ = fwd.push(arg);
		} else if has_prefix(arg, "--build.compiler=") {
			stellac = arg[17..arg.len];
			let _ = fwd.push(arg);
		} else if std.str.eq(arg, "--log.verbose") {
			verbose = true;
			let _ = fwd.push(arg);
		} else if std.str.eq(arg, "--log.dry-run") {
			dry_run = true;
			let _ = fwd.push(arg);
		} else if std.str.eq(arg, "--new.lib") {
			new_lib = true;
		} else if std.str.eq(arg, "--new.git") {
			new_git = true;
		} else if !has_prefix(arg, "-") {
			if command.len == 0 {
				command = arg;
			} else if std.str.eq(command, "run") && run_file.len == 0
				&& build.fs.path.ends_with(arg, ".sl") {
				run_file = arg;
			} else if (std.str.eq(command, "new") || std.str.eq(command, "init"))
				&& new_path.len == 0 {
				new_path = arg;
			}
			let _ = fwd.push(arg);
		} else {
			let _ = extra_flags.push(arg);
			let _ = fwd.push(arg);
		}
	}

	if std.str.eq(command, "new") {
		if new_path.len == 0 {
			std.io.eprint!(
				"stellabuild: missing project path (usage: stellabuild new <path> "
			);
			std.io.eprint!("[--new.lib] [--new.git])\n");
			return 1;
		}
		return build.scaffold.create(&alloc, new_path, new_lib, new_git, verbose, dry_run);
	}
	if std.str.eq(command, "init") {
		let target = if new_path.len > 0 { new_path } else { "." };
		return build.scaffold.create(&alloc, target, new_lib, new_git, verbose, dry_run);
	}

	if std.str.eq(command, "run") && run_file.len > 0 {
		return run_single_file(
			&alloc,
			run_file,
			stellac,
			build_dir,
			has_build_dir,
			build_incs.as_slice(),
			extra_flags.as_slice(),
			run_args.as_slice(),
			verbose,
			dry_run
		);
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
		let incs = build_incs.as_slice();
		for let mut i usize = 0; i < incs.len; i += 1 {
			let inc_flag = build_flag(&alloc, "--src.include=", incs[i]);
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
	let rc = std.proc.exec(build.fs.path.cstr(&alloc, runner), r_args.as_slice().ptr);
	if rc < 0 { 1 } else { (rc & 0xff) cast u8 }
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
