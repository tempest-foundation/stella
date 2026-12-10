import "build/build.sl";

/// Build script entry point for Bindings.
pub fn main(argc usize, argv [*][*]u8) u8 {
	let mut b = build.Builder.init(argc, argv);
	defer b.deinit();

	let objs = build.add.objects(&b, "stellabind");
	objs.glob("src/llvm", ".sl");
	objs.include("src");
	objs.interface_base = "src";
	objs.function_sections = true;

	build.install.dir(&b, "src", "share/stella/bind", ".sl");

	build.run(&b)
}
