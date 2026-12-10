mod front.log;
import "std/env.sl";
import "std/io.sl";
import "std/mem.sl";
import "std/str.sl";

/// Source position pointing to a file, line, column, and token length.
pub struct SourceLoc {
	/// Path of the source file.
	pub file []u8,
	/// 1-based line number (`0` when synthetic or unknown).
	pub line i32,
	/// 1-based column number (`0` when synthetic or unknown).
	pub column i32,
	/// Span length in bytes.
	pub length i32
}

impl SourceLoc {
	/// Returns an empty synthetic `SourceLoc`.
	pub fn empty() SourceLoc {
		.{ file = "", line = 0, column = 0, length = 0 }
	}

	/// Constructs a `SourceLoc` from file path, line, column, and length.
	pub fn make(file []u8, line i32, column i32, length i32) SourceLoc {
		.{ file = file, line = line, column = column, length = length }
	}
}

/// Half-open source range defined by start and end locations.
pub struct SourceSpan {
	/// Inclusive start location.
	pub start SourceLoc,
	/// Exclusive end location.
	pub end SourceLoc
}

impl SourceSpan {
	/// Creates a zero-width range for an insertion.
	pub fn at(loc SourceLoc) SourceSpan {
		.{ start = loc, end = loc }
	}

	/// Creates a single-token `SourceSpan` from `loc`.
	pub fn from_loc(loc SourceLoc) SourceSpan {
		let len i32 = if loc.length > 0 { loc.length } else { 1 };
		let end_loc SourceLoc = .{
			file = loc.file,
			line = loc.line,
			column = loc.column + len,
			length = 0
		};
		.{ start = loc, end = end_loc }
	}
}

/// Severity level of a compiler diagnostic.
pub enum Level u8 {
	Note,
	Error,
	Warning,
	Help
}

/// Compiler phase that originated a diagnostic.
pub enum Phase u8 {
	Cli,
	Lexer,
	Parser,
	Resolver,
	Semantic,
	Codegen,
	Backend,
	Linker,
	Compiler
}

/// Stable diagnostic identifier across all compiler phases.
pub enum DiagCode u16 {
	ErrorLimit,

	// Lexer
	LexInvalidCharacter,
	LexUnknownBuiltin,
	LexInvalidNumber,
	LexUnterminatedString,
	LexUnterminatedChar,

	// Parser
	ParseExpectedToken,
	ParseUnexpectedToken,
	ParseModuleHeader,

	// Resolver
	ModuleRead,
	ModuleNotFound,
	ModuleRoot,
	SourceNotFound,

	// Semantic
	TypeMismatch,
	UndefinedName,
	UndefinedType,
	UnknownMember,
	PrivateMember,
	InvalidAttribute,
	DiscardedReturnValue,
	InvalidRange,
	InvalidControlFlow,
	InvalidAssignment,
	ImmutableAssignment,
	DuplicateDeclaration,
	LayoutMismatch,
	GenericConstraint,
	GenericTypeSet,
	TypeBindingCycle,
	InvalidCall,
	InvalidSelf,
	OrphanRule,
	DuplicateImpl,
	TraitMissingMethod,
	TraitSignatureMismatch,
	TraitUnknownMethod,
	InvalidExpression,
	OutOfBounds,
	IntegerOverflow,
	DivisionByZero,
	InvalidConstant,
	InvalidDeclaration,
	CompileError,

	// Backend / Codegen
	CodegenFailure,
	EmitFailed,
	EmitTemp,
	BackendInit,
	TargetUnsupported,
	TargetCpu,
	TargetSysroot,

	// Linker
	LinkFailed,
	LinkCommand,
	LinkTemp,

	// CLI
	CliInvalidOption,
	CliMissingInput,
	InputRead,
	OutputPathCollision,
	DepfilePathCollision,
	DepfileWrite,
	ModuleCompile,
	RuntimeNotFound,

	// Warnings
	NumericOverflow,
	UnusedName,
	LinkFallback,
	WarningGeneral,

	// Notes
	Note,
	Count
}

/// Output format for emitted diagnostics.
pub enum Format u8 {
	Human,
	Json
}

/// Terminal color policy for diagnostic output.
pub enum Color u8 {
	Auto,
	Always,
	Never
}

/// An explanation attached to a diagnostic, optionally pointing to source.
pub struct RelatedNote {
	/// Explanation shown next to the related range.
	pub message []u8,
	/// The related source range, or an empty range for a text-only note.
	pub span SourceSpan
}

impl RelatedNote {
	/// Creates a note from a source location.
	pub fn at(message []u8, loc SourceLoc) RelatedNote {
		.{ message = message, span = SourceSpan.from_loc(loc) }
	}
}

/// How confidently a suggestion can be applied automatically.
pub enum Applicability u8 {
	MachineApplicable,
	MaybeIncorrect
}

/// Replaces a half-open source range with text, which may be empty for a deletion.
pub struct SourceEdit {
	/// Range replaced by this edit.
	pub span SourceSpan,
	/// Replacement text.
	pub replacement []u8
}

/// An independent suggestion whose edits must be applied together.
pub struct Suggestion {
	/// Human-readable description of the change.
	pub message []u8,
	/// Whether the suggestion is safe to apply mechanically.
	pub applicability Applicability,
	/// The complete set of edits for this suggestion.
	pub edits []SourceEdit
}

/// A diagnostic with any number of related notes and suggestions.
pub struct Diagnostic {
	/// Severity level.
	pub level Level,
	/// Structured diagnostic code.
	pub code DiagCode,
	/// Optional override code string.
	pub custom_code []u8,
	/// Primary diagnostic message.
	pub message []u8,
	/// Primary source span to highlight.
	pub primary SourceSpan,
	/// Optional help text.
	pub help []u8,
	/// Related explanations in display order.
	pub related []RelatedNote,
	/// Independent suggestions in display order.
	pub suggestions []Suggestion,
	/// Compiler phase associated with this diagnostic.
	pub phase Phase
}

struct RegisteredSource {
	path []u8,
	content []u8
}

/// Mutable diagnostic collector and source registry for a compilation.
pub struct DiagState {
	/// Selected output format.
	pub format Format,
	/// Selected ANSI color mode.
	pub color Color,
	/// Maximum number of errors before suppressing further errors.
	pub error_limit i32,
	/// Total errors emitted so far.
	pub error_count i32,
	/// Total warnings emitted so far.
	pub warning_count i32,
	/// Whether warnings are promoted to errors.
	pub warn_error bool,
	/// Number of diagnostics suppressed after hitting `error_limit`.
	pub suppressed_count i32,
	/// Whether the error-limit notice has already been emitted.
	pub limit_reported bool,
	/// Active source file path used as fallback context.
	pub current_file []u8,
	/// Registered source buffers for snippet rendering.
	pub sources ?[*]mut RegisteredSource,
	/// Number of registered source buffers.
	pub sources_len usize,
	/// Capacity of `sources`.
	pub sources_cap usize
}

impl DiagState {
	/// Initializes a fresh `DiagState`.
	pub fn init() DiagState {
		.{
			format = .Human,
			color = .Auto,
			error_limit = 20,
			error_count = 0,
			warning_count = 0,
			warn_error = false,
			suppressed_count = 0,
			limit_reported = false,
			current_file = "",
			sources = null,
			sources_len = 0,
			sources_cap = 0
		}
	}
}

/// Helper functions for `Level` values.
pub mod level {
	/// Returns the lowercase string name of `lvl`.
	pub fn name(lvl Level) []u8 {
		match lvl {
			.Note => "note",
			.Error => "error",
			.Warning => "warning",
			.Help => "help"
		}
	}
}

/// Helper functions for `Phase` values.
pub mod phase {
	/// Returns the lowercase string name of `p`.
	pub fn as_str(p Phase) []u8 {
		match p {
			.Cli => "cli",
			.Lexer => "lexer",
			.Parser => "parser",
			.Resolver => "resolver",
			.Semantic => "semantic",
			.Codegen => "codegen",
			.Backend => "backend",
			.Linker => "linker",
			.Compiler => "compiler"
		}
	}
}

/// Helper functions for `DiagCode` values.
pub mod code {
	/// Returns the stable error/warning code string for `c`.
	pub fn as_str(c DiagCode) []u8 {
		match c {
			.ErrorLimit => "E_ERROR_LIMIT",
			.LexInvalidCharacter => "E_LEX_INVALID_CHARACTER",
			.LexUnknownBuiltin => "E_LEX_UNKNOWN_BUILTIN",
			.LexInvalidNumber => "E_LEX_INVALID_NUMBER",
			.LexUnterminatedString => "E_LEX_UNTERMINATED_STRING",
			.LexUnterminatedChar => "E_LEX_UNTERMINATED_CHAR",
			.ParseExpectedToken => "E_PARSE_EXPECTED_TOKEN",
			.ParseModuleHeader => "E_PARSE_MODULE_HEADER",
			.ModuleRead => "E_MODULE_READ",
			.ModuleNotFound => "E_MODULE_NOT_FOUND",
			.ModuleRoot => "E_MODULE_ROOT",
			.SourceNotFound => "E_SOURCE_NOT_FOUND",
			.TypeMismatch => "E_TYPE_MISMATCH",
			.UndefinedName => "E_UNDEFINED_NAME",
			.UndefinedType => "E_UNDEFINED_TYPE",
			.UnknownMember => "E_UNKNOWN_MEMBER",
			.PrivateMember => "E_PRIVATE_MEMBER",
			.InvalidAttribute => "E_INVALID_ATTRIBUTE",
			.DiscardedReturnValue => "E_DISCARDED_RETURN_VALUE",
			.InvalidRange => "E_INVALID_RANGE",
			.InvalidControlFlow => "E_INVALID_CONTROL_FLOW",
			.InvalidAssignment => "E_INVALID_ASSIGNMENT",
			.ImmutableAssignment => "E_IMMUTABLE_ASSIGNMENT",
			.DuplicateDeclaration => "E_DUPLICATE_DECLARATION",
			.LayoutMismatch => "E_LAYOUT_MISMATCH",
			.GenericConstraint => "E_GENERIC_CONSTRAINT",
			.GenericTypeSet => "E_GENERIC_TYPE_SET",
			.TypeBindingCycle => "E_TYPE_BINDING_CYCLE",
			.InvalidCall => "E_INVALID_CALL",
			.CodegenFailure => "E_CODEGEN_FAILURE",
			.EmitFailed => "E_EMIT_FAILED",
			.EmitTemp => "E_EMIT_TEMP",
			.BackendInit => "E_BACKEND_INIT",
			.TargetUnsupported => "E_TARGET_UNSUPPORTED",
			.TargetCpu => "E_TARGET_CPU",
			.TargetSysroot => "E_TARGET_SYSROOT",
			.LinkFailed => "E_LINK_FAILED",
			.LinkCommand => "E_LINK_COMMAND",
			.LinkTemp => "E_LINK_TEMP",
			.CliInvalidOption => "E_CLI_INVALID_OPTION",
			.CliMissingInput => "E_CLI_MISSING_INPUT",
			.InputRead => "E_INPUT_READ",
			.OutputPathCollision => "E_OUTPUT_PATH_COLLISION",
			.DepfilePathCollision => "E_DEPFILE_PATH_COLLISION",
			.DepfileWrite => "E_DEPFILE_WRITE",
			.ModuleCompile => "E_MODULE_COMPILE",
			.RuntimeNotFound => "E_RUNTIME_NOT_FOUND",
			.NumericOverflow => "W_NUMERIC_OVERFLOW",
			.UnusedName => "W_UNUSED_NAME",
			.LinkFallback => "W_LINK_FALLBACK",
			.WarningGeneral => "W_GENERAL",
			.Note => "N_NOTE",
			.InvalidSelf => "E_INVALID_SELF",
			.OrphanRule => "E_ORPHAN_RULE",
			.DuplicateImpl => "E_DUPLICATE_IMPL",
			.TraitMissingMethod => "E_TRAIT_MISSING_METHOD",
			.TraitSignatureMismatch => "E_TRAIT_SIGNATURE_MISMATCH",
			.TraitUnknownMethod => "E_TRAIT_UNKNOWN_METHOD",
			.InvalidExpression => "E_INVALID_EXPR",
			.OutOfBounds => "E_OUT_OF_BOUNDS",
			.IntegerOverflow => "E_INTEGER_OVERFLOW",
			.DivisionByZero => "E_DIVISION_BY_ZERO",
			.InvalidConstant => "E_INVALID_CONSTANT",
			.InvalidDeclaration => "E_INVALID_DECLARATION",
			.CompileError => "E_COMPILE_ERROR",
			.ParseUnexpectedToken => "E_PARSE_UNEXPECTED_TOKEN",
			.Count => ""
		}
	}

	/// Looks up an explanation by its stable diagnostic identifier.
	pub fn explain(name []u8) []u8 {
		for let mut value u16 = 0; value < (DiagCode.Count cast u16); value += 1 {
			let candidate = value cast DiagCode;
			if std.str.eq(name, as_str(candidate)) {
				return explanation(candidate);
			}
		}
		""
	}

	fn explanation(c DiagCode) []u8 {
		match c {
			.ErrorLimit =>
				"Compilation stopped because the maximum number of errors was reached.\n\nCause:\n  The compiler limits emitted errors (20 by default) to avoid cascading\n  noise from earlier syntax or type failures.\n\nFix:\n  - Fix the earliest reported errors first; later ones often disappear.\n  - Increase or adjust the limit with `--diag.error-limit=<n>`.",
			.LexInvalidCharacter =>
				"The lexer encountered an unexpected character or malformed sigil.\n\nCause:\n  A character outside Stella's lexical grammar appeared in source text, or a\n  prefix sigil such as `@` or `#` was not followed by an identifier.\n\nFix:\n  Remove the invalid character, place it inside a string/comment if\n  intended as text, or complete the `@module` / `#flag` name.",
			.LexUnknownBuiltin =>
				"The `@` prefix was followed by an unrecognized built-in module name.\n\nCause:\n  Stella reserves `@<module>.<member>` for compiler built-in modules:\n  - `@of`:     size, align, bits, offset, len, type, name.type, name.tag, mod.entry, mod.decl, fn.params, fn.ret\n  - `@va`:     list, start, copy, end, arg\n  - `@src`:    file, line, fn/func, column, embed\n  - `@syn`:    stringify\n  - `@diag`:   warn, err\n  - `@rt`:     trap\n  - `@atomic`: load, store, swap, cas, cas_weak, fetch_add, fetch_sub, fetch_and, fetch_or, fetch_xor, fence\n\nExample:\n  let sz usize = @of.size(i32);\n  @rt.trap();\n\nFix:\n  Check the spelling after `@` and use one of the built-in modules above.",
			.LexInvalidNumber =>
				"A numeric literal has invalid syntax or overflows its literal range.\n\nCause:\n  Possible causes include:\n  - Missing digits after `0x`, `0o`, or `0b`.\n  - Consecutive or trailing `_` separators (e.g. `1__2` or `1_`).\n  - Duplicate or invalid float suffixes (`f`, `~`).\n  - Integer literal exceeding 64-bit unsigned range.\n\nFix:\n  Correct the base prefix, digit separators, suffix, or magnitude.",
			.LexUnterminatedString =>
				"A string literal reached the end of the file or line without a closing `\"`.\n\nCause:\n  A `\"` (or `c\"`) string literal was not terminated before EOF.\n\nFix:\n  Add a closing `\"`, or escape an embedded quote as `\\\"`.",
			.LexUnterminatedChar =>
				"A character literal was empty or missing its closing `'`.\n\nCause:\n  Character literals (`'a'`, `'\\n'`, `'\\x7f'`) must contain one character\n  or escape sequence enclosed in single quotes.\n\nFix:\n  Provide a valid character/escape and close it with `'`.",
			.ParseExpectedToken =>
				"The parser expected a specific token that was not found.\n\nCause:\n  A delimiter (`;`, `)`, `]`, `}`), type annotation, operator, or keyword\n  was missing or mismatched at the highlighted location.\n\nFix:\n  Check the expected token in the message and verify any matching opening\n  delimiter shown in the source context.",
			.ParseModuleHeader =>
				"The file's `mod` header is missing, malformed, or out of order.\n\nCause:\n  Every Stella source file begins with a `mod <path>;` declaration before\n  imports and top-level declarations.\n\nExample:\n  mod app.main;\n\nFix:\n  Add or complete a valid `mod <name>;` header at the top of the file.",
			.ModuleRead =>
				"An imported module file could not be read from disk.\n\nCause:\n  The file exists in resolution or was referenced by path, but opening or\n  reading its bytes failed (permissions, I/O error, or directory path).\n\nFix:\n  Verify that the path points to a readable `.sl` file.",
			.ModuleNotFound =>
				"An `import` target could not be found in any configured search root.\n\nCause:\n  The compiler searched relative to the importing file, `--src.include`\n  roots, and the standard library include directory (unless\n  `--src.no-auto-include` was passed) without finding the file.\n\nFix:\n  Check the import path spelling, or pass `--src.include=<dir>`.",
			.ModuleRoot =>
				"A module path could not be mapped to a configured source root.\n\nCause:\n  The file's location or module name is inconsistent with the configured\n  source/include roots.\n\nFix:\n  Ensure the file resides under a valid `--src.include` root or relative\n  module directory.",
			.SourceNotFound =>
				"A referenced source or embedded file could not be found.\n\nCause:\n  A source path (such as `@src.embed(\"...\")`) did not resolve to an\n  existing regular file.\n\nFix:\n  Check the path relative to the current source file and search roots.",
			.TypeMismatch =>
				"Use a value of the expected type, or make an intentional conversion with cast.\n\nCause:\n  Stella does not perform implicit narrowing, signedness, or pointer\n  conversions. The expression's type is not assignable to the expected\n  type (parameter, variable, return type, condition, or operator operand).\n\nExample:\n  let x i32 = 10;\n  let y i64 = x cast i64;  // explicit conversion required\n\nFix:\n  - Change the expression or annotation so the types match.\n  - Use `expr cast TargetType` for value conversions, `bitcast` for\n    same-width bit reinterpretation, or `mutcast` for mutability.",
			.UndefinedName =>
				"An identifier or module-qualified symbol could not be resolved.\n\nCause:\n  The name is not declared in the current scope, is private to another\n  module, or belongs to a module that has not been imported.\n\nFix:\n  - Check the spelling of the variable, function, or module path.\n  - Add the required `import \"...\";` statement.\n  - Mark cross-module symbols `pub` in their defining module.",
			.UndefinedType =>
				"A referenced type name could not be resolved in the current scope.\n\nCause:\n  The type is misspelled, not imported, private, or not a built-in type\n  (`()`, `opaque`, `never`, `bool`, `uN`, `iN`, `f16`/`f32`/`f64`, `usize`, `isize`).\n\nFix:\n  Check the type name spelling, import the module defining it, or make the\n  type declaration `pub`.",
			.UnknownMember =>
				"A field, method, enum variant, or module member does not exist on the target.\n\nCause:\n  The accessed member name is not defined on the struct, union, enum,\n  trait, or module.\n\nFix:\n  Check the member spelling and verify the receiver or enum type.",
			.PrivateMember =>
				"A private field, method, or symbol was accessed from outside its module.\n\nCause:\n  Struct/module members in Stella are private by default unless marked `pub`.\n\nFix:\n  Use a public accessor/method, or mark the member `pub` if external code\n  should access it directly.",
			.InvalidAttribute =>
				"An attribute (`$...`) has invalid placement, arguments, negation, or combination.\n\nCause:\n  The attribute is not valid on this declaration kind, received unexpected\n  arguments or `!` negation, or conflicts with another attribute.\n  Common attributes and forms:\n  - `$diag.discard` / `$!diag.discard(\"reason\")` on functions, function types, or types\n  - `$opt.inline`, `$fn.tail`, `$fn.naked` (not combinable with `$opt.inline` or `extern`)\n  - `$fn.abi(c)` / `$mem.repr(...)` / `$mem.align(N)` / `$mem.layout(...)`\n  - `$!rt.sanitize(...)`\n\nFix:\n  Review the attribute name, allowed arguments, whether `!` negation is\n  supported, and declaration restrictions.",
			.DiscardedReturnValue =>
				"A non-(), non-never return value was ignored in an expression statement.\n\nCause:\n  Stella requires call return values to be used or explicitly discarded so\n  error codes and results are not silently dropped. Even if a callee has\n  `$diag.discard`, a return type or function marked `$!diag.discard` still requires\n  handling.\n\nExample:\n  // Caller options:\n  let res = compute();\n  let _ = compute();       // explicitly discard at call site\n\n  // Callee option (if callers may ignore the result by default):\n  $diag.discard\n  pub fn compute() i32 { 0 }\n\nFix:\n  - Use the returned value in a binding, condition, or expression.\n  - Explicitly discard it at the call site with `let _ = ...;`.\n  - Or annotate the function/function-type signature with `$diag.discard` if\n    ignoring its return value should be allowed by default.",
			.InvalidRange =>
				"A range or slice expression (`a..b` / `s[a..b]`) has invalid endpoints or types.\n\nCause:\n  Range bounds must have compatible integer types and valid ordering/bounds\n  for the target slice or loop.\n\nFix:\n  Verify the start/end expressions and ensure they are valid `usize`/integer\n  values within bounds.",
			.InvalidControlFlow =>
				"Control flow violates a language rule (missing return, bad `break`/`continue`, etc.).\n\nCause:\n  Common causes include:\n  - A function with a non-`()` return type (including `never`) can reach\n    the end without returning or diverging.\n  - `break` or `continue` used outside a loop (or targeting a `const for`).\n  - Non-exhaustive `match` or unreachable `match` arm.\n\nExample:\n  fn must_ret(ok bool) i32 {\n      if !ok { @rt.trap(); }  // diverges\n      42                      // trailing expression returns 42\n  }\n\nFix:\n  - Return a value on every path (`return expr;` or a trailing expression).\n  - Diverge on failure paths (`@rt.trap()`, calling a `never` function,\n    `unreachable`, or an unconditional `for {}` without `break`).\n  - Keep `break`/`continue` inside a runtime loop.",
			.InvalidAssignment =>
				"The left-hand side of an assignment is not an assignable lvalue.\n\nCause:\n  Only storage locations (local variables, mutable globals, dereferenced\n  mutable pointers, array elements, struct fields) can be assigned to.\n\nFix:\n  Assign to a valid mutable variable, field, or dereferenced `*mut T`.",
			.ImmutableAssignment =>
				"Attempted to mutate an immutable binding, parameter, or `*T` pointer.\n\nCause:\n  Bindings (`let x`), parameters, pointers (`*T`), and slices (`[]T`) are\n  immutable by default in Stella.\n\nExample:\n  let mut count i32 = 0;\n  count += 1;\n\nFix:\n  - Declare local bindings as `let mut x`.\n  - Mark mutable parameters as `mut x T`.\n  - Use `*mut T` or `[]mut T` for mutable indirect writes (or `mutcast`\n    only when an explicit mutability cast is genuinely safe).",
			.DuplicateDeclaration =>
				"A symbol, parameter, field, variant, or method was declared more than once.\n\nCause:\n  Two declarations in the same scope or type share the same name.\n\nFix:\n  Rename one of the declarations or remove the duplicate.",
			.LayoutMismatch =>
				"A compile-time layout assertion or explicit layout constraint failed.\n\nCause:\n  The computed size, alignment, or field offset for the target ABI does\n  not match the `$mem.layout(...)` or `const` assertion.\n\nFix:\n  Adjust the struct fields, `$mem.repr(..., packed)`/`$mem.align(...)` attributes, or the\n  expected layout assertion for the active target.",
			.GenericConstraint =>
				"A generic type argument does not satisfy the parameter's trait or bound.\n\nCause:\n  The concrete type passed to a generic function or type does not\n  implement the required trait(s).\n\nFix:\n  Implement the required trait for the type, or pass a type that satisfies\n  the constraint.",
			.GenericTypeSet =>
				"A generic type argument is not in the generic parameter's allowed type set.\n\nCause:\n  The type parameter restricts arguments to a specific set of types (such\n  as `u`, `i`, `f`, or an explicit union of types).\n\nFix:\n  Supply a type permitted by the generic parameter's type set.",
			.TypeBindingCycle =>
				"A type alias, struct, or generic definition references itself without indirection.\n\nCause:\n  A value type cannot directly contain itself because its size would be\n  infinite.\n\nFix:\n  Break the cycle using a pointer (`*T`, `?*T`) or slice (`[]T`).",
			.InvalidCall =>
				"A function, macro, or built-in invocation is malformed.\n\nCause:\n  Possible causes include:\n  - Calling a non-callable expression.\n  - Wrong number or kind of arguments (including `@src.embed` / `@of.*`).\n  - Invoking a `macro` without `!` (must be `name!(...)`).\n  - Using `!` on a regular function or `@builtin` (must be `name(...)`).\n\nFix:\n  - Check the callee signature and argument count.\n  - Add `!` for macros (`foo!(...)`) or remove `!` for functions/built-ins.",
			.CodegenFailure =>
				"LLVM IR lowering failed for a validated declaration or expression.\n\nCause:\n  The backend encountered an unsupported construct, invalid inline asm,\n  or an LLVM verification failure.\n\nFix:\n  Inspect the declaration or inline assembly reported in the diagnostic.",
			.EmitFailed =>
				"The compiler failed to write the requested object, IR, or binary output.\n\nCause:\n  Writing to `--build.output` failed due to permissions, a missing parent\n  directory, or an LLVM target machine emission error.\n\nFix:\n  Check that the output directory exists and is writable.",
			.EmitTemp =>
				"The compiler could not create or write a temporary build file.\n\nCause:\n  Temporary object emission failed (permissions or disk space).\n\nFix:\n  Ensure `/tmp` (or `TMPDIR`) exists, is writable, and has free space.",
			.BackendInit =>
				"Failed to initialize the LLVM target machine for the selected target.\n\nCause:\n  The target triple, CPU, or relocation/code-model combination could not\n  be initialized by LLVM.\n\nFix:\n  Check `--tar.triple`, `--tar.cpu`, `--tar.relocation`, and\n  `--tar.code-model`.",
			.TargetUnsupported =>
				"The requested target triple is not supported by this compiler build.\n\nCause:\n  LLVM does not have a registered target for `--tar.triple`.\n\nFix:\n  Pass a valid target triple supported by this LLVM build (for example\n  `x86_64-unknown-linux-gnu` or `aarch64-unknown-linux-gnu`).",
			.TargetCpu =>
				"The CPU or tune name passed to `--tar.cpu` / `--tar.tune` is invalid.\n\nCause:\n  LLVM rejected the specified CPU/tune model for the target architecture.\n\nFix:\n  Use `generic`, `native`, or a CPU name valid for `--tar.triple`.",
			.TargetSysroot =>
				"The configured `--tar.sysroot` path is invalid or unusable.\n\nCause:\n  The directory does not exist or lacks expected target libraries/headers.\n\nFix:\n  Point `--tar.sysroot=<path>` to a valid target sysroot directory.",
			.LinkFailed =>
				"The linker failed to produce the final executable or shared artifact.\n\nCause:\n  Common causes include undefined symbols, duplicate `export` symbols,\n  missing `-l` libraries, or incompatible `--link.mode` / `--rt.start`.\n\nFix:\n  Read the linker output below the diagnostic and verify `--link.lib`,\n  `--link.mode`, and `--rt.start`.",
			.LinkCommand =>
				"The compiler could not invoke the configured linker or linker driver.\n\nCause:\n  The binary specified by `--link.driver` or `--link.program` was not\n  found on `PATH` or could not be executed.\n\nFix:\n  Install a supported linker (`ld.lld`, `clang`, `ld`) or pass an\n  explicit path via `--link.driver` / `--link.program`.",
			.LinkTemp =>
				"Failed to create or clean up temporary files needed for linking.\n\nCause:\n  Temporary directory access failed while preparing linker inputs.\n\nFix:\n  Check permissions and free space in `/tmp` or `TMPDIR`.",
			.CliInvalidOption =>
				"An invalid command-line flag, value, or flag combination was passed.\n\nCause:\n  A flag name was misspelled, a required `=<value>` was omitted, an\n  unsupported enum value was given, or an unknown diagnostic code was\n  passed to `--diag.explain`.\n\nFix:\n  Run `stellac --help` to see all valid options and accepted values.",
			.CliMissingInput =>
				"Pass the path to a Stella source file as a positional argument.\n\nCause:\n  `stellac` was invoked without an `<input.sl>` file and without\n  `--help` or `--diag.explain=<code>`.\n\nExample:\n  stellac main.sl --build.output=app\n\nFix:\n  Provide a `.sl` input file path, or run `stellac --help`.",
			.InputRead =>
				"The compiler could not open or read the primary input file.\n\nCause:\n  The `<input.sl>` path does not exist, is a directory, or lacks read\n  permissions.\n\nFix:\n  Verify the file path and permissions.",
			.OutputPathCollision =>
				"The output path (`--build.output`) collides with an input source file.\n\nCause:\n  Writing the output would overwrite a `.sl` source file.\n\nFix:\n  Choose a distinct `--build.output=<path>`.",
			.DepfilePathCollision =>
				"The dependency file path (`--emit.depfile`) collides with input or output.\n\nCause:\n  The `.d` depfile path matches an input file or `--build.output`.\n\nFix:\n  Choose a separate path for `--emit.depfile=<path>`.",
			.DepfileWrite =>
				"Failed to write the dependency file requested by `--emit.depfile`.\n\nCause:\n  The parent directory does not exist or is not writable.\n\nFix:\n  Ensure the destination directory exists and has write permissions.",
			.ModuleCompile =>
				"Compilation failed in an imported module.\n\nCause:\n  An imported `.sl` module reported one or more errors during parsing,\n  semantic analysis, or codegen.\n\nFix:\n  Inspect and fix the diagnostics reported in the imported module.",
			.RuntimeNotFound =>
				"The Stella startup runtime object/library could not be located.\n\nCause:\n  With `--rt.start=stella`, the compiler needs the target runtime\n  startup artifact, which was not found in the configured paths.\n\nFix:\n  Install the Stella runtime for the target, or use `--rt.start=crt` if\n  linking against the system C runtime.",
			.NumericOverflow =>
				"A constant numeric expression or cast overflowed the target type.\n\nCause:\n  The compile-time value lies outside the representable range of the\n  target integer or float type.\n\nFix:\n  Use a wider type (e.g. `i64`/`u64`) or adjust the constant value.",
			.UnusedName =>
				"A local binding, parameter, or private import was never used.\n\nCause:\n  The compiler warns on unused bindings and imports to help catch typos\n  and dead code.\n\nFix:\n  Use the binding/import, remove it, or prefix the name with `_` (e.g.\n  `_unused` or `let _ = ...;`) to silence the warning.",
			.LinkFallback =>
				"The compiler fell back to an alternative linker configuration.\n\nCause:\n  A requested linker or linker flag was unavailable, so a fallback was\n  selected.\n\nFix:\n  Review the warning details and install the preferred linker if needed.",
			.WarningGeneral =>
				"The compiler detected a non-fatal condition worth reviewing.\n\nCause:\n  A general warning was emitted (or triggered via `@diag.warn`).\n\nFix:\n  Review the warning message and source location. Pass `--diag.warn-error`\n  if warnings should fail the build.",
			.Note =>
				"Informational note attached to a preceding diagnostic.\n\nCause:\n  Notes provide extra context such as declaration sites, expected types,\n  or macro expansion origins.\n\nFix:\n  Read the note alongside its parent error or warning.",
			.InvalidSelf =>
				"`Self` was used outside a type definition, `trait`, or `impl` block.\n\nCause:\n  `Self` refers to the enclosing or implementing type and is only valid\n  inside a `struct`/`enum`/`union` definition, `trait` definition, or\n  `impl` block.\n\nFix:\n  Write the concrete type name directly when outside those contexts.",
			.OrphanRule =>
				"An `impl Trait for Type` violates the coherence orphan rule.\n\nCause:\n  To prevent conflicting implementations across modules, a trait `impl`\n  must be defined in the same module as either the `trait` or the target\n  type.\n\nFix:\n  Move the `impl` into the module that defines the trait or the type.",
			.DuplicateImpl =>
				"The same trait was implemented more than once for the same target type.\n\nCause:\n  Each `(Trait, Type)` pair may have at most one `impl`.\n\nFix:\n  Remove the duplicate `impl` block.",
			.TraitMissingMethod =>
				"An `impl Trait for Type` does not implement all required trait methods.\n\nCause:\n  Every method declared without a default body in the `trait` must be\n  implemented in the `impl` block.\n\nFix:\n  Add the missing method(s) with matching signatures.",
			.TraitSignatureMismatch =>
				"A method in `impl Trait for Type` does not match the trait's signature.\n\nCause:\n  The receiver (`self` / `*Self` / `*mut Self`), parameter types, or\n  return type differs from the `trait` declaration.\n\nFix:\n  Update the `impl` method signature to match the `trait`.",
			.TraitUnknownMethod =>
				"A method was declared in `impl Trait for Type` that is not in the trait.\n\nCause:\n  Only methods declared by the trait may appear inside `impl Trait for T`.\n\nFix:\n  Check the method spelling, or move extra methods into an inherent\n  `impl Type { ... }` block.",
			.InvalidExpression =>
				"A statement or non-value construct was used where a value expression is required.\n\nCause:\n  The construct at this location does not evaluate to a value.\n\nFix:\n  Provide an expression that produces a value of the expected type.",
			.OutOfBounds =>
				"An index, slice, shift count, or numeric literal is outside its valid bounds.\n\nCause:\n  An array/slice index, slice range, bit-shift amount, parameter index, or\n  integer literal exceeds the allowed range for its target type or length.\n\nFix:\n  Ensure indices are within `0..len`, slice bounds satisfy `lo <= hi <= len`,\n  shift counts are `< bit_width`, and integer literals fit in the target type.",
			.IntegerOverflow =>
				"An arithmetic operation or negation overflows the representable range of its type.\n\nCause:\n  Signed and standard integer operations in Stella disallow overflow\n  (including `MIN / -1` and `-MIN`).\n\nFix:\n  Use a wider integer type, constrain operand ranges, or use wrapping (`+%`,\n  `-%`, `*%`) or saturating (`+|`, `-|`, `*|`) operators when intended.",
			.DivisionByZero =>
				"An integer division or remainder operation has a divisor of zero.\n\nCause:\n  The right-hand operand of `/` or `%` (or `/=` / `%=`) evaluates to `0`.\n\nFix:\n  Guard the divisor against `0` before dividing or taking the remainder.",
			.InvalidConstant =>
				"A compile-time constant expression is invalid, non-constant, or cyclic.\n\nCause:\n  A `const` definition references itself circularly, or an expression\n  requiring a compile-time constant (such as an array length) could not be\n  evaluated to a valid constant.\n\nFix:\n  Break any circular `const` dependencies and use a valid compile-time\n  constant expression.",
			.InvalidDeclaration =>
				"A declaration violates a structural or modifier requirement.\n\nCause:\n  A function or type declaration is missing a required body or uses an\n  invalid combination of modifiers (for example, a generic or non-`extern`/\n  non-`export` function omitting its body).\n\nFix:\n  Provide a function body or mark the declaration `extern` / `export` as\n  appropriate.",
			.CompileError =>
				"Compilation was halted by a `@diag.err` directive or custom diagnostic.\n\nCause:\n  User or library code explicitly triggered a compile-time error via\n  `@diag.err(...)` without a more specific custom diagnostic code.\n\nFix:\n  Read the diagnostic message to see the condition that triggered `@diag.err`.",
			.ParseUnexpectedToken =>
				"The parser encountered an unexpected token in this syntactic position.\n\nCause:\n  A token appeared where no valid declaration, statement, type, or\n  expression can begin or continue.\n\nFix:\n  Check for missing semicolons, unmatched braces, or typos just before\n  the highlighted token.",
			.Count => ""
		}
	}

	/// Returns the compiler `Phase` associated with `c`.
	pub fn phase(c DiagCode) Phase {
		match c {
			.LexInvalidCharacter | .LexUnknownBuiltin | .LexInvalidNumber | .LexUnterminatedString
				| .LexUnterminatedChar => Phase.Lexer,
			.ParseExpectedToken | .ParseUnexpectedToken | .ParseModuleHeader => Phase.Parser,
			.ModuleRead | .ModuleNotFound | .ModuleRoot | .SourceNotFound => Phase.Resolver,
			.TypeMismatch | .UndefinedName | .UndefinedType | .UnknownMember | .PrivateMember
				| .InvalidAttribute | .DiscardedReturnValue | .InvalidRange
				| .InvalidControlFlow | .InvalidAssignment | .ImmutableAssignment
				| .DuplicateDeclaration
				| .LayoutMismatch | .GenericConstraint | .GenericTypeSet
				| .TypeBindingCycle | .InvalidCall | .NumericOverflow
				| .UnusedName | .InvalidSelf | .OrphanRule | .DuplicateImpl
				| .TraitMissingMethod | .TraitSignatureMismatch | .TraitUnknownMethod
				| .InvalidExpression | .OutOfBounds | .IntegerOverflow | .DivisionByZero
				| .InvalidConstant | .InvalidDeclaration | .CompileError => Phase.Semantic,
			.CodegenFailure | .EmitFailed | .EmitTemp => Phase.Codegen,
			.BackendInit | .TargetUnsupported | .TargetCpu | .TargetSysroot => Phase.Backend,
			.LinkFailed | .LinkCommand | .LinkTemp | .LinkFallback => Phase.Linker,
			.CliInvalidOption | .CliMissingInput | .InputRead | .OutputPathCollision
				| .DepfilePathCollision | .DepfileWrite | .ModuleCompile
				| .RuntimeNotFound => Phase.Cli,
			_ => Phase.Compiler
		}
	}
}

/// Resets `d` to its default state and releases any registered sources.
pub fn reset(d *mut DiagState) {
	d.format = .Human;
	d.color = .Auto;
	d.error_limit = 20;
	d.error_count = 0;
	d.warning_count = 0;
	d.warn_error = false;
	d.suppressed_count = 0;
	d.limit_reported = false;
	d.current_file = "";
	let sources ?[*]mut RegisteredSource = d.sources;
	if sources != null {
		let mut pa = std.mem.page.Allocator.init();
		pa.free(
			sources cast *u8,
			d.sources_cap * @of.size(RegisteredSource),
			@of.align(RegisteredSource)
		);
	}
	d.sources = null;
	d.sources_len = 0;
	d.sources_cap = 0;
}

/// Configures output format, color policy, and error limit on `d`.
pub fn configure(d *mut DiagState, fmt Format, col Color, err_limit i32) {
	d.format = fmt;
	d.color = col;
	d.error_limit = err_limit;
}

/// Enables or disables treating warnings as errors on `d`.
pub fn set_warn_error(d *mut DiagState, enabled bool) {
	d.warn_error = enabled;
}

/// Sets the fallback current source file path on `d`.
pub fn set_current_file(d *mut DiagState, path []u8) {
	d.current_file = path;
}

/// Returns the configured output format of `d`.
pub fn format(d *DiagState) Format {
	d.format
}

/// Returns the configured color policy of `d`.
pub fn color(d *DiagState) Color {
	d.color
}

/// Returns true if at least one error has been recorded on `d`.
pub fn has_error(d *DiagState) bool {
	d.error_count > 0
}

/// Diagnostic counters.
pub mod count {
	/// Returns the number of errors recorded on `d`.
	pub fn errors(d *DiagState) i32 {
		d.error_count
	}

	/// Returns the number of warnings recorded on `d`.
	pub fn warnings(d *DiagState) i32 {
		d.warning_count
	}
}

/// Source file registry.
pub mod source {
	/// Registers source text for `path` so diagnostics can render code snippets.
	pub fn register(d *mut DiagState, path []u8, content []u8) {
		let sources ?[*]mut RegisteredSource = d.sources;
		if sources != null {
			for let mut i usize = 0; i < d.sources_len; i += 1 {
				if std.str.eq(sources[i].path, path) {
					sources[i].content = content;
					return;
				}
			}
		}
		if d.sources_len == d.sources_cap {
			let new_cap usize = if d.sources_cap == 0 { 8 } else { d.sources_cap * 2 };
			let byte_size = new_cap * @of.size(RegisteredSource);
			let mut pa = std.mem.page.Allocator.init();
			match pa.alloc(byte_size, @of.align(RegisteredSource)) {
				.Ok(raw) => {
					let next_buf [*]mut RegisteredSource = raw cast [*]mut RegisteredSource;
					if sources != null {
						std.mem.copy(
							raw cast [*]mut u8,
							sources cast [*]u8,
							d.sources_len * @of.size(RegisteredSource)
						);
						pa.free(
							sources cast *mut u8,
							d.sources_cap * @of.size(RegisteredSource),
							@of.align(RegisteredSource)
						);
					}
					d.sources = next_buf;
					d.sources_cap = new_cap;
				}
				.Err(_) => return
			}
		}
		let storage ?[*]mut RegisteredSource = d.sources;
		if storage != null {
			storage[d.sources_len] = .{ path = path, content = content };
			d.sources_len += 1;
		}
	}

	/// Helper `find`.
	pub fn find(d *DiagState, path []u8) []u8 {
		let sources ?[*]RegisteredSource = d.sources;
		if sources == null {
			return "";
		}
		for let mut i usize = 0; i < d.sources_len; i += 1 {
			if std.str.eq(sources[i].path, path) {
				return sources[i].content;
			}
		}
		""
	}
}

fn line_text(content []u8, target_line i32) []u8 {
	if content.len == 0 || target_line <= 0 {
		return "";
	}
	let mut cur_line i32 = 1;
	let mut start usize = 0;
	let mut i usize = 0;
	for i < content.len {
		if cur_line == target_line {
			start = i;
			for i < content.len && content[i] != '\n' && content[i] != '\r' {
				i += 1;
			}
			return content[start..i];
		}
		if content[i] == '\n' {
			cur_line += 1;
		}
		i += 1;
	}
	""
}

fn count_digits(mut n i32) i32 {
	if n <= 0 {
		return 1;
	}
	let mut d i32 = 0;
	for n > 0 {
		d += 1;
		n /= 10;
	}
	d
}

mod use_color {
	pub fn for_fd(d *DiagState, fd std.io.fd.Descriptor) bool {
		if d.format == Format.Json || d.color == Color.Never {
			return false;
		}
		if d.color == Color.Always {
			return true;
		}
		if std.env.has("NO_COLOR") {
			return false;
		}
		fd.is_tty()
	}

	pub fn enabled(d *DiagState) bool {
		for_fd(d, std.io.fd.err())
	}
}

/// Diagnostic formatting helpers.
pub mod print {
	/// Helper `explain_body`.
	pub fn explain_body(explanation []u8, ansi bool) {
		let mut i usize = 0;
		for i < explanation.len {
			let line_start = i;
			for i < explanation.len && explanation[i] != '\n' {
				i += 1;
			}
			let line []u8 = explanation[line_start..i];
			let is_heading bool = std.str.eq(line, "Cause:")
				|| std.str.eq(line, "Example:")
				|| std.str.eq(line, "Fix:");
			if ansi && is_heading {
				std.io.print!("\x1b[1m\x1b[36m{}\x1b[0m\n", line);
			} else {
				std.io.print!("{}\n", line);
			}
			if i < explanation.len && explanation[i] == '\n' {
				i += 1;
			}
		}
	}

	/// Prints a diagnostic explanation to stdout, colorized when stdout supports ANSI colors.
	pub fn explain(d *DiagState, code_name []u8, explanation []u8) {
		let ansi = use_color.for_fd(d, std.io.fd.out());
		if ansi {
			let color []u8 = if code_name.len > 0 && code_name[0] == 'W' {
				ansi_color_for_level(.Warning)
			} else if code_name.len > 0 && code_name[0] == 'E' {
				ansi_color_for_level(.Error)
			} else {
				ansi_color_for_level(.Note)
			};
			std.io.print!("\x1b[1m{}{}\x1b[0m\n\n", color, code_name);
		} else {
			std.io.print!("{}\n\n", code_name);
		}
		explain_body(explanation, ansi);
	}

	pub mod json_item {
		/// Helper `span`.
		pub fn span(span SourceSpan) {
			std.io.eprint!("{{\"file\":\"");
			eprint.json_escaped(span.start.file);
			std.io.eprint!("\",\"start\":{{\"line\":{},\"column\":{}}},",
				span.start.line,
				span.start.column
			);
			std.io.eprint!("\"end\":{{\"line\":{},\"column\":{}}}}}",
				span.end.line,
				span.end.column
			);
		}

		/// Helper `suggestion`.
		pub fn suggestion(suggestion *Suggestion) {
			std.io.eprint!("{{\"message\":\"");
			eprint.json_escaped(suggestion.message);
			let applicability []u8 = if suggestion.applicability == .MachineApplicable {
				"machine-applicable"
			} else {
				"maybe-incorrect"
			};
			std.io.eprint!("\",\"applicability\":\"{}\",\"edits\":[", applicability);
			for let mut i usize = 0; i < suggestion.edits.len; i += 1 {
				if i > 0 {
					std.io.eprint!(",");
				}
				let edit = suggestion.edits[i];
				std.io.eprint!("{{\"span\":");
				span(edit.span);
				std.io.eprint!(",\"replacement\":\"");
				eprint.json_escaped(edit.replacement);
				std.io.eprint!("\"}}");
			}
			std.io.eprint!("]}}");
		}
	}

	/// Helper `json`.
	pub fn json(diag *Diagnostic) {
		let code_name []u8 = if diag.custom_code.len > 0 {
			diag.custom_code
		} else {
			code.as_str(diag.code)
		};
		let ph_name []u8 = front.log.phase.as_str(diag.phase);
		let sev_name []u8 = level.name(diag.level);

		std.io.eprint!("{{\"severity\":\"");
		eprint.json_escaped(sev_name);
		std.io.eprint!("\",\"code\":\"");
		eprint.json_escaped(code_name);
		std.io.eprint!("\",\"message\":\"");
		eprint.json_escaped(diag.message);
		std.io.eprint!("\",\"phase\":\"");
		eprint.json_escaped(ph_name);
		std.io.eprint!("\",\"primary\":");
		json_item.span(diag.primary);
		std.io.eprint!(",\"related\":[");
		for let mut i usize = 0; i < diag.related.len; i += 1 {
			if i > 0 {
				std.io.eprint!(",");
			}
			let note = diag.related[i];
			std.io.eprint!("{{\"message\":\"");
			eprint.json_escaped(note.message);
			std.io.eprint!("\"");
			if note.span.start.line > 0 {
				std.io.eprint!(",\"span\":");
				json_item.span(note.span);
			}
			std.io.eprint!("}}");
		}
		std.io.eprint!("],\"help\":");
		if diag.help.len == 0 {
			std.io.eprint!("null");
		} else {
			std.io.eprint!("\"");
			eprint.json_escaped(diag.help);
			std.io.eprint!("\"");
		}
		std.io.eprint!(",\"fixits\":[");
		let mut printed = false;
		for let mut i usize = 0; i < diag.suggestions.len; i += 1 {
			let suggestion = diag.suggestions[i];
			if valid_suggestion(&suggestion) {
				if printed {
					std.io.eprint!(",");
				}
				json_item.suggestion(&suggestion);
				printed = true;
			}
		}
		std.io.eprint!("],\"attachments\":[]}}\n");
	}

	/// Helper `source_line`.
	pub fn source_line(
		text []u8,
		line i32,
		width i32,
		start i32,
		end i32,
		highlight []u8
	) {
		eprint.spaces(width - count_digits(line));
		std.io.eprint!("{} | {}\n", line, text);
		eprint.spaces(width);
		std.io.eprint!(" | ");
		for let mut col i32 = 1; col < start; col += 1 {
			let idx = (col - 1) cast usize;
			std.io.eprint!("{c}", if idx < text.len && text[idx] == '\t' { '\t' } else { ' ' });
		}
		std.io.eprint!("{}^", highlight);
		for let mut col i32 = start + 1; col < end; col += 1 {
			std.io.eprint!("~");
		}
		if highlight.len > 0 {
			std.io.eprint!("\x1b[0m");
		}
		std.io.eprint!("\n");
	}

	/// Helper `human_span`.
	pub fn human_span(d *DiagState, span SourceSpan, marker []u8, highlight []u8) {
		if span.start.line <= 0 {
			return;
		}
		let file []u8 = if span.start.file.len > 0 {
			span.start.file
		} else if d.current_file.len > 0 {
			d.current_file
		} else {
			"<input>"
		};
		std.io.eprint!(" {} {}:{}:{}\n", marker, file, span.start.line, span.start.column);
		let content []u8 = source.find(d, file);
		if content.len == 0 {
			return;
		}
		let first []u8 = line_text(content, span.start.line);
		let multiline = span.end.line > span.start.line;
		let last_line i32 = if multiline && span.end.column == 1 {
			span.end.line - 1
		} else {
			span.end.line
		};
		let width = count_digits(last_line);
		eprint.spaces(width);
		std.io.eprint!(" |\n");
		let first_end i32 = if multiline { (first.len cast i32) + 1 } else { span.end.column };
		source_line(first, span.start.line, width, span.start.column, first_end, highlight);
		if last_line > span.start.line {
			if last_line > span.start.line + 1 {
				eprint.spaces(width);
				std.io.eprint!(" | ...\n");
			}
			let last []u8 = line_text(content, last_line);
			let last_end i32 = if last_line == span.end.line {
				span.end.column
			} else {
				(last.len cast i32) + 1
			};
			source_line(last, last_line, width, 1, last_end, highlight);
		}
	}

	/// Helper `human`.
	pub fn human(d *DiagState, diag *Diagnostic) {
		let ansi = use_color.enabled(d);
		let code_name []u8 = if diag.custom_code.len > 0 {
			diag.custom_code
		} else {
			code.as_str(diag.code)
		};
		let sev_name []u8 = level.name(diag.level);

		if ansi {
			std.io.eprint!("\x1b[1m");
			std.io.eprint!("{}", ansi_color_for_level(diag.level));
		}
		std.io.eprint!("{}[{}]", sev_name, code_name);
		if ansi {
			std.io.eprint!("\x1b[0m");
		}
		std.io.eprint!(": {}\n", diag.message);

		let highlight []u8 = if ansi { ansi_color_for_level(diag.level) } else { "" };
		human_span(d, diag.primary, "-->", highlight);

		for let mut i usize = 0; i < diag.related.len; i += 1 {
			let note = diag.related[i];
			std.io.eprint!(" = note: {}\n", note.message);
			human_span(d, note.span, ":::", highlight);
		}
		if diag.help.len > 0 {
			std.io.eprint!(" = help: {}\n", diag.help);
		}
		for let mut i usize = 0; i < diag.suggestions.len; i += 1 {
			let suggestion = diag.suggestions[i];
			if valid_suggestion(&suggestion) {
				std.io.eprint!(" = help: {}\n", suggestion.message);
				for let mut j usize = 0; j < suggestion.edits.len; j += 1 {
					let edit = suggestion.edits[j];
					std.io.eprint!("   {}:{}:{}: ", edit.span.start.file, edit.span.start.line,
						edit.span.start.column
					);
					if edit.replacement.len == 0 {
						std.io.eprint!("delete this range\n");
					} else {
						std.io.eprint!("use `{}`\n", edit.replacement);
					}
				}
			}
		}
	}
}

fn ansi_color_for_level(lvl Level) []u8 {
	match lvl {
		.Error => "\x1b[31m",
		.Warning => "\x1b[33m",
		.Note => "\x1b[36m",
		.Help => "\x1b[32m"
	}
}

mod eprint {
	pub fn spaces(n i32) {
		for let mut i i32 = 0; i < n; i += 1 {
			std.io.eprint!(" ");
		}
	}

	pub fn json_escaped(s []u8) {
		let hex []u8 = "0123456789abcdef";
		for let mut i usize = 0; i < s.len; i += 1 {
			let c = s[i];
			if c == '"' {
				std.io.eprint!("\\\"");
			} else if c == '\\' {
				std.io.eprint!("\\\\");
			} else if c == '\n' {
				std.io.eprint!("\\n");
			} else if c == '\r' {
				std.io.eprint!("\\r");
			} else if c == '\t' {
				std.io.eprint!("\\t");
			} else if c < 32 {
				std.io.eprint!("\\u00{c}{c}", hex[(c >> 4) cast usize], hex[(c & 15) cast usize]);
			} else {
				std.io.eprint!("{c}", c);
			}
		}
	}
}

fn is_edit_range(span SourceSpan) bool {
	span.start.file.len > 0
		&& std.str.eq(span.start.file, span.end.file)
		&& span.start.line > 0
		&& span.start.column > 0
		&& span.end.column > 0
		&& (span.end.line > span.start.line
		|| (span.end.line == span.start.line && span.end.column >= span.start.column))
}

fn position_before(a SourceLoc, b SourceLoc) bool {
	a.line < b.line || (a.line == b.line && a.column < b.column)
}

fn valid_suggestion(suggestion *Suggestion) bool {
	if suggestion.edits.len == 0 {
		return false;
	}
	for let mut i usize = 0; i < suggestion.edits.len; i += 1 {
		let span = suggestion.edits[i].span;
		if !is_edit_range(span) {
			return false;
		}
		for let mut j usize = 0; j < i; j += 1 {
			let prior = suggestion.edits[j].span;
			if std.str.eq(span.start.file, prior.start.file)
				&& ((!position_before(span.start, prior.start)
				&& !position_before(prior.start, span.start))
				|| (position_before(span.start, prior.end)
				&& position_before(prior.start, span.end))) {
				return false;
			}
		}
	}
	true
}

/// Emits a diagnostic record through `d`, respecting `warn_error` and `error_limit`.
pub fn emit(d *mut DiagState, mut diag Diagnostic) {
	if diag.level == Level.Warning && d.warn_error {
		diag.level = Level.Error;
	}
	if diag.level == Level.Error {
		if d.error_limit > 0 && d.error_count >= d.error_limit {
			d.suppressed_count += 1;
			if !d.limit_reported {
				d.limit_reported = true;
				let limit_diag Diagnostic = Diagnostic.make(
					.Error,
					.ErrorLimit,
					"error limit reached; suppressing further errors",
					SourceSpan.at(SourceLoc.empty())
				);
				if d.format == Format.Json {
					print.json(&limit_diag);
				} else {
					print.human(d, &limit_diag);
				}
			}
			d.error_count += 1;
			return;
		}
		d.error_count += 1;
	} else if diag.level == Level.Warning {
		d.warning_count += 1;
	}

	if d.format == Format.Json {
		print.json(&diag);
	} else {
		print.human(d, &diag);
	}
}

impl Diagnostic {
	/// Constructs a diagnostic with severity, code, and an optional primary range.
	pub fn make(lvl Level, diag_code DiagCode, message []u8, primary SourceSpan) Diagnostic {
		.{
			level = lvl,
			code = diag_code,
			custom_code = "",
			message = message,
			primary = primary,
			help = "",
			related = [],
			suggestions = [],
			phase = code.phase(diag_code)
		}
	}
}

/// Reports a diagnostic at the supplied source location.
pub fn report(
	d *mut DiagState,
	lvl Level,
	loc SourceLoc,
	message []u8,
	diag_code DiagCode
) {
	emit(d, Diagnostic.make(lvl, diag_code, message, SourceSpan.from_loc(loc)));
}

/// Diagnostic reporting helpers.
pub mod report {
	/// Reports a diagnostic with optional help and one speculative source edit.
	pub fn help(
		d *mut DiagState,
		lvl Level,
		primary SourceSpan,
		message []u8,
		diag_code DiagCode,
		help []u8,
		fixit_msg []u8,
		fixit_repl []u8,
		fixit_span SourceSpan
	) {
		let edits [1]SourceEdit = [.{ span = fixit_span, replacement = fixit_repl }];
		let suggestions [1]Suggestion = [.{
			message = fixit_msg,
			applicability = .MaybeIncorrect,
			edits = edits[0..1]
		}];
		let mut diag = Diagnostic.make(lvl, diag_code, message, primary);
		diag.help = help;
		diag.suggestions = suggestions[0..1];
		emit(d, diag);
	}

	/// Reports a diagnostic with a related source location.
	pub fn note(
		d *mut DiagState,
		lvl Level,
		loc SourceLoc,
		message []u8,
		diag_code DiagCode,
		note_msg []u8,
		note_loc SourceLoc
	) {
		let notes [1]RelatedNote = [RelatedNote.at(note_msg, note_loc)];
		let mut diag = Diagnostic.make(lvl, diag_code, message, SourceSpan.from_loc(loc));
		if note_msg.len > 0 {
			diag.related = notes[0..1];
		}
		emit(d, diag);
	}

	/// Reports an error with a primary range and an optional related location.
	pub fn error_span(
		d *mut DiagState,
		primary SourceSpan,
		message []u8,
		diag_code DiagCode,
		note_msg []u8,
		note_loc SourceLoc
	) {
		let notes [1]RelatedNote = [RelatedNote.at(note_msg, note_loc)];
		let mut diag = Diagnostic.make(.Error, diag_code, message, primary);
		if note_msg.len > 0 {
			diag.related = notes[0..1];
		}
		emit(d, diag);
	}

	/// Reports a diagnostic with a custom code string and explicit phase.
	pub fn custom(
		d *mut DiagState,
		lvl Level,
		loc SourceLoc,
		message []u8,
		custom_code []u8,
		ph Phase
	) {
		let fallback_code = if lvl == .Warning {
			DiagCode.WarningGeneral
		} else {
			DiagCode.CompileError
		};
		let mut diag = Diagnostic.make(lvl, fallback_code, message, SourceSpan.from_loc(loc));
		diag.custom_code = custom_code;
		diag.phase = ph;
		emit(d, diag);
	}
}

/// Computes the Levenshtein edit distance between `a` and `b` (capped at 99 for long strings).
pub fn levenshtein(a []u8, b []u8) usize {
	if a.len == 0 {
		return b.len;
	}
	if b.len == 0 {
		return a.len;
	}
	if a.len > 63 || b.len > 63 {
		return 99;
	}
	let mut prev [64]usize;
	let mut curr [64]usize;
	for let mut j usize = 0; j <= b.len; j += 1 {
		prev[j] = j;
	}
	for let mut i usize = 1; i <= a.len; i += 1 {
		curr[0] = i;
		for let mut j usize = 1; j <= b.len; j += 1 {
			let cost usize = if a[i - 1] == b[j - 1] { 0 } else { 1 };
			let del = prev[j] + 1;
			let ins = curr[j - 1] + 1;
			let sub = prev[j - 1] + cost;
			let mut m usize = if del < ins { del } else { ins };
			if sub < m {
				m = sub;
			}
			curr[j] = m;
		}
		for let mut j usize = 0; j <= b.len; j += 1 {
			prev[j] = curr[j];
		}
	}
	prev[b.len]
}

/// Prints a summary of suppressed errors if any were dropped.
pub fn finish(d *DiagState) {
	if d.suppressed_count > 0 && d.format == Format.Human {
		std.io.eprint!("note: {} further error(s) suppressed\n", d.suppressed_count);
	}
}
