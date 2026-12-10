import "build/build.sl";
import "std/collections.sl";
import "std/io.sl";
import "std/mem.sl";
import "std/str.sl";

fn has_prefix(s []u8, prefix []u8) bool {
	s.len >= prefix.len && std.str.eq(s[0..prefix.len], prefix)
}

mod for_arch {
	pub fn triple(arch []u8) []u8 {
		if std.str.eq(arch, "aarch64") {
			return "aarch64-linux-gnu";
		} else if std.str.eq(arch, "riscv64") {
			return "riscv64-linux-gnu";
		}
		"x86_64-linux-gnu"
	}

	pub fn loader_name(b *mut build.Builder) []u8 {
		if std.str.eq(b.arch, "aarch64") {
			return "ld-stella-aarch64.so";
		} else if std.str.eq(b.arch, "riscv64") {
			return "ld-stella-riscv64.so";
		}
		"ld-stella-x86_64.so"
	}
}

fn basename_obj(b *mut build.Builder, obj_dir []u8, src []u8) []u8 {
	let base = build.fs.path.basename(src);
	let stem = if build.fs.path.ends_with(base, ".sl") {
		base[0..(base.len - 3)]
	} else {
		base
	};
	let with_ext = match b.alloc.alloc(stem.len + 2, 1) {
		.Ok(raw) => {
			let dst = raw cast [*]mut u8;
			std.mem.copy(dst, stem.ptr, stem.len);
			dst[stem.len] = '.' cast u8;
			dst[stem.len + 1] = 'o' cast u8;
			dst[0..(stem.len + 2)]
		}
		.Err(_) => return ""
	};
	build.fs.path.join(&b.alloc, obj_dir, with_ext)
}

fn configure_objs(art *mut build.Artifact, inc_dir []u8, triple []u8) {
	art.opt = .PerfHigh;
	art.lto = .Full;
	art.reloc = .Pic;
	art.function_sections = true;
	art.no_auto_include = true;
	art.triple = triple;
	art.include(inc_dir);
}

/// Builds `ld-stella` and runs the loader test suite via StellaBuild.
pub fn main(argc usize, argv [*][*]u8) u8 {
	let mut b = build.Builder.init(argc, argv);
	defer b.deinit();

	let arch = b.arch;
	let triple = for_arch.triple(arch);
	let inc_dir = build.fs.path.join(&b.alloc, b.build_dir, "include");
	let loader_inc = build.fs.path.join(&b.alloc, inc_dir, "loader");
	let _ = build.fs.dir.ensure(&b.alloc, loader_inc);

	let arch_target = build.fs.path.join(&b.alloc, "../../../src/arch", arch);
	let _ = build.fs.file.symlink(
		&b.alloc,
		arch_target,
		build.fs.path.join(&b.alloc, loader_inc, "arch")
	);

	let mut all_sl = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(&b.alloc);
	defer all_sl.deinit();
	let _ = build.fs.dir.glob(&b.alloc, "src", ".sl", &all_sl);

	let mut core_srcs = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(&b.alloc);
	defer core_srcs.deinit();
	let mut arch_srcs = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(&b.alloc);
	defer arch_srcs.deinit();

	let arch_prefix = build.fs.path.join(&b.alloc, "src/arch", arch);
	let all_slice = all_sl.as_slice();
	for let mut i usize = 0; i < all_slice.len; i += 1 {
		let s = all_slice[i];
		if !has_prefix(s, "src/arch/") {
			let _ = core_srcs.push(s);
		} else if has_prefix(s, arch_prefix) {
			let _ = arch_srcs.push(s);
		}
	}

	let core_objs = build.add.objects(&b, "ld-stella-core");
	let core_slice = core_srcs.as_slice();
	for let mut i usize = 0; i < core_slice.len; i += 1 {
		core_objs.source(core_slice[i]);
	}
	configure_objs(core_objs, inc_dir, triple);

	let arch_objs = build.add.objects(&b, "ld-stella-arch");
	let arch_slice = arch_srcs.as_slice();
	for let mut i usize = 0; i < arch_slice.len; i += 1 {
		arch_objs.source(arch_slice[i]);
	}
	configure_objs(arch_objs, inc_dir, triple);

	let loader_name = for_arch.loader_name(&b);
	let loader_out = build.fs.path.join(&b.alloc, b.build_dir, loader_name);
	let obj_root = build.fs.path.join(&b.alloc, b.build_dir, "obj");
	let core_obj_dir = build.fs.path.join(&b.alloc, obj_root, "ld-stella-core");
	let arch_obj_dir = build.fs.path.join(&b.alloc, obj_root, "ld-stella-arch");

	let link = build.add.command(&b, "link ld-stella");
	link.arg(b.lld);
	link.arg("-pie");
	link.arg("--no-dynamic-linker");
	link.arg("-Bsymbolic");
	link.arg("-z");
	link.arg("now");
	link.arg("-e");
	link.arg("_start");
	link.arg("--gc-sections");
	link.arg("-o");
	link.arg(loader_out);
	for let mut i usize = 0; i < core_slice.len; i += 1 {
		let op = basename_obj(&b, core_obj_dir, core_slice[i]);
		if op.len > 0 {
			link.arg(op);
		}
	}
	for let mut i usize = 0; i < arch_slice.len; i += 1 {
		let op = basename_obj(&b, arch_obj_dir, arch_slice[i]);
		if op.len > 0 {
			link.arg(op);
		}
	}

	let test_bin = build.fs.path.join(&b.alloc, b.build_dir, "hello_dyn");
	let dl_flag = match b.alloc.alloc(22 + loader_out.len, 1) {
		.Ok(raw) => {
			let dst = raw cast [*]mut u8;
			let prefix = "--link.dynamic-loader=";
			std.mem.copy(dst, prefix.ptr, prefix.len);
			std.mem.copy(dst + prefix.len, loader_out.ptr, loader_out.len);
			dst[0..(prefix.len + loader_out.len)]
		}
		.Err(_) => ""
	};
	let out_flag = match b.alloc.alloc(15 + test_bin.len, 1) {
		.Ok(raw) => {
			let dst = raw cast [*]mut u8;
			let prefix = "--build.output=";
			std.mem.copy(dst, prefix.ptr, prefix.len);
			std.mem.copy(dst + prefix.len, test_bin.ptr, test_bin.len);
			dst[0..(prefix.len + test_bin.len)]
		}
		.Err(_) => ""
	};

	let test_compile = build.add.test_command(&b, "compile hello_dyn");
	test_compile.arg(b.stellac);
	test_compile.arg("tests/hello_dyn.sl");
	test_compile.arg("--link.mode=dynamic");
	test_compile.arg(dl_flag);
	test_compile.arg(out_flag);

	let test_run = build.add.test_command(&b, "run hello_dyn");
	test_run.arg(test_bin);

	let install_dst = build.fs.path.join(&b.alloc, "lib/stella", loader_name);
	build.install.file(&b, loader_out, install_dst);
	build.run(&b)
}
