mod std.start;
import "std/err.sl";

const let DEFAULT_PAGE_SIZE usize = 4096;

/// ELF auxiliary vector tag constants.
pub mod auxv_tag {
	/// End-of-vector terminator.
	pub export const let NULL usize = 0;
	/// Program headers base address.
	pub export const let PHDR usize = 3;
	/// Size of a single program header entry.
	pub export const let PHENT usize = 4;
	/// Number of program header entries.
	pub export const let PHNUM usize = 5;
	/// System page size in bytes.
	pub export const let PAGESZ usize = 6;
}

let mut g_argc usize = 0;
let mut g_argv ?[*]?[*]u8 = null;
let mut g_envp ?[*]?[*]u8 = null;
let mut g_envc usize = 0;
let mut g_auxv ?[*]usize = null;
let mut g_page_size usize = DEFAULT_PAGE_SIZE;

/// Captures process startup pointers (`argc`, `argv`, `envp`, `auxv`, `AT_PAGESZ`)
/// from the initial kernel stack without performing syscalls or allocations.
pub export fn init(argc usize, argv ?**u8) {
	g_argc = argc;
	g_argv = argv cast ?[*]?[*]u8;
	g_envp = null;
	g_envc = 0;
	g_auxv = null;
	g_page_size = DEFAULT_PAGE_SIZE;

	if argv == null {
		return;
	}
	let raw [*]usize = argv cast [*]usize;
	let env_base [*]usize = raw + (argc + 1);
	g_envp = env_base cast ?[*]?[*]u8;

	let mut count usize = 0;
	for env_base[count] != 0 {
		count += 1;
	}
	g_envc = count;

	let aux [*]usize = env_base + (count + 1);
	g_auxv = aux;

	let mut i usize = 0;
	for aux[i] != auxv_tag.NULL {
		if aux[i] == auxv_tag.PAGESZ {
			let ps = aux[i + 1];
			if ps >= 4096 && (ps & (ps - 1)) == 0 {
				g_page_size = ps;
			}
		}
		i += 2;
	}
}

/// Returns the argument count passed to the process.
$opt.inline
pub export fn argc() usize {
	g_argc
}

/// Returns the NULL-terminated argument vector passed to the process.
$opt.inline
pub export fn argv() ?[*]?[*]u8 {
	g_argv
}

/// Returns the NULL-terminated environment vector passed to the process.
$opt.inline
pub export fn envp() ?[*]?[*]u8 {
	g_envp
}

/// Returns the number of entries in `envp()`.
$opt.inline
pub export fn envc() usize {
	g_envc
}

/// Returns the raw ELF auxiliary vector pointer (`[tag, value]` pairs ending at `AT_NULL`).
$opt.inline
pub export fn auxv() ?[*]usize {
	g_auxv
}

/// Looks up `tag` in the ELF auxiliary vector captured at process startup.
pub export fn auxv_get(tag usize) std.err.Option<usize> {
	let aux ?[*]usize = g_auxv;
	if aux == null || tag == auxv_tag.NULL {
		return .None;
	}
	let mut i usize = 0;
	for aux[i] != auxv_tag.NULL {
		if aux[i] == tag {
			return .Some(aux[i + 1]);
		}
		i += 2;
	}
	.None
}

/// Returns the system page size discovered from `AT_PAGESZ` (defaulting to 4096).
$opt.inline
pub export fn page_size() usize {
	g_page_size
}

/// Converts a supported `main` return value into a process exit status byte.
$opt.inline
pub fn to_exit_code<R>(res R) u8 {
	const if @of.type(R) == @of.type(u8) {
		res
	} else if @of.type(R) == @of.type(i32) {
		(res & 0xff) cast u8
	} else if @of.type(R) == @of.type(std.err.Code) {
		res cast u8
	} else if @of.type(R) == @of.type(std.err.Result<(), std.err.Code>) {
		match res {
			.Ok(_) => 0,
			.Err(e) => e cast u8
		}
	} else {
		let _ = res;
		1
	}
}

/// Dispatches to the entry module's `main` function with compile-time signature validation.
pub macro dispatch(argc usize, argv **u8) u8 {
	const if @of.mod.decl(@of.mod.entry(), "main") == null {
		@diag.err("E_NO_MAIN", "entry module does not define `main`");
		yield 1;
	} else if @of.fn.ret(@of.mod.decl(@of.mod.entry(), "main")) != @of.type(())
		&& @of.fn.ret(@of.mod.decl(@of.mod.entry(), "main")) != @of.type(u8)
		&& @of.fn.ret(@of.mod.decl(@of.mod.entry(), "main")) != @of.type(i32)
		&& @of.fn.ret(@of.mod.decl(@of.mod.entry(), "main")) != @of.type(std.err.Code)
		&& @of.fn.ret(@of.mod.decl(@of.mod.entry(), "main"))
			!= @of.type(std.err.Result<(), std.err.Code>) {
		@diag.err(
			"E_INVALID_MAIN",
			"`main` must return `()`, `u8`, `i32`, `Code`, or `Result<(), Code>`"
		);
		yield 1;
	} else if @of.len(@of.fn.params(@of.mod.decl(@of.mod.entry(), "main"))) == 0 {
		const if @of.fn.ret(@of.mod.decl(@of.mod.entry(), "main")) == @of.type(()) {
			@of.mod.decl(@of.mod.entry(), "main")();
			yield 0;
		} else {
			yield std.start.to_exit_code(@of.mod.decl(@of.mod.entry(), "main")());
		}
	} else if @of.len(@of.fn.params(@of.mod.decl(@of.mod.entry(), "main"))) == 2 {
		const if @of.fn.params(@of.mod.decl(@of.mod.entry(), "main"))[0] != @of.type(usize) {
			@diag.err("E_INVALID_MAIN", "`main` first parameter must be `usize`");
			yield 1;
		} else if @of.fn.params(@of.mod.decl(@of.mod.entry(), "main"))[1] == @of.type(**u8) {
			const if @of.fn.ret(@of.mod.decl(@of.mod.entry(), "main")) == @of.type(()) {
				@of.mod.decl(@of.mod.entry(), "main")(argc, argv);
				yield 0;
			} else {
				yield std.start.to_exit_code(@of.mod.decl(@of.mod.entry(), "main")(argc, argv));
			}
		} else if @of.fn.params(@of.mod.decl(@of.mod.entry(), "main"))[1] == @of.type([*][*]u8) {
			const if @of.fn.ret(@of.mod.decl(@of.mod.entry(), "main")) == @of.type(()) {
				@of.mod.decl(@of.mod.entry(), "main")(argc, argv cast [*][*]u8);
				yield 0;
			} else {
				yield std.start.to_exit_code(
					@of.mod.decl(@of.mod.entry(), "main")(argc, argv cast [*][*]u8)
				);
			}
		} else {
			@diag.err("E_INVALID_MAIN", "`main` second parameter must be `**u8` or `[*][*]u8`");
			yield 1;
		}
	} else {
		@diag.err("E_INVALID_MAIN", "`main` must take 0 or 2 parameters");
		yield 1;
	}
}
