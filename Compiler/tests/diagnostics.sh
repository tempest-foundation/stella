#!/bin/sh
set -eu

compiler=$1
work_dir=$2

mkdir -p "$work_dir"

# 1. Missing input
if "$compiler" > "$work_dir/missing.log" 2>&1; then
	echo "expected missing input to fail" >&2
	exit 1
fi
grep -Fq 'E_CLI_MISSING_INPUT' "$work_dir/missing.log"

# 2. Invalid option
if "$compiler" --unknown.flag > "$work_dir/bad_opt.log" 2>&1; then
	echo "expected unknown option to fail" >&2
	exit 1
fi
grep -Fq 'E_CLI_INVALID_OPTION' "$work_dir/bad_opt.log"

# 3. Human diagnostic with source snippet & underline
printf 'let x u8 = @nope;\n' > "$work_dir/human.sl"
if "$compiler" "$work_dir/human.sl" --diag.color=never > "$work_dir/human.log" 2>&1; then
	echo "expected human.sl to fail" >&2
	exit 1
fi
grep -Fq "error[E_LEX_UNKNOWN_BUILTIN]: unknown compiler builtin '@nope'" "$work_dir/human.log"
grep -Fq ' --> ' "$work_dir/human.log"
grep -Fq 'let x u8 = @nope;' "$work_dir/human.log"
grep -Fq '^~~~~' "$work_dir/human.log"

# 4. JSON diagnostic format
if "$compiler" "$work_dir/human.sl" --diag.format=json > "$work_dir/json.log" 2>&1; then
	echo "expected human.sl with json format to fail" >&2
	exit 1
fi
grep -Fq '"severity":"error"' "$work_dir/json.log"
grep -Fq '"code":"E_LEX_UNKNOWN_BUILTIN"' "$work_dir/json.log"
grep -Fq '"phase":"lexer"' "$work_dir/json.log"
grep -Eq '"start":\{"line":1,"column":[0-9]+\},"end":\{"line":1,"column":[0-9]+\}\}' "$work_dir/json.log"

# 5. --diag.warn-error promotes unknown escape warning to error
printf 'let s []u8 = "\\q";\npub fn main() () {}\n' > "$work_dir/warn.sl"
"$compiler" "$work_dir/warn.sl" --diag.color=never > "$work_dir/warn_ok.log" 2>&1
grep -Fq 'warning[W_GENERAL]: unknown escape' "$work_dir/warn_ok.log"

if "$compiler" "$work_dir/warn.sl" --diag.warn-error --diag.color=never > "$work_dir/warn_err.log" 2>&1; then
	echo "expected --diag.warn-error to fail on warning" >&2
	exit 1
fi
grep -Fq 'error[W_GENERAL]: unknown escape' "$work_dir/warn_err.log"

# 6. --opt.base validation and removal of --opt.level
if "$compiler" "$work_dir/warn.sl" --opt.level=high > "$work_dir/old_opt_level.log" 2>&1; then
	echo "expected removed --opt.level to fail" >&2
	exit 1
fi
grep -Fq 'E_CLI_INVALID_OPTION' "$work_dir/old_opt_level.log"

if "$compiler" "$work_dir/warn.sl" --opt.base=invalid > "$work_dir/bad_opt_base.log" 2>&1; then
	echo "expected invalid --opt.base to fail" >&2
	exit 1
fi
grep -Fq 'E_CLI_INVALID_OPTION' "$work_dir/bad_opt_base.log"

capture_diagnostic() {
	name=$1
	source=$2
	if "$compiler" "$source" --diag.color=never > "$work_dir/$name.human" 2>&1; then
		echo "expected $source to fail" >&2
		exit 1
	fi
	if "$compiler" "$source" --diag.format=json > "$work_dir/$name.json" 2>&1; then
		echo "expected $source to fail with JSON diagnostics" >&2
		exit 1
	fi
}

cat > "$work_dir/call_types.sl" <<'EOF'
fn set_count(count u8) u8 { count }
pub export fn main() u8 {
  let _ = set_count(
    true &&
    false
  );
  0
}
EOF
capture_diagnostic call_types "$work_dir/call_types.sl"
cat > "$work_dir/call_types.expected" <<EOF
error[E_TYPE_MISMATCH]: argument 1 to \`set_count\` for parameter \`count\`: expected \`u8\`, got \`bool\`
 --> $work_dir/call_types.sl:4:5
  |
4 |     true &&
  |     ^~~~~~~
5 |     false
  | ^~~~~~~~~
 = note: parameter declared here
 ::: $work_dir/call_types.sl:1:14
  |
1 | fn set_count(count u8) u8 { count }
  |              ^~~~~
EOF
diff -u "$work_dir/call_types.expected" "$work_dir/call_types.human"

printf 'let value u8 = 1' > "$work_dir/missing_semicolon.sl"
capture_diagnostic missing_semicolon "$work_dir/missing_semicolon.sl"

printf 'let value u8 = (1;\n' > "$work_dir/missing_delimiter.sl"
capture_diagnostic missing_delimiter "$work_dir/missing_delimiter.sl"

printf 'fn f() {' > "$work_dir/unclosed_block.sl"
capture_diagnostic unclosed_block "$work_dir/unclosed_block.sl"

printf 'fn value() u8 { retrn 1; }\n' > "$work_dir/keyword_typo.sl"
capture_diagnostic keyword_typo "$work_dir/keyword_typo.sl"

printf 'struct Item { value u8 }\nstruct Item { value u8 }\n' > "$work_dir/duplicate.sl"
capture_diagnostic duplicate "$work_dir/duplicate.sl"

cat > "$work_dir/semantic_types.sl" <<'EOF'
let value u8 = true;
fn callback() i32 { 1 }
fn wrong_return() u8 { return false; }
fn wrong_tail() u8 { true }
fn check() {
  let mut target u8 = 1;
  target = false;
  let _handler fn() = callback;
}
EOF
capture_diagnostic semantic_types "$work_dir/semantic_types.sl"

cat > "$work_dir/combined_edit.sl" <<'EOF'
fn take(value u8) u8 { value }
pub export fn main() u8 {
  let wide u16 = 5;
  let _ = take(wide + 1);
  0
}
EOF
capture_diagnostic combined_edit "$work_dir/combined_edit.sl"

cat > "$work_dir/unbounded_notes.sl" <<'EOF'
fn sum(a u8, b u8, c u8, d u8, e u8) u8 { a + b + c + d + e }
pub export fn main() u8 {
  let _ = sum(1);
  0
}
EOF
capture_diagnostic unbounded_notes "$work_dir/unbounded_notes.sl"
grep -Fq 'call to `sum` expects 5 arguments but received 1' "$work_dir/unbounded_notes.human"
test "$(grep -Fc 'missing argument for this parameter' "$work_dir/unbounded_notes.human")" -eq 4
grep -Fq 'use `(`' "$work_dir/combined_edit.human"
grep -Fq 'use `) cast u8`' "$work_dir/combined_edit.human"

"$compiler" --diag.explain=E_TYPE_MISMATCH > "$work_dir/explain.txt"
grep -Fxq 'E_TYPE_MISMATCH' "$work_dir/explain.txt"
grep -Fq 'Use a value of the expected type' "$work_dir/explain.txt"
grep -Fxq 'Cause:' "$work_dir/explain.txt"
grep -Fxq 'Fix:' "$work_dir/explain.txt"
"$compiler" --diag.explain=E_TYPE_MISMATCH --diag.color=always > "$work_dir/explain_color.txt"
grep -Fq $'\x1b[1m\x1b[31mE_TYPE_MISMATCH\x1b[0m' "$work_dir/explain_color.txt"
grep -Fq $'\x1b[1m\x1b[36mCause:\x1b[0m' "$work_dir/explain_color.txt"
"$compiler" --diag.explain=E_DISCARDED_RETURN_VALUE > "$work_dir/explain_discard.txt"
grep -Fq '$diag.discard' "$work_dir/explain_discard.txt"
grep -Fq 'let _ = ...;' "$work_dir/explain_discard.txt"
if "$compiler" --diag.explain=E_NONEXISTENT > "$work_dir/explain_unknown.log" 2>&1; then
	echo 'expected an unknown diagnostic code to fail' >&2
	exit 1
fi
grep -Fq 'unknown diagnostic code' "$work_dir/explain_unknown.log"

cat > "$work_dir/trait_bound.sl" <<'EOF'
trait First { fn first(self *Self) u8; }
trait Second { fn second(self *Self) u8; }
struct Value { pub item u8 }
impl First for Value { fn first(self *Self) u8 { self.item } }
fn check<T First + Second>(value T) T { value }
fn probe(value Value) Value { check(value) }
EOF
capture_diagnostic trait_bound "$work_dir/trait_bound.sl"
test "$(grep -Fc 'error[E_GENERIC_CONSTRAINT]' "$work_dir/trait_bound.human")" -eq 1
grep -Fq 'type `Value` does not implement trait `Second`' "$work_dir/trait_bound.human"

cat > "$work_dir/match_flow.sl" <<'EOF'
enum Color { Red, Green, Blue }
fn probe(color Color) {
  match color {
    .Red => {}
    .Red => {}
  }
}
EOF
capture_diagnostic match_flow "$work_dir/match_flow.sl"

printf 'fn probe(flag bool) u8 { if flag { return 1; } }\n' > "$work_dir/return_flow.sl"
capture_diagnostic return_flow "$work_dir/return_flow.sl"

fail_json() {
	name=$1
	shift
	if "$compiler" --diag.format=json "$@" > "$work_dir/$name.json" 2>&1; then
		echo "expected $name to fail" >&2
		exit 1
	fi
}
printf 'pub export fn main() u8 { 0 }\n' > "$work_dir/backend.sl"
fail_json target "$work_dir/backend.sl" --tar.triple=invalid-unknown-none
fail_json output "$work_dir/backend.sl" --emit.ir "--build.output=$work_dir"
printf '#!/bin/sh\nexit 12\n' > "$work_dir/failing-linker"
chmod +x "$work_dir/failing-linker"
fail_json link "$work_dir/backend.sl" "--link.program=$work_dir/failing-linker" \
	"--build.output=$work_dir/link-output"
fail_json input "$work_dir/missing-input.sl"

cat > "$work_dir/trait_impl.sl" <<'EOF'
trait Required {
  fn get(self *Self) i32;
  fn put(self *Self, value u8);
  fn clear(self *Self);
}
struct Value { pub data u8 }
impl Required for Value {
  fn get(self *Self) u64 { return 1; }
  fn put(self *Self, value bool) { let _ = value; }
}
EOF
capture_diagnostic trait_impl "$work_dir/trait_impl.sl"

for code in E_INVALID_SELF E_ORPHAN_RULE E_DUPLICATE_IMPL E_TRAIT_MISSING_METHOD \
	E_TRAIT_SIGNATURE_MISMATCH E_TRAIT_UNKNOWN_METHOD E_INVALID_EXPR E_PARSE_UNEXPECTED_TOKEN \
	E_OUT_OF_BOUNDS E_INTEGER_OVERFLOW E_DIVISION_BY_ZERO E_INVALID_CONSTANT \
	E_INVALID_DECLARATION E_COMPILE_ERROR
do
	"$compiler" "--diag.explain=$code" > "$work_dir/explain-$code.txt"
	grep -Fxq "$code" "$work_dir/explain-$code.txt"
	test "$(sed -n '3p' "$work_dir/explain-$code.txt")" != ""
done
fail_json unknown_option --does.not-exist=yes
fail_json invalid_value --tar.relocation=bogus
fail_json unexpected_argument "$work_dir/backend.sl" extra.sl
fail_json missing_input

control_source="$work_dir/$(printf 'control\013\037').sl"
printf 'let value u8 = @nope;\n' > "$control_source"
capture_diagnostic escape "$control_source"

python3 - "$work_dir" "$control_source" <<'PY'
import json
from pathlib import Path
import sys

work_dir = Path(sys.argv[1])


def diagnostic(name, code):
    entries = [
        json.loads(line)
        for line in (work_dir / f"{name}.json").read_text().splitlines()
    ]
    return next(entry for entry in entries if entry["code"] == code)


def span(name, start_line, start_column, end_line, end_column):
    return {
        "file": str(work_dir / f"{name}.sl"),
        "start": {"line": start_line, "column": start_column},
        "end": {"line": end_line, "column": end_column},
    }


call = diagnostic("call_types", "E_TYPE_MISMATCH")
assert call["primary"] == span("call_types", 4, 5, 5, 10), call
assert call["related"] == [{
    "message": "parameter declared here",
    "span": span("call_types", 1, 14, 1, 19),
}], call

semicolon = diagnostic("missing_semicolon", "E_PARSE_EXPECTED_TOKEN")
assert semicolon["message"].endswith("but got end of file"), semicolon
assert semicolon["fixits"] == [{
    "message": "insert `;`",
    "applicability": "machine-applicable",
    "edits": [{"replacement": ";", "span": span("missing_semicolon", 1, 17, 1, 17)}],
}], semicolon

delimiter = diagnostic("missing_delimiter", "E_PARSE_EXPECTED_TOKEN")
assert delimiter["message"].endswith("but got `;`"), delimiter
assert delimiter["related"] == [{
    "message": "opening delimiter is here",
    "span": span("missing_delimiter", 1, 16, 1, 17),
}], delimiter

block = diagnostic("unclosed_block", "E_PARSE_EXPECTED_TOKEN")
assert block["related"] == [{
    "message": "opening delimiter is here",
    "span": span("unclosed_block", 1, 8, 1, 9),
}], block
assert block["fixits"] == [{
    "message": "insert `}`",
    "applicability": "machine-applicable",
    "edits": [{"replacement": "}", "span": span("unclosed_block", 1, 9, 1, 9)}],
}], block

typo = diagnostic("keyword_typo", "E_PARSE_EXPECTED_TOKEN")
assert typo["fixits"] == [{
    "message": "replace with `return`",
    "applicability": "maybe-incorrect",
    "edits": [{"replacement": "return", "span": span("keyword_typo", 1, 17, 1, 22)}],
}], typo

duplicate = diagnostic("duplicate", "E_DUPLICATE_DECLARATION")
assert duplicate["primary"] == span("duplicate", 2, 8, 2, 12), duplicate
assert duplicate["related"] == [{
    "message": "previous declaration is here",
    "span": span("duplicate", 1, 8, 1, 12),
}], duplicate

semantic = [
    json.loads(line) for line in (work_dir / "semantic_types.json").read_text().splitlines()
]
mismatches = {
    entry["primary"]["start"]["line"]: entry
    for entry in semantic
    if entry["code"] == "E_TYPE_MISMATCH"
}
for line, expected, actual, label in [
    (1, "u8", "bool", "global type declared here"),
    (3, "u8", "bool", "return type declared here"),
    (4, "u8", "bool", "return type declared here"),
    (7, "u8", "bool", "assignment target is here"),
    (8, "fn() ()", "fn() i32", "variable type declared here"),
]:
    mismatch = mismatches[line]
    assert mismatch["message"].endswith(f"expected `{expected}`, got `{actual}`"), mismatch
    assert mismatch["related"][0]["message"] == label, mismatch

arity = diagnostic("unbounded_notes", "E_INVALID_CALL")
assert arity["related"] == [
    {
        "message": "missing argument for this parameter",
        "span": span("unbounded_notes", 1, column, 1, column + 1),
    }
    for column in [14, 20, 26, 32]
], arity

combined = diagnostic("combined_edit", "E_TYPE_MISMATCH")
assert combined["related"][0]["message"] == "parameter declared here", combined
assert combined["fixits"] == [{
    "message": "convert explicitly if the value fits the parameter type",
    "applicability": "maybe-incorrect",
    "edits": [
        {"replacement": "(", "span": span("combined_edit", 4, 16, 4, 16)},
        {"replacement": ") cast u8", "span": span("combined_edit", 4, 24, 4, 24)},
    ],
}], combined
lines = (work_dir / "combined_edit.sl").read_text().splitlines(keepends=True)
for edit in reversed(combined["fixits"][0]["edits"]):
    point = edit["span"]["start"]
    line, column = point["line"] - 1, point["column"] - 1
    lines[line] = lines[line][:column] + edit["replacement"] + lines[line][column:]
(work_dir / "combined_edit_fixed.sl").write_text("".join(lines))

bound = diagnostic("trait_bound", "E_GENERIC_CONSTRAINT")
assert bound["message"] == "type `Value` does not implement trait `Second`", bound
assert bound["primary"] == span("trait_bound", 6, 31, 6, 43), bound
assert bound["related"] == [{
    "message": "trait bound required here",
    "span": span("trait_bound", 5, 20, 5, 26),
}], bound

duplicate_arm = diagnostic("match_flow", "E_INVALID_CONTROL_FLOW")
assert duplicate_arm["message"] == "duplicate pattern in match", duplicate_arm
assert duplicate_arm["related"][0]["span"]["start"]["line"] == 4, duplicate_arm
match_entries = [
    json.loads(line) for line in (work_dir / "match_flow.json").read_text().splitlines()
]
missing = next(entry for entry in match_entries if "non-exhaustive" in entry["message"])
assert [note["message"] for note in missing["related"]] == ["Green", "Blue"], missing
assert "wildcard arm" in missing["help"], missing

returns = diagnostic("return_flow", "E_INVALID_CONTROL_FLOW")
assert returns["related"][0]["message"] == "return type declared here", returns
assert "every path" in returns["help"], returns

target = diagnostic("target", "E_TARGET_UNSUPPORTED")
assert target["related"][0]["message"] == "invalid-unknown-none", target
assert len(target["related"]) == 2 and "--tar.triple" in target["help"], target

output = diagnostic("output", "E_EMIT_FAILED")
assert output["related"][0]["message"] == str(work_dir), output
assert len(output["related"]) == 2 and "writable" in output["help"], output

link = diagnostic("link", "E_LINK_FAILED")
assert [note["message"] for note in link["related"]] == [
    str(work_dir / "failing-linker"), str(work_dir / "link-output")
], link
assert "linker output" in link["help"], link

source = diagnostic("input", "E_INPUT_READ")
assert source["related"][0]["message"] == str(work_dir / "missing-input.sl"), source
assert "readable" in source["help"], source

implementation = [
    json.loads(line) for line in (work_dir / "trait_impl.json").read_text().splitlines()
]
missing_method = next(d for d in implementation if d["code"] == "E_TRAIT_MISSING_METHOD")
assert missing_method["related"][0]["span"]["start"]["line"] == 4, missing_method
bad_return = next(d for d in implementation if "return type mismatch" in d["message"])
assert bad_return["message"].endswith("expected `i32`, got `u64`"), bad_return
assert bad_return["primary"]["start"]["line"] == 8, bad_return
assert bad_return["related"][0]["span"]["start"]["line"] == 2, bad_return
bad_param = next(d for d in implementation if "mismatched type" in d["message"])
assert bad_param["related"][0]["span"]["start"]["line"] == 3, bad_param

for fixture, argument in [
    ("unknown_option", "--does.not-exist=yes"),
    ("invalid_value", "--tar.relocation=bogus"),
    ("unexpected_argument", "extra.sl"),
]:
    cli = diagnostic(fixture, "E_CLI_INVALID_OPTION")
    assert cli["related"] == [{"message": argument}], cli
    assert "stellac --help" in cli["help"], cli
missing_input = diagnostic("missing_input", "E_CLI_MISSING_INPUT")
assert "path to a Stella source file" in missing_input["help"], missing_input

escaped = diagnostic("escape", "E_LEX_UNKNOWN_BUILTIN")
assert escaped["primary"]["file"] == sys.argv[2], escaped
assert escaped["message"] == "unknown compiler builtin '@nope'", escaped
PY
"$compiler" "$work_dir/combined_edit_fixed.sl" --build.output="$work_dir/combined_edit_fixed"
