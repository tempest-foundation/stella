import "build/build.sl";
import "std/collections.sl";
import "std/err.sl";
import "std/io.sl";
import "std/mem.sl";
import "std/str.sl";

struct Binding {
	name []u8,
	enabled bool
}

fn find_binding(bindings []Binding, name []u8) std.err.Option<usize> {
	for let mut i usize = 0; i < bindings.len; i += 1 {
		if std.str.eq(bindings[i].name, name) {
			return .Some(i);
		}
	}
	.None
}

fn print_unknown_binding(name []u8, bindings []Binding) {
	if bindings.len == 0 {
		std.io.eprint!("stellabuild: unknown binding `{}` (no bindings found in src/)\n", name);
		return;
	}
	std.io.eprint!("stellabuild: unknown binding `{}` (available:", name);
	for let mut i usize = 0; i < bindings.len; i += 1 {
		if i > 0 {
			std.io.eprint!(",");
		}
		std.io.eprint!(" {}", bindings[i].name);
	}
	std.io.eprint!(")\n");
}

fn sort_bindings(bindings []mut Binding) {
	for let mut i usize = 1; i < bindings.len; i += 1 {
		let cur = bindings[i];
		let mut j = i;
		for j > 0 && std.str.cmp(bindings[j - 1].name, cur.name) > 0 {
			bindings[j] = bindings[j - 1];
			j -= 1;
		}
		bindings[j] = cur;
	}
}

fn discover_bindings(
	alloc *mut std.mem.page.Allocator,
	out *mut std.collections.Vector<Binding, std.mem.page.Allocator>
) bool {
	match std.io.dir.open(c"src") {
		.Ok(mut handle) => {
			let mut name_buf [512]u8;
			for {
				let mut ent std.io.dir.Entry;
				let code = std.io.dir.next(
					&handle,
					(&name_buf[0]) cast [*]mut u8,
					512,
					&ent
				);
				if code != .Success {
					std.io.eprint!("stellabuild: failed to read src/\n");
					let _ = handle.close();
					return false;
				}
				if ent.name_length == 0 {
					break;
				}
				let ename = name_buf[0..ent.name_length];
				if std.str.eq(ename, ".") || std.str.eq(ename, "..") {
					continue;
				}
				let mut is_dir = ent.kind == .Directory;
				if !is_dir && (ent.kind == .SymbolicLink || ent.kind == .Unknown) {
					let full = build.fs.path.join(alloc, "src", ename);
					match std.io.dir.stat(build.fs.path.cstr(alloc, full), true) {
						.Ok(info) => {
							is_dir = info.kind == .Directory;
						}
						.Err(_) => {}
					}
				}
				if !is_dir {
					continue;
				}
				let dup = build.fs.path.dupe(alloc, ename);
				if dup.len == 0 {
					std.io.eprint!("stellabuild: out of memory\n");
					let _ = handle.close();
					return false;
				}
				if out.push(.{ name = dup, enabled = true }) != .Success {
					std.io.eprint!("stellabuild: out of memory\n");
					let _ = handle.close();
					return false;
				}
			}
			let _ = handle.close();
			sort_bindings(out.as_mut_slice());
			true
		}
		.Err(_) => {
			std.io.eprint!("stellabuild: failed to open src/\n");
			false
		}
	}
}

fn apply_flags(argc usize, argv [*][*]u8, bindings []mut Binding) bool {
	for let mut i usize = 1; i < argc; i += 1 {
		let arg = std.str.c.from(argv[i]);
		if std.str.eq(arg, "--") {
			break;
		}
		let rest = match std.str.strip_prefix(arg, "--bind.") {
			.Some(r) => r,
			.None => continue
		};
		match std.str.strip_prefix(rest, "only=") {
			.Some(list) => {
				for let mut j usize = 0; j < bindings.len; j += 1 {
					bindings[j].enabled = false;
				}
				if list.len > 0 {
					let mut it = std.str.split.byte(list, ',');
					for {
						let part = match it.next() {
							.Some(p) => p,
							.None => break
						};
						if part.len == 0 {
							std.io.eprint!(
								"stellabuild: empty binding name in `{}`\n",
								arg
							);
							return false;
						}
						match find_binding(bindings, part) {
							.Some(idx) => {
								bindings[idx].enabled = true;
							}
							.None => {
								print_unknown_binding(part, bindings);
								return false;
							}
						}
					}
				}
				continue;
			}
			.None => {}
		}
		let eq_pos = match std.str.find.byte.index(rest, '=') {
			.Some(pos) => pos,
			.None => {
				std.io.eprint!(
					"stellabuild: invalid option `{}` (expected --bind.only=<list> or ",
					arg
				);
				std.io.eprint!("--bind.<name>=true|false)\n");
				return false;
			}
		};
		let name = rest[0..eq_pos];
		let val = rest[eq_pos + 1 ..];
		if name.len == 0 {
			std.io.eprint!(
				"stellabuild: invalid option `{}` (expected --bind.<name>=true|false)\n",
				arg
			);
			return false;
		}
		let idx = match find_binding(bindings, name) {
			.Some(k) => k,
			.None => {
				print_unknown_binding(name, bindings);
				return false;
			}
		};
		if std.str.eq(val, "true") {
			bindings[idx].enabled = true;
		} else if std.str.eq(val, "false") {
			bindings[idx].enabled = false;
		} else {
			std.io.eprint!(
				"stellabuild: invalid value `{}` for `--bind.{}` (expected `true` or `false`)\n",
				val,
				name
			);
			return false;
		}
	}
	true
}

/// Build script entry point for Bindings.
pub fn main(argc usize, argv [*][*]u8) u8 {
	let mut b = build.Builder.init(argc, argv);
	defer b.deinit();

	if std.str.eq(b.command, "clean") {
		return build.run(&b);
	}

	let mut bindings = std.collections.Vector<Binding, std.mem.page.Allocator>.init(&b.alloc);
	defer bindings.deinit();

	if !discover_bindings(&b.alloc, &bindings) {
		return 1;
	}
	if !apply_flags(argc, argv, bindings.as_mut_slice()) {
		return 1;
	}

	let objs = build.add.objects(&b, "stellabind");
	objs.include("src");
	objs.interface_base = "src";
	objs.function_sections = true;

	let bslice = bindings.as_slice();
	for let mut i usize = 0; i < bslice.len; i += 1 {
		if !bslice[i].enabled {
			continue;
		}
		let src_dir = build.fs.path.join(&b.alloc, "src", bslice[i].name);
		let dst_rel = build.fs.path.join(&b.alloc, "share/stella/bind", bslice[i].name);
		objs.glob(src_dir, ".sl");
		build.install.dir(&b, src_dir, dst_rel, ".sl");
	}

	build.run(&b)
}
