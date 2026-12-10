mod driver.cli;
import "front/log.sl";
import "std/collections.sl";
import "std/io.sl";
import "std/mem.sl";
import "std/str.sl";

/// Enumerates `OptBase` variants.
pub enum OptBase u8 {
	None,
	PerfLow,
	PerfMedium,
	PerfHigh,
	SizeCompact,
	SizeMinimal
}

/// Enumerates `LtoMode` variants.
pub enum LtoMode u8 {
	None,
	Full,
	Thin
}

/// Enumerates `RelocModel` variants.
pub enum RelocModel u8 {
	Static,
	Pic
}

/// Enumerates `CodeModel` variants.
pub enum CodeModel u8 {
	Tiny,
	Small,
	Kernel,
	Medium,
	Large
}

/// Enumerates `RelroMode` variants.
pub enum RelroMode u8 {
	None,
	Partial,
	Full
}

/// Enumerates `IcfMode` variants.
pub enum IcfMode u8 {
	None,
	Safe,
	All
}

let mut g_page_allocator std.mem.page.Allocator;

/// Returns the shared `PageAllocator` instance used by compiler vectors.
pub fn page_allocator() *mut std.mem.page.Allocator {
	&g_page_allocator
}

/// Appends `s` to `list` if it is not already present.
pub fn push_unique_str(
	list *mut std.collections.Vector<[]u8, std.mem.page.Allocator>,
	s []u8
) bool {
	let items [][]u8 = list.as_slice();
	for let mut i usize = 0; i < items.len; i += 1 {
		if std.str.eq(items[i], s) {
			return true;
		}
	}
	std.err.code.is_ok(list.push(s))
}

/// Represents the `CliOptions` data structure.
pub struct CliOptions {
	/// Stores the `argv0` field (executable invocation path).
	pub argv0 []u8,
	/// Stores the `show_help` field (show help).
	pub show_help bool,
	/// Diagnostic code requested for standalone explanation.
	pub explain_code []u8,
	/// Stores the `input` field (input).
	pub input []u8,
	/// Stores the `output` field (output).
	pub output []u8,
	/// Stores the `compile_only` field (compile only).
	pub compile_only bool,
	/// Optional batch manifest file (`<input>\t<output>[\t<interface>]` per line).
	pub batch_path []u8,
	/// Parallel worker count for batch mode (`0` = auto-detect CPU count).
	pub jobs i32,
	/// Stores the `emit_ir` field (emit ir).
	pub emit_ir bool,
	/// Stores the `emit_tokens` field (emit tokens).
	pub emit_tokens bool,
	/// Stores the `emit_aosoa` field (emit aosoa).
	pub emit_aosoa bool,
	/// Stores the `emit_depfile` field (emit depfile).
	pub emit_depfile bool,
	/// Stores the `depfile_path` field (depfile path).
	pub depfile_path []u8,
	/// Stores the `emit_interface` field (emit interface).
	pub emit_interface bool,
	/// Stores the `interface_path` field (interface path).
	pub interface_path []u8,
	/// Stores the `opt_base` field (opt base).
	pub opt_base OptBase,
	/// Stores the `lto` field (lto).
	pub lto LtoMode,
	/// Stores the `function_sections` field (function sections).
	pub function_sections bool,
	/// Stores the `target_triple` field (target triple).
	pub target_triple []u8,
	/// Stores the `cpu_specific` field (cpu specific).
	pub cpu_specific []u8,
	/// Stores the `cpu_tune` field (cpu tune).
	pub cpu_tune []u8,
	/// Stores the `relocation` field (relocation).
	pub relocation RelocModel,
	/// Stores the `code_model` field (code model).
	pub code_model CodeModel,
	/// Stores the `target_sysroot` field (target sysroot).
	pub target_sysroot []u8,
	/// Stores the `libraries` field (libraries).
	pub libraries std.collections.Vector<[]u8, std.mem.page.Allocator>,
	/// Stores the `link_mode` field (link mode).
	pub link_mode []u8,
	/// Stores the `relro_mode` field (relro mode).
	pub relro_mode RelroMode,
	/// Stores the `icf_mode` field (icf mode).
	pub icf_mode IcfMode,
	/// Enables linker garbage collection of unused sections.
	pub gc_sections bool,
	/// Stores the `linker` field (linker).
	pub linker []u8,
	/// Stores the `raw_linker` field (raw linker).
	pub raw_linker []u8,
	/// Stores the `dynamic_linker` field (dynamic linker).
	pub dynamic_linker []u8,
	/// Stores the `startup` field (startup).
	pub startup []u8,
	/// Optional path to `stellac.toml` configuration file.
	pub config_path []u8,
	/// Stores the `user_flags` field (user flags).
	pub user_flags std.collections.Vector<[]u8, std.mem.page.Allocator>,
	/// Stores the `import_roots` field (import roots).
	pub import_roots std.collections.Vector<[]u8, std.mem.page.Allocator>,
	/// Stores the `auto_include_packages` field (auto include packages).
	pub auto_include_packages bool,
	/// Stores the `warn_error` field (warn error).
	pub warn_error bool,
	/// Stores the `diag_format` field (diag format).
	pub diag_format front.log.Format,
	/// Stores the `diag_color` field (diag color).
	pub diag_color front.log.Color,
	/// Stores the `error_limit` field (error limit).
	pub error_limit i32,
	/// Stores whether optional runtime bounds-checking is enabled.
	pub rt_bounds_check bool
}

impl CliOptions {
	/// Returns default compiler CLI options.
	pub fn default() CliOptions {
		.{
			argv0 = "",
			show_help = false,
			explain_code = "",
			input = "",
			output = "",
			compile_only = false,
			batch_path = "",
			jobs = 0,
			emit_ir = false,
			emit_tokens = false,
			emit_aosoa = false,
			emit_depfile = false,
			depfile_path = "",
			emit_interface = false,
			interface_path = "",
			opt_base = .None,
			lto = .None,
			function_sections = false,
			target_triple = "",
			cpu_specific = "generic",
			cpu_tune = "generic",
			relocation = .Static,
			code_model = .Small,
			target_sysroot = "",
			libraries = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(page_allocator()),
			link_mode = "dynamic",
			relro_mode = .None,
			icf_mode = .None,
			gc_sections = false,
			linker = "cc",
			raw_linker = "ld.lld",
			dynamic_linker = "",
			startup = "stella",
			config_path = "",
			user_flags = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(
				page_allocator()
			),
			import_roots = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(
				page_allocator()
			),
			auto_include_packages = true,
			warn_error = false,
			diag_format = .Human,
			diag_color = .Auto,
			error_limit = 20,
			rt_bounds_check = false
		}
	}

	/// Releases vector buffers owned by `self`.
	pub fn free(self *mut Self) {
		self.libraries.deinit();
		self.user_flags.deinit();
		self.import_roots.deinit();
	}
}

/// Executes `print_usage` (print usage).
pub fn print_usage() {
	std.io.eprint!(
		"Usage: stellac <input.sl> [--build.output=<path>] [--build.compile-only]\n"
	);
	std.io.eprint!(
		"                     [--build.batch=<path>] [--build.jobs=<N>]\n"
	);
	std.io.eprint!(
		"                     [--emit.ir] [--emit.depfile[=<path>]] [--emit.interface[=<path>]] "
	);
	std.io.eprint!("[--emit.tokens] [--emit.aosoa]\n");
	std.io.eprint!(
		"                     [--opt.base=<none*|perf.low|perf.medium|perf.high|"
	);
	std.io.eprint!("size.compact|size.minimal>]\n");
	std.io.eprint!(
		"                     [--opt.lto=<none*|thin|full>]\n"
	);
	std.io.eprint!(
		"                     [--opt.function-sections]\n"
	);
	std.io.eprint!(
		"                     [--tar.triple=<triple>]\n"
	);
	std.io.eprint!(
		"                     [--tar.cpu=<generic*|cpu|native>]\n"
	);
	std.io.eprint!(
		"                     [--tar.tune=<generic*|cpu|native>]\n"
	);
	std.io.eprint!(
		"                     [--tar.relocation=<static*|pic>]\n"
	);
	std.io.eprint!(
		"                     [--tar.code-model=<tiny|small*|kernel|medium|large>]\n"
	);
	std.io.eprint!(
		"                     [--tar.sysroot=<path>]\n"
	);
	std.io.eprint!(
		"                     [--link.lib=<name> ...]\n"
	);
	std.io.eprint!(
		"                     [--link.mode=<dynamic*|static>]\n"
	);
	std.io.eprint!(
		"                     [--link.relro=<none*|partial|full>]\n"
	);
	std.io.eprint!(
		"                     [--link.icf=<none*|safe|all>]\n"
	);
	std.io.eprint!(
		"                     [--link.gc-sections]\n"
	);
	std.io.eprint!(
		"                     [--link.driver=<driver>]\n"
	);
	std.io.eprint!(
		"                     [--link.program=<linker>]\n"
	);
	std.io.eprint!(
		"                     [--link.dynamic-loader=<path>]\n"
	);
	std.io.eprint!(
		"                     [--rt.start=<stella*|crt>]\n"
	);
	std.io.eprint!(
		"                     [--rt.bounds-check]\n"
	);
	std.io.eprint!(
		"                     [--src.flag=<flag> ...]\n"
	);
	std.io.eprint!(
		"                     [--src.include=<dir>]\n"
	);
	std.io.eprint!(
		"                     [--src.no-auto-include]\n"
	);
	std.io.eprint!(
		"                     [--diag.warn-error]\n"
	);
	std.io.eprint!(
		"                     [--diag.format=<human*|json>]\n"
	);
	std.io.eprint!(
		"                     [--diag.color=<auto*|always|never>]\n"
	);
	std.io.eprint!(
		"                     [--diag.error-limit=<n>]\n"
	);
	std.io.eprint!(
		"                     [--diag.explain=<code>]\n"
	);
	std.io.eprint!(
		"                     [--help]\n"
	);
}

fn cli_error(
	diag *mut front.log.DiagState,
	argument []u8,
	message []u8,
	code front.log.DiagCode
) {
	let empty = front.log.SourceLoc.empty();
	let mut error front.log.Diagnostic = front.log.Diagnostic.make(
		.Error,
		code,
		message,
		front.log.SourceSpan.at(empty)
	);
	let notes [1]front.log.RelatedNote = [front.log.RelatedNote.at(argument, empty)];
	if argument.len > 0 {
		error.related = notes[0..1];
	}
	error.help = if code == .CliMissingInput {
		"pass the path to a Stella source file, or run stellac --help"
	} else {
		"run stellac --help to see supported options and values"
	};
	front.log.emit(diag, error);
}

/// CLI argument parsing helpers.
pub mod parse {
	/// Helper `nonneg_i32`.
	pub fn nonneg_i32(s []u8, out *mut i32) bool {
		if s.len == 0 {
			return false;
		}
		let mut v i64 = 0;
		for let mut i usize = 0; i < s.len; i += 1 {
			let c = s[i];
			if c < '0' || c > '9' {
				return false;
			}
			v = v * 10 + ((c - '0') cast i64);
			if v > 2147483647 {
				return false;
			}
		}
		*out = v cast i32;
		true
	}

	/// Executes `args` (parse args).
	pub fn args(
		argc usize,
		argv **u8,
		opts *mut CliOptions,
		diag *mut front.log.DiagState
	) bool {
		apply_diag_config(diag, opts);

		if argc > 0 {
			opts.argv0 = std.str.c.from((argv cast [*][*]u8)[0]);
		}

		for let mut i usize = 1; i < argc; i += 1 {
			let a []u8 = std.str.c.from((argv cast [*][*]u8)[i]);
			if std.str.eq(a, "--help") {
				opts.show_help = true;
				return true;
			}

			if starts_with(a, "--") {
				let eq_idx isize = find_byte(a, '=');
				let has_value = eq_idx >= 0;
				let key []u8 = if has_value { a[2..(eq_idx cast usize)] } else { a[2..a.len] };
				let val []u8 = if has_value { a[((eq_idx cast usize) + 1)..a.len] } else { "" };

				let dot_idx isize = find_byte(key, '.');
				if dot_idx < 0 {
					cli_error(diag, a, "unknown option", front.log.DiagCode.CliInvalidOption);
					return false;
				}
				let mod_name []u8 = key[0..(dot_idx cast usize)];
				let opt_name []u8 = key[((dot_idx cast usize) + 1)..key.len];

				if std.str.eq(mod_name, "build") && std.str.eq(opt_name, "output") {
					if !has_value || val.len == 0 {
						cli_error(
							diag,
							a,
							"--build.output requires a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					opts.output = val;
				} else if std.str.eq(mod_name, "build") && std.str.eq(opt_name, "compile-only") {
					if has_value {
						cli_error(
							diag,
							a,
							"--build.compile-only does not take a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					opts.compile_only = true;
				} else if std.str.eq(mod_name, "build") && std.str.eq(opt_name, "batch") {
					if !has_value || val.len == 0 {
						cli_error(
							diag,
							a,
							"--build.batch requires a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					opts.batch_path = val;
				} else if std.str.eq(mod_name, "build") && std.str.eq(opt_name, "jobs") {
					if !has_value || val.len == 0 {
						cli_error(
							diag,
							a,
							"--build.jobs requires a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					let mut j i32 = 0;
					if !nonneg_i32(val, &j) || j <= 0 {
						cli_error(
							diag,
							a,
							"--build.jobs requires a positive integer",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					opts.jobs = j;
				} else if std.str.eq(mod_name, "emit") && std.str.eq(opt_name, "ir") {
					if has_value {
						cli_error(
							diag,
							a,
							"--emit.ir does not take a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					opts.emit_ir = true;
				} else if std.str.eq(mod_name, "emit") && std.str.eq(opt_name, "tokens") {
					if has_value {
						cli_error(
							diag,
							a,
							"--emit.tokens does not take a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					opts.emit_tokens = true;
				} else if std.str.eq(mod_name, "emit") && std.str.eq(opt_name, "aosoa") {
					if has_value {
						cli_error(
							diag,
							a,
							"--emit.aosoa does not take a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					opts.emit_aosoa = true;
				} else if std.str.eq(mod_name, "emit") && std.str.eq(opt_name, "depfile") {
					if has_value && val.len == 0 {
						cli_error(
							diag,
							a,
							"--emit.depfile requires a path when '=' is used",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					opts.emit_depfile = true;
					if has_value {
						opts.depfile_path = val;
					}
				} else if std.str.eq(mod_name, "emit") && std.str.eq(opt_name, "interface") {
					if has_value && val.len == 0 {
						cli_error(
							diag,
							a,
							"--emit.interface requires a path when '=' is used",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					opts.emit_interface = true;
					if has_value {
						opts.interface_path = val;
					}
				} else if std.str.eq(mod_name, "opt") && std.str.eq(opt_name, "base") {
					if !has_value || val.len == 0 {
						cli_error(
							diag,
							a,
							"--opt.base requires a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					if std.str.eq(val, "none") {
						opts.opt_base = OptBase.None;
					} else if std.str.eq(val, "perf.low") {
						opts.opt_base = OptBase.PerfLow;
					} else if std.str.eq(val, "perf.medium") {
						opts.opt_base = OptBase.PerfMedium;
					} else if std.str.eq(val, "perf.high") {
						opts.opt_base = OptBase.PerfHigh;
					} else if std.str.eq(val, "size.compact") {
						opts.opt_base = OptBase.SizeCompact;
					} else if std.str.eq(val, "size.minimal") {
						opts.opt_base = OptBase.SizeMinimal;
					} else {
						cli_error(
							diag,
							a,
							"--opt.base: use none, perf.low/medium/high, or size.compact/minimal",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
				} else if std.str.eq(mod_name, "opt") && std.str.eq(opt_name, "lto") {
					if !has_value || val.len == 0 {
						cli_error(
							diag,
							a,
							"--opt.lto requires a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					if std.str.eq(val, "none") {
						opts.lto = LtoMode.None;
					} else if std.str.eq(val, "thin") {
						opts.lto = LtoMode.Thin;
					} else if std.str.eq(val, "full") {
						opts.lto = LtoMode.Full;
					} else {
						cli_error(
							diag,
							a,
							"--opt.lto must be one of: none, thin, full",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
				} else if std.str.eq(mod_name, "opt") && std.str.eq(opt_name, "function-sections") {
					if has_value {
						cli_error(
							diag,
							a,
							"--opt.function-sections does not take a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					opts.function_sections = true;
				} else if std.str.eq(mod_name, "tar") && std.str.eq(opt_name, "triple") {
					if !has_value || val.len == 0 {
						cli_error(
							diag,
							a,
							"--tar.triple requires a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					opts.target_triple = val;
				} else if std.str.eq(mod_name, "tar") && std.str.eq(opt_name, "cpu") {
					if !has_value || val.len == 0 {
						cli_error(
							diag,
							a,
							"--tar.cpu requires a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					opts.cpu_specific = val;
				} else if std.str.eq(mod_name, "tar") && std.str.eq(opt_name, "tune") {
					if !has_value || val.len == 0 {
						cli_error(
							diag,
							a,
							"--tar.tune requires a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					opts.cpu_tune = val;
				} else if std.str.eq(mod_name, "tar") && std.str.eq(opt_name, "relocation") {
					if !has_value || val.len == 0 {
						cli_error(
							diag,
							a,
							"--tar.relocation requires a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					if std.str.eq(val, "static") {
						opts.relocation = RelocModel.Static;
					} else if std.str.eq(val, "pic") {
						opts.relocation = RelocModel.Pic;
					} else {
						cli_error(
							diag,
							a,
							"--tar.relocation must be one of: static, pic",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
				} else if std.str.eq(mod_name, "tar") && std.str.eq(opt_name, "code-model") {
					if !has_value || val.len == 0 {
						cli_error(
							diag,
							a,
							"--tar.code-model requires a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					if std.str.eq(val, "tiny") {
						opts.code_model = CodeModel.Tiny;
					} else if std.str.eq(val, "small") {
						opts.code_model = CodeModel.Small;
					} else if std.str.eq(val, "kernel") {
						opts.code_model = CodeModel.Kernel;
					} else if std.str.eq(val, "medium") {
						opts.code_model = CodeModel.Medium;
					} else if std.str.eq(val, "large") {
						opts.code_model = CodeModel.Large;
					} else {
						cli_error(
							diag,
							a,
							"--tar.code-model must be one of: tiny, small, kernel, medium, large",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
				} else if std.str.eq(mod_name, "tar") && std.str.eq(opt_name, "sysroot") {
					if !has_value || val.len == 0 {
						cli_error(
							diag,
							a,
							"--tar.sysroot requires a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					opts.target_sysroot = val;
				} else if std.str.eq(mod_name, "link") && std.str.eq(opt_name, "lib") {
					if !has_value || val.len == 0 {
						cli_error(
							diag,
							a,
							"--link.lib requires a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					let _ = opts.libraries.push(val);
				} else if std.str.eq(mod_name, "link") && std.str.eq(opt_name, "mode") {
					if !has_value || val.len == 0 {
						cli_error(
							diag,
							a,
							"--link.mode requires a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					if !std.str.eq(val, "dynamic") && !std.str.eq(val, "static") {
						cli_error(
							diag,
							a,
							"--link.mode must be one of: dynamic, static",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					opts.link_mode = val;
				} else if std.str.eq(mod_name, "link") && std.str.eq(opt_name, "relro") {
					if !has_value || val.len == 0 {
						cli_error(
							diag,
							a,
							"--link.relro requires a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					if std.str.eq(val, "none") {
						opts.relro_mode = RelroMode.None;
					} else if std.str.eq(val, "partial") {
						opts.relro_mode = RelroMode.Partial;
					} else if std.str.eq(val, "full") {
						opts.relro_mode = RelroMode.Full;
					} else {
						cli_error(
							diag,
							a,
							"--link.relro must be one of: none, partial, full",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
				} else if std.str.eq(mod_name, "link") && std.str.eq(opt_name, "icf") {
					if !has_value || val.len == 0 {
						cli_error(
							diag,
							a,
							"--link.icf requires a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					if std.str.eq(val, "none") {
						opts.icf_mode = IcfMode.None;
					} else if std.str.eq(val, "safe") {
						opts.icf_mode = IcfMode.Safe;
					} else if std.str.eq(val, "all") {
						opts.icf_mode = IcfMode.All;
					} else {
						cli_error(
							diag,
							a,
							"--link.icf must be one of: none, safe, all",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
				} else if std.str.eq(mod_name, "link") && std.str.eq(opt_name, "gc-sections") {
					if has_value {
						cli_error(
							diag,
							a,
							"--link.gc-sections does not take a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					opts.gc_sections = true;
				} else if std.str.eq(mod_name, "link") && std.str.eq(opt_name, "driver") {
					if !has_value || val.len == 0 {
						cli_error(
							diag,
							a,
							"--link.driver requires a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					opts.linker = val;
				} else if std.str.eq(mod_name, "link") && std.str.eq(opt_name, "program") {
					if !has_value || val.len == 0 {
						cli_error(
							diag,
							a,
							"--link.program requires a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					opts.raw_linker = val;
				} else if std.str.eq(mod_name, "link") && std.str.eq(opt_name, "dynamic-loader") {
					if !has_value || val.len == 0 {
						cli_error(
							diag,
							a,
							"--link.dynamic-loader requires a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					opts.dynamic_linker = val;
				} else if std.str.eq(mod_name, "rt") && std.str.eq(opt_name, "start") {
					if !has_value || val.len == 0 {
						cli_error(
							diag,
							a,
							"--rt.start requires a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					opts.startup = val;
				} else if std.str.eq(mod_name, "rt") && std.str.eq(opt_name, "config") {
					if !has_value || val.len == 0 {
						cli_error(
							diag,
							a,
							"--rt.config requires a path",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					opts.config_path = val;
				} else if std.str.eq(mod_name, "rt") && std.str.eq(opt_name, "bounds-check") {
					if has_value {
						cli_error(
							diag,
							a,
							"--rt.bounds-check does not take a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					opts.rt_bounds_check = true;
				} else if std.str.eq(mod_name, "src") && std.str.eq(opt_name, "flag") {
					if !has_value || val.len == 0 {
						cli_error(
							diag,
							a,
							"--src.flag requires a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					let _ = opts.user_flags.push(val);
				} else if std.str.eq(mod_name, "src") && std.str.eq(opt_name, "include") {
					if !has_value || val.len == 0 {
						cli_error(
							diag,
							a,
							"--src.include requires a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					let _ = opts.import_roots.push(val);
				} else if std.str.eq(mod_name, "src") && std.str.eq(opt_name, "no-auto-include") {
					if has_value {
						cli_error(
							diag,
							a,
							"--src.no-auto-include does not take a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					opts.auto_include_packages = false;
				} else if std.str.eq(mod_name, "diag") && std.str.eq(opt_name, "explain") {
					if !has_value || val.len == 0 || opts.explain_code.len > 0 {
						cli_error(
							diag,
							a,
							"--diag.explain requires exactly one diagnostic code",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					opts.explain_code = val;
				} else if std.str.eq(mod_name, "diag") && std.str.eq(opt_name, "warn-error") {
					if has_value {
						cli_error(
							diag,
							a,
							"--diag.warn-error does not take a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					opts.warn_error = true;
					apply_diag_config(diag, opts);
				} else if std.str.eq(mod_name, "diag") && std.str.eq(opt_name, "format") {
					if !has_value || val.len == 0 {
						cli_error(
							diag,
							a,
							"--diag.format requires a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					if std.str.eq(val, "human") {
						opts.diag_format = front.log.Format.Human;
					} else if std.str.eq(val, "json") {
						opts.diag_format = front.log.Format.Json;
					} else {
						cli_error(
							diag,
							a,
							"--diag.format must be one of: human, json",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					apply_diag_config(diag, opts);
				} else if std.str.eq(mod_name, "diag") && std.str.eq(opt_name, "color") {
					if !has_value || val.len == 0 {
						cli_error(
							diag,
							a,
							"--diag.color requires a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					if std.str.eq(val, "auto") {
						opts.diag_color = front.log.Color.Auto;
					} else if std.str.eq(val, "always") {
						opts.diag_color = front.log.Color.Always;
					} else if std.str.eq(val, "never") {
						opts.diag_color = front.log.Color.Never;
					} else {
						cli_error(
							diag,
							a,
							"--diag.color must be one of: auto, always, never",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					apply_diag_config(diag, opts);
				} else if std.str.eq(mod_name, "diag") && std.str.eq(opt_name, "error-limit") {
					if !has_value || val.len == 0 {
						cli_error(
							diag,
							a,
							"--diag.error-limit requires a value",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					let mut limit i32 = 0;
					if !nonneg_i32(val, &limit) {
						cli_error(
							diag,
							a,
							"--diag.error-limit requires a non-negative integer",
							front.log.DiagCode.CliInvalidOption
						);
						return false;
					}
					opts.error_limit = limit;
					apply_diag_config(diag, opts);
				} else {
					cli_error(diag, a, "unknown option", front.log.DiagCode.CliInvalidOption);
					return false;
				}
				continue;
			}

			if opts.input.len == 0 {
				opts.input = a;
			} else {
				cli_error(diag, a, "unexpected argument", front.log.DiagCode.CliInvalidOption);
				return false;
			}
		}

		if opts.explain_code.len > 0 {
			if opts.input.len > 0 {
				cli_error(
					diag,
					opts.input,
					"--diag.explain does not take an input file",
					front.log.DiagCode.CliInvalidOption
				);
				return false;
			}
			return true;
		}
		if opts.batch_path.len > 0 {
			return true;
		}
		if opts.input.len == 0 {
			cli_error(diag, "", "an input file is required", .CliMissingInput);
			return false;
		}
		true
	}
}

fn find_byte(s []u8, target u8) isize {
	for let mut i usize = 0; i < s.len; i += 1 {
		if s[i] == target {
			return i cast isize;
		}
	}
	-1
}

fn starts_with(s []u8, prefix []u8) bool {
	if s.len < prefix.len {
		return false;
	}
	std.str.eq(s[0..prefix.len], prefix)
}

/// Applies diagnostic formatting and error limit settings to `diag`.
pub fn apply_diag_config(diag *mut front.log.DiagState, opts *CliOptions) {
	front.log.configure(diag, opts.diag_format, opts.diag_color, opts.error_limit);
	front.log.set_warn_error(diag, opts.warn_error);
}
