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

	let mut pt0 = c"stellabuild";
	let mut pt1 = c"build";
	let mut pt2 = c"--";
	let mut pt3 = c"--opt.base=perf.high";
	let mut pt4 = c"extra";
	let mut pt_argv = [pt0, pt1, pt2, pt3, pt4];
	let mut b3 = build.Builder.init(5, pt_argv[..].ptr);
	defer b3.deinit();
	let cargs = b3.compiler_args.as_slice();
	if !assert_true(std.str.eq(b3.command, "build"), "passthrough preserves command")
		|| !assert_true(cargs.len == 2, "compiler_args.len")
		|| !assert_true(std.str.eq(cargs[0], "--opt.base=perf.high"), "compiler_args[0]")
		|| !assert_true(std.str.eq(cargs[1], "extra"), "compiler_args[1]") {
		return 1;
	}

	let mut r0 = c"stellabuild";
	let mut r1 = c"run";
	let mut r2 = c"demo";
	let mut r3 = c"--";
	let mut r4 = c"--flag";
	let mut r5 = c"val";
	let mut r_argv = [r0, r1, r2, r3, r4, r5];
	let mut b4 = build.Builder.init(6, r_argv[..].ptr);
	defer b4.deinit();
	let rargs = b4.run_args.as_slice();
	if !assert_true(std.str.eq(b4.command, "run"), "run command")
		|| !assert_true(std.str.eq(b4.run_target, "demo"), "run positional target")
		|| !assert_true(b4.compiler_args.len() == 0, "run does not populate compiler_args")
		|| !assert_true(rargs.len == 2, "run_args.len")
		|| !assert_true(std.str.eq(rargs[0], "--flag"), "run_args[0]")
		|| !assert_true(std.str.eq(rargs[1], "val"), "run_args[1]") {
		return 1;
	}

	let mut rt0 = c"stellabuild";
	let mut rt1 = c"run";
	let mut rt2 = c"--run.target=app";
	let mut rt3 = c"--";
	let mut rt4 = c"hello";
	let mut rt_argv = [rt0, rt1, rt2, rt3, rt4];
	let mut b5 = build.Builder.init(5, rt_argv[..].ptr);
	defer b5.deinit();
	let rt_args = b5.run_args.as_slice();
	if !assert_true(std.str.eq(b5.command, "run"), "run flag command")
		|| !assert_true(std.str.eq(b5.run_target, "app"), "run explicit target")
		|| !assert_true(rt_args.len == 1, "run explicit args len")
		|| !assert_true(std.str.eq(rt_args[0], "hello"), "run explicit args[0]") {
		return 1;
	}
	std.io.print!("all StellaBuild tests passed\n");
	0
}
