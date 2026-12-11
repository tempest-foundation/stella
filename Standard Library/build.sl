import "build/build.sl";
import "std/collections.sl";
import "std/io.sl";
import "std/mem.sl";
import "std/str.sl";

fn has_prefix(s []u8, prefix []u8) bool {
	s.len >= prefix.len && std.str.eq(s[0..prefix.len], prefix)
}

fn concat_str(alloc *mut std.mem.page.Allocator, a []u8, b []u8) []u8 {
	match alloc.alloc(a.len + b.len, 1) {
		.Ok(raw) => {
			let dst = raw cast [*]mut u8;
			if a.len > 0 {
				std.mem.copy(dst, a.ptr, a.len);
			}
			if b.len > 0 {
				std.mem.copy(dst + a.len, b.ptr, b.len);
			}
			dst[0..(a.len + b.len)]
		}
		.Err(_) => ""
	}
}

fn triple_for_arch(arch []u8) []u8 {
	if std.str.eq(arch, "aarch64") {
		return "aarch64-linux-gnu";
	} else if std.str.eq(arch, "riscv64") {
		return "riscv64-linux-gnu";
	}
	"x86_64-linux-gnu"
}

fn configure_std_lib(
	art *mut build.Artifact,
	srcs [][]u8,
	inc_dir []u8,
	triple []u8
) {
	for let mut i usize = 0; i < srcs.len; i += 1 {
		art.source(srcs[i]);
	}
	art.opt = .PerfHigh;
	art.lto = .Full;
	art.function_sections = true;
	art.no_auto_include = true;
	art.triple = triple;
	art.interface_base = "src";
	art.include(inc_dir);
}

/// Build script entry point for Standard-Library.
pub fn main(argc usize, argv [*][*]u8) u8 {
	let mut b = build.Builder.init(argc, argv);
	defer b.deinit();

	if std.str.eq(b.command, "clean") {
		return build.run(&b);
	}

	let arch = b.arch;
	let os = "linux";
	let triple = triple_for_arch(arch);
	let inc_dir = build.fs.path.join(&b.alloc, b.build_dir, "include");
	let std_inc = build.fs.path.join(&b.alloc, inc_dir, "std");
	let iface_dir = build.fs.path.join(&b.alloc, b.build_dir, "interface");
	let _ = build.fs.dir.ensure(&b.alloc, std_inc);

	match std.io.dir.open(c"src") {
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
				let ename = build.fs.path.dupe(&b.alloc, name_buf[0..ent.name_length]);
				if std.str.eq(ename, ".") || std.str.eq(ename, "..")
					|| std.str.eq(ename, "arch") || std.str.eq(ename, "os") {
					continue;
				}
				let target = build.fs.path.join(&b.alloc, "../../../src", ename);
				let link_p = build.fs.path.join(&b.alloc, std_inc, ename);
				let _ = build.fs.file.symlink(&b.alloc, target, link_p);

				let iface_src = build.fs.path.join(&b.alloc, iface_dir, ename);
				let dst_rel = build.fs.path.join(&b.alloc, "share/stella/std", ename);
				if ent.kind == .Directory {
					build.install.dir(&b, iface_src, dst_rel, ".sl");
				} else if build.fs.path.ends_with(ename, ".sl") {
					build.install.file(&b, iface_src, dst_rel);
				}
			}
			let _ = handle.close();
		}
		.Err(_) => {
			std.io.eprint!("stellabuild: failed to open src/\n");
			return 1;
		}
	}

	let arch_target = build.fs.path.join(&b.alloc, "../../../src/arch", arch);
	let arch_link = build.fs.path.join(&b.alloc, std_inc, "arch");
	let _ = build.fs.file.symlink(&b.alloc, arch_target, arch_link);

	let os_inc = build.fs.path.join(&b.alloc, std_inc, "os");
	let os_inc_c = build.fs.path.cstr(&b.alloc, os_inc);
	match std.io.dir.stat(os_inc_c, false) {
		.Ok(st) => {
			if st.kind == .SymbolicLink {
				let _ = std.io.dir.remove(os_inc_c);
			}
		}
		.Err(_) => {}
	}
	let _ = build.fs.dir.ensure(&b.alloc, os_inc);
	let os_src_dir = build.fs.path.join(&b.alloc, "src/os", os);
	match std.io.dir.open(build.fs.path.cstr(&b.alloc, os_src_dir)) {
		.Ok(mut os_handle) => {
			let mut os_name_buf [512]u8;
			for {
				let mut ent std.io.dir.Entry;
				let code = std.io.dir.next(
					&os_handle,
					(&os_name_buf[0]) cast [*]mut u8,
					512,
					&ent
				);
				if code != .Success || ent.name_length == 0 {
					break;
				}
				let ename = build.fs.path.dupe(&b.alloc, os_name_buf[0..ent.name_length]);
				if !build.fs.path.ends_with(ename, ".sl") {
					continue;
				}
				let target = build.fs.path.join(
					&b.alloc,
					build.fs.path.join(&b.alloc, "../../../../src/os", os),
					ename
				);
				let link_p = build.fs.path.join(&b.alloc, os_inc, ename);
				let _ = build.fs.file.symlink(&b.alloc, target, link_p);
				let iface_src = build.fs.path.join(
					&b.alloc,
					build.fs.path.join(&b.alloc, iface_dir, build.fs.path.join(&b.alloc, "os", os)),
					ename
				);
				let dst_rel = build.fs.path.join(&b.alloc, "share/stella/std/os", ename);
				build.install.file(&b, iface_src, dst_rel);
			}
			let _ = os_handle.close();
		}
		.Err(_) => {
			std.io.eprint!("stellabuild: failed to open {}\n", os_src_dir);
			return 1;
		}
	}
	let os_arch_target = build.fs.path.join(
		&b.alloc,
		build.fs.path.join(&b.alloc, "../../../../src/os", os),
		build.fs.path.join(&b.alloc, "arch", arch)
	);
	let _ = build.fs.file.symlink(
		&b.alloc,
		os_arch_target,
		build.fs.path.join(&b.alloc, os_inc, "sys")
	);

	let rt_target = build.fs.path.join(&b.alloc, "../../../rt", arch);
	let _ = build.fs.file.symlink(&b.alloc, rt_target, build.fs.path.join(&b.alloc, std_inc, "rt"));

	let mut all_sl = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(&b.alloc);
	defer all_sl.deinit();
	let _ = build.fs.dir.glob(&b.alloc, "src", ".sl", &all_sl);

	let mut srcs = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(&b.alloc);
	defer srcs.deinit();
	let arch_prefix = build.fs.path.join(&b.alloc, "src/arch", arch);
	let os_prefix = build.fs.path.join(&b.alloc, "src/os", os);
	let os_arch_base = build.fs.path.join(&b.alloc, os_prefix, "arch/");
	let os_arch_prefix = build.fs.path.join(&b.alloc, os_arch_base, arch);
	let all_slice = all_sl.as_slice();
	for let mut i usize = 0; i < all_slice.len; i += 1 {
		let s = all_slice[i];
		let arch_ok = !has_prefix(s, "src/arch/") || has_prefix(s, arch_prefix);
		let os_ok = !has_prefix(s, "src/os/")
			|| (has_prefix(s, os_prefix)
			&& (!has_prefix(s, os_arch_base) || has_prefix(s, os_arch_prefix)));
		if arch_ok && os_ok {
			let _ = srcs.push(s);
		}
	}

	let src_slice = srcs.as_slice();
	let static_lib = build.add.lib.archive(&b, "stellalib.a");
	configure_std_lib(static_lib, src_slice, inc_dir, triple);
	static_lib.interface_dir = iface_dir;
	static_lib.interface_base = "src";

	let shared_lib = build.add.lib.shared(&b, "stellalib.so.0");
	configure_std_lib(shared_lib, src_slice, inc_dir, triple);
	shared_lib.soname = "stellalib.so.0";

	let test_bin = build.fs.path.join(&b.alloc, b.build_dir, "std_tests");
	let test_compile = build.add.test_command(&b, "compile std_tests");
	test_compile.arg("env");
	test_compile.arg(concat_str(&b.alloc, "STELLA_RUNTIME_PATH=", b.build_dir));
	test_compile.arg(b.stellac);
	test_compile.arg("tests/main.sl");
	test_compile.arg("--src.no-auto-include");
	test_compile.arg(concat_str(&b.alloc, "--src.include=", inc_dir));
	test_compile.arg("--src.include=tests");
	test_compile.arg("--link.mode=static");
	test_compile.arg(concat_str(&b.alloc, "--build.output=", test_bin));

	let test_run = build.add.test_command(&b, "run std_tests");
	test_run.arg(test_bin);

	let iface_arch = build.fs.path.join(
		&b.alloc,
		iface_dir,
		build.fs.path.join(&b.alloc, "arch", arch)
	);
	let iface_os_sys = build.fs.path.join(
		&b.alloc,
		iface_dir,
		build.fs.path.join(
			&b.alloc,
			build.fs.path.join(&b.alloc, "os", os),
			build.fs.path.join(&b.alloc, "arch", arch)
		)
	);
	build.install.dir(&b, iface_arch, "share/stella/std/arch", ".sl");
	build.install.dir(&b, iface_os_sys, "share/stella/std/os/sys", ".sl");
	build.install.dir(&b, build.fs.path.join(&b.alloc, "rt", arch), "share/stella/std/rt", ".sl");
	build.install.artifact(&b, static_lib, "lib/stella");
	build.install.artifact(&b, shared_lib, "lib/stella");
	build.install.symlink(&b, "stellalib.so.0", "lib/stella/stellalib.so");

	build.run(&b)
}
