import "build/build.sl";
import "std/collections.sl";
import "std/env.sl";
import "std/str.sl";

fn triple_for_arch(arch []u8) []u8 {
	if std.str.eq(arch, "aarch64") {
		return "aarch64-linux-gnu";
	} else if std.str.eq(arch, "riscv64") {
		return "riscv64-linux-gnu";
	}
	"x86_64-linux-gnu"
}

mod find {
	pub mod stdlib {
		pub fn root(alloc *mut std.mem.page.Allocator) []u8 {
			let mut buf [4096]u8;
			match std.env.get("STELLA_STD_DIR", buf[..]) {
				.Some(v) => {
					if v.len > 0 {
						return build.fs.path.dupe(alloc, v);
					}
				}
				.None => {}
			}
			let candidates = [
				"/usr/local/share/stella",
				"/usr/share/stella"
			];
			for let mut i usize = 0; i < candidates.len; i += 1 {
				let probe = build.fs.path.join(alloc, candidates[i], "std/err.sl");
				if build.fs.file.exists(alloc, probe) {
					return candidates[i];
				}
			}
			"/usr/local/share/stella"
		}

		pub fn lib(alloc *mut std.mem.page.Allocator) []u8 {
			let candidates = [
				"/usr/local/lib/stella/stellalib.a",
				"/usr/lib/stella/stellalib.a"
			];
			for let mut i usize = 0; i < candidates.len; i += 1 {
				if build.fs.file.exists(alloc, candidates[i]) {
					return candidates[i];
				}
			}
			"/usr/local/lib/stella/stellalib.a"
		}
	}
}

fn join2(alloc *mut std.mem.page.Allocator, a []u8, c []u8) []u8 {
	let total = a.len + c.len;
	let buf = alloc.alloc(total + 1, 1).unwrap() cast [*]mut u8;
	if a.len > 0 {
		std.mem.copy(buf, a.ptr, a.len);
	}
	if c.len > 0 {
		std.mem.copy(buf + a.len, c.ptr, c.len);
	}
	buf[total] = 0;
	buf[0..total]
}

fn configure_lib(
	art *mut build.Artifact,
	std_root []u8,
	triple []u8
) {
	art.glob("src", ".sl");
	art.opt = .PerfHigh;
	art.lto = .Full;
	art.function_sections = true;
	art.no_auto_include = true;
	art.triple = triple;
	art.interface_base = "src";
	art.include("src");
	art.include(std_root);
}

/// Build script entry point for Standard-Library-C.
pub fn main(argc usize, argv [*][*]u8) u8 {
	let mut b = build.Builder.init(argc, argv);
	defer b.deinit();

	let arch = b.arch;
	let triple = triple_for_arch(arch);
	let std_root = find.stdlib.root(&b.alloc);
	let std_lib = find.stdlib.lib(&b.alloc);

	let static_lib = build.add.lib.archive(&b, "libstellalib_c.a");
	configure_lib(static_lib, std_root, triple);

	let shared_lib = build.add.lib.shared(&b, "libstellalib_c.so.0");
	configure_lib(shared_lib, std_root, triple);
	shared_lib.soname = "libstellalib_c.so.0";

	let start_src = build.fs.path.join(
		&b.alloc,
		build.fs.path.join(&b.alloc, "src/arch", arch),
		"start.s"
	);
	let start_obj = build.fs.path.join(&b.alloc, b.build_dir, "start.o");
	let start_step = build.add.command(&b, "start_o");
	start_step.input_path = start_src;
	start_step.output_path = start_obj;
	start_step.arg("clang");
	start_step.arg("-c");
	start_step.arg(start_src);
	start_step.arg(join2(&b.alloc, "--target=", triple));
	start_step.arg("-o");
	start_step.arg(start_obj);

	let wrapper_out = build.fs.path.join(&b.alloc, b.build_dir, "stellalib-clang");
	let sed_script = join2(
		&b.alloc,
		join2(
			&b.alloc,
			"sed -e 's|@CMAKE_C_COMPILER@|clang|g' -e 's|@STELLALIB_C_ARCH@|",
			arch
		),
		join2(
			&b.alloc,
			"|g' tools/stellalib-clang.in > ",
			join2(&b.alloc, wrapper_out, join2(&b.alloc, " && chmod +x ", wrapper_out))
		)
	);
	let wrap_step = build.add.command(&b, "stellalib-clang");
	wrap_step.input_path = "tools/stellalib-clang.in";
	wrap_step.output_path = wrapper_out;
	wrap_step.arg("sh");
	wrap_step.arg("-c");
	wrap_step.arg(sed_script);

	build.install.dir(&b, "include", "include/stellalib-c", "");
	build.install.artifact(&b, static_lib, "lib/stellalib-c");
	build.install.artifact(&b, shared_lib, "lib/stellalib-c");
	build.install.symlink(&b, "libstellalib_c.so.0", "lib/stellalib-c/libstellalib_c.so");
	build.install.file(&b, start_obj, "lib/stellalib-c/start.o");
	build.install.file(&b, wrapper_out, "bin/stellalib-clang");

	let t_status = build.add.test_command(&b, "status_db_check");
	t_status.arg("python3");
	t_status.arg("status/gen_status.py");
	t_status.arg("--input");
	t_status.arg("status/headers.json");
	t_status.arg("--check");

	let mut c_tests = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(&b.alloc);
	defer c_tests.deinit();
	let _ = build.fs.dir.glob(&b.alloc, "tests", ".c", &c_tests);
	let tslice = c_tests.as_slice();
	let archive_out = build.exec.runner.artifact_output(&b, static_lib);
	let tests_dir = build.fs.path.join(&b.alloc, b.build_dir, "tests");
	let _ = build.fs.dir.ensure(&b.alloc, tests_dir);

	for let mut i usize = 0; i < tslice.len; i += 1 {
		let src = tslice[i];
		let base = build.fs.path.basename(src);
		let tname = base[0..(base.len - 2)];
		let obj = build.fs.path.join(&b.alloc, tests_dir, join2(&b.alloc, tname, ".o"));
		let bin = build.fs.path.join(&b.alloc, tests_dir, tname);
		let extra = if std.str.eq(tname, "test_stdfix") { "-ffixed-point " } else { "" };
		let cflags = join2(
			&b.alloc,
			"clang -std=c23 -ffreestanding -nostdlib -nostdinc ",
			"-fno-builtin -fno-stack-protector -Wall -Wextra -Werror "
		);
		let mut cmd = join2(&b.alloc, cflags, extra);
		cmd = join2(&b.alloc, cmd, "-isystem include --target=");
		cmd = join2(&b.alloc, cmd, triple);
		cmd = join2(&b.alloc, cmd, " -c ");
		cmd = join2(&b.alloc, cmd, src);
		cmd = join2(&b.alloc, cmd, " -o ");
		cmd = join2(&b.alloc, cmd, obj);
		cmd = join2(&b.alloc, cmd, " && ");
		cmd = join2(&b.alloc, cmd, b.lld);
		cmd = join2(&b.alloc, cmd, " -o ");
		cmd = join2(&b.alloc, cmd, bin);
		cmd = join2(&b.alloc, cmd, " ");
		cmd = join2(&b.alloc, cmd, start_obj);
		cmd = join2(&b.alloc, cmd, " ");
		cmd = join2(&b.alloc, cmd, obj);
		cmd = join2(&b.alloc, cmd, " --start-group ");
		cmd = join2(&b.alloc, cmd, archive_out);
		cmd = join2(&b.alloc, cmd, " ");
		cmd = join2(&b.alloc, cmd, std_lib);
		cmd = join2(&b.alloc, cmd, " --end-group && ");
		cmd = join2(&b.alloc, cmd, bin);

		let tc = build.add.test_command(&b, tname);
		tc.arg("sh");
		tc.arg("-c");
		tc.arg(cmd);
	}

	build.run(&b)
}
