mod build;
import "./fs.sl";
import "std/collections.sl";
import "std/mem.sl";
import "std/str.sl";

/// Optimization preset passed to `stellac --opt.base`.
pub enum OptMode u8 {
	None,
	PerfLow,
	PerfMedium,
	PerfHigh,
	SizeCompact,
	SizeMinimal
}

/// Link-time optimization mode passed to `stellac --opt.lto`.
pub enum LtoMode u8 {
	None,
	Thin,
	Full
}

/// Code relocation model passed to `stellac --tar.relocation`.
pub enum RelocMode u8 {
	Static,
	Pic
}

/// Output kind produced by an `Artifact`.
pub enum ArtifactKind u8 {
	Executable,
	StaticLib,
	SharedLib,
	Object
}

/// Kind of installation item registered on a `Builder`.
pub enum InstallKind u8 {
	Artifact,
	Directory,
	File,
	Symlink
}

/// A compiled Stella target (executable, static library, shared library, or object).
pub struct Artifact {
	/// Target name (also used for default output filename).
	pub name []u8,
	/// Output artifact kind.
	pub kind ArtifactKind,
	/// Root source file (for `Executable` or `Object`) or primary entry.
	pub root_source []u8,
	/// Source files (for `StaticLib` or `SharedLib` multi-file builds).
	pub sources std.collections.Vector<[]u8, std.mem.page.Allocator>,
	/// Include search directories (`--src.include=...`).
	pub includes std.collections.Vector<[]u8, std.mem.page.Allocator>,
	/// Linked library names (`--link.lib=...`).
	pub link_libs std.collections.Vector<[]u8, std.mem.page.Allocator>,
	/// Linked object/archive file paths.
	pub link_files std.collections.Vector<[]u8, std.mem.page.Allocator>,
	/// Extra raw flags passed to `stellac`.
	pub extra_flags std.collections.Vector<[]u8, std.mem.page.Allocator>,
	/// Explicit output path (defaults to `<build_dir>/<name>`).
	pub output_path []u8,
	/// Optional directory where `--emit.interface` `.sl` files are written.
	pub interface_dir []u8,
	/// Source root used to compute relative interface paths when `interface_dir` is set.
	pub interface_base []u8,
	/// Optional `stellac.toml` path passed via `--rt.config=...`.
	pub rt_config []u8,
	/// Optimization preset.
	pub opt OptMode,
	/// LTO mode.
	pub lto LtoMode,
	/// Relocation model.
	pub reloc RelocMode,
	/// Enable `--opt.function-sections`.
	pub function_sections bool,
	/// Enable `--link.icf=all`.
	pub icf_all bool,
	/// Disable auto-include (`--src.no-auto-include`).
	pub no_auto_include bool,
	/// Optional target triple (`--tar.triple=...`).
	pub triple []u8,
	/// Optional target CPU (`--tar.cpu=...`).
	pub cpu []u8,
	/// Optional target tune CPU (`--tar.tune=...`).
	pub tune []u8,
	/// Optional ELF SONAME for `SharedLib` (e.g. `libstellatoml.so.0`).
	pub soname []u8,
	/// Optional linker driver (`--link.driver=...`).
	pub link_driver []u8,
	/// Optional linker program (`--link.program=...`).
	pub link_program []u8,
	/// Optional extra `LIBRARY_PATH` directory when linking.
	pub library_path []u8
}

/// An external command step or test binary to execute.
pub struct CommandStep {
	/// Step label for logging.
	pub name []u8,
	/// Command argv (program + arguments).
	pub argv std.collections.Vector<[]u8, std.mem.page.Allocator>,
	/// Optional artifact index to build before running.
	pub artifact_idx isize,
	/// Optional input path for incremental rebuild checks.
	pub input_path []u8,
	/// Optional output path for incremental rebuild checks.
	pub output_path []u8
}

/// An installation item copied into `<prefix>/<dest>`.
pub struct InstallItem {
	/// Whether this installs an artifact, directory, or single file.
	pub kind InstallKind,
	/// Index into `Builder.artifacts` when `kind == .Artifact`.
	pub artifact_idx usize,
	/// Source path for `.Directory` or `.File`.
	pub src_path []u8,
	/// Destination path relative to `Builder.prefix`.
	pub dest_rel []u8,
	/// Optional filename suffix filter for `.Directory` (e.g. `".sl"`).
	pub suffix []u8
}

/// Top-level build context passed to `build(b *mut Builder)`.
pub struct Builder {
	/// Allocator backing all build metadata.
	pub alloc std.mem.page.Allocator,
	/// Build output/cache directory (defaults to `build`).
	pub build_dir []u8,
	/// Installation prefix (empty unless set in `build.sl` or via `--install.prefix=`).
	pub prefix []u8,
	/// Compiler executable (defaults to `stellac`).
	pub stellac []u8,
	/// Archiver executable (defaults to `llvm-ar`).
	pub ar []u8,
	/// Shared-library linker executable (defaults to `ld.lld`).
	pub lld []u8,
	/// Requested subcommand/step (`build`, `test`, `install`, `clean`, `run`).
	pub command []u8,
	/// Optional executable target name for `stellabuild run`.
	pub run_target []u8,
	/// Target architecture (`x86_64`, `aarch64`, `riscv64`).
	pub arch []u8,
	/// Maximum parallel compile jobs (defaults to host CPU count).
	pub jobs usize,
	/// Print executed commands.
	pub verbose bool,
	/// Print commands without executing them.
	pub dry_run bool,
	/// Registered artifacts.
	pub artifacts std.collections.Vector<*mut Artifact, std.mem.page.Allocator>,
	/// Registered post-artifact command steps.
	pub steps std.collections.Vector<*mut CommandStep, std.mem.page.Allocator>,
	/// Registered test commands.
	pub tests std.collections.Vector<*mut CommandStep, std.mem.page.Allocator>,
	/// Registered install items.
	pub installs std.collections.Vector<InstallItem, std.mem.page.Allocator>,
	/// Extra raw arguments passed to `stellac` after `--`.
	pub compiler_args std.collections.Vector<[]u8, std.mem.page.Allocator>,
	/// Arguments passed to the executed binary after `--` on `stellabuild run`.
	pub run_args std.collections.Vector<[]u8, std.mem.page.Allocator>,
	/// Completed build steps for progress reporting.
	pub step_done usize,
	/// Total build steps for progress reporting.
	pub step_total usize
}

impl Builder {
	/// Initializes a `Builder` from process `(argc, argv)`.
	pub fn init(argc usize, argv [*][*]u8) Builder {
		let mut alloc = std.mem.page.Allocator.init();
		let mut b Builder = .{
			alloc = alloc,
			build_dir = "build",
			prefix = "",
			stellac = "stellac",
			ar = "llvm-ar",
			lld = "ld.lld",
			command = "build",
			run_target = "",
			arch = build.fs.host_arch(),
			jobs = build.fs.cpu_count(),
			verbose = false,
			dry_run = false,
			artifacts = std.collections.Vector<*mut Artifact, std.mem.page.Allocator>.init(&alloc),
			steps = std.collections.Vector<*mut CommandStep, std.mem.page.Allocator>.init(&alloc),
			tests = std.collections.Vector<*mut CommandStep, std.mem.page.Allocator>.init(&alloc),
			installs = std.collections.Vector<InstallItem, std.mem.page.Allocator>.init(&alloc),
			compiler_args = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(&alloc),
			run_args = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(&alloc),
			step_done = 0,
			step_total = 0
		};
		let mut passthrough = false;
		let mut have_command = false;
		for let mut i usize = 1; i < argc; i += 1 {
			let arg = std.str.c.from(argv[i]);
			if passthrough {
				if std.str.eq(b.command, "run") {
					let _ = b.run_args.push(arg);
				} else {
					let _ = b.compiler_args.push(arg);
				}
				continue;
			}
			if std.str.eq(arg, "--") {
				passthrough = true;
			} else if std.str.eq(arg, "--log.verbose") {
				b.verbose = true;
			} else if std.str.eq(arg, "--log.dry-run") {
				b.dry_run = true;
			} else if has_prefix(arg, "--install.prefix=") {
				b.prefix = arg[17..arg.len];
			} else if has_prefix(arg, "--build.compiler=") {
				b.stellac = arg[17..arg.len];
			} else if has_prefix(arg, "--build.dir=") {
				b.build_dir = arg[12..arg.len];
			} else if has_prefix(arg, "--tar.arch=") {
				b.arch = arg[11..arg.len];
			} else if has_prefix(arg, "--build.jobs=") {
				let parsed = parse_usize(arg[13..arg.len]);
				b.jobs = if parsed > 0 { parsed } else { 1 };
			} else if has_prefix(arg, "--run.target=") {
				b.run_target = arg[13..arg.len];
			} else if !has_prefix(arg, "-") {
				if !have_command {
					b.command = arg;
					have_command = true;
				} else if std.str.eq(b.command, "run") && b.run_target.len == 0 {
					b.run_target = arg;
				} else {
					b.command = arg;
				}
			}
		}
		b
	}

	/// Releases memory owned by `self`.
	pub fn deinit(self *mut Self) {
		let arts = self.artifacts.as_slice();
		for let mut i usize = 0; i < arts.len; i += 1 {
			let a = arts[i];
			a.sources.deinit();
			a.includes.deinit();
			a.link_libs.deinit();
			a.link_files.deinit();
			a.extra_flags.deinit();
			self.alloc.free(a cast *u8, @of.size(Artifact), @of.align(Artifact));
		}
		self.artifacts.deinit();
		let sslice = self.steps.as_slice();
		for let mut i usize = 0; i < sslice.len; i += 1 {
			let s = sslice[i];
			s.argv.deinit();
			self.alloc.free(s cast *u8, @of.size(CommandStep), @of.align(CommandStep));
		}
		self.steps.deinit();
		let tslice = self.tests.as_slice();
		for let mut i usize = 0; i < tslice.len; i += 1 {
			let t = tslice[i];
			t.argv.deinit();
			self.alloc.free(t cast *u8, @of.size(CommandStep), @of.align(CommandStep));
		}
		self.tests.deinit();
		self.installs.deinit();
		self.compiler_args.deinit();
		self.run_args.deinit();
	}

	/// Sets the default installation prefix if `--install.prefix=` was not passed.
	pub fn set_prefix(self *mut Self, prefix []u8) {
		if self.prefix.len == 0 {
			self.prefix = prefix;
		}
	}

	/// Registers a new executable artifact.
	fn alloc_artifact(
		self *mut Self,
		name []u8,
		kind ArtifactKind,
		root_source []u8
	) *mut Artifact {
		let a = self.alloc.alloc(@of.size(Artifact), @of.align(Artifact)).unwrap()
			cast *mut Artifact;
		*a = .{
			name = name,
			kind = kind,
			root_source = root_source,
			sources = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(&self.alloc),
			includes = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(&self.alloc),
			link_libs = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(&self.alloc),
			link_files = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(&self.alloc),
			extra_flags = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(&self.alloc),
			output_path = "",
			interface_dir = "",
			interface_base = "",
			rt_config = "",
			opt = .None,
			lto = .None,
			reloc = .Static,
			function_sections = false,
			icf_all = false,
			no_auto_include = false,
			triple = "",
			cpu = "",
			tune = "",
			soname = "",
			link_driver = "",
			link_program = "",
			library_path = ""
		};
		let _ = self.artifacts.push(a);
		a
	}

	fn alloc_command(self *mut Self, name []u8, artifact_idx isize) *mut CommandStep {
		let s = self.alloc.alloc(@of.size(CommandStep), @of.align(CommandStep)).unwrap()
			cast *mut CommandStep;
		*s = .{
			name = name,
			argv = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(&self.alloc),
			artifact_idx = artifact_idx,
			input_path = "",
			output_path = ""
		};
		s
	}
}

/// Target and step registration helpers for `Builder`.
pub mod add {
	/// Registers a new executable artifact.
	pub fn executable(b *mut Builder, name []u8, root_source []u8) *mut Artifact {
		b.alloc_artifact(name, .Executable, root_source)
	}

	/// Library artifact registration helpers.
	pub mod lib {
		/// Registers a new static library artifact.
		pub fn archive(b *mut Builder, name []u8) *mut Artifact {
			b.alloc_artifact(name, .StaticLib, "")
		}

		/// Registers a new shared library artifact.
		pub fn shared(b *mut Builder, name []u8) *mut Artifact {
			let a = b.alloc_artifact(name, .SharedLib, "");
			a.reloc = .Pic;
			a
		}
	}

	/// Registers a multi-file object compilation target (compile-only).
	pub fn objects(b *mut Builder, name []u8) *mut Artifact {
		b.alloc_artifact(name, .Object, "")
	}

	/// Registers a custom command step to execute during `build`.
	pub fn command(b *mut Builder, name []u8) *mut CommandStep {
		let s = b.alloc_command(name, -1);
		let _ = b.steps.push(s);
		s
	}

	/// Registers a custom command step to execute during `stellabuild test`.
	pub fn test_command(b *mut Builder, name []u8) *mut CommandStep {
		let s = b.alloc_command(name, -1);
		let _ = b.tests.push(s);
		s
	}

	/// Registers `art` (an executable) as a test to execute on `stellabuild test`.
	pub fn test(b *mut Builder, art *Artifact) {
		let mut idx isize = -1;
		let arts = b.artifacts.as_slice();
		for let mut i usize = 0; i < arts.len; i += 1 {
			if arts[i] == (art mutcast) {
				idx = i cast isize;
				break;
			}
		}
		let s = b.alloc_command(art.name, idx);
		let out_p = if art.output_path.len > 0 {
			art.output_path
		} else {
			build.fs.path.join(&b.alloc, b.build_dir, art.name)
		};
		let _ = s.argv.push(out_p);
		let _ = b.tests.push(s);
	}
}

/// Installation registration helpers for `Builder`.
pub mod install {
	/// Registers `art` to be installed under `<prefix>/<dest_rel>`.
	pub fn artifact(b *mut Builder, art *Artifact, dest_rel []u8) {
		let arts = b.artifacts.as_slice();
		for let mut i usize = 0; i < arts.len; i += 1 {
			if arts[i] == (art mutcast) {
				let _ = b.installs.push(.{
					kind = .Artifact,
					artifact_idx = i,
					src_path = "",
					dest_rel = dest_rel,
					suffix = ""
				});
				return;
			}
		}
	}

	/// Registers directory `src_dir` (filtered by `suffix`) to be installed under
	/// `<prefix>/<dest_rel>`.
	pub fn dir(
		b *mut Builder,
		src_dir []u8,
		dest_rel []u8,
		suffix []u8
	) {
		let _ = b.installs.push(.{
			kind = .Directory,
			artifact_idx = 0,
			src_path = src_dir,
			dest_rel = dest_rel,
			suffix = suffix
		});
	}

	/// Registers single file `src_path` to be installed at `<prefix>/<dest_rel>`.
	pub fn file(b *mut Builder, src_path []u8, dest_rel []u8) {
		let _ = b.installs.push(.{
			kind = .File,
			artifact_idx = 0,
			src_path = src_path,
			dest_rel = dest_rel,
			suffix = ""
		});
	}

	/// Registers symlink `<prefix>/<dest_rel> -> target`.
	pub fn symlink(b *mut Builder, target []u8, dest_rel []u8) {
		let _ = b.installs.push(.{
			kind = .Symlink,
			artifact_idx = 0,
			src_path = target,
			dest_rel = dest_rel,
			suffix = ""
		});
	}
}

impl CommandStep {
	/// Appends an argument to this command step.
	pub fn arg(self *mut Self, a []u8) {
		let _ = self.argv.push(a);
	}
}

impl Artifact {
	/// Adds a source file to this artifact.
	pub fn source(self *mut Self, path []u8) {
		let _ = self.sources.push(path);
	}

	/// Recursively adds all files in `dir` ending with `suffix` (e.g. `".sl"`).
	pub fn glob(self *mut Self, dir []u8, suffix []u8) {
		let mut alloc = std.mem.page.Allocator.init();
		let _ = build.fs.dir.glob(&alloc, dir, suffix, &self.sources);
	}

	/// Adds an include search directory (`--src.include`).
	pub fn include(self *mut Self, dir []u8) {
		let _ = self.includes.push(dir);
	}

	/// Links a library by name (`--link.lib`).
	pub fn link(self *mut Self, name []u8) {
		let _ = self.link_libs.push(name);
	}

	/// Adds an arbitrary raw flag passed to `stellac`.
	pub fn flag(self *mut Self, raw []u8) {
		let _ = self.extra_flags.push(raw);
	}
}

fn has_prefix(s []u8, prefix []u8) bool {
	s.len >= prefix.len && std.str.eq(s[0..prefix.len], prefix)
}

fn parse_usize(s []u8) usize {
	let mut val usize = 0;
	let zero = '0' cast u8;
	let nine = '9' cast u8;
	for let mut i usize = 0; i < s.len; i += 1 {
		let c = s[i];
		if c < zero || c > nine {
			return 0;
		}
		val = val * 10 + ((c - zero) cast usize);
	}
	val
}
