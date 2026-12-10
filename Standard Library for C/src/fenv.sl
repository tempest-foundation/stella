mod fenv;
import "types.sl";

mod fe {
	pub const let ALL_EXCEPT u32 = 0x3d;
	pub const let TONEAREST types.int = 0x000;
	pub const let DOWNWARD types.int = 0x400;
	pub const let UPWARD types.int = 0x800;
	pub const let TOWARDZERO types.int = 0xc00;
}

$mem.repr(c)
struct Fenv {
	excepts u32,
	round types.int
}

let mut g_excepts u32 = 0;
let mut g_round types.int = fe.TONEAREST;

fn valid_round(r types.int) bool {
	r == fe.TONEAREST || r == fe.DOWNWARD || r == fe.UPWARD || r == fe.TOWARDZERO
}

/// Clears the supported floating-point exceptions specified by `excepts`.
$[fn.abi(c), link.name]
export fn feclearexcept(excepts types.int) types.int {
	g_excepts &= ~((excepts cast u32) & fe.ALL_EXCEPT);
	0
}

/// Stores the current state of `excepts` into `*flagp`.
$[fn.abi(c), link.name]
export fn fegetexceptflag(flagp *mut u32, excepts types.int) types.int {
	*flagp = g_excepts & ((excepts cast u32) & fe.ALL_EXCEPT);
	0
}

/// Raises the supported floating-point exceptions specified by `excepts`.
$[fn.abi(c), link.name]
export fn feraiseexcept(excepts types.int) types.int {
	g_excepts |= (excepts cast u32) & fe.ALL_EXCEPT;
	0
}

/// Sets the exception flags specified by `excepts` without trapping.
$[fn.abi(c), link.name]
export fn fesetexcept(excepts types.int) types.int {
	g_excepts |= (excepts cast u32) & fe.ALL_EXCEPT;
	0
}

/// Restores the exception flags specified by `excepts` from `*flagp`.
$[fn.abi(c), link.name]
export fn fesetexceptflag(flagp *u32, excepts types.int) types.int {
	let mask = (excepts cast u32) & fe.ALL_EXCEPT;
	g_excepts = (g_excepts & ~mask) | (*flagp & mask);
	0
}

/// Returns the currently set exception flags among `excepts`.
$[fn.abi(c), link.name]
export fn fetestexcept(excepts types.int) types.int {
	(g_excepts & ((excepts cast u32) & fe.ALL_EXCEPT)) cast _
}

/// Tests the exception flags in `*flagp` against `excepts`.
$[fn.abi(c), link.name]
export fn fetestexceptflag(flagp *u32, excepts types.int) types.int {
	((*flagp) & ((excepts cast u32) & fe.ALL_EXCEPT)) cast _
}

/// Returns the current rounding direction.
$[fn.abi(c), link.name]
export fn fegetround() types.int { g_round }

/// Sets the current rounding direction.
$[fn.abi(c), link.name]
export fn fesetround(round types.int) types.int {
	if !valid_round(round) {
		return -1;
	}
	g_round = round;
	0
}

/// Saves the current floating-point environment into `*envp`.
$[fn.abi(c), link.name]
export fn fegetenv(envp *mut Fenv) types.int {
	envp.excepts = g_excepts;
	envp.round = g_round;
	0
}

/// Saves the current environment into `*envp` and clears all exceptions.
$[fn.abi(c), link.name]
export fn feholdexcept(envp *mut Fenv) types.int {
	envp.excepts = g_excepts;
	envp.round = g_round;
	g_excepts = 0;
	0
}

/// Establishes the floating-point environment stored in `*envp`.
$[fn.abi(c), link.name]
export fn fesetenv(envp *Fenv) types.int {
	if !valid_round(envp.round) {
		return -1;
	}
	g_excepts = envp.excepts & fe.ALL_EXCEPT;
	g_round = envp.round;
	0
}

/// Saves current exceptions, restores `*envp`, and re-raises saved exceptions.
$[fn.abi(c), link.name]
export fn feupdateenv(envp *Fenv) types.int {
	let saved = g_excepts;
	if fesetenv(envp) != 0 {
		return -1;
	}
	g_excepts |= saved;
	0
}
