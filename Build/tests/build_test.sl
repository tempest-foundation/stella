import "build/build.sl";
import "std/io.sl";
import "std/str.sl";

fn assert_true(cond bool, msg []u8) bool {
	if !cond {
		std.io.eprint!("FAIL: {}\n", msg);
		return false;
	}
	true
}

/// Test suite entry point for StellaBuild.
pub fn main() u8 {
	let mut arg0 = c"stellabuild";
	let mut arg1 = c"--install.prefix=/opt/stella";
	let mut arg2 = c"--log.verbose";
	let mut arg3 = c"install";
	let mut argv = [arg0, arg1, arg2, arg3];
	let mut b = build.Builder.init(4, argv[..].ptr);
	defer b.deinit();

	let exe = build.add.executable(&b, "demo", "src/main.sl");
	exe.include("src");
	exe.link("stellatoml");
	exe.opt = .PerfHigh;
	exe.lto = .Full;

	let lib = build.add.lib.shared(&b, "libdemo.so.0");
	lib.source("src/a.sl");
	lib.soname = "libdemo.so.0";

	build.install.artifact(&b, exe, "bin");
	build.install.dir(&b, "interface", "share/stella/demo", ".sl");
	build.add.test(&b, exe);

	b.set_prefix("/opt/default");
	if !assert_true(std.str.eq(b.prefix, "/opt/stella"), "prefix")
		|| !assert_true(b.verbose, "verbose")
		|| !assert_true(std.str.eq(b.command, "install"), "command")
		|| !assert_true(b.artifacts.len() == 2, "artifacts.len")
		|| !assert_true(b.installs.len() == 2, "installs.len")
		|| !assert_true(b.tests.len() == 1, "tests.len")
		|| !assert_true(lib.reloc == .Pic, "shared lib pic") {
		return 1;
	}

	let mut b2 = build.Builder.init(1, argv[..].ptr);
	defer b2.deinit();
	if !assert_true(b2.prefix.len == 0, "default prefix empty") {
		return 1;
	}
	b2.set_prefix("/opt/default");
	if !assert_true(std.str.eq(b2.prefix, "/opt/default"), "set_prefix") {
		return 1;
	}
	std.io.print!("all StellaBuild tests passed\n");
	0
}
