# Stella Style Guide

Conventions for Stella source code (`.sl`), Markdown documentation, and Git commit messages in
official Stella projects.

## Indentation and layout

### 1. Indentation

Use tabs, not spaces (1 tab = 4 visual columns for line-length checks). Continuation lines are
covered in Rule 19.

```stella
pub fn add(a i32, b i32) i32 {
	a + b
}
```

### 2. Line length

Keep source and Markdown lines at most 100 visual columns long, including comments and
documentation. Break long constructs across lines rather than splitting tokens, and wrap prose at
word boundaries. URLs and preformatted blocks that cannot wrap cleanly are exempt.

### 3. Identifier naming

| Identifier | Convention | Examples |
| --- | --- | --- |
| Functions, variables, parameters, modules | `snake_case` | `find_index`, `std.str` |
| Types and traits | `PascalCase` | `StringView`, `Allocator`, `Ord` |
| Constants | `SCREAMING_SNAKE_CASE` | `MAX_SIZE`, `DEFAULT_CAPACITY` |
| Generic type parameters | Uppercase or `PascalCase` | `T`, `K`, `V`, `Element`, `Allocator` |

### 4. Source-file and directory names

Use `snake_case` for `.sl` filenames and source directories (lowercase letters, digits, and
underscores only; no spaces, hyphens, or mixed case).

Examples: `string_view.sl`, `memory_pool.sl`, `buffered_io/`.

### 5. Braces and empty blocks

Use K&R braces: `{` on the same line as the header after one space, `}` aligned with the header.
Write empty blocks as `{}` on one line.

```stella
if ready {
	process();
} else {
	recover();
}

if nothing_to_do {}
```

### 6. Whitespace around syntax

Put one space on each side of binary operators and assignments (`=`, `+=`, `-=`, etc.). Put one
space after commas in single-line lists, and none before. Write typed identifiers as `name Type`,
struct literals as `Type { field = value }`, and inferred struct literals as `.{ field = value }`.
Separate keywords from following identifiers or expressions with one space.

```stella
let mut count usize = 0;
count += 1;
let total i32 = left + right;
let valid bool = count > 0 && ready;
```

Do not vertically align identifiers, types, or assignments with extra spaces.

### 7. Parentheses and indexing brackets

No spaces inside `(...)` or `[...]`, and no space between a function name and `(` or an expression
and `[`. Control-flow keywords keep a space before `(` when parentheses are used.

```stella
let result i32 = (a + b) * (c - d);
let value u8 = buffer[index];
process(value, index);
if (a > 0) {
	process(a, index);
}
```

### 8. Pointer, reference, and cast notation

Write pointer types as `*T`, `*mut T`, `[*]T`, or `[*]mut T`. Keep unary `&` and `*` adjacent to
their operand. Put one space before postfix `mutcast`, `cast`, and `bitcast`, and one space before
the target type or `_`.

```stella
let ptr *mut u8 = buffer;
let first u8 = *ptr;
let narrowed i32 = value cast _;
```

Do not add parentheses around an expression just because it uses `cast`.

### 9. Blank lines

Separate top-level declarations with one blank line. Inside a function, use at most one blank line
between logical groups of statements. Blank lines must be empty (no spaces or tabs).

The `mod` and `import` header (Rule 11) and doc comments or attributes attached to a declaration
(Rules 23-25) have no blank lines between them.

### 10. Trailing whitespace and end of file

No trailing whitespace on any line. Every `.sl` file must end with a single `\n`.

## Modules and declarations

### 11. Module headers and imports

Put `mod` at the top of the file, followed immediately by `import` lines with no blank line between
them. Keep imports in one block, sorted alphabetically, followed by one blank line before the first
declaration.

```stella
mod std.str;
import "./basic.sl";
import "./find.sl";

/// Returns the number of bytes before the NUL terminator.
pub fn len(s *u8) usize {
	let mut i usize = 0;
	for s[i] != 0; i += 1 {}
	i
}
```

### 12. Declaration order

No fixed ordering of constants, types, traits, and functions is required after the import block;
group declarations by functionality. When both `pub` and `export` appear, `export` comes after
`pub` (`pub export fn ...`, `pub export const let ...`).

### 13. Function declarations

Keep parameters on one line when the declaration fits within 100 columns. Otherwise, put one
parameter per line, indented by one tab, with the closing `)` on its own line and no trailing
comma.

Omit the `()` return type on functions and function types that return unit (`fn reset() {`, not
`fn reset() () {`).

```stella
pub fn combine(
	first_value FirstLongParameterType,
	second_value SecondLongParameterType
) i32 {
	0
}
```

### 14. Function calls

Keep calls on one line when they fit within 100 columns. Otherwise, put one argument per line,
indented by one tab, with the closing `)` on its own line and no trailing comma.

```stella
let result ResultType = process(
	first_argument,
	second_argument,
	third_argument
);
```

### 15. Generic argument lists

Write single-line generic arguments as `Pair<T, U>`, with no spaces inside `<` or `>`. If the line
exceeds 100 columns, put one argument per line with no trailing comma.

```stella
let value Container<
	VeryLongKeyType,
	VeryLongValueType
> = source;
```

### 16. Structs, enums, and struct initializers

Put each `struct` field and `enum` variant on its own line, even if multiple would fit on one line.

For struct literals (`Type { ... }` or `.{ ... }`), put one field per line when multiline, written
as `field = value` with no trailing comma.

```stella
let point = Point {
	x = 10,
	y = 20,
	z = 30
};
```

### 17. Array literals

Keep array literals on one line when they fit. When multiline, put one element per line, indented by
one tab, with no trailing comma.

```stella
let values [3]i32 = [
	10,
	20,
	30
];
```

### 18. Trailing commas

Never put a trailing comma after the last item in any list (parameters, arguments, generic
arguments, struct/enum fields, array literals, initializers, or attribute groups), even when
multiline.

```stella
process(
	first,
	second
);
```

## Expressions and control flow

### 19. Continuation lines and operator placement

Indent continuation lines one tab deeper than the originating statement. On multiline binary
expressions and chained member calls, put the operator or `.` at the start of the continuation line.

```stella
let valid bool = first_condition
	&& second_condition
	&& third_condition;

let result Data = object
	.get_data()
	.transform()
	.finalize();
```

### 20. Conditional formatting

Keep `} else {` and `} else if condition {` on one line, with no blank lines before `}` or after
`{`. Multiline conditions follow Rule 19; do not add parentheses just because a condition wraps.

```stella
if first_condition
	&& second_condition
	&& third_condition {
	process();
} else if fallback_ready {
	recover();
} else {
	abort_operation();
}
```

### 21. Loop and switch formatting

In `for` headers, put no space before `;` and one space after `;`.

```stella
for let mut i usize = 0; i < length; i += 1 {
	process(buffer[i]);
}
```

In `match` statements, indent arms one tab inside `match` and block arm bodies one tab further.
Separate the pattern and arm body with `=>`. End single-statement arms with `,` (except the last,
per Rule 18) and do not leave blank lines between arms.

```stella
match value {
	0 => handle_zero(),
	1 => {
		handle_one();
	},
	_ => handle_other()
}
```

### 22. Return statements

Use an implicit return (trailing expression without `return` or `;`) for the final value of a
function or block. Use explicit `return expression;` for early returns, with one space after
`return`.

When a return expression spans multiple lines, start it on the same line (after `return `, or at
the start of the trailing expression) and indent continuations per Rule 19.

```stella
pub fn find_valid(ready bool, a bool, b bool, c bool) bool {
	if !ready {
		return false;
	}
	a
		&& b
		&& c
}
```

## Comments, documentation, and attributes

### 23. Regular comments

Use `//` on its own line, never inline at the end of a code line. Put one space after `//`. Place
comments directly above the code they describe, with no blank line in between, at the same
indentation level.

```stella
// Process the buffer without allocating temporary storage.
// Each iteration consumes one input element.
process_buffer(buffer, length);
```

### 24. Public API documentation

Every public declaration must have a `///` doc comment in English explaining what it does (not
just repeating its name). Use `/// ` on nonempty lines and `///` alone to separate paragraphs,
wrapped at word boundaries.

Place doc comments directly above the declaration or its attributes, with no blank lines.

```stella
/// Finds the first matching element in a NUL-terminated string.
/// The comparison is case-sensitive by default.
///
/// Returns null if no matching element is found.
pub fn find(haystack *u8, needle *u8) ?*u8 {
	null
}
```

### 25. Attributes

Use `$attribute` for a single attribute and `$[attribute1, attribute2]` for multiple attributes,
with `, ` between entries and no trailing comma. Do not wrap a single attribute in `$[...]`, and do
not split multiple attributes across separate lines.

Place the attribute line directly before the declaration, and directly after any `///` doc comment.

```stella
// BAD: group used for a single attribute
$[fn.abi(c)]
extern fn puts(s *u8) i32;

// BAD: multiple attributes split across lines
$fn.abi(c)
$link.name
extern fn malloc(size usize) ?*mut u8;

// GOOD
$fn.abi(c)
extern fn puts(s *u8) i32;

$[fn.abi(c), link.name]
extern fn malloc(size usize) ?*mut u8;
```

## Namespaces and API organization

### 26. Nested namespaces over flattened prefixes

When a noun or subsystem prefix repeats across a cohesive group of declarations (such as flag
constants or 3+ related functions, types, or macros), prefer moving them into a nested `mod` /
`pub mod` or submodule instead of repeating the prefix in every name.

Keep names flat when a nested module would hurt ergonomics, or when the shared prefix or postfix is
a verb, preposition, or modifier rather than a domain namespace (for example `is_ok`, `is_err`,
`unwrap_or`, `unwrap_err`, `from_raw`, `to_owned`, `get_mut`). Put type and trait operations in
`impl` or `trait` blocks—any `fn` or `macro` whose first parameter has type `Self`, `*Self`, or
`*mut Self` supports dot-chaining (`x.method()`).

```stella
// BAD
pub const let FLAG_READ u32 = 1;
pub const let FLAG_WRITE u32 = 2;

pub fn top_kind(id TopDeclId) TopKind { ... }
pub fn top_payload(id TopDeclId) u32 { ... }
pub fn top_span(id TopDeclId) Span { ... }

// GOOD
pub mod flag {
	pub const let READ u32 = 1;
	pub const let WRITE u32 = 2;
}

pub mod top {
	pub fn kind(id TopDeclId) TopKind { ... }
	pub fn payload(id TopDeclId) u32 { ... }
	pub fn span(id TopDeclId) Span { ... }
}

// ALSO GOOD (type operations in `impl`, with flat verb/preposition names)
impl<T, E> Result<T, E> {
	pub fn is_ok(self Self) bool { ... }
	pub fn is_err(self Self) bool { ... }
	pub fn unwrap_or(self Self, default T) T { ... }
	pub macro try(self Self) T { ... }
}
```

When a `mod` block only wraps another `mod` block or a single declaration (`fn`, `macro`, `struct`,
`union`, `enum`, `trait`, `let`, `const let`, or type binding), use the dotted namespace shortcut
instead of extra nesting:

```stella
// BAD: single-child nested mod wrapper
pub mod write {
	pub mod to {
		pub fn file(path []u8) i32 { ... }
		pub fn memory() Buffer { ... }
	}
}

// BAD: single-declaration mod wrapper
pub mod arena {
	pub const let SLAB_SIZE usize = 1048576;
}

// GOOD
pub mod write.to {
	pub fn file(path []u8) i32 { ... }
	pub fn memory() Buffer { ... }
}

pub const let arena.SLAB_SIZE usize = 1048576;
```

Keep explicit nested `mod` blocks when a namespace contains multiple items or needs different
visibility between outer and inner modules.

## Type inference and shorthand literals

### 27. Use type inference when possible

Omit redundant type annotations when the type is clear from the initializer or surrounding context
(`let name = expr;`, `.{ ... }` instead of `Type { ... }`, `.Variant` instead of `Type.Variant`,
`cast _` / `bitcast _` instead of an explicit target type).

```stella
// BAD
pub fn create_image(width u32, height u32) Image {
	let area u32 = width * height;
	Image {
		width = width,
		height = height
	}
}

// GOOD
pub fn create_image(width u32, height u32) Image {
	let area = width * height;
	.{
		width = width,
		height = height
	}
}
```

Write the explicit type only when inference cannot determine it or when naming it improves clarity.

## Temporary variables and direct expressions

### 28. Avoid unnecessary temporary variables

Return or pass expressions directly instead of binding a single-use variable right before
(`let result = ...; result`).

```stella
// BAD
pub export fn init(buffer []mut u8) FixedBufferAllocator {
	let result FixedBufferAllocator = .{
		buffer = buffer,
		offset = 0
	};
	result
}

// GOOD
/// Initializes a `FixedBufferAllocator` backed by `buffer`.
pub export fn init(buffer []mut u8) FixedBufferAllocator {
	.{
		buffer = buffer,
		offset = 0
	}
}
```

Use a temporary variable only when a value is used more than once, mutated before returning, or
split to stay under 100 columns.

## Git commit messages

Commit messages use component prefixes rather than Conventional Commits (`feat:`, `fix:`, `chore:`,
etc.). A template is provided in [.gitmessage](../.gitmessage) (`git config commit.template
.gitmessage`).

### 29. Commit subject line

Format:

```text
<component>[/<subgroup>]: <imperative summary>
```

Components are lowercase and map to the repository layout:

| Component | Repository area | Example subgroups |
| --- | --- | --- |
| `compiler` | `Compiler/` | `front`, `middle`, `back`, `driver`, `tests` |
| `stdlib` | `Standard Library/` | `rt`, `io`, `mem`, `collections`, `net`, `str` |
| `stdlib-c` | `Standard Library for C/` | `stdio`, `stdlib`, `string` |
| `build` | `Build/` | `src`, `tests` |
| `loader` | `Loader/` | `src`, `tests` |
| `bindings` | `Bindings/` | `src` |
| `libs` | `Libraries/` | `<library>` |
| `editors` | `Editors/` | `mate`, `neovim`, `tree-sitter`, `zed` |
| `bench` | `Bench/` | -- |
| `docs` | `Documentation/`, `README.md`, `AGENTS.md`, `License/` | -- |
| `style` | `Style/` | `guide`, `audit` |
| `tools` | `Tools/` | -- |
| `artwork` | `Artwork/` | -- |
| `repo` | Root config (`.editorconfig`, `.gitattributes`, `.gitmessage`) | -- |

- Include `/<subgroup>` when the change is localized to one subsystem; omit it for whole-component
  changes. Keep it to one subgroup level.
- Use the imperative mood (`fix`, `add`, `remove`, `update`), start lowercase after `: `, and omit
  any trailing period.
- Keep the subject at most 72 characters, and aim for 50 or fewer.

```text
compiler/back: fix stack alignment for variadic calls
stdlib/collections: add Vec.reserve_exact
build: support passing extra linker flags
repo: add git commit message template
```

### 30. Commit body

Separate the subject from the body with one blank line and wrap body lines at 72 characters (URLs,
tables, and compiler output exempt). Explain why the change is needed and what changed, rather than
narrating the diff. Simple changes may omit the body.

```text
compiler/front: reject duplicate field names in struct literals

Previously, specifying the same field twice in a struct literal
silently overwrote the earlier initializer during lowering. Track seen
fields in semantic analysis and emit a diagnostic instead.
```

### 31. DCO 1.1 sign-off and trailers

Every commit must include a [DCO 1.1](../License/DCO-1.1) sign-off with the author's real name and
email (`git commit -s`):

```text
Signed-off-by: Full Name <email>
```

Put `Signed-off-by` and any optional trailers (`Closes: #123`, `Fixes: #123`, `Co-authored-by:
Name <email>`) in a trailer block at the end, separated by one blank line. Keep each commit focused
on one logical change.
