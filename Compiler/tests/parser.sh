#!/bin/sh
set -eu

compiler=$1
work_dir=$2
src_dir=$3

mkdir -p "$work_dir"

# 1. Comprehensive AST dump test
cat > "$work_dir/ast_test.sl" << 'EOF'
mod demo.app;
import "std/io.sl";

$mem.layout(8, 4)
pub struct Point<T> {
	pub x T,
	pub y T,
}

union Value {
	i i64,
	f f64,
}

enum Msg u8 {
	Quit,
	Write(i32),
	Move { x i32, y i32 },
}

const let Id type = u64;

trait Printable {
	fn show(self *Self) ();
}

impl Printable for Point<i32> {
	pub fn show(self *Self) () {}
}

const if #debug {
	const let MODE u8 = 1;
} else {
	const let MODE u8 = 0;
}

$fn.abi(c)
extern fn puts(s [*]u8) i32;

$[link.export, !opt.inline]
$!fn.tail
pub fn attr_forms() () {}

pub fn compute(mut a i32, b i32) i32 {
	let mut acc i32 = a + b * 2;
	acc +%= 1;
	let sl []u8 = "hello"[0..2];
	let bits u8 = (a cast u8)[3:0];
	defer { acc = 0; }
	if acc > 0 {
		for let mut i i32 = 0; i < 3; i += 1 {
			if i == 1 { continue; }
			if i == 2 { break; }
		}
	} else {
		unreachable;
	}
	let msg Msg = .Move { x = 1, y = 2 };
	match msg {
		.Quit => return 0,
		.Write(v) | .Move { x = v, y = _ } => return v,
	}
}
EOF

"$compiler" "$work_dir/ast_test.sl" --emit.aosoa > "$work_dir/ast_test.out"

grep -Fq 'Module(demo.app, decls=11)' "$work_dir/ast_test.out"
grep -Fq 'Import(path=std/io.sl)' "$work_dir/ast_test.out"
grep -Fq 'Struct(name=Point, fields=2)' "$work_dir/ast_test.out"
grep -Fq 'Union(name=Value, fields=2)' "$work_dir/ast_test.out"
grep -Fq 'Enum(name=Msg, members=3)' "$work_dir/ast_test.out"
grep -Fq 'TypeBinding(name=Id, target=u64)' "$work_dir/ast_test.out"
grep -Fq 'Trait(name=Printable, methods=1)' "$work_dir/ast_test.out"
grep -Fq 'Impl(trait=Printable, methods=1)' "$work_dir/ast_test.out"
grep -Fq 'Conditional(arms=2)' "$work_dir/ast_test.out"
grep -Fq 'Fn(name=puts, params=1, ret=i32)' "$work_dir/ast_test.out"
grep -Fq 'Fn(name=compute, params=2, ret=i32)' "$work_dir/ast_test.out"
grep -Fq 'Binary(+%)' "$work_dir/ast_test.out"
grep -Fq 'Slice' "$work_dir/ast_test.out"
grep -Fq 'Index(bit_range=true)' "$work_dir/ast_test.out"
grep -Fq 'Defer' "$work_dir/ast_test.out"
grep -Fq 'Match(arms=2)' "$work_dir/ast_test.out"

# 2. Self-parsing: all compiler .sl sources must parse without error
for f in \
	"$src_dir/main.sl" \
	"$src_dir/driver/cli.sl" \
	"$src_dir/front/log.sl" \
	"$src_dir/front/token.sl" \
	"$src_dir/front/lexer.sl" \
	"$src_dir/front/aosoa.sl" \
	"$src_dir/front/parser/expressions.sl" \
	"$src_dir/front/parser/statements.sl" \
	"$src_dir/front/parser/module.sl"
do
	"$compiler" "$f" --emit.aosoa > /dev/null
done

# 3. Syntax error recovery: report errors on bad decls and still parse later valid decls
cat > "$work_dir/recover.sl" << 'EOF'
fn bad( void {}
struct Broken { x }
fn good() () {
	let x i32 = ;
	return;
}
EOF

if "$compiler" "$work_dir/recover.sl" --diag.color=never > "$work_dir/recover.log" 2>&1; then
	echo "expected recover.sl to fail parsing" >&2
	exit 1
fi
grep -Fq 'E_PARSE_EXPECTED_TOKEN' "$work_dir/recover.log"
# Ensure multiple errors were reported (recovery continued past first error)
err_count=$(grep -c 'E_PARSE_EXPECTED_TOKEN' "$work_dir/recover.log")
if [ "$err_count" -lt 2 ]; then
	echo "expected >= 2 parse errors from recovery, got $err_count" >&2
	exit 1
fi

# 4. `const let Name type = Target;` parses as TypeBinding and `type Name = Target;` is rejected
cat > "$work_dir/const_type.sl" << 'EOF'
pub const let c_int type = i32;
EOF
"$compiler" "$work_dir/const_type.sl" --emit.aosoa > "$work_dir/const_type.out"
grep -Fq 'TypeBinding(name=c_int, target=i32)' "$work_dir/const_type.out"

cat > "$work_dir/bad_type_decl.sl" << 'EOF'
type Foo = i32;
EOF
if "$compiler" "$work_dir/bad_type_decl.sl" --emit.aosoa > /dev/null 2>&1; then
	echo "expected top-level 'type Foo = i32;' to fail parsing" >&2
	exit 1
fi

# 5. Function types omit trailing `void` return type consistently with `fn` declarations
cat > "$work_dir/fn_type_void.sl" << 'EOF'
struct Box<T> {
	v T,
}

struct CbHolder {
	cb fn(),
	nested fn(fn()),
}

fn noop() {}

fn takes_cb(cb fn(), ret_cb fn() fn()) fn() {
	let f fn() = noop cast fn();
	let b Box<fn()> = .{ v = f };
	let _ = b;
	let _ = cb;
	return ret_cb();
}
EOF
"$compiler" "$work_dir/fn_type_void.sl" --emit.aosoa > "$work_dir/fn_type_void.out"
grep -Fq 'Struct(name=CbHolder, fields=2)' "$work_dir/fn_type_void.out"
grep -Fq 'Fn(name=takes_cb, params=2, ret=fn() -> <null-type>)' "$work_dir/fn_type_void.out"

# 6. `export` modifier parses on fn/const/let and rejects invalid combinations
cat > "$work_dir/pub_export.sl" << 'EOF'
pub fn p_only() {}
export fn e_only() {}
pub export fn pe_fn() {}
export pub fn ep_fn() {}
export const let E_CONST i32 = 1;
pub export let E_VAR i32 = 2;
EOF
"$compiler" "$work_dir/pub_export.sl" --emit.aosoa > "$work_dir/pub_export.out"
grep -Fq 'Fn(name=e_only' "$work_dir/pub_export.out"
grep -Fq 'Fn(name=pe_fn' "$work_dir/pub_export.out"

for bad in 'export extern fn f();' 'export struct S { x i32 }' 'export const let T type = i32;'; do
	printf '%s\n' "$bad" > "$work_dir/bad_export.sl"
	if "$compiler" "$work_dir/bad_export.sl" --emit.aosoa > /dev/null 2>&1; then
		echo "expected '$bad' to fail parsing" >&2
		exit 1
	fi
done

# 7. Macro invocation sigil `!` parses for plain, qualified, and generic calls
cat > "$work_dir/macro_bang.sl" << 'EOF'
pub fn f() {
	foo!(1, 2);
	std.io.print!("hello\n");
	std.io.write!<u8>(&x, "hi");
}
EOF
"$compiler" "$work_dir/macro_bang.sl" --emit.aosoa > "$work_dir/macro_bang.out"
grep -Fq 'Call(args=2)' "$work_dir/macro_bang.out"

for bad_mac in 'fn f() { let x = foo!; }' 'fn f() { foo!<u8>.bar; }'; do
	printf '%s\n' "$bad_mac" > "$work_dir/bad_macro_bang.sl"
	if "$compiler" "$work_dir/bad_macro_bang.sl" --emit.aosoa > /dev/null 2>&1; then
		echo "expected '$bad_mac' to fail parsing" >&2
		exit 1
	fi
done

# Explicit compile-time control flow is distinct from ordinary control flow in dumps.
cat > "$work_dir/explicit_const.sl" << 'EOF'
const {
	if true {
		pub const let Number type = i32;
	}
}

fn answer() Number {
	const if true {
		const {
			42
		}
	} else {
		invalid
	}
}
EOF
"$compiler" "$work_dir/explicit_const.sl" --emit.aosoa > "$work_dir/explicit_const.out"
grep -Fq 'const ModuleBlock' "$work_dir/explicit_const.out"
grep -Fq 'const Conditional(arms=1)' "$work_dir/explicit_const.out"
grep -Fq 'const If' "$work_dir/explicit_const.out"
grep -Fq 'const Block' "$work_dir/explicit_const.out"

for bad in 	'const OLD i32 = 42;' 	'const Alias type = i32;' 	'fn f() { const OLD i32 = 42; }' 	'if true { fn f() {} }' 	'const for true {}' 	'fn f() i32 { const 42 }' 	'extern const let X i32;' 	'const let X i32;' 	'fn f() { const let X i32; }' 	'extern const fn f();' 	'export const fn f() {}' 	'const fn f();'
do
	printf '%s\n' "$bad" > "$work_dir/old_const_syntax.sl"
	if "$compiler" "$work_dir/old_const_syntax.sl" --emit.aosoa > /dev/null 2>&1; then
		echo "expected '$bad' to fail parsing" >&2
		exit 1
	fi
done

# 8. Dotted inline `mod` blocks and dotted namespace-qualified top-level declarations
cat > "$work_dir/dotted_decls.sl" << 'EOF'
pub mod find.stdlib {
	pub fn helper() i32 {
		1
	}
}

pub fn find.stdlib.bar() i32 {
	helper()
}

pub macro find.stdlib.twice(x i32) i32 {
	x + x
}

pub struct find.stdlib.Box {
	pub v i32
}

pub union find.stdlib.Word {
	pub i i32,
	pub u u32
}

pub enum find.stdlib.Tag u8 {
	A,
	B
}

pub trait find.stdlib.Show {
	fn show(self *Self) i32;
}

pub const let find.stdlib.BASE i32 = 10;
pub const let find.stdlib.Num type = i32;
pub let find.stdlib.COUNT i32 = 2;
EOF
"$compiler" "$work_dir/dotted_decls.sl" --emit.aosoa > "$work_dir/dotted_decls.out"
grep -Fq 'Mod(name=find' "$work_dir/dotted_decls.out"
grep -Fq 'Mod(name=stdlib' "$work_dir/dotted_decls.out"
grep -Fq 'Fn(name=bar' "$work_dir/dotted_decls.out"
grep -Fq 'Macro(name=twice' "$work_dir/dotted_decls.out"
grep -Fq 'Struct(name=Box' "$work_dir/dotted_decls.out"
grep -Fq 'Union(name=Word' "$work_dir/dotted_decls.out"
grep -Fq 'Enum(name=Tag' "$work_dir/dotted_decls.out"
grep -Fq 'Trait(name=Show' "$work_dir/dotted_decls.out"
grep -Fq 'TypeBinding(name=Num, target=i32)' "$work_dir/dotted_decls.out"

for bad_dot in \
	'fn a.() {}' \
	'mod a. {}' \
	'fn a.b.() {}' \
	'fn f() {} mod a.b;' \
	'mod a { mod b.c; }'
do
	printf '%s\n' "$bad_dot" > "$work_dir/bad_dotted_decl.sl"
	if "$compiler" "$work_dir/bad_dotted_decl.sl" --emit.aosoa > /dev/null 2>&1; then
		echo "expected '$bad_dot' to fail parsing" >&2
		exit 1
	fi
done

# 9. Inline `asm` only accepts brace syntax (`asm { ... }`), not parenthesized `asm("...")`
cat > "$work_dir/asm_braces.sl" << 'EOF'
fn f() {
	asm{"nop"};
	asm { "nop" };
	asm volatile { "nop" };
}
EOF
"$compiler" "$work_dir/asm_braces.sl" --emit.aosoa > "$work_dir/asm_braces.out"
asm_count=$(grep -c 'Asm$' "$work_dir/asm_braces.out")
if [ "$asm_count" -ne 3 ]; then
	echo "expected 3 Asm statements, got $asm_count" >&2
	exit 1
fi

for bad_asm in 'fn f() { asm("nop"); }' 'fn f() { asm volatile("nop"); }'; do
	printf '%s\n' "$bad_asm" > "$work_dir/bad_asm.sl"
	if "$compiler" "$work_dir/bad_asm.sl" --emit.aosoa --diag.color=never > "$work_dir/bad_asm.log" 2>&1; then
		echo "expected '$bad_asm' to fail parsing" >&2
		exit 1
	fi
	grep -Fq 'E_PARSE_EXPECTED_TOKEN' "$work_dir/bad_asm.log"
done
