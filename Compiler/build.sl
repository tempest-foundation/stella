import "build/build.sl";
import "std/env.sl";
import "std/mem.sl";

mod find {
	pub mod root {
		pub fn std(alloc *mut std.mem.page.Allocator) []u8 {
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

		pub fn bind(alloc *mut std.mem.page.Allocator) []u8 {
			let candidates = [
				"/usr/local/share/stella/bind",
				"/usr/share/stella/bind"
			];
			for let mut i usize = 0; i < candidates.len; i += 1 {
				let probe = build.fs.path.join(alloc, candidates[i], "llvm/core.sl");
				if build.fs.file.exists(alloc, probe) {
					return candidates[i];
				}
			}
			"/usr/local/share/stella/bind"
		}
	}
}

fn add_sh_test(b *mut build.Builder, name []u8, script []u8) *mut build.CommandStep {
	let t = build.add.test_command(b, name);
	t.arg("sh");
	t.arg(script);
	t
}

/// Build script entry point for the Stella compiler.
pub fn main(argc usize, argv [*][*]u8) u8 {
	let mut b = build.Builder.init(argc, argv);
	defer b.deinit();

	let std_root = find.root.std(&b.alloc);

	let exe = build.add.executable(&b, "stellac", "src/main.sl");
	exe.opt = .PerfHigh;
	exe.lto = .Full;
	exe.function_sections = true;
	exe.icf_all = true;
	exe.no_auto_include = true;
	exe.link("LLVM-23");
	exe.link("stellatoml");
	exe.link_driver = "clang";
	exe.link_program = "lld";
	exe.flag("--link.dynamic-loader=/lib64/ld-linux-x86-64.so.2");
	exe.include("src");
	exe.include(std_root);
	exe.include(find.root.bind(&b.alloc));
	exe.include("/usr/local/share/stella");

	build.install.artifact(&b, exe, "bin");
	build.install.file(&b, "stellac.toml", "share/stella/stellac.toml");

	let out = build.exec.runner.artifact_output(&b, exe);
	let work = build.fs.path.join(&b.alloc, b.build_dir, "test_work");

	let t_lex = add_sh_test(&b, "lexer", "tests/lexer.sh");
	t_lex.arg(out);
	t_lex.arg(build.fs.path.join(&b.alloc, work, "lexer"));

	let t_diag = add_sh_test(&b, "diagnostics", "tests/diagnostics.sh");
	t_diag.arg(out);
	t_diag.arg(build.fs.path.join(&b.alloc, work, "diagnostics"));

	let t_parse = add_sh_test(&b, "parser", "tests/parser.sh");
	t_parse.arg(out);
	t_parse.arg(build.fs.path.join(&b.alloc, work, "parser"));
	t_parse.arg("src");

	let t_sema = add_sh_test(&b, "sema", "tests/sema.sh");
	t_sema.arg(out);
	t_sema.arg(build.fs.path.join(&b.alloc, work, "sema"));

	let t_cg = add_sh_test(&b, "codegen", "tests/codegen.sh");
	t_cg.arg(out);
	t_cg.arg(build.fs.path.join(&b.alloc, work, "codegen"));
	t_cg.arg(std_root);

	let t_par = add_sh_test(&b, "parity", "tests/parity.sh");
	t_par.arg(out);
	t_par.arg(b.stellac);
	t_par.arg(build.fs.path.join(&b.alloc, work, "parity"));
	t_par.arg("src");
	t_par.arg(build.fs.path.join(&b.alloc, std_root, "std"));

	build.run(&b)
}
