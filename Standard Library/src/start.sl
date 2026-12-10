mod std.start;

/// Dispatches to the entry module's `main` function with compile-time signature validation.
pub macro dispatch(argc usize, argv **u8) u8 {
	const if @of.mod.decl(@of.mod.entry(), "main") == null {
		@diag.err("E_NO_MAIN", "entry module does not define `main`");
		yield 1;
	} else {
		const if @of.len(@of.fn.params(@of.mod.decl(@of.mod.entry(), "main"))) == 0 {
			const if @of.fn.ret(@of.mod.decl(@of.mod.entry(), "main")) == @of.type(()) {
				@of.mod.decl(@of.mod.entry(), "main")();
				yield 0;
			} else if @of.fn.ret(@of.mod.decl(@of.mod.entry(), "main")) == @of.type(u8) {
				yield @of.mod.decl(@of.mod.entry(), "main")();
			} else {
				@diag.err("E_INVALID_MAIN", "`main` must return `()` or `u8`");
				yield 1;
			}
		} else if @of.len(@of.fn.params(@of.mod.decl(@of.mod.entry(), "main"))) == 2 {
			const if @of.fn.params(@of.mod.decl(@of.mod.entry(), "main"))[0]
				!= @of.type(usize) {
				@diag.err("E_INVALID_MAIN", "`main` first parameter must be `usize`");
				yield 1;
			} else if @of.fn.params(@of.mod.decl(@of.mod.entry(), "main"))[1]
				== @of.type(**u8) {
				const if @of.fn.ret(@of.mod.decl(@of.mod.entry(), "main")) == @of.type(()) {
					@of.mod.decl(@of.mod.entry(), "main")(argc, argv);
					yield 0;
				} else if @of.fn.ret(@of.mod.decl(@of.mod.entry(), "main")) == @of.type(u8) {
					yield @of.mod.decl(@of.mod.entry(), "main")(argc, argv);
				} else {
					@diag.err("E_INVALID_MAIN", "`main` must return `()` or `u8`");
					yield 1;
				}
			} else if @of.fn.params(@of.mod.decl(@of.mod.entry(), "main"))[1]
				== @of.type(*mut *mut u8) {
				const if @of.fn.ret(@of.mod.decl(@of.mod.entry(), "main")) == @of.type(()) {
					@of.mod.decl(@of.mod.entry(), "main")(argc, argv mutcast);
					yield 0;
				} else if @of.fn.ret(@of.mod.decl(@of.mod.entry(), "main")) == @of.type(u8) {
					yield @of.mod.decl(@of.mod.entry(), "main")(argc, argv mutcast);
				} else {
					@diag.err("E_INVALID_MAIN", "`main` must return `()` or `u8`");
					yield 1;
				}
			} else if @of.fn.params(@of.mod.decl(@of.mod.entry(), "main"))[1]
				== @of.type([*][*]u8) {
				const if @of.fn.ret(@of.mod.decl(@of.mod.entry(), "main")) == @of.type(()) {
					@of.mod.decl(@of.mod.entry(), "main")(argc, argv cast [*][*]u8);
					yield 0;
				} else if @of.fn.ret(@of.mod.decl(@of.mod.entry(), "main")) == @of.type(u8) {
					yield @of.mod.decl(@of.mod.entry(), "main")(argc, argv cast [*][*]u8);
				} else {
					@diag.err("E_INVALID_MAIN", "`main` must return `()` or `u8`");
					yield 1;
				}
			} else {
				@diag.err(
					"E_INVALID_MAIN",
					"`main` second parameter must be `**u8`, `*mut *mut u8`, or `[*][*]u8`"
				);
				yield 1;
			}
		} else {
			@diag.err("E_INVALID_MAIN", "`main` must take 0 or 2 parameters");
			yield 1;
		}
	}
}
