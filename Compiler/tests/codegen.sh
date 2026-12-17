#!/bin/sh
set -eu

compiler=$1
work_dir=$2
std_include="--src.include=$3"

mkdir -p "$work_dir"

cat > "$work_dir/prog.sl" << 'EOF'
struct Pair {
	pub a i32,
	pub b i32,
}

const let BASE i32 = 10;

fn sum_pair(p Pair) i32 {
	return p.a + p.b;
}

pub fn main() u8 {
	let mut p Pair = .{ a = BASE, b = 12 };
	let mut acc i32 = sum_pair(p);
	for let mut i i32 = 0; i < 4; i += 1 {
		if i == 2 {
			continue;
		}
		acc += i;
	}
	// acc = 10 + 12 + 0 + 1 + 3 = 26
	let ptr *mut i32 = &p.a;
	*ptr = acc;
	return p.a cast u8;
}
EOF

# 1. Emit LLVM IR
"$compiler" "$work_dir/prog.sl" --emit.ir "--build.output=$work_dir/prog.ll"
grep -Fq 'define ' "$work_dir/prog.ll"
grep -Fq 'st$main()' "$work_dir/prog.ll"

# 2. Emit object file
"$compiler" "$work_dir/prog.sl" --build.compile-only "--build.output=$work_dir/prog.o"
test -s "$work_dir/prog.o"

# 3. Compile and link executable, then run and verify exit code 26
"$compiler" "$work_dir/prog.sl" "--build.output=$work_dir/prog_bin"
set +e
"$work_dir/prog_bin"
rc=$?
set -e
if [ "$rc" -ne 26 ]; then
	echo "expected exit code 26, got $rc" >&2
	exit 1
fi

# 4. Default trait methods with optional override
cat > "$work_dir/trait_default.sl" << 'EOF'
trait Counter {
	fn base(self *Self) i32;
	fn bonus(self *Self) i32 {
		return self.base() + 5;
	}
}

struct A {
	pub v i32
}

struct B {
	pub v i32
}

impl Counter for A {
	fn base(self *Self) i32 {
		return self.v;
	}
}

impl Counter for B {
	fn base(self *Self) i32 {
		return self.v;
	}
	fn bonus(self *Self) i32 {
		return self.base() + 20;
	}
}

struct Box<T> {
	pub item T
}

impl<T> Counter for Box<T> {
	fn base(self *Self) i32 {
		return 3;
	}
}

pub fn main() u8 {
	let a A = .{ v = 10 };
	let b B = .{ v = 10 };
	let bx Box<i32> = .{ item = 99 };
	// a.bonus() = 15, b.bonus() = 30, bx.bonus() = 8 -> 53
	return (a.bonus() + b.bonus() + bx.bonus()) cast u8;
}
EOF

"$compiler" "$work_dir/trait_default.sl" "--build.output=$work_dir/trait_default_bin"
set +e
"$work_dir/trait_default_bin"
rc=$?
set -e
if [ "$rc" -ne 53 ]; then
	echo "expected exit code 53, got $rc" >&2
	exit 1
fi

# 5. Redesign features end-to-end: Type{}, .{}, tail exprs, mutcast, [*]u8, local inference, optional -> void
cat > "$work_dir/redesign.sl" << 'EOF'
struct Vec2 {
	pub x i32,
	pub y i32
}

enum Op {
	Add(i32, i32),
	Val(i32)
}

fn bump(p *mut i32, delta i32) {
	*p += delta;
}

fn eval_op(op Op) i32 {
	match op {
		.Add(a, b) => a + b,
		.Val(v) => v,
	}
}

fn pick<A, B>(a A, b B) B {
	let _ = a;
	b
}

pub fn main() u8 {
	let v = Vec2 { x = 10, y = 20 };
	let w Vec2 = .{ x = 1, y = 2 };
	let sum = {
		let base = v.x + v.y;
		if base > 20 { base + w.x } else { 0 }
	};
	let cp *i32 = &sum;
	let mut total = eval_op(Op.Add(sum, w.y));
	let mp *mut i32 = cp mutcast;
	bump(mp, 4);
	total += sum;
	let cs [*]u8 = c"AB";
	let c0 i32 = cs[0] cast _;
	let b0 u32 = c0 bitcast _;
	let p_inf *mut _ = &total;
	let picked i32 = pick<i32, _>(1 cast i32, *p_inf);
	// sum = 31 + 4 = 35; eval_op = 33; total = 68; b0 = 65 -> 68 - 65 = 3
	(picked - (b0 cast i32)) cast _
}
EOF

"$compiler" "$work_dir/redesign.sl" "--build.output=$work_dir/redesign_bin"
set +e
"$work_dir/redesign_bin"
rc=$?
set -e
if [ "$rc" -ne 3 ]; then
	echo "expected exit code 3, got $rc" >&2
	exit 1
fi

# Optional runtime bounds-checking (--rt.bounds-check, off by default)
cat > "$work_dir/rt_bounds.sl" << 'EOF'
pub fn add_dyn(a u8, b u8) u8 {
	a + b
}

pub fn add_proven_safe(x u8) u8 {
	if x < 100 {
		return x + 50;
	}
	0
}

pub fn main(argc usize, _argv [*][*]u8) u8 {
	let d u8 = (argc cast u8) +% 9;
	let a u8 = add_dyn(d, 20);
	let b u8 = add_proven_safe(40);
	a + b
}
EOF

# Off by default: should not emit llvm.trap
"$compiler" "$work_dir/rt_bounds.sl" "--emit.ir" "--build.output=$work_dir/rt_bounds_default.ll"
if grep -q "llvm.trap" "$work_dir/rt_bounds_default.ll"; then
	echo "expected no llvm.trap by default" >&2
	exit 1
fi

# Enabled with --rt.bounds-check: emits llvm.sadd.with.overflow.i8 and llvm.trap for add_dyn
"$compiler" "$work_dir/rt_bounds.sl" "--rt.bounds-check" "--emit.ir" "--build.output=$work_dir/rt_bounds_on.ll"
if ! grep -q "llvm.sadd.with.overflow.i8\|llvm.uadd.with.overflow.i8" "$work_dir/rt_bounds_on.ll"; then
	echo "expected overflow intrinsic with --rt.bounds-check" >&2
	exit 1
fi
if ! grep -q "llvm.trap" "$work_dir/rt_bounds_on.ll"; then
	echo "expected llvm.trap with --rt.bounds-check" >&2
	exit 1
fi

"$compiler" "$work_dir/rt_bounds.sl" "--rt.bounds-check" "--build.output=$work_dir/rt_bounds_bin"
set +e
"$work_dir/rt_bounds_bin"
rc=$?
set -e
if [ "$rc" -ne 120 ]; then
	echo "expected exit code 120, got $rc" >&2
	exit 1
fi
# Passing 240+ args makes d = 241..250 -> d + 20 overflows u8 -> runtime llvm.trap!
set +e
"$work_dir/rt_bounds_bin" $(seq 1 240)
rc_trap=$?
set -e
if [ "$rc_trap" -eq 0 ]; then
	echo "expected runtime trap on u8 overflow with --rt.bounds-check" >&2
	exit 1
fi

# Runtime array/slice bounds check with --rt.bounds-check
cat > "$work_dir/rt_arr_bounds.sl" << 'EOF'
pub fn get_elem(arr *[4]i32, i usize) i32 {
	(*arr)[i]
}

pub fn main(argc usize, _argv [*][*]u8) u8 {
	let arr [4]i32 = [10, 20, 30, 40];
	get_elem(&arr, argc - 1) cast u8
}
EOF

"$compiler" "$work_dir/rt_arr_bounds.sl" "--rt.bounds-check" "--build.output=$work_dir/rt_arr_bin"
set +e
"$work_dir/rt_arr_bin" a
rc_ok=$?
"$work_dir/rt_arr_bin" a b c d e
rc_oob=$?
set -e
if [ "$rc_ok" -ne 20 ]; then
	echo "expected exit code 20 for in-bounds arr[1], got $rc_ok" >&2
	exit 1
fi
if [ "$rc_oob" -eq 0 ]; then
	echo "expected runtime trap on out-of-bounds arr[5] with --rt.bounds-check" >&2
	exit 1
fi

# `pub` vs `export` linkage, visibility, and calling convention
cat > "$work_dir/pub_vs_export.sl" << 'EOF'
pub fn pub_only(x i32) i32 {
	return x + 1;
}

export fn exp_stella(x i32) i32 {
	return x + 2;
}

$fn.abi(c)
export fn exp_c(x i32) i32 {
	return x + 3;
}

pub fn main() u8 {
	return pub_only(1) cast u8;
}
EOF

"$compiler" "$work_dir/pub_vs_export.sl" "--emit.ir" "--build.output=$work_dir/pub_vs_export.ll"
if ! grep -Eq "define hidden fastcc (noundef )?i32 @.*pub_only" "$work_dir/pub_vs_export.ll"; then
	echo "expected pub_only to have hidden fastcc in --emit.ir" >&2
	exit 1
fi
if ! grep -Eq "define fastcc (noundef )?i32 @.*exp_stella" "$work_dir/pub_vs_export.ll"; then
	echo "expected exp_stella to have default-visibility external fastcc in --emit.ir" >&2
	exit 1
fi
if ! grep -Eq "define (noundef )?i32 @.*exp_c" "$work_dir/pub_vs_export.ll"; then
	echo "expected exp_c to have default-visibility C ABI in --emit.ir" >&2
	exit 1
fi

# --opt.base variants
for mode in none perf.low perf.medium perf.high size.compact size.minimal; do
	"$compiler" "$work_dir/pub_vs_export.sl" "--opt.base=$mode" "--build.output=$work_dir/opt_$mode"
	set +e
	"$work_dir/opt_$mode"
	rc=$?
	set -e
	if [ "$rc" -ne 2 ]; then
		echo "expected exit code 2 for --opt.base=$mode, got $rc" >&2
		exit 1
	fi
done

# @of.name.type and @of.name.tag
cat > "$work_dir/of_name.sl" << 'EOF'
import "std/str.sl";

struct Box<T> {
	pub val T,
}

enum Color u8 {
	Red,
	Green = 5,
	Blue,
}

enum Value {
	None,
	Int(i32),
}

fn type_name<T>() []u8 {
	@of.name.type(T)
}

fn pick_color(flag bool) Color {
	if flag { Color.Green } else { Color.Blue }
}

fn pick_val(flag bool) Value {
	if flag { Value.Int(42) } else { Value.None }
}

pub fn main() u8 {
	let x i32 = 10;
	if !std.str.eq(@of.name.type(i32), "i32") {
		return 1;
	}
	if !std.str.eq(@of.name.type([]u8), "[]u8") {
		return 2;
	}
	if !std.str.eq(@of.name.type([4]u8), "[4]u8") {
		return 3;
	}
	if !std.str.eq(@of.name.type(x), "i32") {
		return 4;
	}
	if !std.str.eq(type_name<Color>(), "Color") {
		return 5;
	}
	if !std.str.eq(@of.name.type(Box<i32>), "Box<i32>") {
		return 6;
	}
	let c Color = pick_color(true);
	if !std.str.eq(@of.name.tag(c), "Green") {
		return 7;
	}
	let c2 Color = pick_color(false);
	if !std.str.eq(@of.name.tag(c2), "Blue") {
		return 8;
	}
	let v Value = pick_val(true);
	if !std.str.eq(@of.name.tag(v), "Int") {
		return 9;
	}
	let v2 Value = pick_val(false);
	if !std.str.eq(@of.name.tag(v2), "None") {
		return 10;
	}
	return 0;
}
EOF

"$compiler" "$work_dir/of_name.sl" "$std_include" "--build.output=$work_dir/of_name_bin"
set +e
"$work_dir/of_name_bin"
rc=$?
set -e
if [ "$rc" -ne 0 ]; then
	echo "expected exit code 0 for of_name test, got $rc" >&2
	exit 1
fi

# 0..N for headers, @of.len(...), and compile-time for unrolling over ...[i]
cat > "$work_dir/ct_for_varargs.sl" << 'EOF'
import "std/str.sl";

fn score_one<T>(x T) usize {
	if std.str.eq(@of.name.type(T), "i32") {
		return 10;
	}
	if std.str.eq(@of.name.type(T), "[]u8") {
		return 20;
	}
	if std.str.eq(@of.name.type(T), "bool") {
		return 30;
	}
	let _ = x;
	return 1;
}

macro sum_varargs(acc *mut usize, ...) {
	const for let mut i usize = 0; i < @of.len(...); i += 1 {
		*acc += score_one(...[i]);
	}
}

macro count_varargs(...) usize {
	@of.len(...)
}

pub fn main() u8 {
	if @of.len([7]u8) != 7 {
		return 1;
	}
	if count_varargs!() != 0 {
		return 2;
	}
	if count_varargs!(1, 2, 3) != 3 {
		return 3;
	}
	let mut total usize = 0;
	sum_varargs!(&total, 42 cast i32, "hello", true);
	if total != 60 {
		return 4;
	}
	// 0..N semicolon for: 2 inits + cond + 2 steps
	let mut acc usize = 0;
	for let mut i usize = 0; let mut j usize = 10; i < j; i += 1; j -= 1 {
		acc += 1;
	}
	if acc != 5 {
		return 5;
	}
	// 2-clause for: init; cond
	let mut k usize = 0;
	for let mut c usize = 0; c < 3 {
		k += 1;
		c += 1;
	}
	if k != 3 {
		return 6;
	}
	return 0;
}
EOF

"$compiler" "$work_dir/ct_for_varargs.sl" "$std_include" "--build.output=$work_dir/ct_for_varargs_bin"
set +e
"$work_dir/ct_for_varargs_bin"
rc=$?
set -e
if [ "$rc" -ne 0 ]; then
	echo "expected exit code 0 for ct_for_varargs test, got $rc" >&2
	exit 1
fi

# Selected module imports, value blocks, and per-instantiation expansion.
cat > "$work_dir/explicit_const_dep.sl" << 'EOF'
mod explicit_const_dep;

const if #feature {
	/// Returns the offset supplied by the selected dependency.
	pub fn offset() usize {
		3
	}
} else {
	import "./absent_dep.sl";
}
EOF

cat > "$work_dir/explicit_const.sl" << 'EOF'
const let ENABLED bool = const {
	let feature bool = #feature;
	if true {
		feature
	} else {
		false
	}
};
const {
	if ENABLED {
		import "./explicit_const_dep.sl";

		/// Holds the size of an element or a running total.
		pub const let Size type = usize;

		const let SELECTED bool = true;
	} else {
		import "./absent.sl";

		const let INVALID Unknown = missing;
	}
}

const if !SELECTED {
	import "./also_absent.sl";
}

fn count<const N usize>() usize {
	const if N == 0 {
		@of.len([N]u8)
	} else if N == 1 {
		@of.len([N]u8)
	} else {
		undefined_function()
	}
}

fn marker<const N u64>() u64 {
	N
}

fn score<T>(value T) usize {
	let _ = value;
	@of.size(T)
}

macro accumulate(total *mut usize, ...) {
	const for let mut i usize = 0; i < @of.len(...); i += 1 {
		for let mut j usize = 0; j < 2; j += 1 {
			if j == 0 {
				*total = *total * 10 + score(...[i]);
			} else {
				*total += 1;
			}
		}
	}
}

macro append_digits(total *mut usize, ...) {
	const for let mut i usize = 0; i < @of.len(...); i += 1 {
		*total = *total * 10 + ...[i];
	}
}

macro forward_digits(total *mut usize, ...) {
	const for let mut i usize = 0; i < @of.len(...); i += 1 {
		append_digits!(total, ...[i]);
	}
}

macro runtime_count(...) usize {
	let mut count usize = 0;
	for let mut i usize = 0; i < @of.len(...); i += 1 {
		count += 1;
	}
	if @of.len(...) == 0 {
		count += 3;
	}
	count
}

/// Checks the behavior of compile-time and runtime control flow.
pub fn main() u8 {
	let mut total Size = 0;
	accumulate!(&total);
	accumulate!(&total, 1 cast u8, 2 cast u32);
	let value usize = const {
		let k usize = count<0>() + count<1>();
		if true {
			k + explicit_const_dep.offset()
		} else {
			missing
		}
	};
	if total != 25 || value != 4 || runtime_count!() != 3 || runtime_count!(true, 0) != 2 {
		return 1;
	}
	if marker<4294967296>() != 4294967296 || marker<4294967297>() != 4294967297 {
		return 2;
	}
	let mut digits usize = 0;
	forward_digits!(&digits, 1 cast usize, 2 cast usize);
	if digits != 12 {
		return 3;
	}
	let mut sum i32 = 0;
	const for let mut i i32 = -2; i < 1; i += 1 {
		sum += i;
	}
	if sum != -3 {
		return 4;
	}
	0
}
EOF

"$compiler" "$work_dir/explicit_const.sl" --src.flag=feature "--build.output=$work_dir/explicit_const"
"$work_dir/explicit_const"

# Flag selection uses the explicit target even when the host is a different architecture and OS.
cat > "$work_dir/target_const.sl" << 'EOF'
const if #os.windows && #arch.aarch64 && #bits.64 {
	/// Reports whether the expected target was selected.
	pub export fn target_ok() bool {
		true
	}
} else {
	import "./absent.sl";
}
EOF
"$compiler" "$work_dir/target_const.sl" --tar.triple=aarch64-pc-windows-msvc 	--emit.ir "--build.output=$work_dir/target_const.ll"
grep -Fq 'target_ok' "$work_dir/target_const.ll"

# Dotted user flag via --src.flag=mod.flag
cat > "$work_dir/dotted_flag.sl" << 'EOF'
pub fn main() u8 {
	if #my.feature && !#my.other { 0 } else { 1 }
}
EOF
"$compiler" "$work_dir/dotted_flag.sl" --src.flag=my.feature "--build.output=$work_dir/dotted_flag_bin"
"$work_dir/dotted_flag_bin"

# $fn.naked attribute codegen
cat > "$work_dir/naked_cg.sl" << 'EOF'
$[fn.naked, fn.abi(c)]
pub fn naked_add(a i32, b i32) i32 {
	asm volatile {
		"lea (%rdi,%rsi), %eax\nret"
	};
}

$fn.naked
pub fn naked_void() () {
	asm volatile {
		"ret"
	};
}

pub fn main() u8 {
	naked_void();
	return naked_add(20, 22) cast u8;
}
EOF
"$compiler" "$work_dir/naked_cg.sl" "--emit.ir" "--build.output=$work_dir/naked_cg.ll"
grep -Eq "attributes #[0-9]+ = \{[^}]*naked" "$work_dir/naked_cg.ll"
if [ "$(uname -m)" = "x86_64" ]; then
	"$compiler" "$work_dir/naked_cg.sl" "--build.output=$work_dir/naked_cg_bin"
	set +e
	"$work_dir/naked_cg_bin"
	rc=$?
	set -e
	if [ "$rc" -ne 42 ]; then
		echo "expected exit code 42 for naked_cg test, got $rc" >&2
		exit 1
	fi
fi

# Packed layouts preserve the selected representation's field ordering.
cat > "$work_dir/packed.sl" << 'EOF'
$[mem.repr(c, packed), mem.layout(5, 1)]
struct Wire {
	tag u8,
	value u32
}

$[mem.repr(stella, packed), mem.layout(7, 1)]
struct Compact {
	tag u8,
	inner Wire,
	check u8
}

$[mem.repr(packed), mem.layout(5, 1)]
struct DefaultPacked {
	tag u8,
	value u32
}

$[mem.repr(c, packed), mem.layout(5, 1)]
struct GenericWire<T> {
	tag u8,
	value T
}

$fn.abi(c)
pub export fn exchange(value Wire) Wire {
	if value.tag == 0 {
		return .{ tag = 1, value = value.value };
	}
	.{ tag = value.tag, value = value.value + 1 }
}

$mem.repr(c, packed)
struct RegisterPair {
	value u32,
	tag u8
}

$fn.abi(c)
pub export fn exchange_register(value RegisterPair) RegisterPair {
	.{ value = value.value + 1, tag = value.tag }
}

pub fn main() u8 {
	let mut value Compact = .{ tag = 1, inner = .{ tag = 2, value = 3 }, check = 4 };
	let ptr = &value.inner.value;
	*ptr = 7;
	let default_packed DefaultPacked = .{ tag = 1, value = 2 };
	let generic GenericWire<u32> = .{ tag = 3, value = 4 };
	if @of.offset(value.inner, .value) != 1 || @of.offset(value, .inner) != 1 {
		return 1;
	}
	if @of.offset(default_packed, .value) != 0 || @of.offset(generic, .value) != 1 {
		return 2;
	}
	if @of.size(value) != 7 || @of.align(value.inner) != 1 || value.inner.value != 7 {
		return 3;
	}
	let result = exchange(value.inner);
	if result.tag != 2 || result.value != 8 {
		return 4;
	}
	let early = exchange(.{ tag = 0, value = 9 });
	let register = exchange_register(.{ value = 10, tag = 2 });
	if early.tag != 1 || early.value != 9 || register.tag != 2 || register.value != 11 {
		return 5;
	}
	0
}
EOF
"$compiler" "$work_dir/packed.sl" --emit.ir "--build.output=$work_dir/packed.ll"
grep -Eq 'sret\(<\{ i8, i32 \}>\).*byval\(<\{ i8, i32 \}>' "$work_dir/packed.ll"
grep -Eq 'load i32, ptr .*, align 1' "$work_dir/packed.ll"
grep -Eq 'store i32 7, ptr .*, align 1' "$work_dir/packed.ll"
"$compiler" "$work_dir/packed.sl" "--build.output=$work_dir/packed_bin"
"$work_dir/packed_bin"

# General enum niche packing + nullable pointer flow-narrowing
cat > "$work_dir/niche_and_nullable.sl" << 'EOF'
import "std/str.sl";

enum Maybe<T> {
	None,
	Some(T),
}

struct Entry {
	pub key u64,
	pub ptr *u8,
}

enum Bucket {
	Empty,
	Occupied(Entry),
}

fn read_opt_ptr(p ?*i32) i32 {
	if p == null {
		return -1;
	}
	*p
}

struct CbBox {
	pub f fn(),
}

struct SliceBox {
	pub s []u8,
}

enum State {
	Idle,
	Running,
	Failed,
	Done(bool),
}

pub fn main() u8 {
	if @of.size(State) != 1 {
		return 10;
	}
	let st1 State = .Running;
	let st2 State = .Done(true);
	match st1 {
		.Running => {}
		_ => return 11
	}
	match st2 {
		.Done(b) => {
			if !b {
				return 12;
			}
		}
		_ => return 13
	}
	let st3 State = State.Failed;
	match st3 {
		.Failed => {}
		_ => return 14
	}
	if @of.size(Maybe<*u8>) != @of.size(usize) {
		return 1;
	}
	if @of.size(Maybe<[]u8>) != @of.size(SliceBox) {
		return 2;
	}
	if @of.size(Maybe<CbBox>) != @of.size(CbBox) {
		return 3;
	}
	if @of.size(Bucket) != @of.size(Entry) {
		return 4;
	}
	let mut x i32 = 42;
	let p ?*i32 = &x;
	if read_opt_ptr(p) != 42 || read_opt_ptr(null) != -1 {
		return 5;
	}
	let m1 Maybe<*i32> = .Some(&x);
	let m2 Maybe<*i32> = .None;
	match m1 {
		.Some(v) => {
			if *v != 42 {
				return 6;
			}
		}
		.None => return 7
	}
	match m2 {
		.Some(_) => return 8,
		.None => {}
	}
	if !std.str.eq(@of.name.tag(m1), "Some") || !std.str.eq(@of.name.tag(m2), "None") {
		return 9;
	}
	0
}
EOF
"$compiler" "$work_dir/niche_and_nullable.sl" "$std_include" "--build.output=$work_dir/niche_and_nullable_bin"
"$work_dir/niche_and_nullable_bin"

# @rt.trap() codegen: non-trapping paths succeed, trapping path aborts
cat > "$work_dir/rt_trap.sl" << 'EOF'
import "std/mem.sl";
import "std/str.sl";

struct NeverBox<T> {
	tag u8
}

fn die() ! {
	@rt.trap();
}

fn read_non_null(p ?*i32) i32 {
	if p == null {
		die();
	}
	*p
}

fn pick(ok bool) i32 {
	let v i32 = if ok { 42 } else { @rt.trap() };
	let w i32 = if ok { 1 } else { die() };
	v + w - 1
}

pub fn main(argc usize, _argv [*][*]u8) u8 {
	if argc > 1 {
		die();
	}
	let fp fn() ! = die;
	let nb NeverBox<!> = .{ tag = 7 };
	if nb.tag != 7 {
		return 3;
	}
	if @of.size(!) != 0 || @of.align(!) != 1 || @of.bits(!) != 0 || @of.size(!true) != 1 {
		return 4;
	}
	if !std.str.eq(@of.name.type(!), "!") || !std.str.eq(@of.name.type(!true), "bool") {
		return 5;
	}
	let mut x i32 = 42;
	if read_non_null(&x) != 42 {
		return 1;
	}
	if pick(true) != 42 {
		return 2;
	}
	if false {
		fp();
		let _ i32 = @rt.trap();
	}
	0
}
EOF
"$compiler" "$work_dir/rt_trap.sl" "$std_include" "--build.output=$work_dir/rt_trap_bin"
"$work_dir/rt_trap_bin"
if "$work_dir/rt_trap_bin" trigger > /dev/null 2>&1; then
	echo "expected @rt.trap() to terminate abnormally" >&2
	exit 1
fi

# Atomic compiler builtins (@atomic.*)
cat > "$work_dir/atomic_builtins.sl" << 'EOF'
pub fn main() u8 {
	let mut a u32 = 10;
	if @atomic.load(&a) != 10 {
		return 1;
	}
	@atomic.store(&a, 20, release);
	if @atomic.load(&a, acquire) != 20 {
		return 2;
	}
	if @atomic.swap(&a, 30, acq_rel) != 20 {
		return 3;
	}
	if @atomic.fetch_add(&a, 5, relaxed) != 30 {
		return 4;
	}
	if @atomic.fetch_sub(&a, 3) != 35 {
		return 5;
	}
	if @atomic.fetch_and(&a, 0x0f) != 32 {
		return 6;
	}
	if @atomic.fetch_or(&a, 0x05) != 0 {
		return 7;
	}
	if @atomic.fetch_xor(&a, 0x03) != 5 {
		return 8;
	}
	if @atomic.load(&a) != 6 {
		return 9;
	}
	if !@atomic.cas(&a, 6, 42, acq_rel, acquire) {
		return 10;
	}
	if @atomic.cas(&a, 6, 99) {
		return 11;
	}
	let mut ok bool = false;
	for !ok {
		ok = @atomic.cas_weak(&a, 42, 77, seq_cst, relaxed);
	}
	if @atomic.load(&a) != 77 {
		return 12;
	}

	let mut b u8 = 0x5a;
	if @atomic.fetch_add(&b, 1) != 0x5a || @atomic.load(&b) != 0x5b {
		return 13;
	}

	let mut c u16 = 1000;
	if @atomic.fetch_sub(&c, 250) != 1000 || @atomic.load(&c) != 750 {
		return 14;
	}

	let mut flag bool = false;
	if @atomic.swap(&flag, true) {
		return 15;
	}
	if !@atomic.load(&flag) || !@atomic.cas(&flag, true, false) || @atomic.load(&flag) {
		return 16;
	}

	let mut x u8 = 1;
	let mut y u8 = 2;
	let mut p *u8 = &x;
	if @atomic.swap(&p, &y) != &x {
		return 17;
	}
	if @atomic.load(&p) != &y || !@atomic.cas(&p, &y, &x) || @atomic.load(&p) != &x {
		return 18;
	}

	@atomic.fence();
	@atomic.fence(acq_rel);
	0
}
EOF
"$compiler" "$work_dir/atomic_builtins.sl" "$std_include" "--build.output=$work_dir/atomic_builtins_bin"
"$work_dir/atomic_builtins_bin"

# Generic atomic compiler builtins with exact type sets
cat > "$work_dir/atomic_generic.sl" << 'EOF'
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

fn exercise_int<T i8 | i16 | i32 | i64 | isize | u8 | u16 | u32 | u64 | usize>(
	p *mut T,
	init T,
	delta T
) T {
	@atomic.store(p, init, release);
	let old = @atomic.fetch_add(p, delta, acq_rel);
	let cur = @atomic.load(p, acquire);
	let _ = @atomic.cas(p, cur, old, acq_rel, acquire);
	let _ = @atomic.swap(p, cur, seq_cst);
	let _ = @atomic.fetch_sub(p, delta, relaxed);
	let _ = @atomic.fetch_or(p, 1, relaxed);
	let _ = @atomic.fetch_xor(p, 1, relaxed);
	let _ = @atomic.fetch_and(p, init, relaxed);
	@atomic.load(p, relaxed)
}

fn toggle_exact<T bool | u8 | u32>(p *mut T, init T, mask T) T {
	@atomic.store(p, init, release);
	let _ = @atomic.fetch_xor(p, mask, acq_rel);
	@atomic.load(p, acquire)
}

fn store_load_sized<T u<8> | u<16> | u<32> | u<64>>(p *mut T, val T) T {
	@atomic.store(p, val, release);
	@atomic.load(p, acquire)
}

pub fn main() u8 {
	let mut t8 Tmr<u8> = .{ a = 0 };
	write(&t8, 0x2a);
	if read(&t8) != 0x2a {
		return 1;
	}
	t8.write_m(0x55);
	if t8.read_m() != 0x55 {
		return 2;
	}

	let mut t64 Tmr<u64> = .{ a = 0 };
	write(&t64, 0x0123456789abcdef);
	if read(&t64) != 0x0123456789abcdef {
		return 3;
	}
	t64.write_m(0xfedcba9876543210);
	if t64.read_m() != 0xfedcba9876543210 {
		return 4;
	}

	let mut s32 i32 = 0;
	if exercise_int(&s32, 100, 20) != 100 {
		return 5;
	}

	let mut u16_val u16 = 0;
	if exercise_int(&u16_val, 300, 12) != 300 {
		return 6;
	}

	let mut usz usize = 0;
	if exercise_int(&usz, 500, 25) != 500 {
		return 7;
	}

	let mut b bool = false;
	if !toggle_exact(&b, false, true) {
		return 8;
	}

	let mut m32 u32 = 0;
	if toggle_exact(&m32, 0x0f, 0x05) != 0x0a {
		return 9;
	}

	let mut sz32 u<32> = 0;
	if store_load_sized(&sz32, 0xdeadbeef) != 0xdeadbeef {
		return 10;
	}
	0
}
EOF
"$compiler" "$work_dir/atomic_generic.sl" "$std_include" "--build.output=$work_dir/atomic_generic_bin"
"$work_dir/atomic_generic_bin"

# Compile-time []u8 evaluation (.len, [i], [low..high]), const { ... } counter updates, and @diag.err in untaken const if
cat > "$work_dir/comptime_str_and_block.sl" << 'EOF'
import "std/str.sl";

macro count_tokens(s []u8, ...) usize {
	let mut total usize = 0;
	const for let mut i usize = 0; let mut start usize = 0; let mut arg_i usize = 0; i < s.len; i += 1 {
		const if s[i] == '{' {
			const if start < i {
				const let chunk []u8 = s[start..i];
				total += chunk.len;
			}
			const if i + 1 < s.len && s[i + 1] == '}' {
				const if arg_i >= @of.len(...) {
					@diag.err("E_FMT_ARGS", "missing argument");
				} else {
					total += ...[arg_i];
					const {
						arg_i += 1;
						i += 1;
						start = i + 1;
					}
				}
			} else {
				@diag.err("E_FMT_SPEC", "invalid placeholder");
			}
		}
		const if i + 1 == s.len {
			const if start < s.len {
				const let tail []u8 = s[start..s.len];
				total += tail.len;
			}
			const if arg_i != @of.len(...) {
				@diag.err("E_FMT_ARGS", "too many arguments");
			}
		}
	}
	total
}

pub fn main() u8 {
	const let hello []u8 = "hi";
	const let sub []u8 = "abcdef"[1..4];
	if hello.len != 2 || sub.len != 3 || !std.str.eq(sub, "bcd") {
		return 1;
	}
	let res usize = count_tokens!("a={} b={}!", 10 cast usize, 20 cast usize);
	// "a=" (2) + 10 + " b=" (3) + 20 + "!" (1) = 36
	if res != 36 {
		return 2;
	}
	0
}
EOF
"$compiler" "$work_dir/comptime_str_and_block.sl" "$std_include" "--build.output=$work_dir/comptime_str_and_block_bin"
"$work_dir/comptime_str_and_block_bin"

# Macro caller-return, macro yield, block-expression yield, and defer unwinding
cat > "$work_dir/macro_yield_return.sl" << 'EOF'
enum Res u8 {
	Ok(i32),
	Err(i32)
}

macro try_res(r Res, log *mut i32) i32 {
	defer *log += 100;
	match r {
		.Ok(v) => v,
		.Err(e) => return .Err(e)
	}
}

macro early_yield(cond bool, log *mut i32) i32 {
	defer *log += 1;
	if cond {
		yield 42;
	}
	7
}

fn caller_ok(r Res, log *mut i32) Res {
	defer *log += 10;
	let v i32 = try_res!(r, log);
	.Ok(v + 1)
}

fn caller_err(r Res, log *mut i32) Res {
	defer *log += 10;
	let v i32 = try_res!(r, log);
	.Ok(v + 1)
}

pub fn main() u8 {
	let mut log1 i32 = 0;
	match caller_ok(.Ok(5), &log1) {
		.Ok(v) => {
			if v != 6 { return 1; }
		}
		.Err(_) => return 2
	}
	if log1 != 110 {
		return 3;
	}

	let mut log2 i32 = 0;
	match caller_err(.Err(9), &log2) {
		.Ok(_) => return 4,
		.Err(e) => {
			if e != 9 { return 5; }
		}
	}
	if log2 != 110 {
		return 6;
	}

	let mut log3 i32 = 0;
	let y1 i32 = early_yield!(true, &log3);
	let y2 i32 = early_yield!(false, &log3);
	if y1 != 42 || y2 != 7 || log3 != 2 {
		return 7;
	}

	let b1 i32 = {
		if true {
			yield 11;
		}
		22
	};
	let b2 i32 = {
		let inner i32 = {
			if true {
				yield 3;
			}
			4
		};
		inner + 5
	};
	if b1 != 11 || b2 != 8 {
		return 8;
	}
	0
}
EOF
"$compiler" "$work_dir/macro_yield_return.sl" "$std_include" "--build.output=$work_dir/macro_yield_return_bin"
"$work_dir/macro_yield_return_bin"

# Backward propagation of inferred literal-typed locals across loops, comparisons, compound assigns, and macros
cat > "$work_dir/inferred_lit_loop.sl" << 'EOF'
import "std/io.sl";

pub fn main() u8 {
	let n u8 = 7;

	for let mut i = 1; i <= 10; i += 1 {
		std.io.print!("{} x {} = {}\n", n, i, n * i);
	}

	0
}
EOF
"$compiler" "$work_dir/inferred_lit_loop.sl" "$std_include" "--build.output=$work_dir/inferred_lit_loop_bin"
"$work_dir/inferred_lit_loop_bin" > "$work_dir/inferred_lit_loop.out"
grep -Fq "7 x 1 = 7" "$work_dir/inferred_lit_loop.out"
grep -Fq "7 x 10 = 70" "$work_dir/inferred_lit_loop.out"

# Compile-time module and function reflection (@of.mod.*, @of.fn.*, @of.type)
cat > "$work_dir/of_mod_fn.sl" << 'EOF'
pub fn target(a usize, b **u8) u8 {
	let _ = b;
	(a + 40) cast u8
}

pub fn main() u8 {
	const if @of.mod.decl(@of.mod.entry(), "missing") != null {
		@diag.err("expected missing decl to be null");
	}
	const if @of.mod.decl(@of.mod.entry(), "target") == null {
		@diag.err("expected target decl to exist");
	}
	const if @of.len(@of.fn.params(@of.mod.decl(@of.mod.entry(), "target"))) != 2 {
		@diag.err("expected 2 params");
	}
	const if @of.fn.params(@of.mod.decl(@of.mod.entry(), "target"))[0] != @of.type(usize) {
		@diag.err("expected param 0 to be usize");
	}
	const if @of.fn.params(@of.mod.decl(@of.mod.entry(), "target"))[1] != @of.type(**u8) {
		@diag.err("expected param 1 to be **u8");
	}
	const if @of.fn.ret(@of.mod.decl(@of.mod.entry(), "target")) != @of.type(u8) {
		@diag.err("expected ret to be u8");
	}
	let c u8 = 0;
	let p *u8 = &c;
	let r u8 = @of.mod.decl(@of.mod.entry(), "target")(2, &p);
	if r == 42 { 0 } else { 1 }
}
EOF
"$compiler" "$work_dir/of_mod_fn.sl" "--build.output=$work_dir/of_mod_fn_bin"
"$work_dir/of_mod_fn_bin"

# Tuples, (), opaque, and $fn.pure end-to-end codegen
cat > "$work_dir/tuples_unit_opaque_pure.sl" << 'EOF'
let mut side_effect_count u8 = 0;

fn bump() () {
	side_effect_count += 1;
}

fn ret_unit_expr() () {
	return bump();
}

$fn.pure fn pure_add(a i32, b i32) i32 {
	let mut acc i32 = a;
	let p *mut i32 = &acc;
	*p += b;
	acc
}

$fn.pure fn pure_caller(x i32) i32 {
	pure_add(x, 10)
}

pub fn main() u8 {
	// () unit value & side-effecting return
	let u () = ();
	let _ = u;
	ret_unit_expr();
	if side_effect_count != 1 { return 1; }

	// Alignment-optimized tuple layout: (u8, u64, u8) packs u64 first, then two u8s -> size 16
	if @of.size((u8, u64, u8)) != 16 { return 2; }

	// Chained tuple indexing & mutation
	let mut nested = ((10, 20), 30);
	if nested.0.1 != 20 { return 3; }
	nested.0.1 = 25;
	if nested.0.1 != 25 { return 4; }

	// Nested tuple destructuring with mut and wildcard
	let ((a, mut b), _) = nested;
	b += 5;
	if a + b != 40 { return 5; }

	// 1-tuple
	let single (i32,) = (42,);
	if single.0 != 42 { return 6; }

	// opaque pointer round-trip
	let mut val i32 = 77;
	let op *mut opaque = &val;
	let back *mut i32 = op cast *mut i32;
	*back = 88;
	if val != 88 { return 7; }

	// $fn.pure function & $fn.pure -> non-$fn.pure fn ptr covariance
	let fp fn(i32) i32 = pure_caller;
	if fp(32) != 42 { return 8; }

	0
}
EOF
"$compiler" "$work_dir/tuples_unit_opaque_pure.sl" "--build.output=$work_dir/tuples_unit_opaque_pure_bin"
"$work_dir/tuples_unit_opaque_pure_bin"

# Call-site noalias optimization tests (positive & negative)
cat > "$work_dir/noalias_opt.sl" << 'EOF'
$[mem.repr(c)]
struct Big {
	pub a u64,
	pub b u64,
	pub c u64,
	pub d u64
}

struct Small {
	pub v i32
}

impl Small {
	fn read(self *Self) i32 {
		self.v
	}
}

let mut G_VAL i32 = 99;

$[fn.abi(c)]
fn make_big(x u64) Big {
	.{ a = x, b = x + 1, c = x + 2, d = x + 3 }
}

fn make_small(v i32) Small {
	.{ v = v }
}

fn take_one(p *mut i32) i32 {
	*p += 1;
	*p
}

fn take_two_same(a *mut i32, b *i32) i32 {
	*a += *b;
	*a
}

fn take_escaped(p *i32) i32 {
	*p
}

fn take_global(p *i32) i32 {
	*p
}

pub fn main() u8 {
	let big = make_big(10);
	if big.d != 13 { return 1; }

	let sv = make_small(7).read();
	if sv != 7 { return 2; }

	let mut local_ok i32 = 41;
	if take_one(&local_ok) != 42 { return 3; }

	let mut local_dup i32 = 5;
	if take_two_same(&local_dup, &local_dup) != 10 { return 4; }

	let local_esc i32 = 12;
	let held *i32 = &local_esc;
	if take_escaped(&local_esc) + *held != 24 { return 5; }

	if take_global(&G_VAL) != 99 { return 6; }

	0
}
EOF
"$compiler" "$work_dir/noalias_opt.sl" --emit.ir "--build.output=$work_dir/noalias_opt.ll"
grep -Eq 'noalias noundef nonnull writable sret\([^)]*\) align [0-9]+ captures\(none\) dereferenceable\([0-9]+\)' "$work_dir/noalias_opt.ll"
grep -Eq 'call .*Small\.read.*\(ptr noalias noundef nonnull dereferenceable\([0-9]+\) %selftmp' "$work_dir/noalias_opt.ll"
grep -Eq 'call .*take_one.*\(ptr noalias ' "$work_dir/noalias_opt.ll"
if grep -E 'call .*take_two_same' "$work_dir/noalias_opt.ll" | grep -q 'noalias'; then
	echo "unexpected noalias on take_two_same(&x, &x)" >&2
	exit 1
fi
if grep -E 'call .*take_escaped' "$work_dir/noalias_opt.ll" | grep -q 'noalias'; then
	echo "unexpected noalias on take_escaped(&escaped_local)" >&2
	exit 1
fi
if grep -E 'call .*take_global' "$work_dir/noalias_opt.ll" | grep -q 'noalias'; then
	echo "unexpected noalias on take_global(&global)" >&2
	exit 1
fi
"$compiler" "$work_dir/noalias_opt.sl" --opt.base=perf.medium "--build.output=$work_dir/noalias_opt_bin"
"$work_dir/noalias_opt_bin"

# 33. Frontend-enforced pointer nonnull and C ABI signext/zeroext attributes
cat > "$work_dir/ir_attrs.sl" << 'EOF'
$[fn.abi(c), link.name]
extern fn strlen(p ?[*]u8) usize;

$[fn.abi(c), link.name]
pub export fn c_nonnull_and_ext(
	a [*]mut u8,
	b ?*u8,
	flag bool,
	s i8,
	u u16
) *u8 {
	let _ = strlen(a);
	if b != null {
		let _ = flag;
		let _ = s;
		let _ = u;
	}
	a cast *u8
}

fn st_nonnull(p *u8, q ?*u8) *u8 {
	let _ = q;
	p
}

pub fn main() u8 {
	let mut x u8 = 7;
	let r = st_nonnull(&x, null);
	*r
}
EOF
"$compiler" "$work_dir/ir_attrs.sl" --emit.ir "--build.output=$work_dir/ir_attrs.ll"
grep -Eq 'declare noundef i64 @strlen\(ptr noundef\)' "$work_dir/ir_attrs.ll"
grep -Eq 'define noundef nonnull dereferenceable\(1\) ptr @c_nonnull_and_ext\(ptr noundef nonnull %0, ptr noundef dereferenceable_or_null\(1\) %1, i1 noundef zeroext %2, i8 noundef signext %3, i16 noundef zeroext %4\)' "$work_dir/ir_attrs.ll"
grep -Eq 'call noundef i64 @strlen\(ptr noundef nonnull %[a-zA-Z0-9_]+\)' "$work_dir/ir_attrs.ll"
grep -Eq 'define .*fastcc noundef nonnull dereferenceable\(1\) ptr @".*st_nonnull.*"\(ptr noundef nonnull dereferenceable\(1\) %0, ptr noundef dereferenceable_or_null\(1\) %1\)' "$work_dir/ir_attrs.ll"
grep -Eq 'call fastcc noundef nonnull dereferenceable\(1\) ptr @".*st_nonnull.*"\(ptr noalias noundef nonnull dereferenceable\(1\) %x, ptr noundef dereferenceable_or_null\(1\) null\)' "$work_dir/ir_attrs.ll"
"$compiler" "$work_dir/ir_attrs.sl" --build.compile-only "--build.output=$work_dir/ir_attrs.o"
test -s "$work_dir/ir_attrs.o"

# Default parameters: free fn, referencing earlier params, side-effect single eval, methods, generics, traits, macros, variadics, comptime, overloading
cat > "$work_dir/default_params.sl" << 'EOF'
import "std/io.sl";

pub fn add(a u32, b u32 = 10) u32 {
	a + b
}

let mut g_calls u32 = 0;

fn next_val() u32 {
	g_calls += 1;
	g_calls * 3
}

fn chain_def(a u32, b u32 = a + 1, c u32 = b * 2) u32 {
	a + b + c
}

fn mut_def(mut a u32 = 4, b u32 = a + 5) u32 {
	a += 100;
	a + b
}

struct Acc {
	base u32,
}

impl Acc {
	fn add_with_default(self *Self, x u32 = self.base, y u32 = x + 2) u32 {
		self.base + x + y
	}
}

trait Scaler {
	fn scale(self *Self, factor u32 = 3) u32;
}

impl Scaler for Acc {
	fn scale(self *Self, factor u32) u32 {
		self.base * factor
	}
}

fn gen_pair<T u>(a T, b T = a) T {
	a + b
}

macro m_add(a u32, b u32 = 7) u32 {
	a + b
}

$fn.abi(c)
fn var_sum(a u32, b u32 = 10, ...) u32 {
	a + b
}

fn ov_pick(a u32) u32 {
	a + 1000
}

fn ov_pick(a u32, b u32 = 50) u32 {
	a + b
}

fn ov_pick(a f64, b f64 = 7.0) u32 {
	(a cast u32) + (b cast u32)
}

const let CT_ADD u32 = add(5);
const let CT_CHAIN u32 = chain_def(2);

pub fn main() u8 {
	if add(5) != 15 { return 1; }
	if add(5, 20) != 25 { return 2; }
	// chain_def(next_val()): next_val() returns 3 once; b = 4, c = 8 -> 3+4+8 = 15
	if chain_def(next_val()) != 15 { return 3; }
	if g_calls != 1 { return 4; }
	if mut_def() != 113 { return 5; }
	let acc = Acc { base = 5 };
	if acc.add_with_default() != 17 { return 6; }
	if acc.add_with_default(2) != 11 { return 7; }
	if acc.scale() != 15 { return 8; }
	if gen_pair<u32>(6) != 12 { return 9; }
	if m_add!(3) != 10 { return 10; }
	if var_sum(4) != 14 { return 11; }
	if var_sum(4, 5, 99) != 9 { return 12; }
	if ov_pick(5) != 1005 { return 13; }
	if ov_pick(5 cast u32, 20) != 25 { return 14; }
	if ov_pick(3.0) != 10 { return 15; }
	if CT_ADD != 15 { return 16; }
	if CT_CHAIN != 11 { return 17; }
	0
}
EOF
"$compiler" "$work_dir/default_params.sl" "$std_include" "--build.output=$work_dir/default_params_bin"
"$work_dir/default_params_bin"

# Strict compile-time `const fn` (free, generic, impl assoc/method, runtime call sites, no LLVM symbol emitted)
cat > "$work_dir/const_fn.sl" << 'EOF'
const fn add_one(x u32) u32 {
	x + 1
}

const fn sum_to(n u32) u32 {
	let mut acc u32 = 0;
	for let mut i u32 = 1; i <= n; i += 1 {
		acc += add_one(i - 1);
	}
	acc
}

const fn gen_id<T>(x T) T {
	x
}

const fn gen_scale<const K usize>(x u32) u32 {
	x * (K cast u32)
}

struct Pair {
	pub a u32,
	pub b u32
}

impl Pair {
	pub const fn make(a u32, b u32) Self {
		.{ a = a, b = b }
	}

	pub const fn sum(self *Self) u32 {
		self.a + self.b
	}

	pub const fn weighted(self Self, factor u32) u32 {
		self.a * factor + self.b
	}
}

const let G_SUM u32 = sum_to(5);
const let G_PAIR Pair = Pair.make(3, 4);

pub fn main() u8 {
	const let L_SUM u32 = sum_to(4);
	let arr [add_one(3)]u8 = [1, 2, 3, 4];
	let rt_call u32 = sum_to(6);
	let gen_call u32 = gen_scale<3>(gen_id<u32>(7));
	const let P Pair = Pair.make(10, 20);
	let m1 u32 = P.sum();
	let m2 u32 = G_PAIR.weighted(2);
	let ok bool = const if add_one(1) == 2 { true } else { false };
	if G_SUM != 15 { return 1; }
	if L_SUM != 10 { return 2; }
	if arr.len != 4 { return 3; }
	if rt_call != 21 { return 4; }
	if gen_call != 21 { return 5; }
	if m1 != 30 { return 6; }
	if m2 != 10 { return 7; }
	if !ok { return 8; }
	0
}
EOF
"$compiler" "$work_dir/const_fn.sl" "$std_include" "--build.output=$work_dir/const_fn_bin"
"$work_dir/const_fn_bin"
"$compiler" "$work_dir/const_fn.sl" "$std_include" --emit.ir "--build.output=$work_dir/const_fn.ll"
if grep -Eq 'define .*@(add_one|sum_to|gen_scale)' "$work_dir/const_fn.ll"; then
	echo "const fn should not emit a runtime LLVM function" >&2
	exit 1
fi

# Local const let array lengths and comptime []u8 indexing/.len in macro-expanded arrays
cat > "$work_dir/local_const_array.sl" << 'EOF'
import "std/str.sl";

fn unescape_arr<N usize>(s []u8) [N]u8 {
	let mut out [N]u8;
	let mut pos usize = 0;
	let mut i usize = 0;
	for i < s.len {
		if (s[i] == '{' || s[i] == '}') && i + 1 < s.len && s[i + 1] == s[i] {
			out[pos] = s[i];
			pos += 1;
			i += 2;
		} else {
			out[pos] = s[i];
			pos += 1;
			i += 1;
		}
	}
	out
}

macro check_unescape(s []u8, expected []u8) bool {
	const let buf [s.len]u8 = unescape_arr<s.len>(s);
	std.str.eq(buf[0..expected.len], expected)
}

pub fn main() u8 {
	const let local_n usize = 3;
	let mut a [local_n]u8;
	a[0] = 1;
	a[1] = 2;
	a[2] = 3;
	if a.len != 3 || a[0] + a[1] + a[2] != 6 {
		return 1;
	}
	if !check_unescape!("{{hi}}", "{hi}") {
		return 2;
	}
	0
}
EOF
"$compiler" "$work_dir/local_const_array.sl" "$std_include" "--build.output=$work_dir/local_const_array_bin"
"$work_dir/local_const_array_bin"

# BitAnd with unknown RHS must not be folded to LHS_IDENTITY
cat > "$work_dir/bitand_unknown_rhs.sl" << 'EOF'
struct Mask {
	pub m usize,
}

fn compute(x usize, p *Mask) usize {
	x & p.m
}

pub fn main() u8 {
	let m = Mask { m = 2047 };
	if compute(0x12345678, &m) != (0x12345678 & 2047) {
		return 1;
	}
	0
}
EOF
"$compiler" "$work_dir/bitand_unknown_rhs.sl" "$std_include" "--build.output=$work_dir/bitand_unknown_rhs_bin"
"$work_dir/bitand_unknown_rhs_bin"

# Early return combined with trailing if-else implicit return must join both return ranges
cat > "$work_dir/early_ret_tail_if.sl" << 'EOF'
struct Pair {
	pub neg bool,
	pub len usize,
	pub val u64,
}

fn pick_val(p Pair) u64 {
	if p.len == 99 {
		return 0;
	}
	let v u64 = p.val;
	if p.neg { (0 cast u64) -% v } else { v }
}

pub fn main() u8 {
	let p = Pair { neg = false, len = 1, val = 42 };
	let x = pick_val(p);
	if x > 1 {
		return 0;
	}
	1
}
EOF
"$compiler" "$work_dir/early_ret_tail_if.sl" "$std_include" "--build.output=$work_dir/early_ret_tail_if_bin"
"$work_dir/early_ret_tail_if_bin"

# Returning a call that reads a caller stack array must not be miscompiled at perf.high
cat > "$work_dir/tail_call_alloca.sl" << 'EOF'
fn sum2(p *u64) u64 {
	let a = p cast [*]u64;
	a[0] + a[1]
}

fn call_sum(x u64, y u64) u64 {
	let mut elems [2]u64 = [x, y];
	return sum2(&elems[0]);
}

pub fn main() u8 {
	if call_sum(17, 25) != 42 {
		return 1;
	}
	0
}
EOF
"$compiler" "$work_dir/tail_call_alloca.sl" "$std_include" --opt.base=perf.high "--build.output=$work_dir/tail_call_alloca_bin"
"$work_dir/tail_call_alloca_bin"

# Inline asm outputs must widen variable bounds to top so return range is not narrowed to initial value
cat > "$work_dir/asm_output_bounds.sl" << 'EOF'
fn read_via_asm(x isize) isize {
	let mut result isize = 0;
	asm volatile {
		""
		: "=r" (result)
		: "0" (x)
	};
	result
}

pub fn main() u8 {
	let r = read_via_asm(42);
	if r != 42 {
		return 1;
	}
	0
}
EOF
"$compiler" "$work_dir/asm_output_bounds.sl" "$std_include" --opt.base=perf.high "--build.output=$work_dir/asm_output_bounds_bin"
"$work_dir/asm_output_bounds_bin"

# @src.file(), @src.line(), @src.column(), @src.fn() emit source info and propagate macro call sites
cat > "$work_dir/src_builtins.sl" << 'EOF'
import "std/str.sl";

const let TOP_LINE usize = @src.line();

macro here_line() usize {
	@src.line()
}

macro here_fn() []u8 {
	@src.fn()
}

macro here_file() []u8 {
	@src.file()
}

macro here_col() usize {
	@src.column()
}

fn check_loc() u8 {
	let f []u8 = @src.file();
	let l usize = @src.line();
	let c usize = @src.column();
	let n []u8 = @src.fn();
	if f.len == 0 || l != 23 || c == 0 || !std.str.eq(n, "check_loc") {
		return 1;
	}
	if here_line!() != 29 || !std.str.eq(here_fn!(), "check_loc") {
		return 2;
	}
	if here_file!().len == 0 || here_col!() == 0 {
		return 3;
	}
	0
}

pub fn main() u8 {
	if TOP_LINE != 3 {
		return 4;
	}
	check_loc()
}
EOF
"$compiler" "$work_dir/src_builtins.sl" "$std_include" "--build.output=$work_dir/src_builtins_bin"
"$work_dir/src_builtins_bin"

# $opt.inline and $!opt.inline lower to LLVM alwaysinline and noinline across functions, methods, and generics
cat > "$work_dir/opt_inline.sl" << 'EOF'
$opt.inline
fn inlined_add(a i32, b i32) i32 {
	a + b
}

$!opt.inline
fn never_inline_sub(a i32, b i32) i32 {
	a - b
}

$opt.inline
fn gen_id<T>(x T) T {
	x
}

struct Box {
	v i32
}

impl Box {
	$opt.inline
	fn get(self *Self) i32 {
		self.v
	}

	$!opt.inline
	fn get_cold(self *Self) i32 {
		self.v + 1
	}
}

pub fn main() u8 {
	let b = Box { v = 10 };
	let x = inlined_add(b.get(), gen_id<i32>(5));
	let y = never_inline_sub(x, b.get_cold());
	if y != 4 {
		return 1;
	}
	0
}
EOF
"$compiler" "$work_dir/opt_inline.sl" --emit.ir "--build.output=$work_dir/opt_inline.ll"
grep -Eq 'define .*@"[^"]*inlined_add[^"]*".*#[0-9]+' "$work_dir/opt_inline.ll"
grep -Eq 'define .*@"[^"]*never_inline_sub[^"]*".*#[0-9]+' "$work_dir/opt_inline.ll"
grep -Eq 'define .*@"[^"]*gen_id[^"]*".*#[0-9]+' "$work_dir/opt_inline.ll"
grep -Eq 'define .*@"[^"]*Box\.get[^"]*".*#[0-9]+' "$work_dir/opt_inline.ll"
grep -Eq 'define .*@"[^"]*Box\.get_cold[^"]*".*#[0-9]+' "$work_dir/opt_inline.ll"
grep -Eq 'attributes #[0-9]+ = \{[^}]*alwaysinline' "$work_dir/opt_inline.ll"
grep -Eq 'attributes #[0-9]+ = \{[^}]*noinline' "$work_dir/opt_inline.ll"
"$compiler" "$work_dir/opt_inline.sl" "$std_include" --opt.base=perf.high "--build.output=$work_dir/opt_inline_bin"
"$work_dir/opt_inline_bin"

# @syn.stringify turns expressions and macro arguments into compile-time []u8 strings
cat > "$work_dir/syn_stringify.sl" << 'EOF'
import "std/str.sl";

const let TOP_STR []u8 = @syn.stringify(1 + 2);

macro show_cond(cond bool) []u8 {
	@syn.stringify(cond)
}

macro inner_str(x i32) []u8 {
	@syn.stringify(x)
}

macro outer_str(x i32) []u8 {
	inner_str!(x + 1)
}

macro first_vararg(...) []u8 {
	@syn.stringify(...[0])
}

pub fn main() u8 {
	let a i32 = 3;
	let b i32 = 4;
	if !std.str.eq(TOP_STR, "1 + 2") {
		return 1;
	}
	if !std.str.eq(@syn.stringify((a + b) * 2), "(a + b) * 2") {
		return 2;
	}
	if !std.str.eq(show_cond!(a + 1 == b), "a + 1 == b") {
		return 3;
	}
	if !std.str.eq(outer_str!(a * 2), "a * 2 + 1") {
		return 4;
	}
	if !std.str.eq(first_vararg!(b - a, a), "b - a") {
		return 5;
	}
	0
}
EOF
"$compiler" "$work_dir/syn_stringify.sl" "$std_include" "--build.output=$work_dir/syn_stringify_bin"
"$work_dir/syn_stringify_bin"

# Generic impl methods and functions re-resolve function-pointer params across instantiations
cat > "$work_dir/generic_fn_param_mod.sl" << 'EOF'
mod gmod;

pub enum Opt<T> u8 {
	None,
	Some(T)
}

impl<T> Opt<T> {
	pub fn filter(self Self, pred fn(*T) bool) Opt<T> {
		match self {
			.Some(v) => if pred(&v) { .Some(v) } else { .None },
			.None => .None
		}
	}

	pub fn unwrap_or_else(self Self, f fn() T) T {
		match self {
			.Some(v) => v,
			.None => f()
		}
	}
}

pub fn apply_fn<T>(x T, f fn(T) T) T {
	f(x)
}
EOF

cat > "$work_dir/generic_fn_param.sl" << 'EOF'
import "generic_fn_param_mod.sl";

enum LocalOpt<T> u8 {
	None,
	Some(T)
}

impl<T> LocalOpt<T> {
	fn filter(self Self, pred fn(*T) bool) LocalOpt<T> {
		match self {
			.Some(v) => if pred(&v) { .Some(v) } else { .None },
			.None => .None
		}
	}

	fn unwrap_or_else(self Self, f fn() T) T {
		match self {
			.Some(v) => v,
			.None => f()
		}
	}
}

fn is_even_i32(x *i32) bool {
	(*x % 2) == 0
}

fn is_big_u64(x *u64) bool {
	*x > 100
}

fn fallback_i32() i32 {
	42
}

fn fallback_u64() u64 {
	999
}

fn inc_i32(x i32) i32 {
	x + 1
}

fn double_u64(x u64) u64 {
	x * 2
}

pub fn main() u8 {
	let a LocalOpt<i32> = .Some(4);
	if a.filter(is_even_i32).unwrap_or_else(fallback_i32) != 4 {
		return 1;
	}
	let b LocalOpt<i32> = .Some(5);
	if b.filter(is_even_i32).unwrap_or_else(fallback_i32) != 42 {
		return 2;
	}
	let c LocalOpt<u64> = .Some(200);
	if c.filter(is_big_u64).unwrap_or_else(fallback_u64) != 200 {
		return 3;
	}
	let d LocalOpt<u64> = .Some(10);
	if d.filter(is_big_u64).unwrap_or_else(fallback_u64) != 999 {
		return 4;
	}
	let ia gmod.Opt<i32> = .Some(6);
	if ia.filter(is_even_i32).unwrap_or_else(fallback_i32) != 6 {
		return 5;
	}
	let ib gmod.Opt<u64> = .Some(5);
	if ib.filter(is_big_u64).unwrap_or_else(fallback_u64) != 999 {
		return 6;
	}
	if gmod.apply_fn<i32>(10, inc_i32) != 11 {
		return 7;
	}
	if gmod.apply_fn<u64>(25, double_u64) != 50 {
		return 8;
	}
	0
}
EOF
"$compiler" "$work_dir/generic_fn_param.sl" "--src.include=$work_dir" "--build.output=$work_dir/generic_fn_param_bin" 2>"$work_dir/generic_fn_param.stderr"
if grep -q "unused parameter" "$work_dir/generic_fn_param.stderr"; then
	cat "$work_dir/generic_fn_param.stderr" >&2
	exit 1
fi
"$work_dir/generic_fn_param_bin"

# @of.bits returns exact bit width for arbitrary-width integers and floats
cat > "$work_dir/bitsof_width.sl" << 'EOF'
const let B1 usize = @of.bits(u1);
const let B12 usize = @of.bits(u12);
const let B24 usize = @of.bits(u24);
const let BI12 usize = @of.bits(i12);

fn gen_bits<T u>() usize {
	const if @of.bits(T) == 12 {
		12
	} else {
		@of.bits(T)
	}
}

pub fn main() u8 {
	if B1 != 1 || B12 != 12 || B24 != 24 || BI12 != 12 {
		return 1;
	}
	if @of.bits(u1) != 1 || @of.bits(u12) != 12 || @of.bits(u24) != 24 || @of.bits(i12) != 12 {
		return 2;
	}
	if @of.bits(u64) != 64 || @of.bits(u128) != 128 || @of.bits(f32) != 32 || @of.bits(f64) != 64 {
		return 3;
	}
	if gen_bits<u12>() != 12 || gen_bits<u24>() != 24 || gen_bits<u64>() != 64 {
		return 4;
	}
	0
}
EOF
"$compiler" "$work_dir/bitsof_width.sl" "--build.output=$work_dir/bitsof_width_bin"
"$work_dir/bitsof_width_bin"

# Associated methods on concrete, generic, and enum types can be taken as function pointers
cat > "$work_dir/method_fn_ptr.sl" << 'EOF'
struct Counter {
	pub v i32
}

impl Counter {
	pub fn bump(self *mut Self, delta i32) i32 {
		self.v += delta;
		self.v
	}

	pub fn add(a i32, b i32) i32 {
		a + b
	}
}

enum Color u8 {
	Red,
	Blue
}

impl Color {
	pub fn code(self Self) u8 {
		match self {
			.Red => 10,
			.Blue => 20
		}
	}
}

struct Thunk<T>;

impl<T> Thunk<T> {
	pub fn read_val(ptr *opaque) T {
		let p *T = ptr cast _;
		*p
	}
}

fn make_reader<T>() fn(*opaque) T {
	Thunk<T>.read_val
}

pub fn main() u8 {
	let mut c = Counter { v = 5 };
	let bump_fp fn(*mut Counter, i32) i32 = Counter.bump;
	let add_fp fn(i32, i32) i32 = Counter.add;
	if bump_fp(&c, 7) != 12 || c.v != 12 {
		return 1;
	}
	if add_fp(3, 4) != 7 {
		return 2;
	}
	let color_fp fn(Color) u8 = Color.code;
	if color_fp(.Blue) != 20 {
		return 3;
	}
	let x i32 = 99;
	let y u64 = 1234;
	let r32 = make_reader<i32>();
	let r64 = make_reader<u64>();
	if r32((&x) cast *opaque) != 99 {
		return 4;
	}
	if r64((&y) cast *opaque) != 1234 {
		return 5;
	}
	0
}
EOF
"$compiler" "$work_dir/method_fn_ptr.sl" "--build.output=$work_dir/method_fn_ptr_bin"
"$work_dir/method_fn_ptr_bin"

# Local let static and let thread_local lower to LLVM globals with persistent storage
cat > "$work_dir/local_static.sl" << 'EOF'
fn next_count() i32 {
	let static mut n i32 = 10;
	n += 1;
	n
}

fn next_zeroed() i32 {
	let static mut z i32;
	z += 2;
	z
}

fn table_ptr() *i32 {
	let static vals [3]i32 = [7, 14, 21];
	&vals[1]
}

fn add_two(a i32, b i32) i32 {
	a + b
}

struct Op {
	pub bias i32,
	pub func fn(i32, i32) i32
}

fn op_ptr() *Op {
	let static op Op = .{ bias = 5, func = add_two };
	&op
}

fn gen_count<T>() i32 {
	let static mut c i32 = 0;
	c += 1;
	c
}

fn tl_init_ir() i32 {
	let static thread_local mut t i32 = 3;
	t
}

fn tl_step() i32 {
	let static thread_local mut tz i32;
	tz += 1;
	tz
}

pub fn main() u8 {
	if next_count() != 11 || next_count() != 12 || next_count() != 13 {
		return 1;
	}
	if next_zeroed() != 2 || next_zeroed() != 4 {
		return 2;
	}
	let p = table_ptr();
	if *p != 14 {
		return 3;
	}
	let op = op_ptr();
	if op.func(op.bias, 4) != 9 {
		return 4;
	}
	if gen_count<i32>() != 1 || gen_count<i32>() != 2 {
		return 5;
	}
	if gen_count<u64>() != 1 || gen_count<i32>() != 3 {
		return 6;
	}
	if tl_step() != 1 || tl_step() != 2 {
		return 7;
	}
	let _ = tl_init_ir();
	0
}
EOF
"$compiler" "$work_dir/local_static.sl" --emit.ir "--build.output=$work_dir/local_static.ll"
grep -Eq '@n(\.[0-9]+)? = internal global i32 10' "$work_dir/local_static.ll"
grep -Eq '@vals(\.[0-9]+)? = internal constant \[3 x i32\]' "$work_dir/local_static.ll"
grep -Eq '@t(\.[0-9]+)? = internal thread_local\(initialexec\) global i32 3' "$work_dir/local_static.ll"
"$compiler" "$work_dir/local_static.sl" "--build.output=$work_dir/local_static_bin"
"$work_dir/local_static_bin"

# const_eval and comptime respect unsigned vs signed arithmetic before check_expr
cat > "$work_dir/const_eval_signedness.sl" << 'EOF'
const let MAX_U usize = (0 cast usize) -% 1;
const let REP usize = MAX_U / 255;
const let REM_U u64 = (0xffffffffffffffff cast u64) % 10;
const let SHR_U u64 = (0x8000000000000000 cast u64) >> 1;
const let CMP_U bool = MAX_U > 0;
const let CMP_U2 bool = 0 < MAX_U;

const fn signed_ops(a i64, b i64) i64 {
	let q = a / b;
	let r = a % b;
	let s = a >> 1;
	if a < 0 { q + r + s } else { 0 }
}

const let SRES i64 = signed_ops(-10, 3);

pub fn main() u8 {
	if REP != 0x0101010101010101 {
		return 1;
	}
	if REM_U != 5 {
		return 2;
	}
	if SHR_U != 0x4000000000000000 {
		return 3;
	}
	if !CMP_U || !CMP_U2 {
		return 4;
	}
	// -10 / 3 = -3, -10 % 3 = -1, -10 >> 1 = -5 => -9
	if SRES != -9 {
		return 5;
	}
	0
}
EOF
"$compiler" "$work_dir/const_eval_signedness.sl" "--build.output=$work_dir/const_eval_signedness_bin"
"$work_dir/const_eval_signedness_bin"

# $mem.align(N) enforces LLVM layout padding, global/TLS/alloca alignment, and @of.* consistency
cat > "$work_dir/mem_align.sl" << 'EOF'
$mem.repr(c)
$mem.align(64)
struct Aligned64 {
	pub a u64,
	pub b u64
}

struct Outer {
	pub tag u8,
	pub inner Aligned64
}

$mem.repr(c)
struct OuterC {
	pub tag u8,
	pub inner Aligned64
}

$mem.align(32)
union AlignedUnion {
	pub a u32,
	pub b u64
}

let mut g_a64 Aligned64 = .{ a = 11, b = 22 };
let mut g_outer Outer = .{ tag = 7, inner = .{ a = 33, b = 44 } };
let mut g_outer_c OuterC = .{ tag = 5, inner = .{ a = 123, b = 456 } };
let mut g_arr [2]Aligned64;
let thread_local mut g_tl Aligned64 = .{ a = 55, b = 66 };

fn make_outer() Outer {
	.{ tag = 9, inner = .{ a = 77, b = 88 } }
}

fn make_outer_c() OuterC {
	.{ tag = 6, inner = .{ a = 234, b = 567 } }
}

fn check_param(x Aligned64) bool {
	((((&x) cast usize) & 63) == 0) && x.a == 11 && x.b == 22
}

pub fn main() u8 {
	if @of.size(Aligned64) != 64 || @of.align(Aligned64) != 64 {
		return 1;
	}
	if @of.size(Outer) != 128 || @of.align(Outer) != 64 || @of.offset(Outer, .inner) != 0 {
		return 2;
	}
	if @of.size(OuterC) != 128 || @of.align(OuterC) != 64 || @of.offset(OuterC, .inner) != 64 {
		return 16;
	}
	if @of.size([2]Aligned64) != 128 || @of.align([2]Aligned64) != 64 {
		return 3;
	}
	if @of.size(AlignedUnion) != 32 || @of.align(AlignedUnion) != 32 {
		return 4;
	}
	if @of.size((u8, Aligned64)) != 128 || @of.align((u8, Aligned64)) != 64 {
		return 5;
	}
	if (((&g_a64) cast usize) & 63) != 0 || g_a64.a != 11 || g_a64.b != 22 {
		return 6;
	}
	if (((&g_outer) cast usize) & 63) != 0 || (((&g_outer.inner) cast usize) & 63) != 0 {
		return 7;
	}
	if g_outer.tag != 7 || g_outer.inner.a != 33 || g_outer.inner.b != 44 {
		return 8;
	}
	if (((&g_outer_c) cast usize) & 63) != 0 || (((&g_outer_c.inner) cast usize) & 63) != 0 {
		return 17;
	}
	if g_outer_c.tag != 5 || g_outer_c.inner.a != 123 || g_outer_c.inner.b != 456 {
		return 18;
	}
	if (((&g_arr[0]) cast usize) & 63) != 0 || (((&g_arr[1]) cast usize) & 63) != 0 {
		return 9;
	}
	if ((&g_arr[1]) cast usize) - ((&g_arr[0]) cast usize) != 64 {
		return 10;
	}
	let mut local_a Aligned64 = .{ a = 1, b = 2 };
	let mut local_o Outer = make_outer();
	let mut local_oc OuterC = make_outer_c();
	let mut local_u AlignedUnion = .{ b = 99 };
	if (((&local_a) cast usize) & 63) != 0 || (((&local_o.inner) cast usize) & 63) != 0 {
		return 11;
	}
	if local_o.tag != 9 || local_o.inner.a != 77 || local_o.inner.b != 88 {
		return 12;
	}
	if (((&local_oc.inner) cast usize) & 63) != 0 || local_oc.tag != 6
		|| local_oc.inner.a != 234 || local_oc.inner.b != 567 {
		return 19;
	}
	if make_outer().inner.b != 88 || make_outer_c().inner.b != 567 {
		return 13;
	}
	if (((&local_u) cast usize) & 31) != 0 {
		return 14;
	}
	if !check_param(g_a64) {
		return 15;
	}
	let _ = &g_tl;
	0
}
EOF
"$compiler" "$work_dir/mem_align.sl" --emit.ir "--build.output=$work_dir/mem_align.ll"
grep -Eq 'g_a64.*align 64' "$work_dir/mem_align.ll"
grep -Eq 'g_tl.*thread_local.*align 64' "$work_dir/mem_align.ll"
grep -Eq 'alloca .*align 64' "$work_dir/mem_align.ll"
"$compiler" "$work_dir/mem_align.sl" "--build.output=$work_dir/mem_align_bin"
"$work_dir/mem_align_bin"

# Function parameters shadow module-level functions in file-level and nested mods
cat > "$work_dir/shadow_mod.sl" << 'EOF'
mod demo.shadow;

pub fn size() usize {
	4096
}

pub fn use_param(size usize) usize {
	size + demo.shadow.size()
}

pub fn use_gen<T>(size T) T {
	size
}

pub mod inner {
	pub mod deep {
		pub fn size() usize {
			128
		}

		pub fn add_param(size usize) usize {
			size + demo.shadow.inner.deep.size()
		}
	}
}
EOF
cat > "$work_dir/param_shadows_mod_fn.sl" << 'EOF'
mod entry.test;
import "./shadow_mod.sl";

pub fn count() usize {
	99
}

fn echo_count(count usize) usize {
	count
}

pub fn main() u8 {
	if echo_count(7) != 7 || count() != 99 {
		return 1;
	}
	if demo.shadow.use_param(10) != 4106 {
		return 2;
	}
	if demo.shadow.use_gen<usize>(77) != 77 {
		return 3;
	}
	if demo.shadow.inner.deep.add_param(5) != 133 {
		return 4;
	}
	0
}
EOF
"$compiler" "$work_dir/param_shadows_mod_fn.sl" "--build.output=$work_dir/param_shadows_mod_fn_bin"
"$work_dir/param_shadows_mod_fn_bin"

# Structs declared in inline mod blocks are not foreign in their own file
cat > "$work_dir/inline_mod_private_struct.sl" << 'EOF'
pub mod iter {
	pub struct Counter {
		val i32,
		limit i32
	}

	impl Counter {
		pub fn next(self *mut Self) i32 {
			if self.val >= self.limit {
				return -1;
			}
			let out = self.val;
			self.val += 1;
			out
		}
	}

	pub fn make(limit i32) Counter {
		.{ val = 0, limit = limit }
	}
}

pub fn main() u8 {
	let mut c = iter.make(3);
	if c.next() != 0 || c.next() != 1 || c.next() != 2 || c.next() != -1 {
		return 1;
	}
	0
}
EOF
"$compiler" "$work_dir/inline_mod_private_struct.sl" "--build.output=$work_dir/inline_mod_private_struct_bin"
"$work_dir/inline_mod_private_struct_bin"

# Cross-module default trait methods (order-independent, public, and separate-TU)
cat > "$work_dir/xmod_trait.sl" << 'EOF'
mod xmod.tr;

pub trait Acc {
	fn add(self *mut Self, v u32);
	fn get(self *Self) u32;

	fn add_two(self *mut Self, a u32, b u32) {
		self.add(a);
		self.add(b);
	}

	fn add_twice(self *mut Self, v u32) {
		self.add_two(v, v);
	}
}
EOF
cat > "$work_dir/xmod_impl.sl" << 'EOF'
mod xmod.imp;
import "./xmod_trait.sl";

pub struct Counter {
	pub total u32
}

impl xmod.tr.Acc for Counter {
	pub fn add(self *mut Self, v u32) {
		self.total += v;
	}

	pub fn get(self *Self) u32 {
		self.total
	}
}

pub struct Boxed<T> {
	pub total u32,
	pub tag T
}

impl<T> xmod.tr.Acc for Boxed<T> {
	pub fn add(self *mut Self, v u32) {
		self.total += v;
	}

	pub fn get(self *Self) u32 {
		self.total
	}
}
EOF
cat > "$work_dir/xmod_main.sl" << 'EOF'
import "./xmod_impl.sl";

pub fn main() u8 {
	let mut c xmod.imp.Counter = .{ total = 0 };
	c.add_two(3, 4);
	c.add_twice(5);
	if c.get() != 17 {
		return 1;
	}
	let mut b xmod.imp.Boxed<u8> = .{ total = 1, tag = 0 };
	b.add_two(10, 20);
	b.add_twice(2);
	if b.get() != 35 {
		return 2;
	}
	0
}
EOF
"$compiler" "$work_dir/xmod_main.sl" "--build.output=$work_dir/xmod_main_bin"
"$work_dir/xmod_main_bin"
"$compiler" "$work_dir/xmod_impl.sl" --emit.ir "--build.output=$work_dir/xmod_impl.ll"
"$compiler" "$work_dir/xmod_main.sl" --emit.ir "--build.output=$work_dir/xmod_main.ll"
if ! grep -Eq 'define .*@"Acc\$st\$xmod\.imp\.Counter\.add_two' "$work_dir/xmod_impl.ll"; then
	echo "expected xmod_impl.ll to define default trait method Counter.add_two" >&2
	exit 1
fi
if ! grep -Eq 'declare .*@"Acc\$st\$xmod\.imp\.Counter\.add_two' "$work_dir/xmod_main.ll"; then
	echo "expected xmod_main.ll to declare external default trait method Counter.add_two" >&2
	exit 1
fi

# Generic methods on concrete/generic impls, generic default trait methods, and [@of.size(T)]u8
cat > "$work_dir/gen_method_trait.sl" << 'EOF'
mod gm.tr;

pub trait Sink {
	fn write(self *mut Self, bytes []u8);
	fn finish(self *Self) u64;

	fn write_int<T u | i>(self *mut Self, val T) {
		const if @of.size(T) == 1 {
			let buf [1]u8 = [val cast _];
			self.write(buf[..]);
		} else {
			let mut buf [@of.size(T)]u8;
			for let mut i usize = 0; i < @of.size(T); i += 1 {
				buf[i] = (val >> (i * 8) cast T) cast _;
			}
			self.write(buf[..]);
		}
	}
}

pub trait Feed {
	fn feed<S Sink>(self *Self, sink *mut S);
}
EOF
cat > "$work_dir/gen_method_impl.sl" << 'EOF'
mod gm.imp;
import "./gen_method_trait.sl";

pub struct ShiftSink {
	pub acc u64
}

impl gm.tr.Sink for ShiftSink {
	pub fn write(self *mut Self, bytes []u8) {
		for let mut i usize = 0; i < bytes.len; i += 1 {
			self.acc = (self.acc << 8) | bytes[i] cast u64;
		}
	}

	pub fn finish(self *Self) u64 {
		self.acc
	}
}

pub struct SumSink {
	pub total u64
}

impl gm.tr.Sink for SumSink {
	pub fn write(self *mut Self, bytes []u8) {
		for let mut i usize = 0; i < bytes.len; i += 1 {
			self.total += bytes[i] cast u64;
		}
	}

	pub fn finish(self *Self) u64 {
		self.total
	}
}

pub struct BoxSink<Tag> {
	pub total u64,
	pub tag Tag
}

impl<Tag> gm.tr.Sink for BoxSink<Tag> {
	pub fn write(self *mut Self, bytes []u8) {
		for let mut i usize = 0; i < bytes.len; i += 1 {
			self.total += bytes[i] cast u64;
		}
	}

	pub fn finish(self *Self) u64 {
		self.total
	}
}

pub struct Pair {
	pub a u16,
	pub b u8
}

impl gm.tr.Feed for Pair {
	pub fn feed<S gm.tr.Sink>(self *Self, sink *mut S) {
		sink.write_int(self.a);
		sink.write_int(self.b);
	}
}
EOF
cat > "$work_dir/gen_method_main.sl" << 'EOF'
import "./gen_method_impl.sl";

fn local_usize_buf() usize {
	let buf [@of.size(usize)]u8;
	buf.len
}

pub fn main() u8 {
	if local_usize_buf() != @of.size(usize) {
		return 1;
	}
	let mut s1 gm.imp.ShiftSink = .{ acc = 0 };
	s1.write_int<u32>(0x04030201);
	if s1.finish() != 0x01020304 {
		return 2;
	}
	let mut s2 gm.imp.SumSink = .{ total = 0 };
	s2.write_int<u32>(0x04030201);
	let v u16 = 0x0203;
	s2.write_int(v);
	if s2.finish() != 15 {
		return 3;
	}
	let mut bs gm.imp.BoxSink<u8> = .{ total = 0, tag = 9 };
	let w u16 = 0x0506;
	bs.write_int(w);
	if bs.finish() != 11 {
		return 4;
	}
	let p gm.imp.Pair = .{ a = 0x0201, b = 3 };
	let mut s3 gm.imp.ShiftSink = .{ acc = 0 };
	p.feed(&s3);
	if s3.finish() != 0x010203 {
		return 5;
	}
	0
}
EOF
"$compiler" "$work_dir/gen_method_main.sl" "--build.output=$work_dir/gen_method_main_bin"
"$work_dir/gen_method_main_bin"

# Imported private impl methods called by generics are emitted as internal in separate-TU mode
cat > "$work_dir/priv_impl_lib.sl" << 'EOF'
mod priv_impl_lib;

struct Inner {
	v i32
}

impl Inner {
	$opt.inline
	fn get(self *Self) i32 {
		self.v
	}

	$!opt.inline
	fn add_cold(self *Self, d i32) i32 {
		self.v + d
	}
}

pub struct PubInner {
	pub v i32
}

impl PubInner {
	$!opt.inline
	fn secret(self *Self) i32 {
		self.v * 2
	}
}

pub struct Wrapper<T> {
	inner Inner,
	pub_inner PubInner,
	tag T
}

impl<T> Wrapper<T> {
	pub fn init(a i32, b i32, tag T) Wrapper<T> {
		.{
			inner = .{ v = a },
			pub_inner = .{ v = b },
			tag = tag
		}
	}

	pub fn compute(self *Self) i32 {
		self.inner.get() + self.inner.add_cold(3) + self.pub_inner.secret()
	}
}
EOF
cat > "$work_dir/priv_impl_user.sl" << 'EOF'
import "./priv_impl_lib.sl";

pub fn run() i32 {
	let w = priv_impl_lib.Wrapper<u8>.init(4, 5, 1);
	w.compute()
}

pub fn main() u8 {
	if run() != 21 {
		return 1;
	}
	0
}
EOF
"$compiler" "$work_dir/priv_impl_user.sl" --emit.ir --opt.base=perf.high "--build.output=$work_dir/priv_impl_user.ll"
grep -Eq 'define internal .*@"[^"]*Inner\.add_cold[^"]*"' "$work_dir/priv_impl_user.ll"
grep -Eq 'define internal .*@"[^"]*PubInner\.secret[^"]*"' "$work_dir/priv_impl_user.ll"
"$compiler" "$work_dir/priv_impl_user.sl" --build.compile-only --opt.base=perf.high "--build.output=$work_dir/priv_impl_user.o"
test -s "$work_dir/priv_impl_user.o"
if llvm-nm -u "$work_dir/priv_impl_user.o" | grep -Eq 'Inner\.(get|add_cold)|PubInner\.secret'; then
	echo "unexpected undefined private impl method in priv_impl_user.o" >&2
	exit 1
fi
"$compiler" "$work_dir/priv_impl_user.sl" --opt.base=perf.high "--build.output=$work_dir/priv_impl_user_bin"
"$work_dir/priv_impl_user_bin"

# Trait/impl macros, type-based receivers, single-eval macro mutation, precedence & Trait.method
cat > "$work_dir/impl_trait_macros_lib.sl" << 'EOF'
mod impl_trait_macros_lib;

pub trait Acc {
	fn push(self *mut Self, v i32);

	pub macro push(self *mut Self, a i32, b i32) {
		self.push(a + b);
	}
}

pub trait Alpha {
	fn tag(v *Self) i32;
}

pub trait Beta {
	fn tag(v *Self) i32;
}

pub mod sub {
	pub struct Sum {
		pub total i32
	}

	impl impl_trait_macros_lib.Acc for Sum {
		pub fn push(self *mut Self, v i32) {
			self.total += v;
		}
	}
}
EOF
cat > "$work_dir/impl_trait_macros_user.sl" << 'EOF'
import "./impl_trait_macros_lib.sl";

struct LocalAcc {
	total i32
}

impl impl_trait_macros_lib.Acc for LocalAcc {
	pub fn push(self *mut Self, v i32) {
		self.total += v;
	}
}

struct Box<T> {
	val T
}

const let BoxI32 type = Box<i32>;

impl<T> Box<T> {
	pub fn get(b *Box<T>) T {
		b.val
	}

	pub macro get_twice(b *Self) T {
		b.val
	}
}

impl BoxI32 {
	pub fn alias_val(a *BoxI32) i32 {
		a.val
	}
}

struct Builder {
	x i32
}

impl Builder {
	pub fn new() Self {
		.{ x = 1 }
	}

	pub fn add(b Self, d i32) Self {
		.{ x = b.x + d }
	}

	pub fn peek(b *Self) i32 {
		b.x
	}
}

struct Counter {
	n i32
}

impl Counter {
	pub fn bump(c *mut Self) {
		c.n += 1;
	}

	pub macro bump_twice(c *mut Self) {
		c.n += 1;
		c.n += 1;
	}
}

struct Holder {
	pub c Counter
}

struct Dual {
	v i32
}

impl impl_trait_macros_lib.Alpha for Dual {
	pub fn tag(d *Self) i32 {
		d.v + 10
	}
}

impl impl_trait_macros_lib.Beta for Dual {
	pub fn tag(d *Self) i32 {
		d.v + 20
	}
}

struct Overridden {
	v i32
}

impl impl_trait_macros_lib.Alpha for Overridden {
	pub fn tag(o *Self) i32 {
		o.v + 100
	}
}

impl Overridden {
	pub fn tag(o *Self) i32 {
		o.v + 1
	}
}

let mut next_calls i32 = 0;

fn next_idx() usize {
	let idx = next_calls cast usize;
	next_calls += 1;
	idx
}

fn push_generic<A impl_trait_macros_lib.Acc>(a *mut A) {
	a.push!(10, 5);
}

pub fn main() u8 {
	let mut s impl_trait_macros_lib.sub.Sum = .{ total = 0 };
	s.push(1);
	s.push!(2, 3);
	if s.total != 6 {
		return 1;
	}
	let mut la LocalAcc = .{ total = 0 };
	la.push!(4, 5);
	push_generic(&la);
	if la.total != 24 {
		return 2;
	}
	// Type-based receiver (not named self), generic Box<T> spelling, and alias
	let b Box<i32> = .{ val = 21 };
	if b.get() != 21 || Box<i32>.get(&b) != 21 || b.get_twice!() != 21 || b.alias_val() != 21 {
		return 3;
	}
	// By-value Self chaining + read-only *Self on rvalue temporary
	if Builder.new().add(4).add(5).peek() != 10 {
		return 4;
	}
	// Single-eval + original place mutation via *mut Self macro and immutable *mut binding
	let mut c Counter = .{ n = 0 };
	c.bump_twice!();
	if c.n != 2 {
		return 5;
	}
	let p *mut Counter = &c;
	p.bump();
	p.bump_twice!();
	if c.n != 5 {
		return 6;
	}
	let mut h Holder = .{ c = .{ n = 10 } };
	let hp *mut Holder = &h;
	hp.c.bump_twice!();
	if h.c.n != 12 {
		return 7;
	}
	let mut arr [2]Counter = [.{ n = 0 }, .{ n = 0 }];
	next_calls = 0;
	arr[next_idx()].bump_twice!();
	if next_calls != 1 || arr[0].n != 2 || arr[1].n != 0 {
		return 8;
	}
	// Inherent wins over trait; Trait.method disambiguates two traits
	let ov Overridden = .{ v = 5 };
	if ov.tag() != 6 || impl_trait_macros_lib.Alpha.tag(&ov) != 105 {
		return 9;
	}
	let d Dual = .{ v = 3 };
	if impl_trait_macros_lib.Alpha.tag(&d) != 13 || impl_trait_macros_lib.Beta.tag(&d) != 23 {
		return 10;
	}
	0
}
EOF
"$compiler" "$work_dir/impl_trait_macros_user.sl" "--build.output=$work_dir/impl_trait_macros_user_bin"
"$work_dir/impl_trait_macros_user_bin"

# Generic traits, default methods, bound inference, partial explicit args & Trait<Args>.method
cat > "$work_dir/generic_traits.sl" << 'EOF'
trait Rng<T u> {
	fn next(g *mut Self) T;
	fn below(g *mut Self, bound T) T;
	fn range(g *mut Self, min T, max T) T {
		if min >= max {
			return min;
		}
		let span = max - min;
		if span == (~(0 cast T)) {
			return g.next();
		}
		min + g.below(span + 1)
	}
}

struct R32 {
	v u32
}

impl Rng<u32> for R32 {
	fn next(g *mut Self) u32 {
		g.v += 1;
		g.v
	}

	fn below(g *mut Self, bound u32) u32 {
		if bound == 0 {
			return 0;
		}
		g.next() % bound
	}
}

struct R64 {
	v u64
}

impl Rng<u64> for R64 {
	fn next(g *mut Self) u64 {
		g.v += 10;
		g.v
	}

	fn below(g *mut Self, bound u64) u64 {
		if bound == 0 {
			return 0;
		}
		g.next() % bound
	}
}

struct Dual {
	v32 u32,
	v64 u64
}

impl Rng<u32> for Dual {
	fn next(g *mut Self) u32 {
		g.v32 += 1;
		g.v32
	}

	fn below(g *mut Self, bound u32) u32 {
		if bound == 0 {
			return 0;
		}
		g.next() % bound
	}
}

impl Rng<u64> for Dual {
	fn next(g *mut Self) u64 {
		g.v64 += 100;
		g.v64
	}

	fn below(g *mut Self, bound u64) u64 {
		if bound == 0 {
			return 0;
		}
		g.next() % bound
	}
}

trait Get<T> {
	fn unwrap_val(self *Self) T;
}

struct Wrap<T> {
	inner T
}

impl<T> Get<T> for Wrap<T> {
	fn unwrap_val(self *Self) T {
		self.inner
	}
}

fn draw<T u, R Rng<T>>(r *mut R) T {
	r.next()
}

fn take_wrapped<T, W Get<T>>(w *W) T {
	w.unwrap_val()
}

pub fn main() u8 {
	let mut r32 R32 = .{ v = 0 };
	let mut r64 R64 = .{ v = 0 };
	// Full range [0, MAX] overflow-free path + min >= max
	if r32.range(0, 0xffff_ffff) != 1 {
		return 1;
	}
	if r32.range(5, 5) != 5 || r32.range(10, 3) != 10 {
		return 2;
	}
	if r64.range(0, 0xffff_ffff_ffff_ffff) != 10 {
		return 3;
	}
	if r64.range(8, 8) != 8 || r64.range(20, 4) != 20 {
		return 4;
	}
	// Bound inference `<T u, R Rng<T>>` with only `R` in args
	if draw(&r32) != 2 || draw(&r64) != 20 {
		return 5;
	}
	// Dual impl: Trait<Args>.method and partial explicit generic arg `draw<u32>(&d)`
	let mut d Dual = .{ v32 = 0, v64 = 0 };
	if Rng<u32>.next(&d) != 1 || Rng<u64>.next(&d) != 100 {
		return 6;
	}
	if draw<u32>(&d) != 2 || draw<u64>(&d) != 200 {
		return 7;
	}
	// Generic impl satisfying generic trait bound
	let w Wrap<i32> = .{ inner = 77 };
	if take_wrapped(&w) != 77 {
		return 8;
	}
	0
}
EOF
"$compiler" "$work_dir/generic_traits.sl" "--build.output=$work_dir/generic_traits_bin"
"$work_dir/generic_traits_bin"

# Dotted inline `mod` blocks and dotted namespace-qualified top-level declarations
cat > "$work_dir/dotted_ns.sl" << 'EOF'
pub mod find.stdlib {
	pub fn base() i32 {
		10
	}
}

pub fn find.stdlib.bar() i32 {
	base() + OFFSET
}

pub macro find.stdlib.double(x i32) i32 {
	x + x
}

pub struct find.stdlib.Holder {
	pub val i32
}

pub union find.stdlib.Bits {
	pub i i32,
	pub u u32
}

pub enum find.stdlib.Step u8 {
	One = 1,
	Three = 3
}

pub trait find.stdlib.Get {
	fn get(self *Self) i32;
}

impl find.stdlib.Get for find.stdlib.Holder {
	fn get(self *Self) i32 {
		self.val
	}
}

pub const let find.stdlib.OFFSET i32 = 5;
pub const let find.stdlib.Num type = i32;
pub let mut find.stdlib.ACC i32 = 2;

pub fn main() u8 {
	let h find.stdlib.Holder = .{ val = find.stdlib.bar() };
	let b find.stdlib.Bits = .{ i = find.stdlib.double!(4) };
	let s find.stdlib.Step = .Three;
	find.stdlib.ACC += 1;
	let total find.stdlib.Num = h.get() + b.i + (s cast i32) + find.stdlib.ACC;
	// 15 + 8 + 3 + 3 = 29
	if total != 29 {
		return 1;
	}
	0
}
EOF
"$compiler" "$work_dir/dotted_ns.sl" "--build.output=$work_dir/dotted_ns_bin"
"$work_dir/dotted_ns_bin"
