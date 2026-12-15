import pathlib
import re
import sys
from collections import Counter, defaultdict

ROOT = pathlib.Path(__file__).resolve().parent.parent
TARGETS = [pathlib.Path(a).resolve() for a in sys.argv[1:]] if len(sys.argv) > 1 else [ROOT]
SL_FILES = []
for tgt in TARGETS:
    if tgt.is_file() and tgt.suffix == ".sl":
        SL_FILES.append(tgt)
    elif tgt.is_dir():
        SL_FILES.extend(
            p for p in tgt.rglob("*.sl")
            if "build" not in p.parts
        )
SL_FILES = sorted(set(SL_FILES))

counts = Counter()
by_project = defaultdict(Counter)
samples = defaultdict(list)


def rel_to_root(path):
    return path.relative_to(ROOT) if path.is_relative_to(ROOT) else path


def record(rule, path, line_no, detail=""):
    counts[rule] += 1
    rel = rel_to_root(path)
    proj = rel.parts[0] if len(rel.parts) > 1 else path.parent.name
    by_project[proj][rule] += 1
    if len(samples[rule]) < 50:
        samples[rule].append(f"{rel}:{line_no}: {detail}" if detail else f"{rel}:{line_no}")


def split_top_level_attrs(inner):
    """Split contents of `$[...]` at top-level commas (outside parens/brackets)."""
    parts = []
    start = 0
    depth = 0
    for i, ch in enumerate(inner):
        if ch in "([":
            depth += 1
        elif ch in ")]" and depth > 0:
            depth -= 1
        elif ch == "," and depth == 0:
            parts.append(inner[start:i])
            start = i + 1
    parts.append(inner[start:])
    return parts


def strip_strings_and_comments(line):
    """Replace string literals with '_' and strip // comments to avoid false positives."""
    out = []
    i = 0
    n = len(line)
    in_str = False
    while i < n:
        ch = line[i]
        if in_str:
            if ch == "\\" and i + 1 < n:
                i += 2
                continue
            if ch == '"':
                in_str = False
                out.append('"')
            else:
                out.append("_")
            i += 1
        else:
            if ch == '"':
                in_str = True
                out.append('"')
                i += 1
            elif ch == "/" and i + 1 < n and line[i + 1] == "/":
                break
            else:
                out.append(ch)
                i += 1
    return "".join(out)


snake_re = re.compile(r"^[a-z0-9_]+$")
ident_snake_re = re.compile(r"^[a-z_][a-z0-9_]*$")
pascal_re = re.compile(r"^[A-Z][A-Za-z0-9]*$")
screaming_re = re.compile(r"^[A-Z][A-Z0-9_]*$")

pub_decl_re = re.compile(
    r"^pub\s+(?:export\s+|extern\s+)?(?:fn|struct|enum|union|trait|mod|const|type|macro)\b"
)
top_decl_re = re.compile(
    r"^(?:pub\s+)?(?:export\s+|extern\s+)?(?:fn|struct|enum|union|trait|mod|const\s+let|type|macro)\b"
)
decl_name_re = re.compile(
    r"^(\t*)(?:pub\s+)?(?:export\s+|extern\s+)?(?:fn|const\s+let|struct|enum|union|trait|macro)\s+(?:[A-Za-z_][A-Za-z0-9_]*\.)*([A-Za-z_][A-Za-z0-9_]*)"
)
mod_open_re = re.compile(
    r"^(\t*)(?:pub\s+)?mod\s+((?:[A-Za-z_][A-Za-z0-9_]*\.)*[A-Za-z_][A-Za-z0-9_]*)\s*\{"
)
impl_open_re = re.compile(r"^(\t*)(?:impl|trait)\b.*\{")
top_item_re = re.compile(
    r"^(?:pub\s+)?(?:export\s+|extern\s+)?(?:const\s+)?(?:fn|macro|struct|enum|union|trait|mod|let|impl|import)\b"
)
collapsible_item_re = re.compile(
    r"^(?:(pub)\s+)?(?:(?:export|extern|const)\s+)*(mod|fn|macro|struct|enum|union|trait|let)\s+((?:[A-Za-z_][A-Za-z0-9_]*\.)*[A-Za-z_][A-Za-z0-9_]*)"
)
fn_decl_re = re.compile(
    r"^(?:\t*)(?:pub\s+)?(?:export\s+)?fn\s+(?:[A-Za-z_][A-Za-z0-9_]*\.)*([A-Za-z_][A-Za-z0-9_]*)\s*\("
)
type_decl_re = re.compile(
    r"^(?:\t*)(?:pub\s+)?(?:struct|enum|union|trait)\s+(?:[A-Za-z_][A-Za-z0-9_]*\.)*([A-Za-z_][A-Za-z0-9_]*)\b"
)
const_decl_re = re.compile(
    r"^(?:\t*)(?:pub\s+)?(?:export\s+)?const\s+let\s+(?:[A-Za-z_][A-Za-z0-9_]*\.)*([A-Za-z_][A-Za-z0-9_]*)\b"
)
const_type_binding_re = re.compile(
    r"\bconst\s+let\s+(?:[A-Za-z_][A-Za-z0-9_]*\.)*[A-Za-z_][A-Za-z0-9_]*(?:<[^>]*>)?\s+type\b"
)
let_decl_re = re.compile(
    r"^(\t+)let\s+(?:mut\s+)?([a-z_][a-z0-9_]*)\b([^=;]*)=\s*(.*)$"
)
call_space_re = re.compile(r"\b([A-Za-z_][A-Za-z0-9_]*)\s+\(")
VERB_PREFIXES = {
    "is", "has", "can", "should", "get", "set", "try", "unwrap", "from", "to",
    "into", "as", "with", "or", "and", "new", "make", "create", "init", "free",
    "drop", "read", "write", "parse", "format", "check", "find", "push", "pop",
    "add", "remove", "clear", "reset", "load", "store", "emit", "eval", "visit",
    "resolve", "lower", "build", "run", "print", "log", "alloc", "dealloc",
    "copy", "move", "swap", "cmp", "eq", "min", "max", "count",
}

CALL_KEYWORDS = {

    "if", "for", "while", "match", "return", "yield", "catch", "orelse",
    "and", "or", "fn", "typeof", "sizeof", "alignof", "else", "as", "let", "mut",
}

checked_dirs = set()

for p in SL_FILES:
    # Rule 4: basename snake_case and directory snake_case (inside project folder)
    if not snake_re.match(p.stem):
        record("R4_filename", p, 0, p.name)
    if p.is_relative_to(ROOT):
        rel_parts = p.relative_to(ROOT).parts
        for idx_part in range(1, len(rel_parts) - 1):
            if rel_parts[0] == "Libraries" and idx_part == 1:
                continue
            d = ROOT.joinpath(*rel_parts[: idx_part + 1])
            if d not in checked_dirs:
                checked_dirs.add(d)
                if not snake_re.match(rel_parts[idx_part]):
                    record("R4_dirname", p, 0, rel_parts[idx_part])

    raw = p.read_bytes()
    if not raw.endswith(b"\n") or raw.endswith(b"\n\n"):
        record("R10_eof_newline", p, 0)

    lines = raw.decode("utf-8", errors="replace").splitlines()
    blank_run = 0
    in_header = True
    seen_mod = False
    seen_import = False
    imports = []
    by_scope = defaultdict(list)
    const_by_scope = defaultdict(list)
    scope_stack = [("top", 0)]
    in_multiline_str = False
    current_fn_ret = None

    for idx, line in enumerate(lines, 1):
        # Rule 10: trailing whitespace
        if line != line.rstrip(" \t"):
            record("R10_trailing_ws", p, idx)

        stripped = line.strip()
        if line == "":
            blank_run += 1
            if blank_run > 1:
                record("R9_multi_blank", p, idx)
            if in_header and seen_import:
                in_header = False
            continue
        blank_run = 0

        # Track multiline "..." strings (outside // comments)
        if in_multiline_str:
            j = 0
            while j < len(line):
                if line[j] == "\\" and j + 1 < len(line):
                    j += 2
                    continue
                if line[j] == '"':
                    in_multiline_str = False
                    break
                j += 1
            continue
        else:
            # Check if an unclosed " opens a multiline string on this line
            j = 0
            in_s = False
            while j < len(line):
                if in_s:
                    if line[j] == "\\" and j + 1 < len(line):
                        j += 2
                        continue
                    if line[j] == '"':
                        in_s = False
                else:
                    if line[j] == '"':
                        in_s = True
                    elif line[j] == "/" and j + 1 < len(line) and line[j + 1] == "/":
                        break
                j += 1
            if in_s:
                in_multiline_str = True

        # Rule 1: leading spaces
        if line[0] == " ":
            record("R1_leading_space", p, idx, line[:40])

        # Rule 2: line length > 100
        vis = sum(4 if c == "\t" else 1 for c in line)
        if vis > 100:
            record("R2_line_len", p, idx, f"len={vis}: {stripped[:60]}")

        s = line.lstrip("\t")
        code = strip_strings_and_comments(s)

        # Rule 11: mod & imports
        if in_header:
            if s.startswith("mod "):
                seen_mod = True
            elif s.startswith("import ") or s.startswith("pub import "):
                if seen_mod and idx >= 2 and lines[idx - 2] == "":
                    record("R11_header_blank", p, idx - 1, "blank line before import")
                seen_import = True
                imports.append((idx, s))
            elif not s.startswith("//"):
                if seen_import and idx >= 2 and lines[idx - 2] != "":
                    record("R11_header_blank", p, idx, "missing blank line after imports")
                in_header = False

        # Rule 3: identifier naming
        m_fn = fn_decl_re.match(line)
        if m_fn and "extern fn " not in line and not (
            "export fn " in line and idx >= 2 and "link.name" in lines[idx - 2]
        ):
            fn_name = m_fn.group(1)
            if not ident_snake_re.match(fn_name):
                record("R3_fn_naming", p, idx, fn_name)
        m_ty = type_decl_re.match(line)
        if m_ty:
            ty_name = m_ty.group(1)
            if not pascal_re.match(ty_name):
                record("R3_type_naming", p, idx, ty_name)
        m_const = const_decl_re.match(line)
        if m_const and len(line) == len(s) and not const_type_binding_re.search(line):
            c_name = m_const.group(1)
            if not screaming_re.match(c_name):
                record("R3_const_naming", p, idx, c_name)

        # Rule 5: opening brace on own line
        if re.match(r"^\t*\{(?:\s|$)", line) and not s.startswith("{}"):
            # Exclude block expressions or struct literals after '=' or '=>'
            prev_nonempty = lines[idx - 2].strip() if idx >= 2 else ""
            if prev_nonempty and not prev_nonempty.endswith(("=", "=>", "(", ",", "[")):
                record("R5_brace_newline", p, idx, prev_nonempty[-40:])

        # Rule 7: spaces inside () / [] or before (
        if code:
            if re.search(r"\(\s+[^)\s]", code) or re.search(r"[^\s(]\s+\)", code):
                record("R7_paren_space", p, idx, s[:60])
            if re.search(r"\[\s+[^\]\s]", code) or re.search(r"[^\s\[]\s+\]", code):
                record("R7_bracket_space", p, idx, s[:60])
            for m_call in call_space_re.finditer(code):
                if m_call.group(1) not in CALL_KEYWORDS:
                    record("R7_call_space", p, idx, s[:60])
                    break

        # Rule 9: consecutive top-level declarations without blank line
        if len(line) == len(s) and top_decl_re.match(s) and idx >= 2:
            k = idx - 2
            while k >= 0 and (
                lines[k].startswith("///")
                or lines[k].startswith("//")
                or lines[k].startswith("$")
                or lines[k].startswith("#[")
            ):
                k -= 1
            if k >= 0 and lines[k] != "" and not lines[k].startswith(("mod ", "import ", "pub import ")):
                record("R9_top_decl_blank", p, idx, s[:50])

        # Rule 12: export pub
        if re.match(r"^(?:pub\s+)?export\s+pub\b", s):
            record("R12_export_pub", p, idx, s[:50])

        # Rule 13: redundant () return on fn declaration
        if re.match(r"^(?:pub\s+)?(?:export\s+|extern\s+)?fn\b.*\)\s*\(\)\s*(?:\{|;)", s):
            record("R13_redundant_unit", p, idx, s[:60])

        # Rule 18: trailing comma (single-line and multiline)
        if re.search(r",\s*[)\]}]", code):
            record("R18_trailing_comma", p, idx, s[:60])
        elif code.rstrip().endswith(",") and idx < len(lines):
            nxt = lines[idx].strip()
            if nxt.startswith((")", "]", "}")):
                record("R18_trailing_comma", p, idx, s[:60])

        # Rule 19: trailing binary operator at end of line (excluding =>, ->, and generic <)
        if re.search(r"(?:&&|\|\||==|!=|<=|>=|(?<![=-])[+\-*/]|(?<![A-Za-z0-9_>])\s*<|(?<![=-])>)\s*$", code) and not code.rstrip().endswith(("=>", "->")):
            if not re.search(r"[A-Za-z0-9_]\s*<\s*$", code):
                if idx < len(lines) and not lines[idx].strip().startswith(("}", ")", "]")):
                    record("R19_trailing_op", p, idx, s[:60])

        # Rule 20: else on own line
        if re.match(r"^\s*else\b", line):
            record("R20_else_newline", p, idx, s[:40])

        # Rule 22: explicit return as final statement of a top-level function
        if re.match(r"^\treturn\s+.*;\s*$", line) and idx < len(lines) and lines[idx] == "}":
            record("R22_explicit_tail_return", p, idx, s[:60])

        # Rule 29: defer with single-statement { ... } block
        if re.match(r"^defer\s*\{", s):
            if "}" in code[code.find("{") + 1:]:
                record("R29_defer_single_stmt", p, idx, s[:60])
            elif idx + 1 < len(lines):
                tabs_d = line[:len(line) - len(s)]
                # Check if next line is 1 statement and line after is closing '}'
                if lines[idx].strip() and not lines[idx].strip().startswith("}"):
                    if lines[idx + 1] == f"{tabs_d}}}":
                        record("R29_defer_single_stmt", p, idx, f"defer {{ {lines[idx].strip()} }}")

        # Rule 23: inline comment and comment spacing
        if "//" in s and not s.startswith("//") and '"' not in s.split("//")[0]:
            record("R23_inline_comment", p, idx, s[:60])
        if s.startswith("//") and not s.startswith("///"):
            if len(s) > 2 and s[2] not in (" ", "/", "="):
                record("R23_comment_space", p, idx, s[:50])

        # Rule 24: pub decl doc comment, doc spacing, doc gap
        if s.startswith("///") and len(s) > 3 and s[3] != " ":
            record("R24_doc_space", p, idx, s[:50])
        if len(line) == len(s) and pub_decl_re.match(s):
            k = idx - 2
            while k >= 0 and (lines[k].lstrip("\t").startswith("$") or lines[k].lstrip("\t").startswith("#[")):
                k -= 1
            prev = lines[k].lstrip("\t") if k >= 0 else ""
            if prev == "":
                # Check if there is a doc comment above the blank line
                m_above = k - 1
                while m_above >= 0 and lines[m_above] == "":
                    m_above -= 1
                if m_above >= 0 and lines[m_above].lstrip("\t").startswith("///"):
                    record("R24_doc_gap", p, idx, s[:60])
                else:
                    record("R24_missing_doc", p, idx, s[:60])
            elif not prev.startswith("///"):
                record("R24_missing_doc", p, idx, s[:60])

        # Rule 25: attribute formatting (`$attribute` for 1, `$[attribute1, attribute2]` for >1)
        if re.match(
            r"^(?:\$|#)(?:\[[^\]]+\]|!?[A-Za-z_][A-Za-z0-9_.]*(?:\([^)]*\))?)\s+(?:pub|export|extern|fn|struct|enum|union|trait|macro|let|const)\b",
            code,
        ):
            record("R25_attr_same_line", p, idx, s[:60])
        elif code.startswith("$[") and code.endswith("]"):
            inner = code[2:-1]
            parts = split_top_level_attrs(inner)
            non_empty = [part for part in parts if part.strip()]
            if len(non_empty) == 1 and not inner.rstrip().endswith(","):
                record("R25_single_attr_group", p, idx, s[:60])
            elif (
                inner != inner.strip()
                or inner.rstrip().endswith(",")
                or any(
                    i > 0 and (not part.startswith(" ") or len(part) > 1 and part[1] == " ")
                    for i, part in enumerate(parts)
                )
                or any(part.rstrip() != part for part in parts[:-1])
            ):
                record("R25_attr_group_spacing", p, idx, s[:60])
        if re.match(r"^\$(?:\[|!?[A-Za-z_])", code) and idx >= 2:
            prev_s = strip_strings_and_comments(lines[idx - 2]).lstrip("\t")
            if re.match(r"^\$(?:\[|!?[A-Za-z_])", prev_s):
                record("R25_split_attrs", p, idx, s[:60])

        # Rule 26: flattened noun/subsystem prefixes (scope-aware, excluding impl/trait, extern/link.name, verb/preposition prefixes, and postfixes)
        tabs = len(line) - len(s)
        while len(scope_stack) > 1 and tabs < scope_stack[-1][1] and s.startswith("}"):
            scope_stack.pop()
        mm = mod_open_re.match(line)
        if mm:
            scope_stack.append((f"mod:{mm.group(2)}@{idx}", tabs + 1))
        else:
            im = impl_open_re.match(line)
            if im:
                scope_stack.append((f"impl@{idx}", tabs + 1))
            else:
                cur_scope, cur_ind = scope_stack[-1]
                if not cur_scope.startswith("impl@") and tabs == cur_ind:
                    m = decl_name_re.match(line)
                    if m and "extern fn " not in line and not (idx >= 2 and "link.name" in lines[idx - 2]) and not const_type_binding_re.search(line):
                        kind_kw, name = m.group(1), m.group(2)
                        if not name.startswith(("LLVM", "SDL_", "_")) and "_" in name:
                            prefix = name.split("_")[0]
                            if kind_kw == "const":
                                const_by_scope[(cur_scope, prefix)].append((idx, name))
                            elif prefix not in VERB_PREFIXES:
                                by_scope[(cur_scope, prefix)].append((idx, name))

        # Rule 26: nested mod shortcut (single-child nested mod or single-declaration mod wrapper)
        if mm:
            mod_pub = line.lstrip("\t").startswith("pub ")
            mod_name = mm.group(2)
            depth = code.count("{") - code.count("}")
            direct_items = []
            scan = idx
            while scan < len(lines) and depth > 0:
                scan_code = strip_strings_and_comments(lines[scan]).strip()
                if depth == 1 and scan_code:
                    if top_item_re.match(scan_code) or scan_code.startswith(("const if ", "const {")):
                        direct_items.append((scan + 1, scan_code))
                depth += scan_code.count("{") - scan_code.count("}")
                scan += 1
            if depth == 0 and len(direct_items) == 1:
                _, child_code = direct_items[0]
                cm = collapsible_item_re.match(child_code)
                if cm:
                    child_pub = bool(cm.group(1))
                    child_kind = cm.group(2)
                    child_name = cm.group(3)
                    if not (mod_pub and not child_pub):
                        if child_kind == "mod":
                            record("R26_nested_mod_shortcut", p, idx, f"mod {mod_name}.{child_name} {{ ... }}")
                        else:
                            record("R26_nested_mod_shortcut", p, idx, f"{child_kind} {mod_name}.{child_name}")

        # Rule 27: redundant explicit type in `let x Type = Type {` or returning `Type {`
        m_fn_ret = re.match(r"^(?:pub\s+)?(?:export\s+)?fn\s+[A-Za-z0-9_]+\([^)]*\)\s+([A-Z][A-Za-z0-9_]*)\s*\{", s)
        if m_fn_ret:
            current_fn_ret = m_fn_ret.group(1)
        elif line == "}":
            current_fn_ret = None
        if current_fn_ret and re.match(rf"^\t{re.escape(current_fn_ret)}\s*\{{", line):
            record("R27_redundant_struct_type", p, idx, s[:60])

        # Rule 28: unnecessary temporary variable returned immediately
        # Pattern: `let [mut] var ... = <expr>;` (single or multiline) followed immediately by `var` or `return var;`
        m_let = let_decl_re.match(line)
        if m_let:
            indent_str, var_name, _type_part, rhs = m_let.groups()
            if var_name != "_":
                # Find the end of the `let` statement (line ending with `;`)
                end_idx = idx - 1
                if not rhs.rstrip().endswith(";"):
                    brace_depth = code.count("{") + code.count("(") - code.count("}") - code.count(")")
                    scan = idx
                    while scan < len(lines) and scan < idx + 30:
                        scan_code = strip_strings_and_comments(lines[scan])
                        brace_depth += scan_code.count("{") + scan_code.count("(") - scan_code.count("}") - scan_code.count(")")
                        if scan_code.rstrip().endswith(";") and brace_depth <= 0:
                            end_idx = scan
                            break
                        scan += 1
                    else:
                        end_idx = -1
                if end_idx != -1 and end_idx + 1 < len(lines):
                    nxt_line = lines[end_idx + 1]
                    if nxt_line == f"{indent_str}{var_name}" or nxt_line == f"{indent_str}return {var_name};":
                        record("R28_temp_var_return", p, idx, f"let {var_name} = ...; {nxt_line.strip()}")

    # Rule 11: import sorting
    if len(imports) > 1:
        imp_strs = [x[1] for x in imports]
        if imp_strs != sorted(imp_strs):
            record("R11_import_order", p, imports[0][0], f"{imp_strs[:3]}")

    # Rule 26: record repeated noun/constant prefixes
    for (indent, prefix), items in const_by_scope.items():
        if len(items) >= 2:
            record("R26_flattened_prefix", p, items[0][0], f"{prefix}_* ({len(items)}): {[n for _, n in items[:4]]}")
    for (indent, prefix), items in by_scope.items():
        if len(items) >= 3:
            record("R26_flattened_prefix", p, items[0][0], f"{prefix}_* ({len(items)}): {[n for _, n in items[:4]]}")

print(f"Scanned {len(SL_FILES)} .sl files\n")
print("=== Violations by Rule ===")
for rule, cnt in counts.most_common():
    print(f"  {rule:26s}: {cnt}")

print("\n=== Violations by Project ===")
for proj in sorted(by_project):
    tot = sum(by_project[proj].values())
    top = ", ".join(f"{r}:{c}" for r, c in by_project[proj].most_common(5))
    print(f"  {proj:20s}: {tot:4d} ({top})")

print("\n=== Samples ===")
for rule, cnt in counts.most_common():
    print(f"\n[{rule}] ({cnt} total):")
    for s in samples[rule][:25]:
        print(f"  {s}")
