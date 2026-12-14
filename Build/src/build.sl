mod build;
import "./exec.sl";
import "./fs.sl";
import "std/io.sl";
import "std/proc.sl";
import "std/str.sl";
pub import "./types.sl";

/// Executes the requested build command (`build`, `run`, `test`, `install`, or `clean`) on `b`.
pub fn run(b *mut Builder) u8 {
	if std.str.eq(b.command, "clean") {
		if b.build_dir.len == 0 || std.str.eq(b.build_dir, "/")
			|| std.str.eq(b.build_dir, ".") {
			std.io.eprint!("stellabuild: refusing to clean `{}`\n", b.build_dir);
			return 1;
		}
		if b.verbose || b.dry_run {
			std.io.print!("rm -rf {}\n", b.build_dir);
		}
		if b.dry_run {
			return 0;
		}
		let mut argv [4]?[*]u8;
		argv[0] = c"rm";
		argv[1] = c"-rf";
		argv[2] = build.fs.path.cstr(&b.alloc, b.build_dir);
		argv[3] = null;
		let st = std.proc.in_path.exec("rm", argv[..].ptr);
		return if st == 0 { 0 } else { 1 };
	}
	let _ = build.fs.dir.ensure(&b.alloc, b.build_dir);
	let arts = b.artifacts.as_slice();
	b.step_done = 0;
	b.step_total = b.steps.len();
	for let mut i usize = 0; i < arts.len; i += 1 {
		let a = arts[i];
		if a.kind == .Executable || (a.kind == .Object && a.root_source.len > 0) {
			b.step_total += 1;
		} else {
			if a.sources.len() > 0 {
				b.step_total += 1;
			}
			if a.kind == .StaticLib || a.kind == .SharedLib {
				b.step_total += 1;
			}
		}
	}
	if !build.exec.runner.compile.all(b) {
		return 1;
	}
	if !build.exec.runner.run.steps(b) {
		return 1;
	}
	if std.str.eq(b.command, "run") {
		return build.exec.runner.run.target(b);
	} else if std.str.eq(b.command, "test") {
		if !build.exec.runner.run.tests(b) {
			return 1;
		}
	} else if std.str.eq(b.command, "install") {
		if !build.exec.runner.run.install(b) {
			return 1;
		}
	} else if !std.str.eq(b.command, "build") {
		std.io.eprint!("Unknown build command: {}\n", b.command);
		return 1;
	}
	0
}
