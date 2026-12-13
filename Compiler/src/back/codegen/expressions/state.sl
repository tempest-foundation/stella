mod back.codegen.expressions;
import "back/codegen/types.sl";
import "back/llvm_ctx.sl";
import "front/aosoa.sl";
import "front/token.sl";
import "llvm/core.sl";
import "llvm/ir.sl";
import "llvm/llvm.sl";
import "llvm/target.sl";
import "middle/sema/validation.sl";
import "middle/symbol.sl";
import "middle/types.sl";
import "std/hash.sl";
import "std/mem.sl";
import "std/str.sl";

/// Represents the `LocalSlot` data structure.

/// `LocalSlot` data structure.
pub struct LocalSlot {
	/// Stores the `name` field (name).
	pub name []u8,
	/// Stores the `ptr` field (ptr).
	pub ptr bind.llvm.core.Value,
	/// Stores the `st_ty` field (st ty).
	pub st_ty *mut middle.types.StType,
	/// Stores the `ll_ty` field (ll ty).
	pub ll_ty bind.llvm.core.Type,
	/// Stores the `scope_depth` field (scope depth).
	pub scope_depth u32,
	/// Whether `llvm.lifetime.start`/`end` markers were emitted for this slot.
	pub has_lifetime bool
}

/// Represents the `GlobalSlot` data structure.
pub struct GlobalSlot {
	/// Stores the `name` field (name).
	pub name []u8,
	/// Stores the `ptr` field (ptr).
	pub ptr bind.llvm.core.Value,
	/// Stores the `st_ty` field (st ty).
	pub st_ty *mut middle.types.StType,
	/// Stores the `ll_ty` field (ll ty).
	pub ll_ty bind.llvm.core.Type
}

/// Represents the `FnSlot` data structure.
pub struct FnSlot {
	/// Stores the `name` field (name).
	pub name []u8,
	/// Stores the `fn_val` field (fn val).
	pub fn_val bind.llvm.core.Value,
	/// Stores the `fn_ll_ty` field (fn ll ty).
	pub fn_ll_ty bind.llvm.core.Type,
	/// Stores the `st_ty` field (st ty).
	pub st_ty *mut middle.types.StType
}

/// Represents the `LoopTarget` data structure.
pub struct LoopTarget {
	/// Stores the `break_bb` field (break bb).
	pub break_bb *opaque,
	/// Stores the `continue_bb` field (continue bb).
	pub continue_bb *opaque,
	/// Stores the `scope_depth` field (scope depth).
	pub scope_depth u32,
	/// Whether `llvm.lifetime.start`/`end` markers were emitted for this slot.
	pub has_lifetime bool
}

/// Represents the `DeferEntry` data structure.
pub struct DeferEntry {
	/// Stores the `stmt` field (stmt).
	pub stmt front.aosoa.StmtId,
	/// Stores the `scope_depth` field (scope depth).
	pub scope_depth u32,
	/// Whether `llvm.lifetime.start`/`end` markers were emitted for this slot.
	pub has_lifetime bool
}

pub let g_ll_dummy u8 = 0;

/// Empty LLVM handle constructors.
pub mod empty_ll {
	/// Returns a sentinel LLVM `Value` representing an unset slot.
	pub fn val() bind.llvm.core.Value {
		bind.llvm.core.wrap.value((&g_ll_dummy) cast *opaque)
	}

	/// Returns a sentinel LLVM `Type` representing an unset type.
	pub fn ty() bind.llvm.core.Type {
		bind.llvm.core.wrap.ty((&g_ll_dummy) cast *opaque)
	}
}

/// Empty LLVM handle predicates.
pub mod is_empty_ll {
	/// Reports whether `v` is the sentinel empty LLVM `Value`.
	pub fn val(v bind.llvm.core.Value) bool {
		v.handle == ((&g_ll_dummy) cast *opaque)
	}

	/// Reports whether `t` is the sentinel empty LLVM `Type`.
	pub fn ty(t bind.llvm.core.Type) bool {
		t.handle == ((&g_ll_dummy) cast *opaque)
	}
}

/// Captures the caller environment for a macro expansion.
pub struct MacroFrame {
	/// Active macro invocation in the caller, if any.
	pub parent ?*Self,
	/// Expressions supplied to this macro at the call site.
	pub args front.aosoa.SpanU32,
	/// Number of parameters preceding the variadic pack.
	pub fixed usize,
	/// Caller locals visible to argument expressions.
	pub caller_locals usize,
	/// Caller generic substitutions visible to argument expressions.
	pub caller_substitutions usize
}

/// Represents the `CodegenState` data structure.
pub struct CodegenState {
	/// Stores the `lc` field (lc).
	pub lc *mut back.llvm_ctx.LLVMCtx,
	/// Stores the `sema` field (sema).
	pub sema *mut middle.sema.validation.SemaContext,
	/// Stores the `current_fn` field (current fn).
	pub current_fn bind.llvm.core.Value,
	/// Stores the `current_fn_ret` field (current fn ret).
	pub current_fn_ret *mut middle.types.StType,
	/// Stores the source ABI of the current function.
	pub current_fn_abi middle.types.AbiKind,
	/// Stores the `scope_depth` field (scope depth).
	pub scope_depth u32,
	/// Stores the `locals` field (locals).
	pub locals front.aosoa.ValList<LocalSlot>,
	/// Stores the `globals` field (globals).
	pub globals front.aosoa.ValList<GlobalSlot>,
	/// Stores the `functions` field (functions).
	pub functions front.aosoa.ValList<FnSlot>,
	/// Stores whether optional runtime bounds checking is enabled.
	pub rt_bounds_check bool,
	/// Target va_list ABI selector (0 = x86_64, 1 = aarch64, 2 = riscv64).
	pub va_arch u8,
	/// Stores the `loop_stack` field (loop stack).
	pub loop_stack front.aosoa.ValList<LoopTarget>,
	/// Stores the `defers` field (defers).
	pub defers front.aosoa.ValList<DeferEntry>,
	/// Stores the `str_counter` field (str counter).
	pub str_counter u32,
	/// Stores the `yield_slot` field (yield slot).
	pub yield_slot bind.llvm.core.Value,
	/// Stores the `yield_ty` field (yield ty).
	pub yield_ty ?*mut middle.types.StType,
	/// Stores the `yield_end_bb` field (yield end bb).
	pub yield_end_bb ?*opaque,
	/// Stores the `yield_scope_depth` field (yield scope depth).
	pub yield_scope_depth u32,
	/// True when the current block's implicit tail expression should store into `yield_slot`.
	pub yield_implicit bool,
	/// Stores the `has_emit_stmt_cb` field (has emit stmt cb).
	pub has_emit_stmt_cb bool,
	/// Stores the `emit_stmt_cb` field (emit stmt cb).
	pub emit_stmt_cb fn(*mut Self, front.aosoa.StmtId) (),
	/// Active macro expansion, if any.
	pub macro_frame ?*MacroFrame,
	/// Reusable builder for entry-block allocas.
	pub alloca_builder bind.llvm.ir.Builder,
	/// Open-addressing hash table for `functions` (stores index + 1; 0 = empty).
	pub fn_buckets ?[*]mut usize,
	/// Capacity of `fn_buckets` (power of 2).
	pub fn_bucket_cap usize,
	/// Open-addressing hash table for `globals` (stores index + 1; 0 = empty).
	pub glob_buckets ?[*]mut usize,
	/// Capacity of `glob_buckets` (power of 2).
	pub glob_bucket_cap usize,
	/// Whether imported non-generic `impl` methods should be skipped in `emit_module`.
	pub skip_imported_impls bool,
	/// Whether compiling a separate translation unit (`--build.compile-only` or `--emit.ir`).
	pub separate_tu bool,
	/// LLVM values marked `$link.used` to emit into `@llvm.used`.
	pub used_globals front.aosoa.ValList<*opaque>,
	/// Local symbols whose address escapes in the current function.
	pub escaped_syms front.aosoa.ValList<*opaque>
}

impl CodegenState {
	/// Initializes a `CodegenState` for `lc`, `sema`, and `va_arch`.
	pub fn init(
		lc *mut back.llvm_ctx.LLVMCtx,
		sema *mut middle.sema.validation.SemaContext,
		va_arch u8
	) CodegenState {
		let mut cs CodegenState;
		cs.lc = lc;
		cs.sema = sema;
		cs.current_fn = empty_ll.val();
		cs.current_fn_ret = sema.tx.unit_t;
		cs.current_fn_abi = .Stella;
		cs.scope_depth = 0;
		cs.locals = front.aosoa.ValList<LocalSlot>.empty();
		cs.globals = front.aosoa.ValList<GlobalSlot>.empty();
		cs.functions = front.aosoa.ValList<FnSlot>.empty();
		cs.loop_stack = front.aosoa.ValList<LoopTarget>.empty();
		cs.defers = front.aosoa.ValList<DeferEntry>.empty();
		cs.str_counter = 0;
		cs.rt_bounds_check = false;
		cs.skip_imported_impls = false;
		cs.separate_tu = false;
		cs.va_arch = va_arch;
		let _ = back.codegen.types.va_list_llvm_type(&lc.ctx, va_arch);
		cs.yield_slot = empty_ll.val();
		cs.yield_ty = null;
		cs.yield_end_bb = null;
		cs.yield_scope_depth = 0;
		cs.yield_implicit = false;
		cs.has_emit_stmt_cb = false;
		cs.macro_frame = null;
		cs.alloca_builder = bind.llvm.ir.builder.create(&lc.ctx);
		cs.fn_buckets = null;
		cs.fn_bucket_cap = 0;
		cs.glob_buckets = null;
		cs.glob_bucket_cap = 0;
		cs.used_globals = front.aosoa.ValList<*opaque>.empty();
		cs.escaped_syms = front.aosoa.ValList<*opaque>.empty();
		cs
	}

	/// Disposes resources owned by `CodegenState`.
	pub fn dispose(self *mut Self) {
		bind.llvm.dispose(&self.alloca_builder);
	}
}

/// Executes `cstr_from_slice` (cstr from slice).
pub fn cstr_from_slice(arena *mut front.aosoa.NodeArena, s []u8) [*]mut u8 {
	let buf [*]mut u8 = front.aosoa.arena_mem.alloc(arena, s.len + 1) cast [*]mut u8;
	if s.len > 0 {
		std.mem.copy(buf, s.ptr, s.len);
	}
	buf[s.len] = 0;
	buf
}

/// Executes `block_has_terminator` (block has terminator).
pub fn block_has_terminator(cg *CodegenState) bool {
	let bb ?*opaque = bind.llvm.ir.insert.block(&cg.lc.builder);
	bb == null || bind.llvm.core.block_terminator(bb) != null
}

/// Applies explicit LLVM alignment to a global or alloca when `st_ty` requires stricter alignment.
pub fn apply_type_align(
	cg *mut CodegenState,
	val *mut bind.llvm.core.Value,
	st_ty *mut middle.types.StType,
	ll_ty bind.llvm.core.Type
) {
	let req = back.codegen.types.effective_align(&cg.lc.ctx, &cg.lc.td, st_ty);
	let nat = bind.llvm.target.data.abi.alignment(&cg.lc.td, ll_ty);
	if req > nat {
		bind.llvm.core.set.alignment(val, req);
	}
}

/// Executes `alloca_in_entry` (alloca in entry).
pub fn alloca_in_entry(
	cg *mut CodegenState,
	ty bind.llvm.core.Type,
	name [*]u8,
	st_ty ?*mut middle.types.StType = null
) bind.llvm.core.Value {
	let entry_bb *opaque = bind.llvm.core.basic_block.entry(cg.current_fn);
	let first_inst ?*opaque = bind.llvm.core.first.instruction(entry_bb);
	if first_inst != null {
		bind.llvm.ir.position.before(&cg.alloca_builder, first_inst);
	} else {
		bind.llvm.ir.position.at_end(&cg.alloca_builder, entry_bb);
	}
	let mut slot = bind.llvm.ir.alloca(&cg.alloca_builder, ty, name);
	if st_ty != null {
		apply_type_align(cg, &slot, st_ty, ty);
	}
	slot
}

/// Codegen symbol lookup helpers.
pub mod find {
	/// Executes `local` (find local).
	pub fn local(cg *CodegenState, name []u8) ?*mut LocalSlot {
		let mut i = cg.locals.len;
		for i > 0 {
			i -= 1;
			if std.str.eq(cg.locals.data[i].name, name) {
				return &cg.locals.data[i];
			}
		}
		null
	}

	/// Executes `global` (find global).
	pub fn global(cg *CodegenState, name []u8) ?*mut GlobalSlot {
		let gb ?[*]mut usize = cg.glob_buckets;
		if gb != null {
			if cg.glob_bucket_cap > 0 {
				let mask = cg.glob_bucket_cap - 1;
				let mut idx usize = (std.hash.fnv.v1a.bits32.hash(name) cast usize) & mask;
				for gb[idx] != 0 {
					let entry = gb[idx] - 1;
					if std.str.eq(cg.globals.data[entry].name, name) {
						return &cg.globals.data[entry];
					}
					idx = (idx + 1) & mask;
				}
				return null;
			}
		}
		for let mut i usize = 0; i < cg.globals.len; i += 1 {
			if std.str.eq(cg.globals.data[i].name, name) {
				return &cg.globals.data[i];
			}
		}
		null
	}

	/// Executes `function` (find function).
	pub fn function(cg *CodegenState, name []u8) ?*mut FnSlot {
		let fb ?[*]mut usize = cg.fn_buckets;
		if fb != null {
			if cg.fn_bucket_cap > 0 {
				let mask = cg.fn_bucket_cap - 1;
				let mut idx usize = (std.hash.fnv.v1a.bits32.hash(name) cast usize) & mask;
				for fb[idx] != 0 {
					let entry = fb[idx] - 1;
					if std.str.eq(cg.functions.data[entry].name, name) {
						return &cg.functions.data[entry];
					}
					idx = (idx + 1) & mask;
				}
				return null;
			}
		}
		for let mut i usize = 0; i < cg.functions.len; i += 1 {
			if std.str.eq(cg.functions.data[i].name, name) {
				return &cg.functions.data[i];
			}
		}
		null
	}
}

mod rehash {
	pub fn globals(cg *mut CodegenState, new_cap usize) {
		let raw [*]mut u8 = front.aosoa.arena_mem.alloc(
			&cg.sema.aosoa.arena,
			new_cap * @of.size(usize)
		) cast [*]mut u8;
		std.mem.set(raw, 0, new_cap * @of.size(usize));
		let buckets [*]mut usize = raw cast [*]mut usize;
		let mask = new_cap - 1;
		for let mut i usize = 0; i < cg.globals.len; i += 1 {
			let mut idx usize =
				(std.hash.fnv.v1a.bits32.hash(cg.globals.data[i].name) cast usize) & mask;
			for buckets[idx] != 0 {
				idx = (idx + 1) & mask;
			}
			buckets[idx] = i + 1;
		}
		cg.glob_buckets = buckets;
		cg.glob_bucket_cap = new_cap;
	}

	pub fn functions(cg *mut CodegenState, new_cap usize) {
		let raw [*]mut u8 = front.aosoa.arena_mem.alloc(
			&cg.sema.aosoa.arena,
			new_cap * @of.size(usize)
		) cast [*]mut u8;
		std.mem.set(raw, 0, new_cap * @of.size(usize));
		let buckets [*]mut usize = raw cast [*]mut usize;
		let mask = new_cap - 1;
		for let mut i usize = 0; i < cg.functions.len; i += 1 {
			let mut idx usize =
				(std.hash.fnv.v1a.bits32.hash(cg.functions.data[i].name) cast usize) & mask;
			for buckets[idx] != 0 {
				idx = (idx + 1) & mask;
			}
			buckets[idx] = i + 1;
		}
		cg.fn_buckets = buckets;
		cg.fn_bucket_cap = new_cap;
	}
}

/// Codegen state slot insertion.
pub mod add {
	/// Slot insertion helpers.
	pub mod slot {
		/// Appends `gs` to `cg.globals` and indexes it for O(1) lookup.
		pub fn global(cg *mut CodegenState, gs GlobalSlot) {
			let slot_idx = cg.globals.len;
			let _ = cg.globals.push(&cg.sema.aosoa.arena, gs);
			if cg.glob_bucket_cap == 0 || (cg.globals.len * 2) > cg.glob_bucket_cap {
				let new_cap usize = if cg.glob_bucket_cap == 0 {
					128
				} else {
					cg.glob_bucket_cap * 2
				};
				rehash.globals(cg, new_cap);
				return;
			}
			let gb ?[*]mut usize = cg.glob_buckets;
			if gb != null {
				let mask = cg.glob_bucket_cap - 1;
				let mut idx usize = (std.hash.fnv.v1a.bits32.hash(gs.name) cast usize) & mask;
				for gb[idx] != 0 {
					idx = (idx + 1) & mask;
				}
				gb[idx] = slot_idx + 1;
			}
		}

		/// Appends `fs` to `cg.functions` and indexes it for O(1) lookup.
		pub fn function(cg *mut CodegenState, fs FnSlot) {
			let slot_idx = cg.functions.len;
			let _ = cg.functions.push(&cg.sema.aosoa.arena, fs);
			if cg.fn_bucket_cap == 0 || (cg.functions.len * 2) > cg.fn_bucket_cap {
				let new_cap usize = if cg.fn_bucket_cap == 0 {
					256
				} else {
					cg.fn_bucket_cap * 2
				};
				rehash.functions(cg, new_cap);
				return;
			}
			let fb ?[*]mut usize = cg.fn_buckets;
			if fb != null {
				let mask = cg.fn_bucket_cap - 1;
				let mut idx usize = (std.hash.fnv.v1a.bits32.hash(fs.name) cast usize) & mask;
				for fb[idx] != 0 {
					idx = (idx + 1) & mask;
				}
				fb[idx] = slot_idx + 1;
			}
		}
	}
}

/// Executes `emit_global_string`.
pub fn emit_global_string(cg *mut CodegenState, text []u8) bind.llvm.core.Value {
	let arr_ty bind.llvm.core.Type = bind.llvm.core.type.array(
		bind.llvm.core.type.int8(&cg.lc.ctx),
		(text.len + 1) cast u64
	);
	let mut gv bind.llvm.core.Value = bind.llvm.core.add.global(&cg.lc.mod_ref, arr_ty, c".str");
	let cstr_val bind.llvm.core.Value = bind.llvm.core.constant.string(
		&cg.lc.ctx,
		if text.len > 0 { text.ptr } else { c"" },
		text.len,
		false
	);
	bind.llvm.core.set.initializer(&gv, cstr_val);
	bind.llvm.core.set.global_constant(&gv, true);
	bind.llvm.core.set.linkage(&gv, bind.llvm.Linkage.Private);
	gv
}

/// Returns the length of the active macro's variadic pack.
pub fn macro_pack_len(cg *CodegenState) usize {
	let frame ?*MacroFrame = cg.macro_frame;
	if frame != null {
		return (frame.args.len cast usize) -| frame.fixed;
	}
	0
}

/// Executes `expr_type` (expr type).
pub fn expr_type(
	cg *CodegenState,
	e front.aosoa.ExprId,
	expected ?*mut middle.types.StType
) *mut middle.types.StType {
	let a *front.aosoa.AoSoAContext = cg.sema.aosoa;
	if e.is_valid() {
		let est ?*opaque = a.expr_sema_ty(e);
		if est != null {
			return (est mutcast) cast *mut middle.types.StType;
		}
		let esy ?*opaque = a.expr_sema_sym(e);
		if esy != null {
			let sym = esy cast *middle.symbol.Symbol;
			let ty ?*mut middle.types.StType = sym.ty;
			if ty != null {
				return ty;
			}
		}
	}
	if expected != null {
		return expected;
	}
	cg.sema.tx.unit_t
}
