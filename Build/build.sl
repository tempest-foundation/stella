import "build/build.sl";

/// Build script entry point for StellaBuild.
pub fn main(argc usize, argv [*][*]u8) u8 {
	let mut b = build.Builder.init(argc, argv);
	defer b.deinit();

	let iface_dir = build.fs.path.join(&b.alloc, b.build_dir, "interface");
	let inc_dir = build.fs.path.join(&b.alloc, b.build_dir, "include");
	let _ = build.fs.file.symlink(
		&b.alloc,
		"../interface",
		build.fs.path.join(&b.alloc, inc_dir, "build")
	);

	let static_lib = build.add.lib.archive(&b, "libstellabuild.a");
	static_lib.source("src/fs.sl");
	static_lib.source("src/types.sl");
	static_lib.source("src/exec.sl");
	static_lib.source("src/build.sl");
	static_lib.include("src");
	static_lib.opt = .PerfHigh;
	static_lib.function_sections = true;
	static_lib.interface_dir = iface_dir;
	static_lib.interface_base = "src";

	let shared_lib = build.add.lib.shared(&b, "libstellabuild.so.0");
	shared_lib.source("src/fs.sl");
	shared_lib.source("src/types.sl");
	shared_lib.source("src/exec.sl");
	shared_lib.source("src/build.sl");
	shared_lib.include("src");
	shared_lib.opt = .PerfHigh;
	shared_lib.lto = .Full;
	shared_lib.function_sections = true;
	shared_lib.soname = "libstellabuild.so.0";

	let cli = build.add.executable(&b, "stellabuild", "src/cli.sl");
	cli.include("src");
	cli.opt = .PerfHigh;
	cli.lto = .Full;
	cli.function_sections = true;
	cli.icf_all = true;

	let t = build.add.executable(&b, "build_test", "tests/build_test.sl");
	t.include(inc_dir);
	t.include("src");
	t.library_path = b.build_dir;
	t.link("stellabuild");
	build.add.test(&b, t);

	build.install.artifact(&b, cli, "bin");
	build.install.artifact(&b, static_lib, "lib/stella");
	build.install.artifact(&b, shared_lib, "lib/stella");
	build.install.symlink(&b, "libstellabuild.so.0", "lib/stella/libstellabuild.so");
	build.install.dir(&b, iface_dir, "share/stella/build", ".sl");
	build.run(&b)
}
