#!/bin/sh
set -eu

compiler=$1
work_dir=$2

mkdir -p "$work_dir"

# 1. Valid semantic analysis + const eval + import resolution
cat > "$work_dir/helper.sl" << 'EOF'
pub fn helper_val() i32 {
	return 7;
}
EOF

cat > "$work_dir/valid_sema.sl" << 'EOF'
import "./helper.sl";

const let SIZE usize = 2 + 3;

struct Pair {
	pub a i32,
	pub b i32,
}

enum Color u8 {
	Red,
	Green,
}

const let MyInt type = i32;
const let ConstInt type = i32;

fn add(x MyInt, y ConstInt) MyInt {
	x + y
}

fn no_ret(x i32) {
	let _ = x;
}

pub fn main() u8 {
	let arr [SIZE]i32 = [1, 2, 3, 4, 5];
	let mut p = Pair { a = 10, b = 20 };
	let p2 Pair = .{ a = 1, b = 2 };
	p.a = add(p.a, arr[0]) + p2.a;
	let c Color = .Red;
	let raw u8 = c cast u8;
	let ptr *mut i32 = &p.b;
	*ptr = 30;
	let cptr *i32 = &p.b;
	let mptr *mut i32 = cptr mutcast;
	*mptr = 31;
	let inf_u16 u16 = raw cast _;
	let _inf_i16 i16 = inf_u16 bitcast _;
	let inf_var _ = raw;
	let inf_ptr *mut _ = &p.b;
	*inf_ptr = inf_var cast i32;
	let cs [*]u8 = c"hi";
	let _ch u8 = cs[0];
	no_ret(1);
	for let mut i usize = 0; i < SIZE; i += 1 {
		if i == 2 {
			continue;
		}
	}
	raw
}
EOF

"$compiler" "$work_dir/valid_sema.sl" --diag.color=never

# 2. Semantic error checks
expect_sema_err() {
	name=$1
	code=$2
	expected_diag=$3
	printf '%s\n' "$code" > "$work_dir/$name.sl"
	if "$compiler" "$work_dir/$name.sl" --diag.color=never > "$work_dir/$name.log" 2>&1; then
		echo "expected $name to fail sema" >&2
		exit 1
	fi
	grep -Fq "$expected_diag" "$work_dir/$name.log"
}

expect_sema_err "implicit_cast" 'fn f() () { let x i64 = (1 cast i32); }' "E_TYPE_MISMATCH"
expect_sema_err "immutable_assign" 'fn f() () { let x i32 = 1; x = 2; }' "E_IMMUTABLE_ASSIGNMENT"
expect_sema_err "non_bool_if" 'fn f() () { if 1 {} }' "E_TYPE_MISMATCH"
expect_sema_err "undef_var" 'fn f() i32 { return nope; }' "E_UNDEFINED_NAME"
expect_sema_err "undef_type" 'fn f() Missing { return 0; }' "E_UNDEFINED_TYPE"
expect_sema_err "dup_local" 'fn f() () { let x i32 = 1; let x i32 = 2; }' "E_DUPLICATE_DECLARATION"
expect_sema_err "break_outside" 'fn f() () { break; }' "E_INVALID_CONTROL_FLOW"
expect_sema_err "missing_return" 'fn f() i32 { let x i32 = 1; }' "E_INVALID_CONTROL_FLOW"
expect_sema_err "missing_import" 'import "./does_not_exist.sl";' "E_SOURCE_NOT_FOUND"
expect_sema_err "bad_bitcast" 'fn f() () { let x u8 = 1; let y u32 = x bitcast u32; }' "E_TYPE_MISMATCH"
expect_sema_err "cast_strip_mut" 'fn f(p *i32) { let _q *mut i32 = p cast *mut i32; }' "E_TYPE_MISMATCH"
expect_sema_err "bitcast_strip_mut" 'fn f(p *i32) { let _q *mut u8 = p bitcast *mut u8; }' "E_TYPE_MISMATCH"
expect_sema_err "single_ptr_index" 'fn f(p *i32) i32 { p[0] }' "E_TYPE_MISMATCH"
expect_sema_err "unconstrained_int" 'fn f() { let x = 42; let _ = x; }' "E_TYPE_MISMATCH"
expect_sema_err "unconstrained_float" 'fn f() { let x = 1.5; let _ = x; }' "E_TYPE_MISMATCH"
expect_sema_err "unconstrained_cast" 'fn f(x u8) { let _y = x cast _; }' "E_TYPE_MISMATCH"
expect_sema_err "unconstrained_bitcast" 'fn f(x u8) { let _y = x bitcast _; }' "E_TYPE_MISMATCH"
expect_sema_err "unconstrained_placeholder" 'fn f() { let x _ = 42; let _ = x; }' "E_TYPE_MISMATCH"
expect_sema_err "trait_missing_req" '
trait T {
	fn req(self *Self) i32;
	fn def(self *Self) i32 { return 1; }
}
struct S { pub x i32 }
impl T for S {}
' "E_TRAIT_MISSING_METHOD"
expect_sema_err "trait_override_bad_sig" '
trait T {
	fn def(self *Self) i32 { return 1; }
}
struct S { pub x i32 }
impl T for S {
	fn def(self *Self) u64 { return 2; }
}
' "E_TRAIT_SIGNATURE_MISMATCH"

# Compile-time UB bounds checking: definite UB errors
expect_sema_err "ub_const_add_u8" 'fn f() u8 { let x u8 = 200; x + 100 }' "E_INTEGER_OVERFLOW"
expect_sema_err "ub_const_sub_u8" 'fn f() u8 { let x u8 = 10; x - 20 }' "E_INTEGER_OVERFLOW"
expect_sema_err "ub_const_mul_u8" 'fn f() u8 { let x u8 = 20; x * 20 }' "E_INTEGER_OVERFLOW"
expect_sema_err "ub_compound_add_u8" 'fn f() u8 { let mut x u8 = 200; x += 100; x }' "E_INTEGER_OVERFLOW"
expect_sema_err "ub_unary_neg_i8_min" 'fn f() i8 { let x i8 = -128; -x }' "E_INTEGER_OVERFLOW"
expect_sema_err "ub_lit_oob_u8" 'fn f() u8 { let x u8 = 300; x }' "E_OUT_OF_BOUNDS"
expect_sema_err "ub_octagon_rel_sub" 'fn f(a u8, b u8) u8 { if a < b { return a - b; } 0 }' "E_INTEGER_OVERFLOW"
expect_sema_err "ub_knownbits_or_add" 'fn f(x u8) u8 { (x | 0x80) + 128 }' "E_INTEGER_OVERFLOW"
expect_sema_err "ub_polyvariant_call" '
fn add_u8(a u8, b u8) u8 { a + b }
fn main() u8 {
	let _ = add_u8(1, 2);
	add_u8(200, 100)
}
' "E_INTEGER_OVERFLOW"
expect_sema_err "ub_div_zero_prop" 'fn f(a u8) u8 { let b u8 = 0; a / b }' "E_DIVISION_BY_ZERO"
expect_sema_err "ub_compound_div_zero_prop" 'fn f(mut a u8) u8 { let b u8 = 0; a /= b; a }' "E_DIVISION_BY_ZERO"
expect_sema_err "ub_match_div_zero" 'fn f(a i32, z i32) i32 { match z { 0 => a / z, _ => 0 } }' "E_DIVISION_BY_ZERO"
expect_sema_err "ub_const_fn_div_zero" 'const fn g(z i32) i32 { 10 / z } fn f() i32 { const let X = g(0); X }' "E_DIVISION_BY_ZERO"
expect_sema_err "ub_shift_oob_prop" 'fn f(a u8) u8 { let s u8 = 8; a << s }' "E_OUT_OF_BOUNDS"
expect_sema_err "ub_struct_field_prop" '
struct P { pub x u8 }
fn f() u8 {
	let mut p = P { x = 200 };
	p.x + 100
}
' "E_INTEGER_OVERFLOW"
expect_sema_err "ub_const_eval_overflow" '
const let C u8 = 200 + 100;
fn f() u8 { C }
' "E_INTEGER_OVERFLOW"
expect_sema_err "ub_array_index_prop" '
fn f() i32 {
	let arr [4]i32 = [1, 2, 3, 4];
	let i usize = 10;
	arr[i]
}
' "E_OUT_OF_BOUNDS"
expect_sema_err "ub_array_index_branch" '
fn f(i usize) i32 {
	let arr [4]i32 = [1, 2, 3, 4];
	if i >= 4 {
		return arr[i];
	}
	0
}
' "E_OUT_OF_BOUNDS"
expect_sema_err "ub_array_slice_prop" '
fn f() []i32 {
	let arr [4]i32 = [1, 2, 3, 4];
	let lo usize = 3;
	let hi usize = 2;
	arr[lo..hi]
}
' "E_OUT_OF_BOUNDS"

# Compile-time UB bounds checking: valid non-UB programs
cat > "$work_dir/valid_bounds.sl" << 'EOF'
pub fn unconstrained(a u8, b u8) u8 {
	a + b
}

pub fn wrapping_and_sat() u8 {
	let a u8 = 200 +% 100;
	let b u8 = 200 +| 100;
	a -% b
}

pub fn narrowed_safe(x u8) u8 {
	if x < 100 {
		return x + 150;
	}
	0
}

pub fn masked_safe(x u8) u8 {
	(x & 0x0F) + 240
}

pub fn loop_safe() u8 {
	let mut sum u8 = 0;
	for let mut i u8 = 0; i < 10; i += 1 {
		sum +%= i;
	}
	sum
}

pub fn dead_branch_skipped() u8 {
	if false {
		let x u8 = 200;
		return x + 100;
	}
	0
}

pub fn match_dead_arm_div_zero(a i32) i32 {
	let z i32 = 1;
	match z {
		0 => a / z,
		_ => 0,
	}
}

const fn guarded_div_zero(z i32) i32 {
	if z != 0 {
		return 10 / z;
	}
	0
}

pub fn const_fn_guarded_div_zero() i32 {
	const let x i32 = guarded_div_zero(0);
	x
}

pub fn escaped_local_safe() u8 {
	let mut x u8 = 200;
	let p *mut u8 = &x;
	*p = 10;
	x + 100
}

pub fn loop_break_index_safe(cond bool) u8 {
	let arr [4]u8 = [10, 20, 30, 40];
	let mut i usize = 0;
	for i < 4 {
		if cond {
			break;
		}
		i += 1;
	}
	arr[i]
}
EOF
"$compiler" "$work_dir/valid_bounds.sl" "--build.compile-only" "--build.output=$work_dir/valid_bounds.o"

# Attribute redesign checks: $singleline, $!singleline, $[...], $abi(c), $repr(c), non-strings
cat > "$work_dir/valid_attrs.sl" << 'EOF'
$[mem.repr(c), mem.layout(8, 4)]
pub struct CPoint {
	pub x i32,
	pub y i32,
}

$fn.abi(c)
$link.name
extern fn c_helper(p CPoint) i32;

$!fn.tail
pub fn call_c() i32 {
	let p = CPoint { x = 1, y = 2 };
	c_helper(p)
}

$!rt.sanitize(address)
pub fn no_asan() () {}

$[!rt.sanitize(address), !rt.sanitize(thread)]
pub fn no_asan_tsan() () {}
EOF
"$compiler" "$work_dir/valid_attrs.sl" "--build.compile-only" "--build.output=$work_dir/valid_attrs.o"

expect_sema_err "old_attr_syntax" '#[repr("C")] struct S { pub x i32 }' "E_LEX_INVALID_CHARACTER"
expect_sema_err "abi_string_rejected" '$fn.abi("c") extern fn f() ();' "E_INVALID_ATTRIBUTE"
expect_sema_err "repr_string_rejected" '$mem.repr("c") struct S { pub x i32 }' "E_INVALID_ATTRIBUTE"
expect_sema_err "repr_duplicate_packing" '$mem.repr(c, packed, packed) struct S { x i32 }' "E_INVALID_ATTRIBUTE"
expect_sema_err "repr_conflicting_bases" '$mem.repr(c, stella, packed) struct S { x i32 }' "E_INVALID_ATTRIBUTE"
expect_sema_err "repr_duplicate_attribute" '$[mem.repr(c), mem.repr(packed)] struct S { x i32 }' "E_INVALID_ATTRIBUTE"
expect_sema_err "repr_packed_alignment" '$[mem.repr(packed), mem.align(4)] struct S { x i32 }' "E_INVALID_ATTRIBUTE"
expect_sema_err "layout_string_rejected" '$mem.layout("8", "4") struct S { pub x i32, pub y i32 }' "E_LAYOUT_MISMATCH"
expect_sema_err "sanitize_positive_rejected" '$rt.sanitize(address) fn f() () {}' "E_INVALID_ATTRIBUTE"
expect_sema_err "sanitize_string_rejected" '$!rt.sanitize("address") fn f() () {}' "E_INVALID_ATTRIBUTE"
expect_sema_err "sanitize_bad_selector" '$!rt.sanitize(leak) fn f() () {}' "E_INVALID_ATTRIBUTE"
expect_sema_err "sanitize_dup_selector" '$[!rt.sanitize(address), !rt.sanitize(address)] fn f() () {}' "E_INVALID_ATTRIBUTE"
expect_sema_err "unknown_attr_fn" '$unknown.attr fn f() () {}' "E_INVALID_ATTRIBUTE"
expect_sema_err "unknown_attr_file" '$unknown.file
fn f() () {}' "E_INVALID_ATTRIBUTE"
expect_sema_err "unknown_attr_mod" '$unknown.mod mod m { fn f() () {} }' "E_INVALID_ATTRIBUTE"
expect_sema_err "misplaced_attr_struct" '$fn.pure struct S { x i32 }' "E_INVALID_ATTRIBUTE"
expect_sema_err "misplaced_attr_fn" '$mem.repr(c) fn f() () {}' "E_INVALID_ATTRIBUTE"
expect_sema_err "misplaced_attr_param" 'fn f($fn.pure x i32) () {}' "E_INVALID_ATTRIBUTE"
expect_sema_err "misplaced_attr_local" 'fn f() () { $fn.pure let x i32 = 1; }' "E_INVALID_ATTRIBUTE"
expect_sema_err "misplaced_attr_fntype" 'fn f(cb $mem.repr(c) fn() ()) () {}' "E_INVALID_ATTRIBUTE"
expect_sema_err "misplaced_attr_trait" '$fn.pure trait T {}' "E_INVALID_ATTRIBUTE"
expect_sema_err "misplaced_attr_impl" 'struct S { x i32 } $fn.pure impl S {}' "E_INVALID_ATTRIBUTE"
expect_sema_err "misplaced_attr_global" '$fn.pure let G i32 = 1;' "E_INVALID_ATTRIBUTE"
expect_sema_err "negated_abi_rejected" '$!fn.abi(c) extern fn f() ();' "E_INVALID_ATTRIBUTE"
expect_sema_err "negated_repr_rejected" '$!mem.repr(c) struct S { x i32 }' "E_INVALID_ATTRIBUTE"
expect_sema_err "negated_layout_rejected" '$!mem.layout(4, 4) struct S { x i32 }' "E_INVALID_ATTRIBUTE"
expect_sema_err "negated_align_rejected" '$!mem.align(4) struct S { x i32 }' "E_INVALID_ATTRIBUTE"
expect_sema_err "negated_link_name_rejected" '$!link.name extern fn f() ();' "E_INVALID_ATTRIBUTE"
expect_sema_err "negated_link_used_rejected" '$!link.used fn f() () {}' "E_INVALID_ATTRIBUTE"
expect_sema_err "negated_link_section_rejected" '$!link.section(".text") fn f() () {}' "E_INVALID_ATTRIBUTE"
expect_sema_err "tail_args_rejected" '$fn.tail(1) fn f() () {}' "E_INVALID_ATTRIBUTE"
expect_sema_err "inline_args_rejected" '$opt.inline(1) fn f() () {}' "E_INVALID_ATTRIBUTE"
expect_sema_err "link_name_non_str_rejected" '$link.name(foo) extern fn f() ();' "E_INVALID_ATTRIBUTE"
expect_sema_err "link_name_two_args_rejected" '$link.name("a", "b") extern fn f() ();' "E_INVALID_ATTRIBUTE"
expect_sema_err "link_used_args_rejected" '$link.used(1) fn f() () {}' "E_INVALID_ATTRIBUTE"
expect_sema_err "link_section_non_str_rejected" '$link.section(123) fn f() () {}' "E_INVALID_ATTRIBUTE"
expect_sema_err "link_section_empty_rejected" '$link.section("") fn f() () {}' "E_INVALID_ATTRIBUTE"
expect_sema_err "align_non_pow2_rejected" '$mem.align(3) struct S { x i32 }' "E_INVALID_ATTRIBUTE"
expect_sema_err "align_str_rejected" '$mem.align("4") struct S { x i32 }' "E_INVALID_ATTRIBUTE"
expect_sema_err "trait_method_unknown_attr" 'trait T { $unknown.attr fn m(); }' "E_INVALID_ATTRIBUTE"
expect_sema_err "impl_method_bad_abi" 'struct S { x i32 } impl S { $fn.abi("c") fn m(self *Self) () {} }' "E_INVALID_ATTRIBUTE"

# $diag.discard / $!diag.discard("message") attribute checks
cat > "$work_dir/discard_ok.sl" << 'EOF'
fn must_use() i32 {
	return 1;
}

$!diag.discard("handle error")
fn must_use_msg() i32 {
	return 2;
}

$diag.discard
fn can_discard() i32 {
	return 3;
}

struct MustHandle {
	pub x i32,
}

fn make_handle() MustHandle {
	return .{ x = 1 };
}

$diag.discard
fn make_ignorable_handle() MustHandle {
	return .{ x = 2 };
}

$diag.discard
fn can_discard_generic<T>(value T) T {
	value
}

fn return_call<T>(value T) i32 {
	let _ = value;
	must_use()
}

fn noop() () {}

pub fn main() () {
	let a = must_use();
	let _ = must_use_msg();
	let _ = a;
	can_discard();
	can_discard_generic(1);
	let _ = return_call(1);
	noop();
	let _ = make_handle();
	make_ignorable_handle();
	let _ = match true {
		true => must_use(),
		false => 0,
	};
}
EOF
"$compiler" "$work_dir/discard_ok.sl" --diag.warn-error --diag.color=never

cat > "$work_dir/discard_error.sl" << 'EOF'
fn must_use() i32 {
	return 1;
}

$!diag.discard("handle error")
fn must_use_msg() i32 {
	return 2;
}

fn gen_use<T>(x T) T {
	return x;
}

struct Box {
	pub v i32,
}

impl Box {
	$!diag.discard("check box")
	pub fn get(self *Box) i32 {
		return self.v;
	}
}

$!diag.discard("must inspect token")
struct Token {
	pub id i32,
}

fn make_token() Token {
	return .{ id = 1 };
}

pub fn main() () {
	must_use();
	must_use_msg();
	gen_use(42);
	let callback fn() i32 = must_use;
	callback();
	let mut b = Box { v = 7 };
	b.get();
	make_token();
	match true {
		true => {
			must_use();
		}
		false => {}
	}
}
EOF
if "$compiler" "$work_dir/discard_error.sl" --diag.color=never > "$work_dir/discard_error.log" 2>&1; then
	echo "expected discard_error.sl to fail" >&2
	exit 1
fi
grep -Fq 'error[E_DISCARDED_RETURN_VALUE]: do not discard return value of `must_use`' "$work_dir/discard_error.log"
grep -Fq 'error[E_DISCARDED_RETURN_VALUE]: do not discard return value of `must_use_msg`: handle error' "$work_dir/discard_error.log"
grep -Fq 'error[E_DISCARDED_RETURN_VALUE]: do not discard return value of `gen_use`' "$work_dir/discard_error.log"
grep -Fq 'error[E_DISCARDED_RETURN_VALUE]: do not discard return value of `callback`' "$work_dir/discard_error.log"
grep -Fq 'error[E_DISCARDED_RETURN_VALUE]: do not discard return value of `get`: check box' "$work_dir/discard_error.log"
grep -Fq 'error[E_DISCARDED_RETURN_VALUE]: do not discard return value of `make_token`: must inspect token' "$work_dir/discard_error.log"

expect_sema_err "discard_pos_with_arg" '$diag.discard("nope") fn f() i32 { return 1; }' "E_INVALID_ATTRIBUTE"
expect_sema_err "discard_neg_non_str" '$!diag.discard(123) fn f() i32 { return 1; }' "E_INVALID_ATTRIBUTE"
expect_sema_err "discard_neg_two_args" '$!diag.discard("a", "b") fn f() i32 { return 1; }' "E_INVALID_ATTRIBUTE"

# Nested pub mod unused-import check
cat > "$work_dir/nested_mod_provider.sl" << 'EOF'
mod test.provider;

pub mod inner {
	pub fn helper() i32 {
		return 7;
	}
}
EOF

cat > "$work_dir/nested_mod_user.sl" << 'EOF'
import "nested_mod_provider.sl";

pub fn main() u8 {
	return test.provider.inner.helper() cast u8;
}
EOF
"$compiler" "$work_dir/nested_mod_user.sl" "--src.include=$work_dir" --diag.warn-error --diag.color=never

# Same-file sibling and nested pub mod resolution with file-level mod header
cat > "$work_dir/same_file_pub_mod.sl" << 'EOF'
mod test.same_file;

pub mod a {
	pub struct Boxed {
		pub v i32,
	}
	pub fn val() i32 {
		return 3;
	}
}

pub mod b {
	pub mod inner {
		pub fn four() i32 {
			return 4;
		}
	}
	pub fn sum() i32 {
		let x a.Boxed = .{ v = a.val() };
		return x.v + inner.four();
	}
}

pub fn main() u8 {
	return b.sum() cast u8;
}
EOF
"$compiler" "$work_dir/same_file_pub_mod.sl" "--src.include=$work_dir" --diag.warn-error --diag.color=never

# Function types omitting return type default to void and match explicit `fn(...) void`
cat > "$work_dir/fn_type_default_void.sl" << 'EOF'
struct Wrapper<T> {
	pub val T,
}

struct Hooks {
	pub on_done fn(),
	pub on_nested fn(fn()),
}

fn noop() {}
fn takes_i32(x i32) { let _ = x; }
fn takes_explicit(cb fn() ()) { cb(); }
fn call_nested(cb fn()) { cb(); }
fn ret_cb() fn() { return noop; }
fn ret_cb_factory() fn() fn() { return ret_cb; }

pub fn main() {
	let a fn() = noop;
	let b fn() () = a;
	let c fn() = b;
	takes_explicit(c);
	let h = Hooks { on_done = c, on_nested = call_nested };
	h.on_nested(h.on_done);
	let w = Wrapper<fn()> { val = noop cast fn() };
	w.val();
	let f fn(i32) = takes_i32;
	f(42);
	let factory fn() fn() = ret_cb_factory();
	let cb fn() = factory();
	cb();
}
EOF
"$compiler" "$work_dir/fn_type_default_void.sl" --diag.warn-error --diag.color=never

expect_sema_err "fn_type_default_void_mismatch" 'fn ret_i32() i32 { return 1; } fn main() { let _f fn() = ret_i32; }' "E_TYPE_MISMATCH"

# `export` is disallowed on generic functions and does not imply `pub`
expect_sema_err "export_generic_fn" 'export fn id<T>(x T) T { return x; }' "E_INVALID_ATTRIBUTE"

cat > "$work_dir/export_not_pub_provider.sl" << 'EOF'
mod test.exp_priv;

export fn hidden_from_sl() i32 {
	return 9;
}
EOF

cat > "$work_dir/export_not_pub_user.sl" << 'EOF'
import "export_not_pub_provider.sl";

pub fn main() u8 {
	return test.exp_priv.hidden_from_sl() cast u8;
}
EOF

if "$compiler" "$work_dir/export_not_pub_user.sl" "--src.include=$work_dir" --diag.color=never > "$work_dir/export_not_pub.log" 2>&1; then
	echo "expected importing non-pub export fn to fail sema" >&2
	exit 1
fi

cat > "$work_dir/intelligent_inference.sl" << 'EOF'
enum Color {
	A,
	B,
}

struct Pair<A, B> {
	pub a A,
	pub b B,
}

fn zeroed<T i | u | f>() T {
	return 0 cast T;
}

fn arr_len_val<T, const N usize>(a [N]T) usize {
	let b [N]T = a;
	return b.len;
}

fn apply_fn<A, B>(f fn(A) B, x A) B {
	return f(x);
}

fn inc_i32(x i32) i32 {
	return x + 1;
}

fn pick_second<T>(a T, b T) T {
	let _ = a;
	return b;
}

pub fn main() u8 {
	let z i32 = zeroed();
	let a = [1, 2, 3 cast i32];
	let a_copy [_]i32 = a;
	let n usize = arr_len_val(a_copy);
	let applied i32 = apply_fn(inc_i32, 41);
	let picked i16 = pick_second(1, 2 cast i16);
	let p1 = Pair { a = 1 cast i32, b = 2 cast i64 };
	let p2 Pair<_, _> = .{ a = 3 cast u8, b = 4 cast i16 };
	let cond_v = if true { 10 } else { 20 };
	let cv i16 = cond_v;
	let mut lv = 5;
	let lp *i32 = &lv;
	let c Color = Color.B;
	let eq_c bool = .B == c;
	let eq_lit bool = 5 == *lp;
	let imm_v i32 = 5;
	let imm_p *i32 = &imm_v;
	let mp *mut _ = (imm_p mutcast) cast *mut _;
	let _ = z;
	let _ = n;
	let _ = applied;
	let _ = picked;
	let _ = p1.a;
	let _ = p2.b;
	let _ = cv;
	let _ = eq_c;
	let _ = eq_lit;
	return 0;
}
EOF
"$compiler" "$work_dir/intelligent_inference.sl" --diag.warn-error --diag.color=never

# @of.name.tag rejects non-enum values
cat > "$work_dir/bad_name_tag.sl" << 'EOF'
pub fn main() u8 {
	let _ = @of.name.tag(123);
	return 0;
}
EOF
set +e
err_out=$("$compiler" "$work_dir/bad_name_tag.sl" --diag.color=never 2>&1)
rc=$?
set -e
if [ "$rc" -eq 0 ]; then
	echo "expected @of.name.tag(123) to fail sema" >&2
	exit 1
fi
echo "$err_out" | grep -Fq "@of.name.tag expects an enum value"

# Macro invocation requires `!`, and non-macro functions reject `!`
expect_sema_err "macro_missing_bang" 'macro m(x i32) i32 { x } fn main() i32 { return m(1); }' "E_INVALID_CALL"
expect_sema_err "fn_unexpected_bang" 'fn f(x i32) i32 { return x; } fn main() i32 { return f!(1); }' "E_INVALID_CALL"
expect_sema_err "generic_fn_unexpected_bang" 'fn id<T>(x T) T { return x; } fn main() i32 { return id!<i32>(1); }' "E_INVALID_CALL"

cat > "$work_dir/macro_bang_ok.sl" << 'EOF'
macro add1(x i32) i32 {
	x + 1
}

fn regular(x i32) i32 {
	return x;
}

pub fn main() u8 {
	return regular(add1!(41)) cast u8;
}
EOF
"$compiler" "$work_dir/macro_bang_ok.sl" --diag.warn-error --diag.color=never

# $fn.naked attribute checks
expect_sema_err "naked_negated" '$!fn.naked fn f() () {}' "E_INVALID_ATTRIBUTE"
expect_sema_err "naked_args" '$fn.naked(1) fn f() () {}' "E_INVALID_ATTRIBUTE"
expect_sema_err "naked_extern" '$fn.naked extern fn f() ();' "E_INVALID_ATTRIBUTE"
expect_sema_err "naked_macro" '$fn.naked macro m() () {}' "E_INVALID_ATTRIBUTE"
expect_sema_err "naked_inline" '$[fn.naked, opt.inline] fn f() () {}' "E_INVALID_ATTRIBUTE"
expect_sema_err "naked_non_asm_stmt" '$fn.naked fn f() i32 { return 1; }' "E_INVALID_ATTRIBUTE"
expect_sema_err "naked_asm_operands" '$fn.naked fn f(x i32) () { asm volatile { "nop" : : "r"(x) }; }' "E_INVALID_ATTRIBUTE"

cat > "$work_dir/naked_ok.sl" << 'EOF'
$[fn.naked, fn.abi(c)]
pub fn naked_add(a i32, b i32) i32 {
	asm volatile {
		"lea (%rdi,%rsi), %eax\nret"
	};
}

$fn.naked
pub fn naked_nop() () {
	asm volatile {
		"ret"
	};
}

pub fn main() i32 {
	naked_nop();
	return naked_add(1, 2);
}
EOF
"$compiler" "$work_dir/naked_ok.sl" "--build.compile-only" "--build.output=$work_dir/naked_ok.o" --diag.warn-error --diag.color=never

# Non-nullable pointers by default and ?*T / ?[*]T flow-narrowing
expect_sema_err "null_to_nonnull_ptr" 'fn f() { let _p *i32 = null; }' "E_TYPE_MISMATCH"
expect_sema_err "null_to_nonnull_many_ptr" 'fn f() { let _p [*]u8 = null; }' "E_TYPE_MISMATCH"
expect_sema_err "null_cmp_nonnull_ptr" 'fn f(p *i32) bool { p == null }' "E_TYPE_MISMATCH"
expect_sema_err "int_cast_nonnull_ptr" 'fn f() { let _p *u8 = 0 cast *u8; }' "E_TYPE_MISMATCH"
expect_sema_err "cast_strip_nullable" 'fn f(p ?*i32) { let _q *i32 = p cast *i32; }' "E_TYPE_MISMATCH"
expect_sema_err "mutcast_strip_nullable" 'fn f(p ?*i32) *mut i32 { p mutcast }' "E_TYPE_MISMATCH"
expect_sema_err "nullable_array_to_slice" 'fn f(p ?*[2]i32) []i32 { p }' "E_TYPE_MISMATCH"
expect_sema_err "nullable_void_ptr_to_fn" 'fn f(p ?*opaque) fn() { p }' "E_TYPE_MISMATCH"
expect_sema_err "deref_nullable_ptr" 'fn f(p ?*i32) i32 { *p }' "E_TYPE_MISMATCH"
expect_sema_err "index_nullable_ptr" 'fn f(p ?[*]u8) u8 { p[0] }' "E_TYPE_MISMATCH"
expect_sema_err "member_nullable_ptr" 'struct S { pub v i32 } fn f(p ?*S) i32 { p.v }' "E_TYPE_MISMATCH"
expect_sema_err "nullable_wrong_and_branch" 'fn f(p ?*i32) bool { p == null && *p > 0 }' "E_TYPE_MISMATCH"
expect_sema_err "nullable_wrong_or_branch" 'fn f(p ?*i32) bool { p != null || *p > 0 }' "E_TYPE_MISMATCH"
expect_sema_err "nullable_guard_does_not_escape" 'fn f(p ?*i32) i32 { let _ok = p != null && *p > 0; *p }' "E_TYPE_MISMATCH"
expect_sema_err "nullable_guard_with_fallthrough" 'fn f(p ?*i32) i32 { if p == null { 0 } *p }' "E_TYPE_MISMATCH"

cat > "$work_dir/nullable_ok.sl" << 'EOF'
struct S {
	pub v i32
}

fn deref_if(p ?*i32) i32 {
	if p != null {
		return *p;
	}
	0
}

fn guard_ret(a ?*S, b ?*S) i32 {
	if a == null || b == null {
		return -1;
	}
	a.v + b.v
}

fn wide_and_int(x *i32) ?*i32 {
	let _z ?*u8 = 0 cast ?*u8;
	x
}

fn guarded_and(a ?*S, b ?*S) bool {
	(a != null && b != null) && a.v == b.v
}

fn guarded_or(p ?*i32) bool {
	null == p || *p > 0
}

fn mutable_nullable(p ?[*]u8) ?[*]mut u8 {
	p mutcast
}

fn continue_if_null(p ?*i32) i32 {
	let mut result i32 = 0;
	for let mut i usize = 0; i < 2; i += 1 {
		if p == null {
			continue;
		}
		result += *p;
	}
	result
}

pub fn main() u8 {
	let mut s = S { v = 21 };
	let _q ?*i32 = wide_and_int(&s.v);
	if !guarded_and(&s, &s) || guarded_and(null, &s) || !guarded_or(null)
		|| continue_if_null(null) != 0 || continue_if_null(&s.v) != 42 {
		return 1;
	}
	(deref_if(&s.v) + guard_ret(&s, &s)) cast u8
}
EOF
"$compiler" "$work_dir/nullable_ok.sl" --diag.warn-error --diag.color=never

# Invalid expansion headers, transfers, and missing value results are diagnosed.
check_const_error() {
	name=$1
	expected=$2
	if "$compiler" "$work_dir/$name.sl" --diag.format=json > "$work_dir/$name.log" 2>&1; then
		echo "expected $name to fail semantic checking" >&2
		exit 1
	fi
	grep -Fq "$expected" "$work_dir/$name.log"
}

cat > "$work_dir/const_runtime_condition.sl" << 'EOF'
pub export fn f(runtime bool) i32 {
	const if runtime {
		1
	} else {
		2
	}
}
EOF
check_const_error const_runtime_condition 'compile-time condition must be a constant bool'

cat > "$work_dir/const_runtime_step.sl" << 'EOF'
pub export fn f(runtime usize) {
	const for let mut i usize = 0; i < 1; i += runtime {}
}
EOF
check_const_error const_runtime_step 'unsupported compile-time loop step'

cat > "$work_dir/const_limit.sl" << 'EOF'
pub export fn f() {
	const for true {}
}
EOF
check_const_error const_limit 'compile-time loop exceeded the expansion limit'

cat > "$work_dir/const_transfer.sl" << 'EOF'
pub export fn f() {
	const for true {
		break;
	}
}
EOF
check_const_error const_transfer 'loop transfer targets a compile-time loop'

cat > "$work_dir/const_no_value.sl" << 'EOF'
pub export fn f() i32 {
	let value i32 = const if false {
		1
	};
	value
}
EOF
check_const_error const_no_value 'selected compile-time path must yield a value'

cat > "$work_dir/const_missing_for.sl" << 'EOF'
macro pick(...) {
	for let mut i usize = 0; i < @of.len(...); i += 1 {
		let _ = ...[i];
	}
}

pub export fn f() {
	pick!(1 cast usize);
}
EOF
check_const_error const_missing_for 'variadic index requires a compile-time integer'
grep -Fq '"replacement":"const "' "$work_dir/const_missing_for.log"

cat > "$work_dir/const_runtime_if.sl" << 'EOF'
macro test(...) {
	if @of.len(...) == 0 {
		missing();
	}
}

pub export fn f() {
	test!(1 cast usize);
}
EOF
check_const_error const_runtime_if 'missing'

cat > "$work_dir/const_module_late.sl" << 'EOF'
const if LATE {
	pub const let VALUE i32 = 1;
}
const let LATE bool = true;
EOF
check_const_error const_module_late 'module compile-time condition must be a constant bool'

cat > "$work_dir/const_str_oob.sl" << 'EOF'
pub fn f() u8 {
	const if "ab"[5] == 'a' {
		return 1;
	}
	0
}
EOF
check_const_error const_str_oob 'constant index out of bounds'

cat > "$work_dir/const_slice_oob.sl" << 'EOF'
pub fn f() usize {
	const let s []u8 = "ab"[1..5];
	s.len
}
EOF
check_const_error const_slice_oob 'constant slice bounds out of bounds'

cat > "$work_dir/const_diag_err_taken.sl" << 'EOF'
macro m(s []u8) {
	const if s[0] == 'x' {
		@diag.err("E_BAD", "bad format");
	}
}
pub fn f() {
	m!("x");
}
EOF
check_const_error const_diag_err_taken 'bad format'

# @rt.trap() and `!` never type, divergence, null-narrowing, and error cases
cat > "$work_dir/rt_trap_ok.sl" << 'EOF'
const let NeverAlias type = !;

struct Holder<T> {
	tag u8
}

fn die() ! {
	@rt.trap();
}

fn loop_forever() ! {
	for {}
}

fn alias_die() NeverAlias {
	@rt.trap();
}

fn guard_ret(cond bool) i32 {
	if cond {
		die();
	}
	1
}

fn narrow_ptr(p ?*i32) i32 {
	if p == null {
		die();
	}
	*p
}

fn expr_pos(cond bool) i32 {
	let v i32 = if cond { 10 } else { @rt.trap() };
	let w i32 = if cond { 20 } else { die() };
	v + w
}

pub export fn main() u8 {
	let fp fn() ! = die;
	let _h Holder<!> = .{ tag = 1 };
	let _s usize = @of.size(!);
	let _b usize = @of.size(!true);
	if false {
		fp();
		alias_die();
		loop_forever();
	}
	(guard_ret(false) + expr_pos(true)) cast u8
}
EOF
"$compiler" "$work_dir/rt_trap_ok.sl" --diag.color=never

expect_sema_err "never_falls_off" 'fn f() ! {}' "E_INVALID_CONTROL_FLOW"
expect_sema_err "never_returns_val" 'fn f() ! { return 1; }' "E_TYPE_MISMATCH"
expect_sema_err "old_never_removed" 'fn f() never { @rt.trap(); }' "E_UNDEFINED_TYPE"

cat > "$work_dir/rt_trap_with_arg.sl" << 'EOF'
pub export fn f() {
	@rt.trap(1);
}
EOF
if "$compiler" "$work_dir/rt_trap_with_arg.sl" --diag.color=never > "$work_dir/rt_trap_with_arg.log" 2>&1; then
	echo "expected @rt.trap(1) to fail" >&2
	exit 1
fi

cat > "$work_dir/rt_unknown_member.sl" << 'EOF'
pub export fn f() {
	@rt.nope();
}
EOF
if "$compiler" "$work_dir/rt_unknown_member.sl" --diag.color=never > "$work_dir/rt_unknown_member.log" 2>&1; then
	echo "expected @rt.nope() to fail" >&2
	exit 1
fi
grep -Fq "unknown built-in module member" "$work_dir/rt_unknown_member.log"

expect_sema_err "atomic_bad_ord_tok" 'fn f(p *u32) u32 { @atomic.load(p, bogus) }' "E_PARSE_EXPECTED_TOKEN"
expect_sema_err "atomic_load_release" 'fn f(p *u32) u32 { @atomic.load(p, release) }' "E_INVALID_CALL"
expect_sema_err "atomic_store_acquire" 'fn f(p *mut u32) { @atomic.store(p, 1, acquire) }' "E_INVALID_CALL"
expect_sema_err "atomic_fence_relaxed" 'fn f() { @atomic.fence(relaxed) }' "E_INVALID_CALL"
expect_sema_err "atomic_cas_fail_release" 'fn f(p *mut u32) bool { @atomic.cas(p, 0, 1, seq_cst, release) }' "E_INVALID_CALL"
expect_sema_err "atomic_cas_fail_stronger" 'fn f(p *mut u32) bool { @atomic.cas(p, 0, 1, acquire, seq_cst) }' "E_INVALID_CALL"
expect_sema_err "atomic_immutable_ptr" 'fn f(p *u32) { @atomic.store(p, 1) }' "E_TYPE_MISMATCH"
expect_sema_err "atomic_packed_field" '
$mem.repr(packed)
struct P { pub a u8, pub b u32 }
fn f() u32 {
	let p P = .{ a = 1, b = 2 };
	@atomic.load(&p.b)
}
' "E_TYPE_MISMATCH"
expect_sema_err "atomic_float_unsupported" 'fn f(p *f32) f32 { @atomic.load(p) }' "E_TYPE_MISMATCH"
expect_sema_err "atomic_generic_unconstrained" 'fn f<T>(p *T) T { @atomic.load(p) }' "E_TYPE_MISMATCH"
expect_sema_err "atomic_generic_uint_unbounded" 'fn f<T u>(p *T) T { @atomic.load(p) }' "E_TYPE_MISMATCH"
expect_sema_err "atomic_generic_sint_unbounded" 'fn f<T i>(p *T) T { @atomic.load(p) }' "E_TYPE_MISMATCH"
expect_sema_err "atomic_generic_int_unbounded" 'fn f<T i | u>(p *T) T { @atomic.load(p) }' "E_TYPE_MISMATCH"
expect_sema_err "atomic_generic_float" 'fn f<T f>(p *T) T { @atomic.load(p) }' "E_TYPE_MISMATCH"
expect_sema_err "atomic_generic_mixed_float" 'fn f<T u8 | f32>(p *T) T { @atomic.load(p) }' "E_TYPE_MISMATCH"
expect_sema_err "atomic_generic_exact_u24" 'fn f<T u8 | u16 | u24>(p *T) T { @atomic.load(p) }' "E_TYPE_MISMATCH"
expect_sema_err "atomic_generic_exact_u128" 'fn f<T u8 | u128>(p *T) T { @atomic.load(p) }' "E_TYPE_MISMATCH"
expect_sema_err "atomic_generic_bool_fetch_add" 'fn f<T bool | u8>(p *mut T, v T) T { @atomic.fetch_add(p, v) }' "E_TYPE_MISMATCH"
expect_sema_err "atomic_generic_sized_uint" 'fn f<const N usize>(p *u<N>) u<N> { @atomic.load(p) }' "E_TYPE_MISMATCH"
expect_sema_err "atomic_generic_sized_float" 'fn f<const N usize>(p *f<N>) f<N> { @atomic.load(p) }' "E_TYPE_MISMATCH"
expect_sema_err "exact_typeset_rejects_u128" '
fn ld<T u8 | u16 | u32 | u64>(p *T) T { @atomic.load(p, relaxed) }
fn main() u8 {
	let x u128 = 1;
	let _ = ld(&x);
	0
}
' "E_GENERIC_CONSTRAINT"
expect_sema_err "exact_typeset_rejects_i32" '
fn ld<T u8 | u16 | u32 | u64>(p *T) T { @atomic.load(p, relaxed) }
fn main() u8 {
	let x i32 = 1;
	let _ = ld(&x);
	0
}
' "E_GENERIC_CONSTRAINT"
expect_sema_err "exact_typeset_rejects_u24" '
fn ld<T u8 | u16 | u32 | u64>(p *T) T { @atomic.load(p, relaxed) }
fn main() u8 {
	let x u<24> = 1;
	let _ = ld(&x);
	0
}
' "E_GENERIC_CONSTRAINT"
expect_sema_err "exact_typeset_no_narrow_forward" '
fn atomic_ld<U u8 | u16 | u32 | u64>(p *U) U { @atomic.load(p, relaxed) }
fn bad<T u>(p *T) T { atomic_ld(p) }
' "E_GENERIC_CONSTRAINT"
expect_sema_err "exact_typeset_overlap_with_uint" '
trait Tag { fn tag(self *Self) u8; }
struct Box<T> { pub v T }
impl<T u> Tag for Box<T> { fn tag(self *Self) u8 { let _ = self; 1 } }
impl<T u8 | u16> Tag for Box<T> { fn tag(self *Self) u8 { let _ = self; 2 } }
' "overlapping"

cat > "$work_dir/atomic_generic_def_ok.sl" << 'EOF'
pub struct Tmr<T u8 | u16 | u32 | u64> {
	pub a T
}

impl<T u8 | u16 | u32 | u64> Tmr<T> {
	pub fn write_m(self *mut Self, val T) {
		@atomic.store(&self.a, val, relaxed);
	}

	pub fn read_m(self *Self) T {
		@atomic.load(&self.a, relaxed)
	}
}

pub fn write<T u8 | u16 | u32 | u64>(t *mut Tmr<T>, val T) {
	@atomic.store(&t.a, val, relaxed);
}

pub fn read<T u8 | u16 | u32 | u64>(t *mut Tmr<T>) T {
	@atomic.load(&t.a, relaxed)
}

pub fn all_ops_signed<T i8 | i16 | i32 | i64 | isize>(p *mut T, v T) T {
	@atomic.store(p, v, release);
	let _ = @atomic.swap(p, v, acq_rel);
	let _ = @atomic.cas(p, v, 0, acq_rel, acquire);
	let _ = @atomic.cas_weak(p, 0, v, seq_cst, relaxed);
	let _ = @atomic.fetch_add(p, 1, relaxed);
	let _ = @atomic.fetch_sub(p, 1);
	let _ = @atomic.fetch_and(p, v);
	let _ = @atomic.fetch_or(p, v);
	let _ = @atomic.fetch_xor(p, v);
	@atomic.load(p, acquire)
}

pub fn bool_or_int_ops<T bool | u8 | u32>(p *mut T, a T, b T) bool {
	@atomic.store(p, a, release);
	let _ = @atomic.fetch_xor(p, b, relaxed);
	let cur = @atomic.load(p, acquire);
	cur == a
}

pub fn load_sized_exact<T u<8> | u<16> | u<32> | u<64>>(p *T) T {
	@atomic.load(p, relaxed)
}

fn accept_any_uint<U u>(x U) U {
	x + 1
}

pub fn forward_to_uint<T u8 | u16 | u32 | u64>(x T) T {
	accept_any_uint(x)
}

fn utag(x u8) u8 { let _ = x; 1 }
fn utag(x u16) u8 { let _ = x; 2 }
fn utag(x u32) u8 { let _ = x; 3 }
fn utag(x u64) u8 { let _ = x; 4 }

pub fn dispatch_exact<T u8 | u16 | u32 | u64>(x T) u8 {
	utag(x)
}

trait Kind { fn kind(self *Self) u8; }
struct Wrap<T> { pub v T }
impl<T u8 | u16> Kind for Wrap<T> { fn kind(self *Self) u8 { let _ = self; 1 } }
impl<T u32 | u64> Kind for Wrap<T> { fn kind(self *Self) u8 { let _ = self; 2 } }

pub fn load_ptr<T>(p **T) *T {
	@atomic.load(p, acquire)
}

pub fn wide_exact<T u70000 | i70000>(x T) T {
	x + 1
}

pub fn use_wide_exact(a u70000, b i<70000>) (u70000, i70000) {
	(wide_exact(a), wide_exact(b))
}
EOF
"$compiler" "$work_dir/atomic_generic_def_ok.sl" --build.compile-only "--build.output=$work_dir/atomic_generic_def_ok.o" --diag.warn-error --diag.color=never

# pub mod name isolation across imports (no root-scope pollution by qualified modules)
cat > "$work_dir/pub_mod_iso_a.sl" << 'EOF'
mod pkg;
pub mod mode {
	pub const let READ i32 = 1;
}
pub mod read {
	pub fn val() i32 {
		return 2;
	}
}
EOF

cat > "$work_dir/pub_mod_iso_b.sl" << 'EOF'
mod other;
pub fn mode() i32 {
	return 10;
}
pub fn read() i32 {
	return 20;
}
pub fn write() i32 {
	return 30;
}
EOF

cat > "$work_dir/pub_mod_iso_user.sl" << 'EOF'
mod pkg;
import "pub_mod_iso_a.sl";
import "pub_mod_iso_b.sl";

pub fn main() u8 {
	return (mode.READ + read.val() + other.mode() + other.read() + other.write()) cast u8;
}
EOF
"$compiler" "$work_dir/pub_mod_iso_user.sl" "--src.include=$work_dir" --diag.warn-error --diag.color=never

# Qualified module constant as static array length and generic const argument
cat > "$work_dir/mod_const_ecc.sl" << 'EOF'
mod ecc;
pub const let WORDS_COUNT usize = 4;
EOF

cat > "$work_dir/mod_const_user.sl" << 'EOF'
import "mod_const_ecc.sl";

const let ALIAS_WORDS usize = ecc.WORDS_COUNT;

fn take_n<const N usize>() usize {
	return N;
}

pub fn main() u8 {
	let arr [ecc.WORDS_COUNT]u8 = [1, 2, 3, 4];
	let arr2 [ALIAS_WORDS]u8 = [1, 2, 3, 4];
	let n usize = take_n<ecc.WORDS_COUNT>();
	return ((arr[0] cast i32) + (arr2[0] cast i32) + (n cast i32)) cast u8;
}
EOF
"$compiler" "$work_dir/mod_const_user.sl" "--src.include=$work_dir" --diag.warn-error --diag.color=never

# cast _ inference from function call arguments
cat > "$work_dir/cast_infer_fn_arg.sl" << 'EOF'
fn take_u32(x u32) u32 {
	return x;
}

pub fn main() u8 {
	let a i32 = 42;
	let b u32 = take_u32(a cast _);
	return b cast u8;
}
EOF
"$compiler" "$work_dir/cast_infer_fn_arg.sl" --diag.warn-error --diag.color=never

# Nested pub mod calling generic parent-module fn when another import shares the name
cat > "$work_dir/nested_gen_a.sl" << 'EOF'
mod cpu;
pub mod mmio {
	pub fn read<T u>(addr usize) T {
		let _ = addr;
		return 0;
	}
	pub fn write<T u>(addr usize, val T) {
		let _ = addr;
		let _ = val;
	}
}
EOF

cat > "$work_dir/nested_gen_b.sl" << 'EOF'
mod seu.tmr;
pub struct Box<T u> { pub v T }
pub fn read<T u>(b *Box<T>) T {
	return b.v;
}
pub fn write<T u>(b *mut Box<T>, val T) {
	b.v = val;
}
pub mod float64 {
	pub fn get(b *Box<u64>) u64 {
		return read<u64>(b);
	}
	pub fn set(b *mut Box<u64>, val u64) {
		write<u64>(b, val);
	}
}
EOF

cat > "$work_dir/nested_gen_user.sl" << 'EOF'
mod app;
import "nested_gen_a.sl";
import "nested_gen_b.sl";

pub fn main() u8 {
	let mut b seu.tmr.Box<u64> = .{ v = 1 };
	seu.tmr.float64.set(&b, 2);
	let x u64 = seu.tmr.float64.get(&b);
	let y u32 = cpu.mmio.read<u32>(0);
	cpu.mmio.write<u32>(0, y);
	return x cast u8;
}
EOF
"$compiler" "$work_dir/nested_gen_user.sl" "--src.include=$work_dir" --diag.warn-error --diag.color=never

# Same-file submodule constant as array length through codegen
cat > "$work_dir/same_file_mod_arr_len.sl" << 'EOF'
mod main;
mod ecc {
	pub const let WORDS_COUNT usize = 16;
}
pub fn main() i32 {
	let mut x [ecc.WORDS_COUNT]u8;
	x[0] = 1;
	return x[0] cast i32;
}
EOF
"$compiler" "$work_dir/same_file_mod_arr_len.sl" --build.compile-only "--build.output=$work_dir/same_file_mod_arr_len.o" --diag.warn-error --diag.color=never

# yield in fn body is rejected, return in macro checks against enclosing fn, block yield checks all paths
expect_sema_err "yield_in_fn" 'fn f() i32 { yield 1; }' "E_INVALID_CONTROL_FLOW"
expect_sema_err "macro_return_mismatch" 'macro m() i32 { return true; } fn f() i32 { m!() }' "E_TYPE_MISMATCH"
expect_sema_err "macro_yield_mismatch" 'macro m() i32 { yield true; } fn f() i32 { m!() }' "E_TYPE_MISMATCH"
expect_sema_err "block_yield_missing_path" 'fn f(c bool) i32 { let x i32 = { if c { yield 1; } let _y i32 = 0; }; x }' "E_INVALID_CONTROL_FLOW"

# Extensionless import must fail (literal file path required)
mkdir -p "$work_dir/extless_mod"
echo 'mod extless; pub fn f() i32 { 1 }' > "$work_dir/extless_mod/item.sl"
cat > "$work_dir/extless_import_user.sl" << 'EOF'
import "./extless_mod/item";
fn main() i32 { extless.f() }
EOF
if "$compiler" "$work_dir/extless_import_user.sl" --diag.color=never > /dev/null 2> "$work_dir/extless_import.err"; then
	echo "expected extensionless import to fail" >&2
	exit 1
fi
grep -Fq "E_SOURCE_NOT_FOUND" "$work_dir/extless_import.err"

# Untyped integer/float literals must not fall back to 64-bit in generic type inference
expect_sema_err "generic_int_lit_no_fallback" '
fn id<T i>(x T) T { x }
fn f() { let _ = id(1); }
' "E_INVALID_CALL"
expect_sema_err "generic_float_lit_no_fallback" '
fn id<T f>(x T) T { x }
fn f() { let _ = id(1.0); }
' "E_INVALID_CALL"

# Mutual circular module imports: functions, type bindings, and const array lengths
cat > "$work_dir/circ_a.sl" << 'EOF'
mod circ_a;
import "./circ_b.sl";

pub const let LEN_A usize = 3;
pub const let AliasA type = circ_b.ValB;

pub struct ValA {
	pub x i32,
	pub buf [circ_b.LEN_B]u8
}

pub fn from_a() i32 {
	return 10;
}

pub fn call_b() i32 {
	return circ_b.from_b();
}
EOF

cat > "$work_dir/circ_b.sl" << 'EOF'
mod circ_b;
import "./circ_a.sl";

pub const let LEN_B usize = 4;
pub const let AliasB type = circ_a.ValA;

pub struct ValB {
	pub y i32,
	pub buf [circ_a.LEN_A]u8
}

pub fn from_b() i32 {
	return 20;
}

pub fn call_a() i32 {
	return circ_a.from_a();
}
EOF

cat > "$work_dir/circ_user.sl" << 'EOF'
mod circ_user;
import "./circ_a.sl";
import "./circ_b.sl";

pub fn main() u8 {
	let a circ_b.AliasB = .{ x = circ_a.call_b(), buf = [1, 2, 3, 4] };
	let b circ_a.AliasA = .{ y = circ_b.call_a(), buf = [5, 6, 7] };
	return ((a.x + b.y) cast u8);
}
EOF
"$compiler" "$work_dir/circ_user.sl" --build.compile-only "--build.output=$work_dir/circ_user.o" --diag.warn-error --diag.color=never

# Cyclic cross-module type binding must still error with E_TYPE_BINDING_CYCLE
cat > "$work_dir/circ_alias_a.sl" << 'EOF'
mod circ_alias_a;
import "./circ_alias_b.sl";
pub const let A type = circ_alias_b.B;
EOF
cat > "$work_dir/circ_alias_b.sl" << 'EOF'
mod circ_alias_b;
import "./circ_alias_a.sl";
pub const let B type = circ_alias_a.A;
EOF
cat > "$work_dir/circ_alias_user.sl" << 'EOF'
import "./circ_alias_a.sl";
pub fn main() u8 {
	let _x circ_alias_a.A = 0;
	return 0;
}
EOF
if "$compiler" "$work_dir/circ_alias_user.sl" --build.compile-only "--build.output=$work_dir/circ_alias_user.o" --diag.color=never > /dev/null 2> "$work_dir/circ_alias.err"; then
	echo "expected cyclic type binding across modules to fail" >&2
	exit 1
fi
grep -Fq "E_TYPE_BINDING_CYCLE" "$work_dir/circ_alias.err"

# Bodyless export fn and export impl method are allowed in .sl
cat > "$work_dir/bodyless_export_ok.sl" << 'EOF'
export fn ext_stella_fn(x i32) i32;
pub struct Boxed {
	pub v i32,
}
impl Boxed {
	export fn ext_method(self *Self) i32;
}
pub fn main() u8 {
	let b = Boxed { v = 1 };
	let _ = ext_stella_fn(b.v);
	let _ = b.ext_method();
	0
}
EOF
"$compiler" "$work_dir/bodyless_export_ok.sl" --build.compile-only "--build.output=$work_dir/bodyless_export_ok.o" --diag.warn-error --diag.color=never

# Bodyless non-export/non-extern and generic functions/methods must error
expect_sema_err "bodyless_priv_fn" 'fn f() i32;' "only \`extern\` or \`export\` functions may omit a body"
expect_sema_err "bodyless_pub_fn" 'pub fn f() i32;' "only \`extern\` or \`export\` functions may omit a body"
expect_sema_err "bodyless_generic_fn" 'export fn f<T>(x T) T;' "generic functions must have a body"
expect_sema_err "bodyless_generic_impl_method" '
struct Box<T> { pub v T }
impl<T> Box<T> {
	export fn get(self *Self) T;
}
' "generic functions must have a body"

# Tuples, (), opaque, and $fn.pure semantic checks
expect_sema_err "void_removed" 'fn f() void {}' "E_UNDEFINED_TYPE"
expect_sema_err "tuple_index_oob" 'fn f() i32 { let t = (1, 2); t.2 }' "tuple index out of bounds"
expect_sema_err "tuple_destructure_arity" 'fn f() { let (a, b) = (1, 2, 3); let _ = a; let _ = b; }' "tuple pattern arity"
expect_sema_err "opaque_local_var" 'fn f() { let x opaque; }' "incomplete"
expect_sema_err "opaque_deref" 'fn f(p *opaque) { let _ = *p; }' "incomplete type"
expect_sema_err "opaque_sizeof" 'fn f() usize { @of.size(opaque) }' "incomplete"
expect_sema_err "opaque_alignof" 'fn f() usize { @of.align(opaque) }' "incomplete"
expect_sema_err "opaque_bitsof" 'fn f() usize { @of.bits(opaque) }' "incomplete"

expect_sema_err "pure_read_global" 'let mut g i32 = 1; $fn.pure fn f() i32 { g }' "cannot read global or static variable in \$fn.pure function"
expect_sema_err "pure_write_param_ptr" '$fn.pure fn f(p *mut i32) { *p = 1; }' "cannot write to external or volatile memory in \$fn.pure function"
expect_sema_err "pure_read_param_ptr" '$fn.pure fn f(p *i32) i32 { *p }' "cannot read external or volatile pointer in \$fn.pure function"
expect_sema_err "pure_call_impure" 'fn imp() i32 { 1 } $fn.pure fn f() i32 { imp() }' "cannot call non-\$fn.pure function from \$fn.pure function"
expect_sema_err "pure_asm" '$fn.pure fn f() { asm { "nop" }; }' "inline asm is not allowed in \$fn.pure functions"
expect_sema_err "pure_atomic" '$fn.pure fn f(p *mut i32) i32 { @atomic.load(p, seq_cst) }' "atomic operations are not allowed in \$fn.pure functions"
expect_sema_err "pure_fn_ptr_assign" 'fn imp() i32 { 1 } fn f() { let _p $fn.pure fn() i32 = imp; }' "E_TYPE_MISMATCH"

# Rust-style definition-time generic checking (uninstantiated generics)
expect_sema_err "generic_def_unconstrained_cast" 'fn bad<T>() T { return 0 cast T; }' "E_TYPE_MISMATCH"
expect_sema_err "generic_def_unconstrained_add" 'fn bad<T>(x T) T { return x + x; }' "E_TYPE_MISMATCH"
expect_sema_err "generic_def_wrap_on_float" 'fn bad<T f>(x T) T { return x +% x; }' "E_TYPE_MISMATCH"
expect_sema_err "generic_def_unconstrained_method" 'fn bad<T>(x T) i32 { return x.foo(); }' "E_UNKNOWN_MEMBER"
expect_sema_err "generic_def_missing_bound_forwarding" '
trait Foo { fn foo(self *Self) i32; }
fn need_foo<U Foo>(u *U) i32 { u.foo() }
fn caller<T>(x *T) i32 { need_foo(x) }
' "E_GENERIC_CONSTRAINT"
expect_sema_err "generic_def_non_const_if" 'fn bad<T>(x T, b bool) T { const if b { return x; } else { return x; } }' "compile-time condition must be a constant bool"

cat > "$work_dir/generic_def_const_if_ok.sl" << 'EOF'
fn ct_branch<const N usize>() usize {
	const if N == 0 {
		return 0;
	} else {
		return undefined_fn();
	}
}
EOF
"$compiler" "$work_dir/generic_def_const_if_ok.sl" --build.compile-only "--build.output=$work_dir/generic_def_const_if_ok.o" --diag.warn-error --diag.color=never

# Type-set overload matching at definition time
cat > "$work_dir/generic_def_typeset_ov_ok.sl" << 'EOF'
fn tag(x f16) u8 { let _ = x; 1 }
fn tag(x f32) u8 { let _ = x; 2 }
fn tag(x f64) u8 { let _ = x; 3 }
fn tag(x f128) u8 { let _ = x; 4 }
fn get_tag<T f>(x T) u8 { tag(x) }
EOF
"$compiler" "$work_dir/generic_def_typeset_ov_ok.sl" --build.compile-only "--build.output=$work_dir/generic_def_typeset_ov_ok.o" --diag.warn-error --diag.color=never

expect_sema_err "generic_def_typeset_ov_missing" '
fn tag(x f32) u8 { let _ = x; 2 }
fn tag(x f64) u8 { let _ = x; 3 }
fn get_tag<T f>(x T) u8 { tag(x) }
' "E_TYPE_MISMATCH"

expect_sema_err "generic_def_arbitrary_uint_not_finite" '
fn utag(x u8) u8 { let _ = x; 1 }
fn utag(x u16) u8 { let _ = x; 2 }
fn utag(x u32) u8 { let _ = x; 3 }
fn utag(x u64) u8 { let _ = x; 4 }
fn utag(x usize) u8 { let _ = x; 5 }
fn get_utag<T u>(x T) u8 { utag(x) }
' "E_TYPE_MISMATCH"

# Compile-time sized primitive types u<N> / i<N> / f<N>
cat > "$work_dir/of_type_width_ok.sl" << 'EOF'
fn sign_bit<T f>(x T) bool {
	let bits u<@of.bits(T)> = x bitcast _;
	let shift u<@of.bits(T)> = (@of.bits(T) - 1) cast _;
	(bits >> shift) != 0
}
fn widened<const N usize>(x u<N>) u<N + 1> {
	x cast _
}
fn main() u8 {
	let a u<13> = 7;
	let b i<3 * 8> = -1;
	let c f<32> = 1.0;
	let d = widened<13>(a);
	let _ = b;
	let _ = c;
	let _ = d;
	if sign_bit(-1.0 cast f32) { 1 } else { 0 }
}
EOF
"$compiler" "$work_dir/of_type_width_ok.sl" --build.compile-only "--build.output=$work_dir/of_type_width_ok.o" --diag.warn-error --diag.color=never

# Default parameters semantic error checks
expect_sema_err "default_param_non_trailing" 'fn f(a u32 = 1, b u32) u32 { a + b }' "non-default parameter cannot follow"
expect_sema_err "default_param_type_mismatch" 'fn f(a u32 = true) u32 { a }' "E_TYPE_MISMATCH"
expect_sema_err "default_param_self_ref" 'fn f(a u32 = a) u32 { a }' "E_UNDEFINED_NAME"
expect_sema_err "default_param_later_ref" 'fn f(a u32 = b, b u32 = 1) u32 { a + b }' "E_UNDEFINED_NAME"
expect_sema_err "default_param_impl_trait" '
trait T { fn m(self *Self, x u32 = 1) u32; }
struct S { v u32 }
impl T for S { fn m(self *Self, x u32 = 2) u32 { self.v + x } }
' "trait implementation method cannot declare default parameter values"
expect_sema_err "default_param_overload_ambig" '
fn f(a u32, b u32 = 1) u32 { a + b }
fn f(a u32, b u32 = 2, c u32 = 3) u32 { a + b + c }
fn main() u32 { f(10) }
' "ambiguous call to overloaded function"

# Self in struct / union / enum definitions
cat > "$work_dir/self_in_type_decl_ok.sl" << 'EOF'
struct HeapBlock {
	payload_size usize,
	is_free bool,
	prev ?*mut Self,
	next ?*mut Self,
}

union LinkUnion {
	next ?*mut Self,
	raw usize,
}

enum Chain {
	Empty,
	Cons(?*Self),
}

struct GenNode<T> {
	val T,
	next ?*mut Self,
}

fn use_types() u32 {
	let mut a HeapBlock = .{ payload_size = 16, is_free = false, prev = null, next = null };
	let b HeapBlock = .{ payload_size = 32, is_free = true, prev = &a, next = null };
	a.next = &a;
	let mut u0 LinkUnion = .{ raw = 0 };
	let u LinkUnion = .{ next = &u0 };
	let _ = u;
	let c Chain = Chain.Empty;
	let d Chain = Chain.Cons(&c);
	let _ = d;
	let mut n1 GenNode<u32> = .{ val = 1, next = null };
	let n2 GenNode<u32> = .{ val = 2, next = &n1 };
	let _ = b;
	n2.val
}
EOF
"$compiler" "$work_dir/self_in_type_decl_ok.sl" --build.compile-only "--build.output=$work_dir/self_in_type_decl_ok.o" --diag.warn-error --diag.color=never

expect_sema_err "self_in_free_fn" '
fn bad() Self { }
' "E_INVALID_SELF"

expect_sema_err "self_by_value_enum_cycle" '
enum Bad {
	A(Self),
}
fn main() () {}
' "by-value recursive aggregate cycle"

expect_sema_err "self_by_value_struct_cycle" '
struct Bad {
	next Self,
}
fn main() () {}
' "E_TYPE_BINDING_CYCLE"

expect_sema_err "self_by_value_union_cycle" '
union BadU {
	next Self,
}
fn main() () {}
' "E_TYPE_BINDING_CYCLE"

expect_sema_err "mutual_by_value_struct_cycle" '
struct A { b B }
struct B { a A }
fn main() () {}
' "E_TYPE_BINDING_CYCLE"

expect_sema_err "generic_by_value_struct_cycle" '
struct GenBad<T> {
	val T,
	next Self,
}
fn main() () {
	let _x ?*GenBad<u32> = null;
}
' "E_TYPE_BINDING_CYCLE"

expect_sema_err "strict_const_local_runtime" '
fn f(x i32) i32 {
	const let c i32 = x + 1;
	c
}
' "E_INVALID_CONSTANT"

expect_sema_err "strict_const_global_runtime" '
let mut g i32 = 5;
const let C i32 = g;
fn main() u8 { C cast u8 }
' "E_INVALID_CONSTANT"

expect_sema_err "strict_const_impl_runtime" '
extern fn ext_val() i32;
struct S { x i32 }
impl S {
	pub const let C i32 = ext_val();
}
fn main() u8 { S.C cast u8 }
' "E_INVALID_CONSTANT"

expect_sema_err "strict_const_tuple_destructure" '
fn main() () {
	const let (a, b) = (1, 2);
	let _ = a + b;
}
' "E_INVALID_CONSTANT"

expect_sema_err "const_fn_runtime_arg" '
const fn double(x i32) i32 { x * 2 }
fn main() u8 {
	let mut n i32 = 5;
	double(n) cast u8
}
' "E_INVALID_CONSTANT"

expect_sema_err "const_fn_runtime_receiver" '
struct Boxed { pub v i32 }
impl Boxed {
	pub const fn get(self *Self) i32 { self.v }
}
fn main() u8 {
	let mut b = Boxed { v = 3 };
	b.get() cast u8
}
' "E_INVALID_CONSTANT"

expect_sema_err "const_fn_calls_non_const" '
fn runtime_helper() i32 { 1 }
const fn bad() i32 { runtime_helper() }
fn main() u8 { bad() cast u8 }
' "E_INVALID_CONSTANT"

expect_sema_err "const_fn_addr_of" '
const fn f(x i32) i32 { x + 1 }
fn main() () {
	let _p = &f;
}
' "E_INVALID_CONSTANT"

expect_sema_err "const_fn_as_value" '
const fn f(x i32) i32 { x + 1 }
fn main() () {
	let _fp = f;
}
' "E_INVALID_CONSTANT"

expect_sema_err "opt_inline_conflict" '
$[opt.inline, !opt.inline]
fn f(x i32) i32 { x + 1 }
fn main() u8 { f(1) cast u8 }
' "E_INVALID_ATTRIBUTE"

expect_sema_err "stringify_missing_arg" '
fn main() u8 {
	let _ = @syn.stringify();
	0
}
' "E_INVALID_CALL"

# Generic function with deferred const if must not emit false unused-parameter warnings
cat > "$work_dir/generic_const_if_used.sl" << 'EOF'
fn widen<T u>(x T) u64 {
	const if @of.bits(T) <= 32 {
		x cast u64
	} else {
		x cast u64
	}
}
pub fn main() u8 {
	(widen<u16>(7) + widen<u64>(3)) cast u8
}
EOF
"$compiler" "$work_dir/generic_const_if_used.sl" --emit.ir --diag.warn-error "--build.output=$work_dir/generic_const_if_used.ll"

# Generic function without deferred const if still warns on genuinely unused parameters
cat > "$work_dir/generic_unused_param.sl" << 'EOF'
fn ignore_param<T u>(x T) u8 {
	0
}
pub fn main() u8 {
	ignore_param<u32>(1)
}
EOF
if "$compiler" "$work_dir/generic_unused_param.sl" --emit.ir --diag.warn-error "--build.output=$work_dir/generic_unused_param.ll" 2>"$work_dir/generic_unused_param.err"; then
	echo "expected unused parameter warning in generic_unused_param.sl" >&2
	exit 1
fi
grep -q "unused parameter" "$work_dir/generic_unused_param.err"

expect_sema_err "const_method_as_value" '
struct S { pub x i32 }
impl S {
	pub const fn get(self *Self) i32 { self.x }
}
fn main() u8 {
	let _fp = S.get;
	0
}
' "E_INVALID_CONSTANT"

# Guarded branch/early-return/short-circuit arithmetic must not become unconditional preconditions
cat > "$work_dir/guarded_precond.sl" << 'EOF'
fn is_pow2(x usize) bool {
	if x == 0 {
		return false;
	}
	(x & (x - 1)) == 0
}

fn diff_dir(a usize, b usize) usize {
	if b <= a {
		return a - b;
	}
	b - a
}

fn short_circuit(x usize) bool {
	x != 0 && (x - 1) == 0
}

pub fn main() u8 {
	let a = is_pow2(0);
	let b = diff_dir(16, 32) + diff_dir(32, 16);
	let c = short_circuit(0);
	if a || b != 32 || c { 1 } else { 0 }
}
EOF
"$compiler" "$work_dir/guarded_precond.sl" --emit.ir "--build.output=$work_dir/guarded_precond.ll"

# Unconditional entry-path overflow still triggers E_INTEGER_OVERFLOW at call site
expect_sema_err "uncond_precond_overflow" '
fn dec(x u32) u32 { x - 1 }
pub fn main() u8 { dec(0) cast u8 }
' "E_INTEGER_OVERFLOW"

expect_sema_err "local_static_non_const_init" '
fn f(x i32) i32 {
	let static s i32 = x + 1;
	s
}
pub fn main() u8 { f(1) cast u8 }
' "E_INVALID_CONSTANT"

expect_sema_err "local_tls_in_pure" '
$fn.pure
fn f() i32 {
	let thread_local x i32 = 1;
	x
}
pub fn main() u8 { f() cast u8 }
' "E_INVALID_ATTRIBUTE"

expect_sema_err "ufcs_macro_non_macro_bang" '
struct S { pub x i32 }
impl S {
	pub fn get(self *Self) i32 { self.x }
}
pub fn main() u8 {
	let s S = .{ x = 1 };
	s.get!() cast u8
}
' "cannot invoke non-macro with"

expect_sema_err "no_ufcs_free_fn" '
struct S { pub x i32 }
fn helper(s *S) i32 { s.x }
pub fn main() u8 {
	let s S = .{ x = 1 };
	s.helper() cast u8
}
' "no field or method"

expect_sema_err "assoc_fn_not_method" '
struct S { pub x i32 }
impl S {
	pub fn init(v i32) Self { .{ x = v } }
}
pub fn main() u8 {
	let s S = .{ x = 1 };
	let _ = s.init(2);
	0
}
' "is an associated function, not a method"

expect_sema_err "mut_method_on_immut_lval" '
struct S { pub x i32 }
impl S { pub fn inc(s *mut Self) { s.x += 1; } }
pub fn main() u8 {
	let s S = .{ x = 1 };
	s.inc();
	0
}
' "immutable or temporary place"

expect_sema_err "mut_macro_on_immut_lval" '
struct S { pub x i32 }
impl S { pub macro inc(s *mut Self) { s.x += 1; } }
pub fn main() u8 {
	let s S = .{ x = 1 };
	s.inc!();
	0
}
' "immutable or temporary place"

expect_sema_err "mut_method_on_rvalue" '
struct S { pub x i32 }
impl S {
	pub fn make() Self { .{ x = 1 } }
	pub fn inc(s *mut Self) { s.x += 1; }
}
pub fn main() u8 {
	S.make().inc();
	0
}
' "rvalue temporary"

expect_sema_err "mut_macro_on_rvalue" '
struct S { pub x i32 }
impl S {
	pub fn make() Self { .{ x = 1 } }
	pub macro inc(s *mut Self) { s.x += 1; }
}
pub fn main() u8 {
	S.make().inc!();
	0
}
' "rvalue temporary"

expect_sema_err "mut_method_on_rvalue_field" '
struct Inner { pub x i32 }
impl Inner { pub fn inc(s *mut Self) { s.x += 1; } }
struct Outer { pub inner Inner }
fn make() Outer { .{ inner = .{ x = 1 } } }
pub fn main() u8 {
	make().inner.inc();
	0
}
' "immutable or temporary place"

expect_sema_err "mut_method_on_rvalue_array_elem" '
struct Inner { pub x i32 }
impl Inner { pub fn inc(s *mut Self) { s.x += 1; } }
fn make_arr() [2]Inner { [.{ x = 1 }, .{ x = 2 }] }
pub fn main() u8 {
	make_arr()[0].inc();
	0
}
' "immutable or temporary place"

expect_sema_err "mut_method_through_immut_ptr" '
struct S { pub x i32 }
impl S { pub fn inc(s *mut Self) { s.x += 1; } }
pub fn main() u8 {
	let mut s S = .{ x = 1 };
	let p *S = &s;
	p.inc();
	0
}
' "through immutable pointer"

expect_sema_err "mut_method_through_immut_ptr_field" '
struct Inner { pub x i32 }
impl Inner { pub fn inc(s *mut Self) { s.x += 1; } }
struct Outer { pub inner Inner }
pub fn main() u8 {
	let mut o Outer = .{ inner = .{ x = 1 } };
	let p *Outer = &o;
	p.inner.inc();
	0
}
' "immutable or temporary place"

expect_sema_err "addr_of_rvalue_no_mut_bypass_type" '
struct S { pub x i32 }
impl S {
	pub fn make() Self { .{ x = 1 } }
	pub fn inc(s *mut Self) { s.x += 1; }
}
pub fn main() u8 {
	S.inc(&S.make());
	0
}
' "cannot convert immutable pointer to mutable pointer"

expect_sema_err "addr_of_rvalue_no_mut_bypass_trait" '
trait T { fn inc(s *mut Self); }
struct S { pub x i32 }
impl S { pub fn make() Self { .{ x = 1 } } }
impl T for S { pub fn inc(s *mut Self) { s.x += 1; } }
pub fn main() u8 {
	T.inc(&S.make());
	0
}
' "E_TYPE_MISMATCH"

expect_sema_err "addr_of_rvalue_field_no_mut_bypass" '
struct Inner { pub x i32 }
impl Inner { pub fn inc(s *mut Self) { s.x += 1; } }
struct Outer { pub inner Inner }
fn make() Outer { .{ inner = .{ x = 1 } } }
pub fn main() u8 {
	Inner.inc(&make().inner);
	0
}
' "cannot convert immutable pointer to mutable pointer"

expect_sema_err "trait_macro_override_forbidden" '
trait T {
	fn push(s *mut Self, v i32);
	pub macro push(s *mut Self, a i32, b i32) { s.push(a + b); }
}
struct S { pub x i32 }
impl T for S {
	pub fn push(s *mut Self, v i32) { s.x += v; }
	pub macro push(s *mut Self, a i32, b i32) { s.push(a * b); }
}
' "cannot override trait macro"

expect_sema_err "ambiguous_trait_methods" '
trait A { fn foo(s *Self) i32; }
trait B { fn foo(s *Self) i32; }
struct S { pub x i32 }
impl A for S { pub fn foo(s *Self) i32 { s.x } }
impl B for S { pub fn foo(s *Self) i32 { s.x + 1 } }
pub fn main() u8 {
	let s S = .{ x = 1 };
	s.foo() cast u8
}
' "ambiguous method"

expect_sema_err "unused_non_unit_if_no_else" '
fn f(c bool) i32 {
	if c {
		42
	}
	0
}
' "unused non-unit expression"

expect_sema_err "unused_non_unit_if_else_stmt" '
fn f(c bool) i32 {
	if c { 1 } else { 2 }
	0
}
' "unused non-unit expression"

expect_sema_err "unused_non_unit_for_body" '
fn f() i32 {
	for let mut i i32 = 0; i < 3; i += 1 {
		i + 1
	}
	0
}
' "unused non-unit expression"

expect_sema_err "unused_non_unit_nested_if_missing_return" '
fn f(a bool, b bool) i32 {
	if a {
		if b { -1 } else { 1 }
	}
	0
}
' "unused non-unit expression"

expect_sema_err "generic_trait_arity_missing" '
trait Rng<T u> { fn next(g *mut Self) T; }
struct S { v u32 }
impl Rng for S { fn next(g *mut Self) u32 { g.v } }
' "expects 1 generic argument(s), got 0"

expect_sema_err "generic_trait_arity_extra" '
trait Rng<T u> { fn next(g *mut Self) T; }
struct S { v u32 }
impl Rng<u32, u64> for S { fn next(g *mut Self) u32 { g.v } }
' "expects 1 generic argument(s), got 2"

expect_sema_err "generic_trait_constraint_violation" '
trait Rng<T u> { fn next(g *mut Self) T; }
struct S { v f32 }
impl Rng<f32> for S { fn next(g *mut Self) f32 { g.v } }
' "does not satisfy"

expect_sema_err "generic_trait_dup_concrete" '
trait Rng<T u> { fn next(g *mut Self) T; }
struct S { v u32 }
impl Rng<u32> for S { fn next(g *mut Self) u32 { g.v } }
impl Rng<u32> for S { fn next(g *mut Self) u32 { g.v + 1 } }
' "overlapping implementation of trait"

expect_sema_err "generic_trait_overlap_gen_then_conc" '
trait Marker { fn m(s *Self) u32; }
trait Rng<T> { fn next(g *mut Self) T; }
struct Box<T> { v T }
struct Elem { x u32 }
impl<T Marker> Rng<T> for Box<T> { fn next(g *mut Self) T { g.v } }
impl Rng<Elem> for Box<Elem> { fn next(g *mut Self) Elem { g.v } }
impl Marker for Elem { fn m(s *Self) u32 { s.x } }
' "overlapping implementation of trait"

expect_sema_err "generic_trait_overlap_conc_then_gen" '
trait Marker { fn m(s *Self) u32; }
trait Rng<T> { fn next(g *mut Self) T; }
struct Box<T> { v T }
struct Elem { x u32 }
impl Rng<Elem> for Box<Elem> { fn next(g *mut Self) Elem { g.v } }
impl<T Marker> Rng<T> for Box<T> { fn next(g *mut Self) T { g.v } }
impl Marker for Elem { fn m(s *Self) u32 { s.x } }
' "overlapping implementation of trait"

expect_sema_err "generic_trait_overlap_gen_vs_gen" '
trait Rng<T> { fn next(g *mut Self) T; }
struct Box<T> { v T }
impl<T> Rng<u32> for Box<T> { fn next(g *mut Self) u32 { 0 } }
impl<U> Rng<U> for Box<U> { fn next(g *mut Self) U { g.v } }
' "overlapping implementation of trait"

expect_sema_err "generic_trait_unsatisfied_bound" '
trait Rng<T u> { fn next(g *mut Self) T; }
struct S { v u32 }
impl Rng<u32> for S { fn next(g *mut Self) u32 { g.v } }
fn take64<R Rng<u64>>(r *mut R) u64 { r.next() }
pub fn main() u8 {
	let mut s S = .{ v = 1 };
	take64(&s) cast u8
}
' "does not implement trait"

expect_sema_err "generic_trait_ambig_bound_infer" '
trait Rng<T u> { fn next(g *mut Self) T; }
struct Dual { v32 u32, v64 u64 }
impl Rng<u32> for Dual { fn next(g *mut Self) u32 { g.v32 } }
impl Rng<u64> for Dual { fn next(g *mut Self) u64 { g.v64 } }
fn draw<T u, R Rng<T>>(r *mut R) T { r.next() }
pub fn main() u8 {
	let mut d Dual = .{ v32 = 1, v64 = 2 };
	draw(&d) cast u8
}
' "ambiguous generic argument"

expect_sema_err "generic_trait_ambig_method_call" '
trait Rng<T u> { fn next(g *mut Self) T; }
struct Dual { v32 u32, v64 u64 }
impl Rng<u32> for Dual { fn next(g *mut Self) u32 { g.v32 } }
impl Rng<u64> for Dual { fn next(g *mut Self) u64 { g.v64 } }
pub fn main() u8 {
	let mut d Dual = .{ v32 = 1, v64 = 2 };
	d.next() cast u8
}
' "ambiguous method"

# Inferred literal locals in compound/plain assignments and nested binary expressions
cat > "$work_dir/inferred_lit_compound_assign.sl" << 'EOF'
pub fn main() u8 {
	let mut soma = 0;
	for let mut i i32 = 1; i <= 10; i += 1 {
		soma += i;
	}
	let mut plain = 0;
	let step i32 = 2;
	plain = plain + step;

	let mut delayed = 0;
	delayed += 1;
	delayed += step;

	let mut a = 0;
	let mut b = 0;
	a += b;
	b += step;

	let nested = a + (0 + step);

	let mut cond_var = 0;
	cond_var = if soma > 50 { step } else { 1 };

	let _ = plain + delayed + nested + cond_var;
	0
}
EOF
"$compiler" "$work_dir/inferred_lit_compound_assign.sl" --diag.color=never --build.compile-only --build.output="$work_dir/inferred_lit_compound_assign.o"

expect_sema_err "inferred_lit_assign_conflict_in_rhs" '
fn f(y i64) {
	let mut soma = 0;
	soma = { let _ i32 = soma; y };
}
' "assignment type mismatch"

expect_sema_err "immutable_ptr_deref_assign" '
fn f(p *i32) {
	*p = 1;
}
' "E_IMMUTABLE_ASSIGNMENT"

expect_sema_err "immutable_ptr_deref_compound_assign" '
fn f(p *i32) {
	*p += 1;
}
' "E_IMMUTABLE_ASSIGNMENT"

expect_sema_err "immutable_slice_index_assign" '
fn f(s []i32) {
	s[0] = 1;
}
' "E_IMMUTABLE_ASSIGNMENT"

expect_sema_err "immutable_ptr_member_assign" '
struct S { x i32 }
fn f(p *S) {
	p.x = 1;
}
' "E_IMMUTABLE_ASSIGNMENT"

expect_sema_err "immutable_array_index_assign" '
fn f() {
	let arr [2]i32 = [1, 2];
	arr[0] = 3;
}
' "E_IMMUTABLE_ASSIGNMENT"

expect_sema_err "immutable_struct_member_assign" '
struct S { x i32 }
fn f() {
	let s S = .{ x = 1 };
	s.x = 2;
}
' "E_IMMUTABLE_ASSIGNMENT"

expect_sema_err "non_lvalue_assign" '
fn f() {
	1 = 2;
}
' "E_INVALID_ASSIGNMENT"

expect_sema_err "match_tuple_variant_too_few" '
enum Shape u8 { Circle(i32), Rect(i32, i32), Point }
fn f(s Shape) i32 {
	match s {
		.Rect(w) => w,
		_ => 0,
	}
}
' "tuple variant pattern expects 2 binding(s), got 1"

expect_sema_err "match_tuple_variant_too_many" '
enum Shape u8 { Circle(i32), Rect(i32, i32), Point }
fn f(s Shape) i32 {
	match s {
		.Rect(w, h, z) => w + h,
		_ => 0,
	}
}
' "tuple variant pattern expects 2 binding(s), got 3"

expect_sema_err "match_unit_variant_payload" '
enum Shape u8 { Circle(i32), Point }
fn f(s Shape) i32 {
	match s {
		.Point(x) => 1,
		_ => 0,
	}
}
' "unit enum variant does not take a payload"

expect_sema_err "match_tuple_variant_struct_syntax" '
enum Shape u8 { Rect(i32, i32) }
fn f(s Shape) i32 {
	match s {
		.Rect { a = x } => 1,
		_ => 0,
	}
}
' "tuple variant cannot use struct pattern"

expect_sema_err "match_struct_variant_tuple_syntax" '
enum Msg u8 { Move { x i32, y i32 } }
fn f(m Msg) i32 {
	match m {
		.Move(a, b) => 1,
		_ => 0,
	}
}
' "struct variant pattern must use struct syntax"

expect_sema_err "match_struct_variant_unknown_field" '
enum Msg u8 { Move { x i32, y i32 } }
fn f(m Msg) i32 {
	match m {
		.Move { x, bogus = b } => x,
		_ => 0,
	}
}
' "unknown field in struct variant pattern"

expect_sema_err "match_struct_variant_dup_field" '
enum Msg u8 { Move { x i32, y i32 } }
fn f(m Msg) i32 {
	match m {
		.Move { x = a, x = b } => a + b,
		_ => 0,
	}
}
' "duplicate field in struct variant pattern"

expect_sema_err "match_unknown_variant_pattern" '
enum Shape u8 { Circle(i32) }
fn f(s Shape) i32 {
	match s {
		.Nope(x) => 1,
		_ => 0,
	}
}
' "unknown enum variant"

# Dotted `mod` blocks and dotted namespace-qualified top-level declarations
cat > "$work_dir/dotted_ns_lib.sl" << 'EOF'
pub mod find.stdlib {
	pub fn base() i32 {
		10
	}
}

pub fn find.stdlib.bar() i32 {
	base() + OFFSET
}

pub macro find.stdlib.add_one(x i32) i32 {
	x + 1
}

pub struct find.stdlib.Pair {
	pub a i32,
	pub b i32
}

pub enum find.stdlib.Kind u8 {
	One = 1,
	Two = 2
}

pub const let find.stdlib.OFFSET i32 = 5;
pub const let find.stdlib.Num type = i32;
EOF

cat > "$work_dir/dotted_ns_main.sl" << 'EOF'
import "./dotted_ns_lib.sl";

pub fn main() u8 {
	let n find.stdlib.Num = find.stdlib.bar();
	let p find.stdlib.Pair = .{ a = n, b = find.stdlib.add_one!(3) };
	let k find.stdlib.Kind = .Two;
	((p.a + p.b + (k cast i32)) cast u8)
}
EOF
"$compiler" "$work_dir/dotted_ns_main.sl" --diag.color=never

expect_sema_err "qualified_immut_global_assign" '
pub let a.b.X i32 = 1;
fn f() {
	a.b.X = 2;
}
' "E_IMMUTABLE_ASSIGNMENT"
