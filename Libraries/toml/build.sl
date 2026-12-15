import "build/build.sl";

/// Build script entry point for StellaTOML.
pub fn main(argc usize, argv [*][*]u8) u8 {
	let mut b = build.Builder.init(argc, argv);
	defer b.deinit();

	let iface_dir = build.fs.path.join(&b.alloc, b.build_dir, "interface");

	let static_lib = build.add.lib.archive(&b, "libstellatoml.a");
	static_lib.glob("src", ".sl");
	static_lib.include("src");
	static_lib.opt = .PerfHigh;
	static_lib.function_sections = true;
	static_lib.interface_dir = iface_dir;
	static_lib.interface_base = "src";

	let shared_lib = build.add.lib.shared(&b, "libstellatoml.so.0");
	shared_lib.glob("src", ".sl");
	shared_lib.include("src");
	shared_lib.opt = .PerfHigh;
	shared_lib.lto = .Full;
	shared_lib.function_sections = true;
	shared_lib.soname = "libstellatoml.so.0";

	let t = build.add.executable(&b, "toml_test", "tests/toml_test.sl");
	t.include(iface_dir);
	t.include("src");
	t.library_path = b.build_dir;
	t.link("stellatoml");
	build.add.test(&b, t);

	build.install.dir(&b, iface_dir, "share/stella/toml", ".sl");
	build.install.artifact(&b, static_lib, "lib/stella");
	build.install.artifact(&b, shared_lib, "lib/stella");
	build.install.symlink(&b, "libstellatoml.so.0", "lib/stella/libstellatoml.so");

	build.run(&b)
}
