mod back.llvm_ctx;
import "driver/cli.sl";
import "driver/paths.sl";
import "front/aosoa.sl";
import "front/log.sl";
import "llvm/analysis.sl";
import "llvm/bitcode.sl";
import "llvm/core.sl";
import "llvm/ir.sl";
import "llvm/llvm.sl";
import "llvm/target.sl";
import "std/str.sl";

fn report_llvm_failure(
	state *mut front.log.DiagState,
	code front.log.DiagCode,
	message []u8,
	context []u8,
	detail ?[*]u8,
	help []u8
) {
	let empty = front.log.SourceLoc.empty();
	let mut notes [2]front.log.RelatedNote = [
		front.log.RelatedNote.at(context, empty),
		front.log.RelatedNote.at("", empty)
	];
	let mut count usize = 1;
	if detail != null {
		let explanation []u8 = std.str.c.from(detail);
		if explanation.len > 0 {
			notes[1] = front.log.RelatedNote.at(explanation, empty);
			count += 1;
		}
	}
	let mut diag front.log.Diagnostic = front.log.Diagnostic.make(
		.Error,
		code,
		message,
		front.log.SourceSpan.at(empty)
	);
	diag.related = notes[0..count];
	diag.help = help;
	front.log.emit(state, diag);
}

/// Represents the `LLVMCtx` data structure.
pub struct LLVMCtx {
	/// Arena for LLVM input strings retained for this compilation.
	pub arena *mut front.aosoa.NodeArena,
	/// Stores the `diag` field (diag).
	pub diag *mut front.log.DiagState,
	/// Stores the `ctx` field (ctx).
	pub ctx bind.llvm.core.Context,
	/// Stores the `mod_ref` field (mod ref).
	pub mod_ref bind.llvm.core.Module,
	/// Stores the `builder` field (builder).
	pub builder bind.llvm.ir.Builder,
	/// Stores the `tm` field (tm).
	pub tm bind.llvm.target.TargetMachine,
	/// Stores the `td` field (td).
	pub td bind.llvm.target.TargetData,
	/// Stores the `opt_base` field (opt base).
	pub opt_base driver.cli.OptBase
}

mod map {
	pub fn opt_base(opt driver.cli.OptBase) bind.llvm.CodeGenOptLevel {
		match opt {
			.None => return bind.llvm.CodeGenOptLevel.None,
			.PerfLow => return bind.llvm.CodeGenOptLevel.Less,
			.PerfMedium | .SizeCompact | .SizeMinimal => {
				return bind.llvm.CodeGenOptLevel.Default;
			}
			.PerfHigh => return bind.llvm.CodeGenOptLevel.Aggressive
		}
	}

	pub fn reloc(r driver.cli.RelocModel) bind.llvm.RelocMode {
		match r {
			.Static => return bind.llvm.RelocMode.Static,
			.Pic => return bind.llvm.RelocMode.PIC
		}
	}

	pub fn code_model(cm driver.cli.CodeModel) bind.llvm.CodeModel {
		match cm {
			.Tiny => return bind.llvm.CodeModel.Tiny,
			.Small => return bind.llvm.CodeModel.Small,
			.Kernel => return bind.llvm.CodeModel.Kernel,
			.Medium => return bind.llvm.CodeModel.Medium,
			.Large => return bind.llvm.CodeModel.Large
		}
	}
}

impl LLVMCtx {
	/// Initializes `out` for the requested target and reports failure through `diag`.
	pub fn init(
		arena *mut front.aosoa.NodeArena,
		diag *mut front.log.DiagState,
		mod_name []u8,
		triple []u8,
		cpu []u8,
		opt_base driver.cli.OptBase,
		reloc driver.cli.RelocModel,
		code_model driver.cli.CodeModel,
		out *mut Self
	) bool {
		bind.llvm.target.host.init_all();

		let ctriple [*]u8 = if triple.len > 0 {
			driver.paths.to_cstr(arena, triple)
		} else {
			bind.llvm.target.host.triple.default()
		};
		defer {
			if triple.len == 0 {
				bind.llvm.core.module.dispose_message(ctriple);
			}
		}

		let mut target bind.llvm.target.Target;
		let mut err_msg ?[*]u8 = null;
		if bind.llvm.target.discover.from.triple(ctriple, &target, &err_msg) != 0 {
			report_llvm_failure(
				diag,
				.TargetUnsupported,
				"unsupported target triple",
				std.str.c.from(ctriple),
				err_msg,
				"pass a supported target triple with --tar.triple"
			);
			if err_msg != null {
				bind.llvm.core.module.dispose_message(err_msg);
			}
			return false;
		}

		let native_cpu bool = std.str.eq(cpu, "native");
		let ccpu [*]u8 = if native_cpu {
			bind.llvm.target.host.cpu.name()
		} else if cpu.len > 0 && !std.str.eq(cpu, "generic") && !std.str.eq(cpu, "cpu") {
			driver.paths.to_cstr(arena, cpu)
		} else {
			c"generic"
		};
		defer {
			if native_cpu {
				bind.llvm.core.module.dispose_message(ccpu);
			}
		}

		let machine ?*opaque = bind.llvm.target.machine.create(
			&target,
			ctriple,
			ccpu,
			c"",
			map.opt_base(opt_base),
			map.reloc(reloc),
			map.code_model(code_model)
		);
		if machine == null {
			report_llvm_failure(
				diag,
				.BackendInit,
				"could not initialize LLVM for this target",
				std.str.c.from(ctriple),
				null,
				"check the target triple and CPU selection"
			);
			return false;
		}

		let ctx = bind.llvm.core.context.create();
		let cname [*]u8 = driver.paths.to_cstr(arena, mod_name);
		let mut mod_ref = bind.llvm.core.module.create(cname, &ctx);
		let tm = bind.llvm.target.wrap.machine(machine);
		let td = bind.llvm.target.machine.data_layout(&tm);
		bind.llvm.core.set.target(&mod_ref, ctriple);
		bind.llvm.target.data.set_module(&mod_ref, &td);

		*out = .{
			arena = arena,
			diag = diag,
			ctx = ctx,
			mod_ref = mod_ref,
			builder = bind.llvm.ir.builder.create(&ctx),
			tm = tm,
			td = td,
			opt_base = opt_base
		};
		true
	}
}

/// LLVM module verification and optimization.
pub mod module {
	/// Executes `optimize` (optimize module).
	pub fn optimize(lc *mut LLVMCtx) bool {
		let mut passes [*]u8 = c"default<O0>";
		match lc.opt_base {
			.None => { passes = c"globaldce"; }
			.PerfLow => { passes = c"default<O1>"; }
			.PerfMedium | .SizeCompact | .SizeMinimal => { passes = c"default<O2>"; }
			.PerfHigh => { passes = c"default<O3>"; }
		}
		let mut msg ?*mut u8 = null;
		if bind.llvm.target.passes.run(&lc.mod_ref, passes, &lc.tm, &msg) != 0 {
			if msg != null {
				front.log.report(
					lc.diag,
					front.log.Level.Error,
					front.log.SourceLoc.empty(),
					std.str.c.from(msg cast [*]u8),
					front.log.DiagCode.CodegenFailure
				);
				bind.llvm.target.passes.dispose_error_message(msg);
			}
			return false;
		}
		true
	}

	/// Executes `verify` (verify module).
	pub fn verify(lc *mut LLVMCtx) bool {
		let mut err_msg ?[*]u8 = null;
		if bind.llvm.analysis.verify.module(
			&lc.mod_ref,
			bind.llvm.VerifierFailureAction.ReturnStatus,
			&err_msg
		)
			!= 0 {
			if err_msg != null {
				front.log.report(
					lc.diag,
					front.log.Level.Error,
					front.log.SourceLoc.empty(),
					std.str.c.from(err_msg),
					front.log.DiagCode.CodegenFailure
				);
				bind.llvm.core.module.dispose_message(err_msg);
			} else {
				front.log.report(
					lc.diag,
					front.log.Level.Error,
					front.log.SourceLoc.empty(),
					"LLVM module verification failed",
					front.log.DiagCode.CodegenFailure
				);
			}
			return false;
		}
		true
	}
}

/// Target attribute application on all functions in the module.
pub fn apply_target_attrs(lc *mut LLVMCtx, cpu []u8) {
	let tm_cpu [*]u8 = bind.llvm.target.machine.cpu(&lc.tm);
	let tm_feats [*]u8 = if std.str.eq(cpu, "native") {
		bind.llvm.target.host.cpu.features()
	} else {
		bind.llvm.target.machine.feature_string(&lc.tm)
	};
	let nw_kind u32 = bind.llvm.core.enum_attr_kind(c"nounwind", 8);
	let nw_attr *opaque = bind.llvm.core.create.attr.enum_kind(&lc.ctx, nw_kind, 0);
	let mut size_attr ?*opaque = null;
	if lc.opt_base == driver.cli.OptBase.SizeCompact {
		let os_kind u32 = bind.llvm.core.enum_attr_kind(c"optsize", 7);
		if os_kind != 0 {
			size_attr = bind.llvm.core.create.attr.enum_kind(&lc.ctx, os_kind, 0);
		}
	} else if lc.opt_base == driver.cli.OptBase.SizeMinimal {
		let ms_kind u32 = bind.llvm.core.enum_attr_kind(c"minsize", 7);
		if ms_kind != 0 {
			size_attr = bind.llvm.core.create.attr.enum_kind(&lc.ctx, ms_kind, 0);
		}
	}
	let mut fn_handle ?*opaque = bind.llvm.core.first.function(&lc.mod_ref);
	for {
		let handle ?*opaque = fn_handle;
		if handle == null {
			break;
		}
		let fn_val = bind.llvm.core.wrap.value(handle);
		bind.llvm.core.add.attr.target_dependent_fn(fn_val, c"no-builtins", c"");
		bind.llvm.core.add.attr.fn_at_index(fn_val, (~(0 cast u32)), nw_attr);
		if size_attr != null {
			bind.llvm.core.add.attr.fn_at_index(fn_val, (~(0 cast u32)), size_attr);
		}
		if tm_cpu[0] != 0 {
			bind.llvm.core.add.attr.target_dependent_fn(fn_val, c"target-cpu", tm_cpu);
		}
		if tm_feats[0] != 0 {
			bind.llvm.core.add.attr.target_dependent_fn(fn_val, c"target-features", tm_feats);
		}
		fn_handle = bind.llvm.core.fn_iter.next(fn_val);
	}
	bind.llvm.core.module.dispose_message(tm_cpu);
	bind.llvm.core.module.dispose_message(tm_feats);
}

/// Output emitters for LLVM IR, object files, and bitcode.
pub mod emit {
	/// Writes the module's textual LLVM IR to `path`.
	pub fn ir(lc *mut LLVMCtx, path []u8) bool {
		let cpath [*]u8 = driver.paths.to_cstr(lc.arena, path);
		let mut err_msg ?[*]u8 = null;
		let rc = bind.llvm.core.print.to.file(&lc.mod_ref, cpath, &err_msg);
		if rc != 0 {
			report_llvm_failure(
				lc.diag,
				.EmitFailed,
				"could not write LLVM IR to this path",
				path,
				err_msg,
				"choose a file path in an existing, writable directory"
			);
			if err_msg != null {
				bind.llvm.core.module.dispose_message(err_msg);
			}
			return false;
		}
		true
	}

	/// Emits a native object file for the module to `path`.
	pub fn obj(lc *mut LLVMCtx, path []u8) bool {
		let cpath [*]u8 = driver.paths.to_cstr(lc.arena, path);
		let mut err_msg ?[*]u8 = null;
		let rc i32 = bind.llvm.target.machine.emit_to_file(
			&lc.tm,
			&lc.mod_ref,
			cpath,
			bind.llvm.CodeGenFileType.Object,
			&err_msg
		);
		if rc != 0 {
			report_llvm_failure(
				lc.diag,
				.EmitFailed,
				"could not emit an object file to this path",
				path,
				err_msg,
				"check the output path and the selected target"
			);
			if err_msg != null {
				bind.llvm.core.module.dispose_message(err_msg);
			}
			return false;
		}
		true
	}

	/// Writes LLVM bitcode for the module to `path`.
	pub fn bc(lc *mut LLVMCtx, path []u8) bool {
		let cpath [*]u8 = driver.paths.to_cstr(lc.arena, path);
		let rc = bind.llvm.bitcode.write.to.file(&lc.mod_ref, cpath);
		if rc != 0 {
			report_llvm_failure(
				lc.diag,
				.EmitFailed,
				"could not write LLVM bitcode to this path",
				path,
				null,
				"choose a file path in an existing, writable directory"
			);
			return false;
		}
		true
	}
}

impl LLVMCtx {
	/// Disposes all LLVM handles owned by this `LLVMCtx`.
	pub fn dispose(self *mut Self) {
		bind.llvm.dispose(&self.td);
		bind.llvm.dispose(&self.tm);
		bind.llvm.dispose(&self.builder);
		bind.llvm.dispose(&self.mod_ref);
		bind.llvm.dispose(&self.ctx);
	}
}
