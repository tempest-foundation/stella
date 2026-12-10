mod middle.resolver;
import "driver/cli.sl";
import "front/aosoa.sl";
import "front/lexer.sl";
import "front/log.sl";
import "front/parser/module.sl";
import "front/token.sl";
import "middle/sema/const_eval.sl";
import "middle/symbol.sl";
import "middle/types.sl";
import "std/collections.sl";
import "std/err.sl";
import "std/io.sl";
import "std/mem.sl";
import "std/str.sl";

/// Represents the `LoadedModule` data structure.
pub struct LoadedModule {
	/// Stores the `path` field (path).
	pub path []u8,
	/// Stores the `source` field (source).
	pub source []u8,
	/// Stores the `tokens` field (tokens).
	pub tokens std.collections.Vector<front.token.Token, std.mem.page.Allocator>,
	/// Parsed AoSoA module unit.
	pub mod_unit front.aosoa.Module,
	/// Stores the `in_progress` field (in progress).
	pub in_progress bool,
	/// Stores the `resolved` field (resolved).
	pub resolved bool
}

/// Represents the `ModuleTable` data structure.
pub struct ModuleTable {
	/// AoSoA node store.
	pub aosoa *mut front.aosoa.AoSoAContext,
	/// Diagnostic state.
	pub diag *mut front.log.DiagState,
	/// Stores the `modules` field (modules).
	pub modules front.aosoa.PtrList<LoadedModule>,
	/// Pointer width used to evaluate target-sized constants.
	pub ptr_bits i32,
	/// Stores the `include_roots` field (include roots).
	pub include_roots *std.collections.Vector<[]u8, std.mem.page.Allocator>
}

impl ModuleTable {
	/// Initializes an empty `ModuleTable` with the given `include_roots`.
	pub fn init(
		include_roots *std.collections.Vector<[]u8, std.mem.page.Allocator>,
		aosoa *mut front.aosoa.AoSoAContext,
		diag *mut front.log.DiagState,
		ptr_bits i32
	) ModuleTable {
		.{
			aosoa = aosoa,
			diag = diag,
			modules = front.aosoa.PtrList<LoadedModule>.empty(),
			include_roots = include_roots,
			ptr_bits = ptr_bits
		}
	}
}

fn has_module_conditionals(a *front.aosoa.AoSoAContext, decls front.aosoa.SpanU32) bool {
	for let mut i usize = 0; i < (decls.len cast usize); i += 1 {
		let td front.aosoa.TopDeclId = .{ raw = a.span_get(decls, i) };
		let kind = a.top_kind(td);
		if kind == .Conditional {
			return true;
		}
		if kind == .Mod && has_module_conditionals(a, a.mod_body(.{ raw = a.top_payload(td) })) {
			return true;
		}
	}
	false
}

fn select_module_decls(
	table *mut ModuleTable,
	scopes *mut middle.symbol.ScopeStack,
	types *mut middle.types.TypeContext,
	decls front.aosoa.SpanU32,
	selected *mut front.aosoa.ValList<u32>
) {
	let a *mut front.aosoa.AoSoAContext = table.aosoa;
	for let mut i usize = 0; i < (decls.len cast usize); i += 1 {
		let td front.aosoa.TopDeclId = .{ raw = a.span_get(decls, i) };
		let payload = a.top_payload(td);
		match a.top_kind(td) {
			.Conditional => {
				let arms front.aosoa.SpanU32 = a.cond_arms(.{ raw = payload });
				for let mut j usize = 0; j < (arms.len cast usize); j += 1 {
					let arm front.aosoa.CondArmId = .{ raw = a.span_get(arms, j) };
					let cond = a.cond_arm_cond(arm);
					if cond.is_valid() {
						let value middle.sema.const_eval.ConstVal =
							middle.sema.const_eval.eval.expr(
								table.diag, a, cond, scopes, types
							);
						if value.kind != .Bool {
							front.log.report(
								table.diag,
								.Error,
								a.expr_loc(cond),
								"module compile-time condition must be a constant bool",
								.InvalidControlFlow
							);
							break;
						}
						if !value.bool_val {
							continue;
						}
					}
					select_module_decls(table, scopes, types, a.cond_arm_body(arm), selected);
					break;
				}
				continue;
			}
			.Const => {
				let gd front.aosoa.GlobalDeclId = .{ raw = payload };
				if a.global_flag(gd, front.aosoa.decl_flag.global.CONST) {
					let mut sym middle.symbol.Symbol =
						middle.symbol.Symbol.new(.Const, a.global_name(gd), a.global_loc(gd));
					sym.glob = gd;
					let _ = scopes.define(sym);
				}
			}
			.Mod => {
				let md front.aosoa.ModDeclId = .{ raw = payload };
				let mut nested = front.aosoa.ValList<u32>.empty();
				let _ = scopes.enter();
				select_module_decls(table, scopes, types, a.mod_body(md), &nested);
				scopes.leave();
				a.set_mod_body(md, a.push_u32_span(nested.data[0..nested.len]));
				nested.free_array();
			}
			_ => {}
		}
		let _ = selected.push(&a.arena, td.raw);
	}
}

/// Executes `read_file_bytes` (read file bytes).
pub fn read_file_bytes(
	arena *mut front.aosoa.NodeArena,
	path []u8,
	out_buf *mut []u8
) bool {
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

/// Directory path helpers.
pub mod dir {
	/// Executes `of` (dir of).
	pub fn of(path []u8) []u8 {
		let mut i = path.len;
		for i > 0 {
			i -= 1;
			if path[i] == '/' {
				return path[0..i];
			}
		}
		"."
	}

	/// Helper `exists`.
	pub fn exists(arena *mut front.aosoa.NodeArena, path []u8) bool {
		let cpath ?[*]mut u8 = front.aosoa.arena_mem.try_alloc(arena, path.len + 1) cast ?[*]mut u8;
		if cpath == null {
			return false;
		}
		if path.len > 0 {
			std.mem.copy(cpath, path.ptr, path.len);
		}
		cpath[path.len] = 0;
		let mut ok = false;
		match std.io.dir.open(cpath) {
			.Ok(mut d_handle) => {
				let _ = d_handle.close();
				ok = true;
			}
			.Err(_) => { ok = false; }
		}
		ok
	}
}

/// Executes `join_path` (join path).
pub fn join_path(arena *mut front.aosoa.NodeArena, base []u8, rel []u8) []u8 {
	let clean_rel []u8 = if (rel.len >= 2 && rel[0] == '.' && rel[1] == '/') {
		rel[2..rel.len]
	} else {
		rel
	};
	if base.len == 0 || std.str.eq(base, ".") {
		return clean_rel;
	}
	let need_slash bool = base[base.len - 1] != '/';
	let total usize = base.len + (if need_slash { 1 } else { 0 }) + clean_rel.len;
	let buf ?[*]mut u8 = front.aosoa.arena_mem.try_alloc(arena, total) cast ?[*]mut u8;
	if buf == null {
		return clean_rel;
	}
	std.mem.copy(buf, base.ptr, base.len);
	let mut off = base.len;
	if need_slash {
		buf[off] = '/';
		off += 1;
	}
	std.mem.copy((&buf[off]) cast [*]mut u8, clean_rel.ptr, clean_rel.len);
	buf[0..total]
}

/// Executes `file_exists` (file exists).
pub fn file_exists(arena *mut front.aosoa.NodeArena, path []u8) bool {
	let cpath ?[*]mut u8 = front.aosoa.arena_mem.try_alloc(arena, path.len + 1) cast ?[*]mut u8;
	if cpath == null {
		return false;
	}
	if path.len > 0 {
		std.mem.copy(cpath, path.ptr, path.len);
	}
	cpath[path.len] = 0;
	let mut ok = false;
	match std.io.file.open(cpath, std.io.file.OpenFlags.Read, 0) {
		.Ok(mut f_handle) => {
			let _ = f_handle.close();
			ok = true;
		}
		.Err(_) => { ok = false; }
	}
	ok
}

fn ends_with(s []u8, suffix []u8) bool {
	if s.len < suffix.len {
		return false;
	}
	std.str.eq(s[(s.len - suffix.len)..s.len], suffix)
}

mod file {
	pub fn load_and_resolve(
	table *mut ModuleTable,
	resolved []u8,
	loc front.log.SourceLoc
) bool {
	if table.find(resolved) != null {
		return true;
	}
	let mut src []u8 = "";
	if !read_file_bytes(&table.aosoa.arena, resolved, &src) {
		front.log.report(
			table.diag,
			front.log.Level.Error,
			loc,
			"could not read imported source file",
			front.log.DiagCode.ModuleRead
		);
		return false;
	}
	front.log.source.register(table.diag, resolved, src);
	let mut tokens std.collections.Vector<front.token.Token, std.mem.page.Allocator> =
		std.collections.Vector<front.token.Token, std.mem.page.Allocator>.init(
			front.token.page_allocator()
		);
	let _ = tokens.reserve_exact(if src.len >= 16 { src.len / 4 } else { 16 cast usize });
	let mut lex front.lexer.Lexer = front.lexer.Lexer.init(
		src,
		resolved,
		true,
		&tokens,
		&table.aosoa.arena,
		table.diag
	);
	if !lex.tokenize() {
		tokens.deinit();
		return false;
	}
	let mut mod_unit = front.aosoa.Module.init(resolved);
	let mut p front.parser.Parser = front.parser.Parser.init(
		&tokens,
		resolved,
		table.aosoa,
		table.diag
	);
	if !front.parser.parse_mod.module(&p, &mod_unit) {
		tokens.deinit();
		return false;
	}
	let child ?*mut LoadedModule = table.register_parsed(resolved, src, tokens, mod_unit);
	if child == null {
		tokens.deinit();
		return false;
	}
	table.resolve_module_imports(child)
}

fn base_of(path []u8) []u8 {
	let mut i = path.len;
	for i > 0 {
		i -= 1;
		if path[i] == '/' {
			return path[(i + 1)..path.len];
		}
	}
	path
}

	pub fn stat(arena *mut front.aosoa.NodeArena, path []u8, out *mut std.io.fs.Info) bool {
	let cpath ?[*]mut u8 = front.aosoa.arena_mem.try_alloc(arena, path.len + 1) cast ?[*]mut u8;
	if cpath == null {
		return false;
	}
	if path.len > 0 {
		std.mem.copy(cpath, path.ptr, path.len);
	}
	cpath[path.len] = 0;
	match std.io.dir.stat(cpath, true) {
		.Ok(info) => {
			*out = info;
			return true;
		}
		.Err(_) => return false
	}
}

	pub fn same(arena *mut front.aosoa.NodeArena, a []u8, b []u8) bool {
	if !std.str.eq(base_of(a), base_of(b)) {
		return false;
	}
	let mut ia std.io.fs.Info;
	let mut ib std.io.fs.Info;
	if !stat(arena, a, &ia) || !stat(arena, b, &ib) {
		return false;
	}
	return ia.size == ib.size && ia.modified_ns == ib.modified_ns
		&& ia.permissions == ib.permissions && ia.links == ib.links;
	}
}

impl ModuleTable {
	/// Executes `find` (find).
	pub fn find(self *mut ModuleTable, path []u8) ?*mut LoadedModule {
		for let mut i usize = 0; i < self.modules.len; i += 1 {
			if std.str.eq(self.modules.data[i].path, path) {
				return self.modules.data[i];
			}
		}
		for let mut i usize = 0; i < self.modules.len; i += 1 {
			if file.same(&self.aosoa.arena, self.modules.data[i].path, path) {
				return self.modules.data[i];
			}
		}
		null
	}

	/// Executes `resolve_dir_path` (resolve dir path).
	pub fn resolve_dir_path(self *mut ModuleTable, from_file []u8, written_dir []u8) []u8 {
		if written_dir.len == 0 {
			return "";
		}
		if written_dir[0] == '/' {
			return if dir.exists(&self.aosoa.arena, written_dir) { written_dir } else { "" };
		}
		if written_dir.len >= 2 && written_dir[0] == '.' && written_dir[1] == '/' {
			let candidate []u8 = join_path(&self.aosoa.arena, dir.of(from_file), written_dir);
			if dir.exists(&self.aosoa.arena, candidate) {
				return candidate;
			}
		}
		let roots [][]u8 = self.include_roots.as_slice();
		for let mut i usize = 0; i < roots.len; i += 1 {
			let candidate []u8 = join_path(
				&self.aosoa.arena,
				roots[i],
				written_dir
			);
			if dir.exists(&self.aosoa.arena, candidate) {
				return candidate;
			}
		}
		let rel_cand []u8 = join_path(&self.aosoa.arena, dir.of(from_file), written_dir);
		if dir.exists(&self.aosoa.arena, rel_cand) {
			return rel_cand;
		}
		""
	}

	/// Parses a directory glob (`dir/*` or `dir/*.ext`) into `dir_out` and `suffix_out`.
	pub fn parse_dir_glob(wp []u8, dir_out *mut []u8, suffix_out *mut []u8) bool {
		if wp.len < 2 {
			return false;
		}
		for let mut i usize = 0; i + 1 < wp.len; i += 1 {
			if wp[i] == '/' && wp[i + 1] == '*' {
				let suffix []u8 = wp[(i + 2)..wp.len];
				for let mut j usize = 0; j < suffix.len; j += 1 {
					if suffix[j] == '/' {
						return false;
					}
				}
				*dir_out = if i == 0 { "/" } else { wp[0..i] };
				*suffix_out = suffix;
				return true;
			}
		}
		false
	}

	/// Returns true when a directory entry is a regular file (or symlink) matching `suffix`.
	pub fn match_dir_entry(ent *std.io.dir.Entry, ename []u8, suffix []u8) bool {
		if ent.kind != std.io.fs.Kind.Regular && ent.kind != std.io.fs.Kind.SymbolicLink {
			return false;
		}
		suffix.len == 0 || ends_with(ename, suffix)
	}

	/// Resolves an import path literally (relative to `from_file` or include roots).
	pub fn resolve_import_path(self *mut ModuleTable, from_file []u8, written []u8) []u8 {
		if written.len == 0 {
			return "";
		}
		if written[0] == '/' {
			return if file_exists(&self.aosoa.arena, written) { written } else { "" };
		}
		if written.len >= 2 && written[0] == '.' && written[1] == '/' {
			let candidate []u8 = join_path(&self.aosoa.arena, dir.of(from_file), written);
			if file_exists(&self.aosoa.arena, candidate) {
				return candidate;
			}
		}
		let roots [][]u8 = self.include_roots.as_slice();
		for let mut i usize = 0; i < roots.len; i += 1 {
			let candidate []u8 = join_path(&self.aosoa.arena, roots[i], written);
			if file_exists(&self.aosoa.arena, candidate) {
				return candidate;
			}
		}
		let rel_cand []u8 = join_path(&self.aosoa.arena, dir.of(from_file), written);
		if file_exists(&self.aosoa.arena, rel_cand) {
			return rel_cand;
		}
		if file_exists(&self.aosoa.arena, written) { written } else { "" }
	}

	/// Executes `register_parsed` (register parsed).
	pub fn register_parsed(
		self *mut ModuleTable,
		path []u8,
		source []u8,
		tokens std.collections.Vector<front.token.Token, std.mem.page.Allocator>,
		mod_unit front.aosoa.Module
	) ?*mut LoadedModule {
		let raw ?*mut u8 =
			front.aosoa.arena_mem.try_alloc(&self.aosoa.arena, @of.size(LoadedModule));
		if raw != null {
			let lm *mut LoadedModule = raw cast *mut LoadedModule;
			*lm = .{
				path = path,
				source = source,
				tokens = tokens,
				mod_unit = mod_unit,
				in_progress = false,
				resolved = false
			};
			if self.modules.push(&self.aosoa.arena, lm) {
				return lm;
			}
		}
		front.log.report(
			self.diag,
			front.log.Level.Error,
			front.log.SourceLoc.empty(),
			"could not allocate storage for parsed module",
			front.log.DiagCode.ModuleRead
		);
		null
	}

	/// Executes `resolve_module_imports` (resolve module imports).
	pub fn resolve_module_imports(self *mut ModuleTable, lm *mut LoadedModule) bool {
		if lm.resolved {
			return true;
		}
		if lm.in_progress {
			return true;
		}
		lm.in_progress = true;
		if has_module_conditionals(self.aosoa, lm.mod_unit.decls) {
			let mut scopes middle.symbol.ScopeStack =
				middle.symbol.ScopeStack.init(&self.aosoa.arena);
			let mut types middle.types.TypeContext =
				middle.types.TypeContext.init(self.ptr_bits, &self.aosoa.arena);
			let mut selected = front.aosoa.ValList<u32>.empty();
			let _ = scopes.enter();
			select_module_decls(self, &scopes, &types, lm.mod_unit.decls, &selected);
			scopes.free();
			lm.mod_unit.decls = self.aosoa.push_u32_span(selected.data[0..selected.len]);
			selected.free_array();
		}
		let ok bool = !front.log.has_error(self.diag)
			&& self.resolve_decl_imports(lm.path, lm.mod_unit.decls);
		lm.in_progress = false;
		lm.resolved = ok;
		ok
	}

	fn resolve_decl_imports(self *mut ModuleTable, path []u8, decls front.aosoa.SpanU32) bool {
		let mut all_ok = true;
		for let mut i usize = 0; i < (decls.len cast usize); i += 1 {
			let td front.aosoa.TopDeclId = .{ raw = self.aosoa.span_get(decls, i) };
			let kind = self.aosoa.top_kind(td);
			if kind == .Mod {
				let md front.aosoa.ModDeclId = .{ raw = self.aosoa.top_payload(td) };
				if !self.resolve_decl_imports(path, self.aosoa.mod_body(md)) {
					all_ok = false;
				}
			}
			if kind != .Import {
				continue;
			}
			let imp front.aosoa.ImportDeclId = .{ raw = self.aosoa.top_payload(td) };
			if imp.is_null() {
				continue;
			}
			let wp []u8 = self.aosoa.import_written_path(imp);
			if wp.len == 0 {
				continue;
			}
			let iloc = self.aosoa.import_loc(imp);
			let mut dir_rel []u8 = "";
			let mut suffix []u8 = "";
			if ModuleTable.parse_dir_glob(wp, &dir_rel, &suffix) {
				let dir_path []u8 = self.resolve_dir_path(path, dir_rel);
				if dir_path.len == 0 {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						iloc,
						"imported directory could not be found",
						front.log.DiagCode.SourceNotFound
					);
					all_ok = false;
					continue;
				}
				let cdir ?[*]mut u8 = front.aosoa.arena_mem.try_alloc(
					&self.aosoa.arena,
					dir_path.len + 1
				) cast ?[*]mut u8;
				if cdir == null {
					all_ok = false;
					continue;
				}
				std.mem.copy(cdir, dir_path.ptr, dir_path.len);
				cdir[dir_path.len] = 0;
				match std.io.dir.open(cdir) {
					.Ok(mut d_handle) => {
						let mut name_buf [512]u8;
						for {
							let mut ent std.io.dir.Entry;
							let code std.err.Code = std.io.dir.next(
								&d_handle,
								(&name_buf[0]) cast [*]mut u8,
								512,
								&ent
							);
							if code != std.err.Code.Success || ent.name_length == 0 {
								break;
							}
							let ename []u8 = name_buf[0..ent.name_length];
							if ModuleTable.match_dir_entry(&ent, ename, suffix) {
								let full_file []u8 = join_path(&self.aosoa.arena, dir_path, ename);
								if !file.load_and_resolve(self, full_file, iloc) {
									all_ok = false;
								}
							}
						}
						let _ = d_handle.close();
					}
					.Err(_) => {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							iloc,
							"could not open imported directory",
							front.log.DiagCode.ModuleRead
						);
						all_ok = false;
					}
				}
				continue;
			}
			let resolved []u8 = self.resolve_import_path(path, wp);
			if resolved.len == 0 {
				front.log.report(
					self.diag,
					front.log.Level.Error,
					iloc,
					"imported source file could not be found",
					front.log.DiagCode.SourceNotFound
				);
				all_ok = false;
				continue;
			}
			if !file.load_and_resolve(self, resolved, iloc) {
				all_ok = false;
			}
		}
		all_ok
	}

	/// Loads an additional module by import path into this table.
	pub fn load_extra_module(self *mut ModuleTable, written []u8) bool {
		let resolved []u8 = self.resolve_import_path("", written);
		if resolved.len == 0 {
			return false;
		}
		file.load_and_resolve(self, resolved, front.log.SourceLoc.empty())
	}
}
