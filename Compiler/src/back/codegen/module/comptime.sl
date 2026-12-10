mod back.codegen.module;
import "back/codegen/expressions.sl";
import "front/aosoa.sl";
import "llvm/core.sl";
import "middle/sema/validation.sl";
import "middle/types.sl";

/// Evaluates a pure global initializer at compile time into an LLVM constant.
pub fn eval_global_init_const(
	cg *mut back.codegen.expressions.CodegenState,
	e front.aosoa.ExprId,
	st_ty *mut middle.types.StType
) bind.llvm.core.Value {
	let cv middle.sema.validation.CtVal = middle.sema.validation.ct.eval.expr(
		cg.sema,
		e,
		null,
		st_ty,
		0
	);
	if cv.kind == middle.sema.validation.CtKind.Invalid {
		return back.codegen.expressions.empty_ll.val();
	}
	back.codegen.expressions.ct_to_llvm_const(cg, &cv, st_ty)
}
