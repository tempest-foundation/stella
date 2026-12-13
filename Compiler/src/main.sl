import "back/codegen/expressions.sl";
import "back/codegen/module.sl";
import "back/codegen/types.sl";
import "back/llvm_ctx.sl";
import "driver/cli.sl";
import "driver/config.sl";
import "driver/paths.sl";
import "front/aosoa.sl";
import "front/lexer.sl";
import "front/log.sl";
import "front/parser/expressions.sl";
import "front/parser/module.sl";
import "front/parser/statements.sl";
import "front/token.sl";
import "llvm/core.sl";
import "llvm/target.sl";
import "middle/resolver.sl";
import "middle/sema/bounds_check.sl";
import "middle/sema/validation.sl";
import "middle/symbol.sl";
import "std/collections.sl";
import "std/err.sl";
import "std/io.sl";
import "std/mem.sl";
import "std/os/io.sl";
import "std/proc.sl";
import "std/str.sl";

fn add_target_flag(ctx *mut front.aosoa.AoSoAContext, prefix []u8, value []u8) {
	let count = prefix.len + value.len;
	let raw ?*mut u8 = front.aosoa.arena_mem.try_alloc(&ctx.arena, count);
	if raw != null {
		let bytes [*]mut u8 = raw cast [*]mut u8;
		std.mem.copy(bytes, prefix.ptr, prefix.len);
		std.mem.copy(bytes + prefix.len, value.ptr, value.len);
		let _ = ctx.flags.push(&ctx.arena, bytes[0..count]);
	}
}

fn set_target_flags(
	ctx *mut front.aosoa.AoSoAContext,
	triple []u8,
	ptr_bits i32
) {
	let mut start usize = 0;
	let mut part usize = 0;
	for let mut i usize = 0; i <= triple.len; i += 1 {
		if i < triple.len && triple[i] != '-' {
			continue;
		}
		if part == 0 {
			add_target_flag(ctx, "arch.", triple[start..i]);
		} else if part == 2 {
			let os []u8 = triple[start..i];
			add_target_flag(ctx, "os.", os);
			break;
		}
		start = i + 1;
		part += 1;
	}
	if ptr_bits == 32 {
		add_target_flag(ctx, "bits.", "32");
	} else if ptr_bits == 64 {
		add_target_flag(ctx, "bits.", "64");
	}
}

mod file {
	pub fn read_entire(
		arena *mut front.aosoa.NodeArena,
		path []u8,
		out_buf *mut []u8
	) bool {
		// Create a NUL-terminated copy of path for std.io.file.open.
		let cpath ?[*]mut u8 = front.aosoa.arena_mem.try_alloc(arena, path.len + 1) cast ?[*]mut u8;
		if cpath == null {
			return false;
		}
		if path.len > 0 {
			std.mem.copy(cpath, path.ptr, path.len);
		}
		cpath[path.len] = 0;

		let mut file std.io.file.File;
		match std.io.file.open(cpath, std.io.file.OpenFlags.Read, 0) {
			.Ok(opened) => { file = opened; }
			.Err(_) => return false
		}

		let mut cap usize = 4096;
		let mut len usize = 0;
		let mut buf ?[*]mut u8 = front.aosoa.arena_mem.try_alloc(arena, cap) cast ?[*]mut u8;
		if buf == null {
			let _ = file.close();
			return false;
		}

		for {
			if len == cap {
				let new_cap = cap * 2;
				let nb ?[*]mut u8 = front.aosoa.arena_mem.try_alloc(arena, new_cap) cast ?[*]mut u8;
				if nb == null {
					let _ = file.close();
					return false;
				}
				std.mem.copy(nb, buf, len);
				buf = nb;
				cap = new_cap;
			}
			match file.read(buf[len..cap]) {
				.Ok(n) => {
					if n == 0 {
						break;
					}
					len += n;
				}
				.Err(e) => {
					if e == std.err.Code.InterruptedSystemCall {
						continue;
					}
					let _ = file.close();
					return false;
				}
			}
		}

		let _ = file.close();
		*out_buf = buf[0..len];
		true
	}

	pub fn emit_interface(
		arena *mut front.aosoa.NodeArena,
		a *front.aosoa.AoSoAContext,
		lm *middle.resolver.LoadedModule,
		interface_path []u8
	) {
		let mut ranges std.collections.Vector<InterfaceStripRange, std.mem.page.Allocator> =
			std.collections.Vector<InterfaceStripRange, std.mem.page.Allocator>.init(
				driver.cli.page_allocator()
			);
		defer ranges.deinit();
		collect_interface_strip_ranges(a, lm.mod_unit.decls, lm.source, &lm.tokens, &ranges);
		let rslice []mut InterfaceStripRange = ranges.as_mut_slice();
		for let mut i usize = 1; i < rslice.len; i += 1 {
			let key = rslice[i];
			let mut j = i;
			for j > 0 && rslice[j - 1].start_off > key.start_off {
				rslice[j] = rslice[j - 1];
				j -= 1;
			}
			rslice[j] = key;
		}
		let cpath [*]mut u8 = back.codegen.expressions.cstr_from_slice(arena, interface_path);
		let raw_flags u32 = (std.io.file.OpenFlags.Write cast u32)
			| (std.io.file.OpenFlags.Create cast u32)
			| (std.io.file.OpenFlags.Truncate cast u32);
		let flags = raw_flags cast std.io.file.OpenFlags;
		match std.io.file.open(cpath, flags, 420) {
			.Ok(mut f) => {
				let mut cursor usize = 0;
				for let mut i usize = 0; i < rslice.len; i += 1 {
					let r = rslice[i];
					if r.start_off >= cursor && r.end_off <= lm.source.len {
						if r.start_off > cursor {
							let _ = std.io.all.write(&f, lm.source[cursor..r.start_off]);
						}
						let _ = std.io.all.write(&f, ";");
						cursor = r.end_off;
					}
				}
				if cursor < lm.source.len {
					let _ = std.io.all.write(&f, lm.source[cursor..lm.source.len]);
				}
				let _ = f.close();
			}
			.Err(_) => {}
		}
	}
}

fn dump_tokens(tokens *std.collections.Vector<front.token.Token, std.mem.page.Allocator>) {
	let toks []front.token.Token = tokens.as_slice();
	for let mut i usize = 0; i < toks.len; i += 1 {
		let t *front.token.Token = &toks[i];
		let kind_str []u8 = front.token.kind.name(t.kind);
		std.io.print!("{}:{} {}", t.loc.line, t.loc.column, kind_str);
		if t.kind == front.token.TokenKind.Operator {
			let base_str []u8 = front.token.op.text(t.op, front.token.OpVariant.Normal);
			std.io.print!(" base={}", base_str);
			match t.variant {
				.Normal => std.io.print!(" var=normal"),
				.Wrap => std.io.print!(" var=wrap"),
				.Sat => std.io.print!(" var=sat")
			}
			if t.compound_assignment {
				std.io.print!(" assign=true");
			}
			std.io.print!(" text={}", t.text);
		} else if t.kind == front.token.TokenKind.IntLit {
			std.io.print!(" text={} val={}", t.text, t.int_val);
		} else if t.kind == front.token.TokenKind.FloatLit {
			std.io.print!(" text={}", t.text);
		} else if t.kind == front.token.TokenKind.StringLit {
			if t.is_cstring {
				std.io.print!(" cstr=true");
			}
			std.io.print!(" text=\"{}\"", t.text);
		} else if t.kind == front.token.TokenKind.CharLit {
			std.io.print!(" val={}", t.char_val);
		} else if t.text.len > 0 && (t.kind == front.token.TokenKind.Ident
			|| t.kind == front.token.TokenKind.FlagRef
			|| t.kind == front.token.TokenKind.BuiltinModuleRef) {
			std.io.print!(" text={}", t.text);
		}
		std.io.print!("\n");
	}
}

struct InterfaceStripRange {
	start_off usize,
	end_off usize
}

fn loc_to_offset(source []u8, loc front.log.SourceLoc) usize {
	if loc.line <= 0 || loc.column <= 0 {
		return source.len;
	}
	let mut cur_line i32 = 1;
	let mut cur_col i32 = 1;
	for let mut i usize = 0; i < source.len; i += 1 {
		if cur_line == loc.line && cur_col == loc.column {
			return i;
		}
		if source[i] == '\n' {
			cur_line += 1;
			cur_col = 1;
		} else {
			cur_col += 1;
		}
	}
	source.len
}

fn find_brace_block_range(
	source []u8,
	tokens *std.collections.Vector<front.token.Token, std.mem.page.Allocator>,
	bloc front.log.SourceLoc
) InterfaceStripRange {
	let tok_slice []front.token.Token = tokens.as_slice();
	for let mut i usize = 0; i < tok_slice.len; i += 1 {
		let t = tok_slice[i];
		if t.kind == front.token.TokenKind.LBrace
			&& t.loc.line == bloc.line && t.loc.column == bloc.column {
			let mut depth usize = 1;
			for let mut j usize = i + 1; j < tok_slice.len; j += 1 {
				let tk = tok_slice[j].kind;
				if tk == front.token.TokenKind.LBrace {
					depth += 1;
				} else if tk == front.token.TokenKind.RBrace {
					depth -= 1;
					if depth == 0 {
						let mut start_off = loc_to_offset(source, t.loc);
						let end_off = loc_to_offset(source, tok_slice[j].loc) + 1;
						if start_off > 0 && (source[start_off - 1] == ' '
							|| source[start_off - 1] == '\t') {
							start_off -= 1;
						}
						return .{ start_off = start_off, end_off = end_off };
					}
				}
			}
			break;
		}
	}
	.{ start_off = source.len, end_off = source.len }
}

fn collect_interface_strip_ranges(
	a *front.aosoa.AoSoAContext,
	decls front.aosoa.SpanU32,
	source []u8,
	tokens *std.collections.Vector<front.token.Token, std.mem.page.Allocator>,
	ranges *mut std.collections.Vector<InterfaceStripRange, std.mem.page.Allocator>
) {
	for let mut i usize = 0; i < (decls.len cast usize); i += 1 {
		let td front.aosoa.TopDeclId = .{ raw = a.span_get(decls, i) };
		if td.is_null() {
			continue;
		}
		let tk = a.top_kind(td);
		let tp = a.top_payload(td);
		if tp == 0 {
			continue;
		}
		if tk == front.aosoa.TopKind.Mod {
			let md front.aosoa.ModDeclId = .{ raw = tp };
			collect_interface_strip_ranges(a, a.mod_body(md), source, tokens, ranges);
		} else if tk == front.aosoa.TopKind.Fn {
			let fd front.aosoa.FnDeclId = .{ raw = tp };
			let body = a.fn_body(fd);
			if a.fn_flag(fd, front.aosoa.decl_flag.fn_decl.EXPORT)
				&& !a.fn_flag(fd, front.aosoa.decl_flag.fn_decl.EXTERN)
				&& !a.fn_flag(fd, front.aosoa.decl_flag.fn_decl.MACRO)
				&& a.fn_generic_params(fd).len == 0
				&& body.is_valid() {
				let r = find_brace_block_range(source, tokens, a.stmt_loc(body));
				if r.start_off < r.end_off {
					let _ = ranges.push(r);
				}
			}
		} else if tk == front.aosoa.TopKind.Impl {
			let imp front.aosoa.ImplDeclId = .{ raw = tp };
			if a.impl_generic_params(imp).len == 0 {
				let methods = a.impl_methods(imp);
				for let mut mi usize = 0; mi < (methods.len cast usize); mi += 1 {
					let fd front.aosoa.FnDeclId = .{ raw = a.span_get(methods, mi) };
					if fd.is_null() {
						continue;
					}
					let body = a.fn_body(fd);
					if a.fn_flag(fd, front.aosoa.decl_flag.fn_decl.EXPORT)
						&& !a.fn_flag(fd, front.aosoa.decl_flag.fn_decl.MACRO)
						&& a.fn_generic_params(fd).len == 0
						&& body.is_valid() {
						let r InterfaceStripRange = find_brace_block_range(
							source,
							tokens,
							a.stmt_loc(body)
						);
						if r.start_off < r.end_off {
							let _ = ranges.push(r);
						}
					}
				}
			}
		}
	}
}

fn default_output_path(
	arena *mut front.aosoa.NodeArena,
	input []u8,
	suffix []u8
) []u8 {
	let mut stem_end = input.len;
	let mut i = input.len;
	for i > 0 {
		i -= 1;
		if input[i] == '/' || input[i] == '\\' {
			break;
		}
		if input[i] == '.' {
			stem_end = i;
			break;
		}
	}
	let total = stem_end + suffix.len;
	let buf ?[*]mut u8 = front.aosoa.arena_mem.try_alloc(arena, total + 1) cast ?[*]mut u8;
	if buf == null {
		return "a.out";
	}
	if stem_end > 0 {
		std.mem.copy(buf, input.ptr, stem_end);
	}
	if suffix.len > 0 {
		std.mem.copy((&buf[stem_end]) cast [*]mut u8, suffix.ptr, suffix.len);
	}
	buf[total] = 0;
	buf[0..total]
}

mod arg {
	pub fn make_prefixed(arena *mut front.aosoa.NodeArena, prefix []u8, val []u8) ?[*]u8 {
		let p ?[*]mut u8 =
			front.aosoa.arena_mem.try_alloc(arena, prefix.len + val.len + 1) cast ?[*]mut u8;
		if p == null {
			return null;
		}
		if prefix.len > 0 {
			std.mem.copy(p, prefix.ptr, prefix.len);
		}
		if val.len > 0 {
			std.mem.copy((&p[prefix.len]) cast [*]mut u8, val.ptr, val.len);
		}
		p[prefix.len + val.len] = 0;
		p
	}

	pub fn append_link(
		arena *mut front.aosoa.NodeArena,
		args *mut front.aosoa.ValList<?[*]u8>,
		value ?[*]u8
	) {
		if !args.push(arena, value) {
			std.proc.abort();
		}
	}
}

fn make_archive_name(arena *mut front.aosoa.NodeArena, lib_name []u8) []u8 {
	let total usize = 3 + lib_name.len + 2;
	let raw ?*mut u8 = front.aosoa.arena_mem.try_alloc(arena, total);
	if raw == null {
		return "";
	}
	let dst = raw cast [*]mut u8;
	std.mem.copy(dst, "lib".ptr, 3);
	if lib_name.len > 0 {
		std.mem.copy((&dst[3]) cast [*]mut u8, lib_name.ptr, lib_name.len);
	}
	std.mem.copy((&dst[3 + lib_name.len]) cast [*]mut u8, ".a".ptr, 2);
	dst[0..total]
}

fn link_executable(
	arena *mut front.aosoa.NodeArena,
	diag *mut front.log.DiagState,
	obj_path []u8,
	out_path []u8,
	opts *driver.cli.CliOptions,
	rt_cfg *driver.config.RuntimeConfig
) bool {
	let use_crt bool = std.str.eq(opts.startup, "crt");
	let prog []u8 = if use_crt {
		opts.linker
	} else if std.str.eq(opts.raw_linker, "lld") {
		"ld.lld"
	} else {
		opts.raw_linker
	};
	let c_prog [*]u8 = driver.paths.to_cstr(arena, prog);
	let c_obj [*]u8 = driver.paths.to_cstr(arena, obj_path);
	let c_out [*]u8 = driver.paths.to_cstr(arena, out_path);

	let mut argv front.aosoa.ValList<?[*]u8> = front.aosoa.ValList<?[*]u8>.empty();
	arg.append_link(arena, &argv, c_prog);
	let mut lib_dirs std.collections.Vector<[]u8, std.mem.page.Allocator> =
		std.collections.Vector<[]u8, std.mem.page.Allocator>.init(driver.cli.page_allocator());
	defer lib_dirs.deinit();

	if use_crt {
		arg.append_link(arena, &argv, c"-no-pie");
		arg.append_link(arena, &argv, c_obj);
		arg.append_link(arena, &argv, c"-o");
		arg.append_link(arena, &argv, c_out);
	} else {
		let use_dynamic bool = std.str.eq(opts.link_mode, "dynamic");
		let mut rt_dirs std.collections.Vector<[]u8, std.mem.page.Allocator> =
			std.collections.Vector<[]u8, std.mem.page.Allocator>.init(driver.cli.page_allocator());
		driver.paths.collect.dirs.runtime(arena, opts.argv0, &rt_dirs);

		let mut shared_dir []u8 = "";
		let mut shared_name []u8 = "";
		let mut static_dir []u8 = "";
		if use_dynamic {
			let sh_names = rt_cfg.shared_names.as_slice();
			for let mut si usize = 0; si < sh_names.len; si += 1 {
				shared_dir = driver.paths.find_dir_with_file(arena, &rt_dirs, sh_names[si]);
				if shared_dir.len > 0 {
					shared_name = sh_names[si];
					break;
				}
			}
			if shared_dir.len == 0 {
				rt_dirs.deinit();
				front.log.report(
					diag,
					front.log.Level.Error,
					front.log.SourceLoc.empty(),
					"stella shared runtime library not found",
					front.log.DiagCode.RuntimeNotFound
				);
				return false;
			}
		} else {
			static_dir = driver.paths.find_dir_with_file(arena, &rt_dirs, rt_cfg.static_name);
			if static_dir.len == 0 {
				rt_dirs.deinit();
				front.log.report(
					diag,
					front.log.Level.Error,
					front.log.SourceLoc.empty(),
					"stella static runtime library not found",
					front.log.DiagCode.RuntimeNotFound
				);
				return false;
			}
		}
		rt_dirs.deinit();

		if use_dynamic || opts.libraries.len() > 0 {
			let dl_str []u8 = if opts.dynamic_linker.len > 0 {
				opts.dynamic_linker
			} else {
				rt_cfg.dynamic_linker
			};
			if dl_str.len == 0 {
				front.log.report(
					diag,
					front.log.Level.Error,
					front.log.SourceLoc.empty(),
					"dynamic_linker not configured in stellac.toml",
					front.log.DiagCode.RuntimeNotFound
				);
				return false;
			}
			let dloader [*]u8 = driver.paths.to_cstr(arena, dl_str);
			driver.paths.collect.dirs.lib(arena, opts.argv0, &lib_dirs);
			let lib_dir_slice [][]u8 = lib_dirs.as_slice();
			for let mut li usize = 0; li < lib_dir_slice.len; li += 1 {
				let l_arg ?[*]u8 = arg.make_prefixed(arena, "-L", lib_dir_slice[li]);
				if l_arg == null {
					return false;
				}
				arg.append_link(arena, &argv, l_arg);
			}
			let cfg_lib_dirs [][]u8 = rt_cfg.lib_dirs.as_slice();
			for let mut li usize = 0; li < cfg_lib_dirs.len; li += 1 {
				let cfg_dir []u8 = cfg_lib_dirs[li];
				if !driver.paths.exists.dir(arena, cfg_dir) {
					continue;
				}
				let l_arg ?[*]u8 = arg.make_prefixed(arena, "-L", cfg_dir);
				if l_arg == null {
					return false;
				}
				arg.append_link(arena, &argv, l_arg);
				arg.append_link(arena, &argv, c"-rpath");
				arg.append_link(arena, &argv, driver.paths.to_cstr(arena, cfg_dir));
			}
			arg.append_link(arena, &argv, c"-dynamic-linker");
			arg.append_link(arena, &argv, dloader);
		}
		if use_dynamic {
			let rt_l_arg ?[*]u8 = arg.make_prefixed(arena, "-L", shared_dir);
			let rt_rpath [*]u8 = driver.paths.to_cstr(arena, shared_dir);
			if rt_l_arg == null {
				return false;
			}
			arg.append_link(arena, &argv, rt_l_arg);
			arg.append_link(arena, &argv, c"-rpath");
			arg.append_link(arena, &argv, rt_rpath);
		}
		arg.append_link(arena, &argv, c_obj);
		if use_dynamic {
			let l_rt ?[*]u8 = arg.make_prefixed(arena, "-l:", shared_name);
			if l_rt == null {
				return false;
			}
			arg.append_link(arena, &argv, c"--as-needed");
			arg.append_link(arena, &argv, l_rt);
			arg.append_link(arena, &argv, c"--no-as-needed");
		} else {
			let path []u8 = driver.paths.path.join(arena, static_dir, rt_cfg.static_name);
			arg.append_link(arena, &argv, driver.paths.to_cstr(arena, path));
		}
		arg.append_link(arena, &argv, c"-o");
		arg.append_link(arena, &argv, c_out);
	}
	let use_static_libs bool = !use_crt && !std.str.eq(opts.link_mode, "dynamic");
	let lib_slice [][]u8 = opts.libraries.as_slice();
	for let mut i usize = 0; i < lib_slice.len; i += 1 {
		if use_static_libs {
			let archive_name []u8 = make_archive_name(arena, lib_slice[i]);
			let mut archive_dir []u8 = if archive_name.len > 0 {
				driver.paths.find_dir_with_file(arena, &rt_cfg.lib_dirs, archive_name)
			} else {
				""
			};
			if archive_dir.len == 0 && archive_name.len > 0 {
				archive_dir = driver.paths.find_dir_with_file(arena, &lib_dirs, archive_name);
			}
			if archive_dir.len > 0 {
				let archive_path []u8 = driver.paths.path.join(arena, archive_dir, archive_name);
				arg.append_link(arena, &argv, driver.paths.to_cstr(arena, archive_path));
				continue;
			}
		}
		let lib_arg ?[*]u8 = arg.make_prefixed(arena, "-l", lib_slice[i]);
		if lib_arg == null {
			return false;
		}
		arg.append_link(arena, &argv, lib_arg);
	}
	if opts.lto == driver.cli.LtoMode.Thin {
		arg.append_link(arena, &argv, if use_crt { c"-Wl,--lto=thin" } else { c"--lto=thin" });
	}
	if opts.opt_base != driver.cli.OptBase.None {
		let mut lto_o [*]u8 = c"--lto-O2";
		match opts.opt_base {
			.PerfLow => lto_o = if use_crt { c"-Wl,--lto-O1" } else { c"--lto-O1" },
			.PerfMedium | .SizeCompact | .SizeMinimal => {
				lto_o = if use_crt { c"-Wl,--lto-O2" } else { c"--lto-O2" };
			}
			.PerfHigh => lto_o = if use_crt { c"-Wl,--lto-O3" } else { c"--lto-O3" },
			.None => {}
		}
		arg.append_link(arena, &argv, lto_o);
	}
	if opts.gc_sections || opts.function_sections {
		let flag [*]u8 = if use_crt { c"-Wl,--gc-sections" } else { c"--gc-sections" };
		arg.append_link(arena, &argv, flag);
	}
	if opts.icf_mode == driver.cli.IcfMode.Safe {
		arg.append_link(arena, &argv, if use_crt { c"-Wl,--icf=safe" } else { c"--icf=safe" });
	} else if opts.icf_mode == driver.cli.IcfMode.All {
		arg.append_link(arena, &argv, if use_crt { c"-Wl,--icf=all" } else { c"--icf=all" });
	}
	arg.append_link(arena, &argv, null);

	let status = std.proc.in_path.exec(prog, argv.data);
	if status != 0 {
		let empty = front.log.SourceLoc.empty();
		let notes [2]front.log.RelatedNote = [
			front.log.RelatedNote.at(prog, empty),
			front.log.RelatedNote.at(out_path, empty)
		];
		let mut failure front.log.Diagnostic = front.log.Diagnostic.make(
			.Error,
			.LinkFailed,
			"linking failed",
			front.log.SourceSpan.at(empty)
		);
		failure.related = notes[0..notes.len];
		failure.help = "review the linker output above and check the selected libraries and target";
		front.log.emit(diag, failure);
		return false;
	}
	let _ = std.io.dir.remove(c_obj);
	true
}

fn cpu_count() usize {
	match std.io.file.open(c"/proc/cpuinfo", .Read, 0) {
		.Ok(mut f) => {
			let mut count usize = 0;
			let mut buf [4096]u8;
			let mut at_line_start = true;
			let key = "processor";
			let mut key_pos usize = 0;
			let mut matched = true;
			for {
				match f.read(buf[..]) {
					.Ok(n) => {
						if n == 0 {
							break;
						}
						for let mut i usize = 0; i < n; i += 1 {
							let c = buf[i];
							if c == ('\n' cast u8) {
								at_line_start = true;
								key_pos = 0;
								matched = true;
								continue;
							}
							if at_line_start && matched {
								if key_pos < key.len {
									if c == key[key_pos] {
										key_pos += 1;
									} else {
										matched = false;
									}
								} else {
									if c == ('\t' cast u8) || c == (' ' cast u8)
										|| c == (':' cast u8) {
										count += 1;
									}
									at_line_start = false;
								}
							} else {
								at_line_start = false;
							}
						}
					}
					.Err(_) => break
				}
			}
			let _ = f.close();
			if count > 0 {
				return count;
			}
		}
		.Err(_) => {}
	}
	1
}

struct BatchUnit {
	input []u8,
	output []u8,
	iface []u8,
	reloc []u8,
	cpu []u8
}

fn run_batch(base_opts *driver.cli.CliOptions, diag *mut front.log.DiagState) u8 {
	let mut batch_arena = front.aosoa.NodeArena.init();
	defer batch_arena.deinit();
	let mut raw []u8 = "";
	if !file.read_entire(&batch_arena, base_opts.batch_path, &raw) {
		front.log.report(
			diag,
			.Error,
			front.log.SourceLoc.empty(),
			"could not read batch manifest",
			.InputRead
		);
		return 1;
	}
	let mut units = std.collections.Vector<BatchUnit, std.mem.page.Allocator>.init(
		front.token.page_allocator()
	);
	defer units.deinit();
	let mut pos usize = 0;
	for pos < raw.len {
		let mut end = pos;
		for end < raw.len && raw[end] != ('\n' cast u8) {
			end += 1;
		}
		let mut line = raw[pos..end];
		if line.len > 0 && line[line.len - 1] == ('\r' cast u8) {
			line = line[0..(line.len - 1)];
		}
		pos = end + 1;
		if line.len == 0 {
			continue;
		}
		let mut t1 = line.len;
		for let mut i usize = 0; i < line.len; i += 1 {
			if line[i] == ('\t' cast u8) {
				t1 = i;
				break;
			}
		}
		if t1 >= line.len {
			continue;
		}
		let mut t2 = line.len;
		for let mut i = t1 + 1; i < line.len; i += 1 {
			if line[i] == ('\t' cast u8) {
				t2 = i;
				break;
			}
		}
		let mut t3 = line.len;
		for let mut i = t2 + 1; i < line.len; i += 1 {
			if line[i] == ('\t' cast u8) {
				t3 = i;
				break;
			}
		}
		let mut t4 = line.len;
		for let mut i = t3 + 1; i < line.len; i += 1 {
			if line[i] == ('\t' cast u8) {
				t4 = i;
				break;
			}
		}
		let in_p = line[0..t1];
		let out_p = line[(t1 + 1)..t2];
		let iface_p = if t2 < line.len { line[(t2 + 1)..t3] } else { "" };
		let reloc_p = if t3 < line.len { line[(t3 + 1)..t4] } else { "" };
		let cpu_p = if t4 < line.len { line[(t4 + 1)..line.len] } else { "" };
		let _ = units.push(.{
			input = in_p,
			output = out_p,
			iface = iface_p,
			reloc = reloc_p,
			cpu = cpu_p
		});
	}
	if units.len() == 0 {
		return 0;
	}
	let mut workers = if base_opts.jobs > 0 {
		base_opts.jobs cast usize
	} else {
		cpu_count()
	};
	if workers > units.len() {
		workers = units.len();
	}
	let uslice = units.as_slice();
	if workers <= 1 {
		for let mut i usize = 0; i < uslice.len; i += 1 {
			let u = uslice[i];
			if !compile_unit(base_opts, u.input, u.output, u.iface, u.reloc, u.cpu) {
				return 1;
			}
		}
		return 0;
	}
	let mut fds [2]i32;
	if std.os.io.pipe(&fds) != .Success {
		for let mut i usize = 0; i < uslice.len; i += 1 {
			let u = uslice[i];
			if !compile_unit(base_opts, u.input, u.output, u.iface, u.reloc, u.cpu) {
				return 1;
			}
		}
		return 0;
	}
	let rfd = fds[0] cast isize;
	let wfd = fds[1] cast isize;
	for let mut i usize = 0; i < uslice.len; i += 1 {
		let idx_val = i cast u32;
		let _ = std.os.io.write(wfd, (&idx_val) cast [*]u8, 4);
	}
	let _ = std.os.io.close(wfd);

	let mut pids = std.collections.Vector<isize, std.mem.page.Allocator>.init(
		front.token.page_allocator()
	);
	defer pids.deinit();
	for let mut w usize = 0; w < workers; w += 1 {
		let pid = std.proc.fork();
		if pid < 0 {
			let _ = std.os.io.close(rfd);
			return 1;
		}
		if pid == 0 {
			for {
				let mut idx_val u32 = 0;
				let mut got usize = 0;
				match std.os.io.read(rfd, (&idx_val) cast [*]mut u8, 4) {
					.Ok(n) => got = n,
					.Err(_) => break
				}
				if got < 4 {
					break;
				}
				let u = uslice[idx_val cast usize];
				if !compile_unit(base_opts, u.input, u.output, u.iface, u.reloc, u.cpu) {
					std.proc.exit(1);
				}
			}
			let _ = std.os.io.close(rfd);
			std.proc.exit(0);
		}
		let _ = pids.push(pid);
	}
	let _ = std.os.io.close(rfd);
	let pslice = pids.as_slice();
	let mut failed = false;
	for let mut w usize = 0; w < pslice.len; w += 1 {
		if std.proc.wait.pid(pslice[w]) != 0 {
			failed = true;
		}
	}
	if failed { 1 } else { 0 }
}

/// Executes `main` (main).
pub fn main(argc usize, argv **u8) u8 {
	let mut diag = front.log.DiagState.init();
	let mut opts = driver.cli.CliOptions.default();

	if !driver.cli.parse.args(argc, argv, &opts, &diag) {
		opts.free();
		front.log.finish(&diag);
		front.log.reset(&diag);
		return 1;
	}

	if opts.show_help {
		driver.cli.print_usage();
		opts.free();
		front.log.finish(&diag);
		front.log.reset(&diag);
		return 0;
	}

	if opts.explain_code.len > 0 {
		let explanation []u8 = front.log.code.explain(opts.explain_code);
		if explanation.len > 0 {
			front.log.print.explain(&diag, opts.explain_code, explanation);
		} else {
			front.log.report(
				&diag,
				.Error,
				front.log.SourceLoc.empty(),
				"unknown diagnostic code",
				.CliInvalidOption
			);
		}
		opts.free();
		front.log.finish(&diag);
		front.log.reset(&diag);
		return if explanation.len > 0 { 0 } else { 1 };
	}

	if opts.batch_path.len > 0 {
		let rc = run_batch(&opts, &diag);
		opts.free();
		front.log.finish(&diag);
		front.log.reset(&diag);
		return rc;
	}

	let ok = compile_unit(&opts, opts.input, opts.output, opts.interface_path, "", "");
	opts.free();
	front.log.finish(&diag);
	front.log.reset(&diag);
	if ok { 0 } else { 1 }
}

fn compile_unit(
	base_opts *driver.cli.CliOptions,
	input_path []u8,
	output_path []u8,
	iface_path []u8,
	reloc_str []u8,
	cpu_str []u8
) bool {
	let mut diag = front.log.DiagState.init();
	let mut opts = *base_opts;
	opts.input = input_path;
	opts.output = output_path;
	if iface_path.len > 0 {
		opts.emit_interface = true;
		opts.interface_path = iface_path;
	}
	if std.str.eq(reloc_str, "pic") {
		opts.relocation = .Pic;
	} else if std.str.eq(reloc_str, "static") {
		opts.relocation = .Static;
	}
	if cpu_str.len > 0 {
		opts.cpu_specific = cpu_str;
	}
	driver.cli.apply_diag_config(&diag, &opts);

	let mut aosoa_ctx = front.aosoa.AoSoAContext.init();
	let mut source []u8 = "";
	if !file.read_entire(&aosoa_ctx.arena, opts.input, &source) {
		let empty = front.log.SourceLoc.empty();
		let notes [1]front.log.RelatedNote = [
			front.log.RelatedNote.at(opts.input, empty)
		];
		let mut failure front.log.Diagnostic = front.log.Diagnostic.make(
			.Error,
			.InputRead,
			"could not read input file",
			front.log.SourceSpan.at(empty)
		);
		failure.related = notes[0..notes.len];
		failure.help = "check that the input path exists and is readable";
		front.log.emit(&diag, failure);
		aosoa_ctx.arena.deinit();
		front.log.finish(&diag);
		front.log.reset(&diag);
		return false;
	}

	front.log.set_current_file(&diag, opts.input);
	front.log.source.register(&diag, opts.input, source);

	let mut init_cap usize = 16;
	if source.len >= 16 {
		init_cap = source.len / 4;
	}
	let mut tokens std.collections.Vector<front.token.Token, std.mem.page.Allocator> =
		std.collections.Vector<front.token.Token, std.mem.page.Allocator>.init(
			front.token.page_allocator()
		);
	let _ = tokens.reserve_exact(init_cap);

	let mut lex front.lexer.Lexer = front.lexer.Lexer.init(
		source,
		opts.input,
		true,
		&tokens,
		&aosoa_ctx.arena,
		&diag
	);
	let mut ok = lex.tokenize();

	if ok && opts.emit_tokens {
		dump_tokens(&tokens);
	}

	let mut lc back.llvm_ctx.LLVMCtx;
	let mut have_target = false;
	let mut ptr_bits i32 = 0;
	let user_flags [][]u8 = opts.user_flags.as_slice();
	for let mut i usize = 0; i < user_flags.len; i += 1 {
		let _ = aosoa_ctx.flags.push(&aosoa_ctx.arena, user_flags[i]);
	}
	if ok && !opts.emit_tokens && !opts.emit_aosoa {
		let triple [*]u8 = if opts.target_triple.len == 0 {
			bind.llvm.target.host.triple.default()
		} else {
			bind.llvm.target.host.triple.normalize(
				driver.paths.to_cstr(&aosoa_ctx.arena, opts.target_triple)
			)
		};
		defer bind.llvm.core.module.dispose_message(triple);
		let target []u8 = std.str.c.from(triple);
		have_target = back.llvm_ctx.LLVMCtx.init(
			&aosoa_ctx.arena,
			&diag,
			opts.input,
			target,
			opts.cpu_specific,
			opts.opt_base,
			opts.relocation,
			opts.code_model,
			&lc
		);
		ok = have_target;
		if have_target {
			ptr_bits = (bind.llvm.target.data.pointer_size(&lc.td) cast i32) * 8;
			set_target_flags(&aosoa_ctx, target, ptr_bits);
		}
	}
	if ok && !opts.emit_tokens {
		let mut mod_unit = front.aosoa.Module.init(opts.input);
		let mut parser front.parser.Parser = front.parser.Parser.init(
			&tokens,
			opts.input,
			&aosoa_ctx,
			&diag
		);
		ok = front.parser.parse_mod.module(&parser, &mod_unit);
		if ok && opts.emit_aosoa {
			front.aosoa.dump.module(&aosoa_ctx, &mod_unit);
		} else if ok {
			driver.paths.resolve.import_roots(&aosoa_ctx.arena, &opts);
			let mut rt_cfg = driver.config.RuntimeConfig.empty();
			defer rt_cfg.deinit();
			let needs_rt bool = !opts.compile_only && !opts.emit_ir
				&& !std.str.eq(opts.startup, "crt");
			if needs_rt {
				if !driver.config.load(&aosoa_ctx.arena, &opts, &diag, &rt_cfg) {
					ok = false;
				}
			}
			let mut mtable middle.resolver.ModuleTable = middle.resolver.ModuleTable.init(
				&opts.import_roots,
				&aosoa_ctx,
				&diag,
				ptr_bits
			);
			let root_lm ?*mut middle.resolver.LoadedModule = mtable.register_parsed(
				opts.input,
				source,
				tokens,
				mod_unit
			);
			ok = ok && root_lm != null && mtable.resolve_module_imports(root_lm);
			let base_mod_count = mtable.modules.len;
			if ok && needs_rt && rt_cfg.entry.len > 0 {
				if !mtable.load_extra_module(rt_cfg.entry) {
					front.log.report(
						&diag,
						front.log.Level.Error,
						front.log.SourceLoc.empty(),
						"stella runtime entry file not found",
						front.log.DiagCode.RuntimeNotFound
					);
					ok = false;
				}
			}
			if ok && root_lm != null {
				let mut sema middle.sema.validation.SemaContext =
					middle.sema.validation.SemaContext.init(
					ptr_bits,
					&aosoa_ctx,
					&diag
				);
				sema.entry_mod = &root_lm.mod_unit;
				for let mut mi usize = 1; mi < mtable.modules.len; mi += 1 {
					sema.register_imported_types(&mtable.modules.data[mi].mod_unit);
				}
				for let mut mi usize = 1; mi < mtable.modules.len; mi += 1 {
					sema.populate_imported_type_bindings(&mtable.modules.data[mi].mod_unit);
				}
				for let mut mi usize = 1; mi < mtable.modules.len; mi += 1 {
					sema.register_imported_traits(&mtable.modules.data[mi].mod_unit);
				}
				for let mut mi usize = 1; mi < mtable.modules.len; mi += 1 {
					sema.register_imported_impls(&mtable.modules.data[mi].mod_unit);
				}
				for let mut mi usize = 1; mi < mtable.modules.len; mi += 1 {
					sema.register_imported_module(&mtable.modules.data[mi].mod_unit);
				}
				for let mut mi usize = 1; mi < mtable.modules.len; mi += 1 {
					sema.populate_imported_type_fields(&mtable.modules.data[mi].mod_unit);
				}
				for let mut mi usize = 1; mi < mtable.modules.len; mi += 1 {
					sema.finalize_imported_layouts(&mtable.modules.data[mi].mod_unit, false);
				}
				for let mut mi usize = 1; mi < mtable.modules.len; mi += 1 {
					sema.finalize_imported_layouts(&mtable.modules.data[mi].mod_unit, true);
				}
				let mut rmi = mtable.modules.len;
				for rmi > 1 {
					rmi -= 1;
					sema.register_imported_private_decls(&mtable.modules.data[rmi].mod_unit);
				}
				ok = true;
				let mut mi = base_mod_count;
				for mi > 1 && ok {
					mi -= 1;
					ok = sema.check_imported_module(&mtable.modules.data[mi].mod_unit);
				}
				if ok {
					ok = sema.check_module(&root_lm.mod_unit);
				}
				// Warn on unused private imports in root module
				if ok {
					sema.check_unused_imports(&mtable, root_lm);
				}
				if ok {
					ok = middle.sema.bounds_check.check.program(
						&mtable,
						&sema,
						opts.compile_only || opts.emit_ir
					);
				}
				if ok && mtable.modules.len > base_mod_count {
					let mut si = mtable.modules.len;
					for si > base_mod_count && ok {
						si -= 1;
						ok = sema.check_imported_module(&mtable.modules.data[si].mod_unit);
					}
				}
				if ok {
					let out_path []u8 = if opts.output.len > 0 {
						opts.output
					} else {
						default_output_path(
							&aosoa_ctx.arena,
							opts.input,
							if opts.emit_ir { ".ll" } else if opts.compile_only { ".o" } else { "" }
						)
					};
					let mut va_arch u8 = 0;
					if (opts.target_triple.len >= 7
						&& std.str.eq(opts.target_triple[0..7], "aarch64"))
						|| (opts.target_triple.len >= 5
						&& std.str.eq(opts.target_triple[0..5], "arm64")) {
						va_arch = 1;
					} else if opts.target_triple.len >= 7
						&& std.str.eq(opts.target_triple[0..7], "riscv64") {
						va_arch = 2;
					}
					let mut cg back.codegen.expressions.CodegenState =
						back.codegen.expressions.CodegenState.init(&lc, &sema, va_arch);
					cg.rt_bounds_check = opts.rt_bounds_check;
					let separate_tu = opts.compile_only || opts.emit_ir;
					for let mut mi usize = 1; mi < mtable.modules.len; mi += 1 {
						back.codegen.module.declare.imported.with_opts(
							&cg,
							&mtable.modules.data[mi].mod_unit,
							separate_tu
						);
					}
					back.codegen.module.declare_fn.instantiated_fns(&cg);
					cg.skip_imported_impls = separate_tu;
					cg.separate_tu = separate_tu;
					for let mut mi usize = 1; mi < base_mod_count; mi += 1 {
						let imp_m *front.aosoa.Module = &mtable.modules.data[mi].mod_unit;
						if separate_tu {
							if !back.codegen.module.module_has_private_mutable_global(
								&aosoa_ctx,
								imp_m
							) {
								back.codegen.module.emit_imports.bodies.avail_ext(
									&cg,
									imp_m
								);
							}
						} else {
							back.codegen.module.emit_imports.bodies.all(&cg, imp_m);
						}
					}
					ok = back.codegen.module.emit_module(&cg, &root_lm.mod_unit);
					if ok && !separate_tu {
						for let mut si usize = base_mod_count; si < mtable.modules.len; si += 1 {
							back.codegen.module.emit_imports.bodies.all(
								&cg,
								&mtable.modules.data[si].mod_unit
							);
						}
					}
					if ok {
						back.llvm_ctx.apply_target_attrs(&lc, opts.cpu_specific);
						ok = back.llvm_ctx.module.optimize(&lc);
					}
					if ok {
						if opts.emit_ir {
							ok = back.llvm_ctx.emit.ir(&lc, out_path);
						} else if opts.compile_only {
							if opts.lto != driver.cli.LtoMode.None {
								ok = back.llvm_ctx.emit.bc(&lc, out_path);
							} else {
								ok = back.llvm_ctx.emit.obj(&lc, out_path);
							}
						} else {
							let tmp_obj []u8 = default_output_path(
								&aosoa_ctx.arena,
								out_path,
								".tmp.o"
							);
							if opts.lto != driver.cli.LtoMode.None {
								ok = back.llvm_ctx.emit.bc(&lc, tmp_obj);
							} else {
								ok = back.llvm_ctx.emit.obj(&lc, tmp_obj);
							}
							if ok {
								ok = link_executable(
									&aosoa_ctx.arena,
									&diag,
									tmp_obj,
									out_path,
									&opts,
									&rt_cfg
								);
							}
						}
						if ok && opts.emit_depfile {
							let dpath []u8 = if opts.depfile_path.len > 0 {
								opts.depfile_path
							} else {
								default_output_path(&aosoa_ctx.arena, out_path, ".d")
							};
							let cpath [*]mut u8 = back.codegen.expressions.cstr_from_slice(
								&aosoa_ctx.arena,
								dpath
							);
							let raw_flags u32 = (std.io.file.OpenFlags.Write cast u32)
								| (std.io.file.OpenFlags.Create cast u32)
								| (std.io.file.OpenFlags.Truncate cast u32);
							let flags std.io.file.OpenFlags = raw_flags
								cast std.io.file.OpenFlags;
							match std.io.file.open(cpath, flags, 420) {
								.Ok(mut f) => {
									let _ = std.io.all.write(&f, out_path);
									let _ = std.io.all.write(&f, ":");
									for let mut mi usize = 0; mi
										< mtable.modules.len; mi += 1 {
										let mp []u8 = mtable.modules.data[mi].path;
										let _ = std.io.all.write(&f, " ");
										let _ = std.io.all.write(&f, mp);
									}
									for let mut ei usize = 0; ei
										< sema.embed_files.len; ei += 1 {
										let ep []u8 = sema.embed_files.data[ei];
										let _ = std.io.all.write(&f, " ");
										let _ = std.io.all.write(&f, ep);
									}
									let _ = std.io.all.write(&f, "\n");
									let _ = f.close();
								}
								.Err(_) => {}
							}
						}
						if ok && opts.emit_interface {
							let ipath []u8 = if opts.interface_path.len > 0 {
								opts.interface_path
							} else {
								default_output_path(&aosoa_ctx.arena, opts.input, ".interface.sl")
							};
							file.emit_interface(&aosoa_ctx.arena, &aosoa_ctx, root_lm, ipath);
						}
					}
					cg.dispose();
				}
				sema.scopes.free();
			}
		}
	}

	if have_target {
		lc.dispose();
	}
	tokens.deinit();
	aosoa_ctx.arena.deinit();
	front.log.finish(&diag);
	front.log.reset(&diag);

	ok
}
