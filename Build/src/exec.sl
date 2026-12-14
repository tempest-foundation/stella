mod build.exec;
import "./fs.sl";
import "./types.sl";
import "std/collections.sl";
import "std/env.sl";
import "std/io.sl";
import "std/mem.sl";
import "std/os/proc.sl";
import "std/proc.sl";
import "std/str.sl";

struct MultiPlan {
	art_idx usize,
	out_path []u8,
	batch_path []u8,
	objs std.collections.Vector<[]u8, std.mem.page.Allocator>,
	dirty_count usize,
	any_rebuilt bool
}

/// Process execution, artifact compilation, and installation helpers.
pub mod runner {
	fn use_color() bool {
		if std.env.has("NO_COLOR") {
			return false;
		}
		let mut buf [64]u8;
		match std.env.get("TERM", buf[..]) {
			.Some(t) => !std.str.eq(t, "dumb"),
			.None => false
		}
	}

	fn digit_width(n usize) usize {
		let mut v = n;
		let mut w usize = 1;
		for v >= 10 {
			v /= 10;
			w += 1;
		}
		w
	}

	fn pad_spaces(count usize) {
		for let mut i usize = 0; i < count; i += 1 {
			std.io.print!(" ");
		}
	}

	fn report_progress(b *mut build.Builder, action []u8, target []u8) {
		b.step_done += 1;
		let total = if b.step_total > 0 { b.step_total } else { b.step_done };
		let color = use_color();
		let w_total = digit_width(total);
		let w_done = digit_width(b.step_done);
		if color {
			std.io.print!("\x1b[2m[");
		} else {
			std.io.print!("[");
		}
		if w_total > w_done {
			pad_spaces(w_total - w_done);
		}
		std.io.print!("{}/{}]", b.step_done, total);
		if color {
			std.io.print!("\x1b[0m \x1b[1;32m{}\x1b[0m", action);
		} else {
			std.io.print!(" {}", action);
		}
		if action.len < 10 {
			pad_spaces(10 - action.len);
		}
		std.io.print!(" {}\n", target);
	}

	fn prepare_c_args(
		b *mut build.Builder,
		args_vec *std.collections.Vector<[]u8, std.mem.page.Allocator>,
		out_c *mut std.collections.Vector<?[*]u8, std.mem.page.Allocator>
	) bool {
		let args = args_vec.as_slice();
		if args.len == 0 {
			return false;
		}
		if b.verbose || b.dry_run {
			for let mut i usize = 0; i < args.len; i += 1 {
				if i > 0 {
					std.io.print!(" ");
				}
				std.io.print!("{}", args[i]);
			}
			std.io.print!("\n");
		}
		if b.dry_run {
			return false;
		}
		for let mut i usize = 0; i < args.len; i += 1 {
			let _ = out_c.push(build.fs.path.cstr(&b.alloc, args[i]));
		}
		let _ = out_c.push(null);
		true
	}

	fn wrap_library_path(
		b *mut build.Builder,
		art *build.Artifact,
		args_vec *std.collections.Vector<[]u8, std.mem.page.Allocator>,
		wrapped *mut std.collections.Vector<[]u8, std.mem.page.Allocator>
	) {
		let _ = wrapped.push("env");
		let mut buf [4096]u8;
		let lib_val = match std.env.get("LIBRARY_PATH", buf[..]) {
			.Some(existing) => {
				if existing.len > 0 {
					let prefix = flag.join(&b.alloc, art.library_path, ":");
					flag.join(&b.alloc, prefix, existing)
				} else {
					art.library_path
				}
			}
			.None => art.library_path
		};
		let _ = wrapped.push(flag.join(&b.alloc, "LIBRARY_PATH=", lib_val));
		let orig = args_vec.as_slice();
		for let mut i usize = 0; i < orig.len; i += 1 {
			let _ = wrapped.push(orig[i]);
		}
	}

	mod exec {
		pub fn argv(
			b *mut build.Builder,
			args_vec *std.collections.Vector<[]u8, std.mem.page.Allocator>
		) bool {
			let mut c_args = std.collections.Vector<?[*]u8, std.mem.page.Allocator>.init(
				&b.alloc
			);
			defer c_args.deinit();
			if !prepare_c_args(b, args_vec, &c_args) {
				return b.dry_run && args_vec.len() > 0;
			}
			let status = std.proc.in_path.exec(
				args_vec.as_slice()[0],
				c_args.as_slice().ptr
			);
			status == 0
		}

		pub fn artifact(
			b *mut build.Builder,
			art *build.Artifact,
			args_vec *std.collections.Vector<[]u8, std.mem.page.Allocator>
		) bool {
			if art.library_path.len == 0 {
				return argv(b, args_vec);
			}
			let mut wrapped = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(
				&b.alloc
			);
			defer wrapped.deinit();
			wrap_library_path(b, art, args_vec, &wrapped);
			argv(b, &wrapped)
		}
	}

	/// Execution helpers for steps, tests, and installation.
	pub mod run {
		/// Executes all registered post-artifact command steps.
		pub fn steps(b *mut build.Builder) bool {
			let list = b.steps.as_slice();
			for let mut i usize = 0; i < list.len; i += 1 {
				let s = list[i];
				if s.output_path.len > 0 && s.input_path.len > 0
					&& !build.fs.file.needs_rebuild(
						&b.alloc,
						s.input_path,
						s.output_path
					) {
					b.step_done += 1;
					continue;
				}
				report_progress(b, "Running", s.name);
				if !exec.argv(b, &s.argv) {
					std.io.eprint!("Step `{}` failed\n", s.name);
					return false;
				}
			}
			true
		}

		fn is_test_artifact(b *build.Builder, art_idx usize) bool {
			let list = b.tests.as_slice();
			let target = art_idx cast isize;
			for let mut i usize = 0; i < list.len; i += 1 {
				if list[i].artifact_idx == target {
					return true;
				}
			}
			false
		}

		fn print_available_executables(b *build.Builder, skip_tests bool) {
			let arts = b.artifacts.as_slice();
			let mut any = false;
			for let mut i usize = 0; i < arts.len; i += 1 {
				if arts[i].kind != .Executable {
					continue;
				}
				if skip_tests && is_test_artifact(b, i) {
					continue;
				}
				if !any {
					std.io.eprint!("Available executable targets:");
					any = true;
				}
				std.io.eprint!(" {}", arts[i].name);
			}
			if any {
				std.io.eprint!("\n");
			}
		}

		/// Executes the selected executable artifact with `b.run_args` and returns its exit code.
		pub fn target(b *mut build.Builder) u8 {
			let arts = b.artifacts.as_slice();
			let mut selected_idx isize = -1;
			if b.run_target.len > 0 {
				for let mut i usize = 0; i < arts.len; i += 1 {
					if arts[i].kind == .Executable && std.str.eq(arts[i].name, b.run_target) {
						selected_idx = i cast isize;
						break;
					}
				}
				if selected_idx < 0 {
					std.io.eprint!(
						"stellabuild: executable target `{}` not found\n",
						b.run_target
					);
					print_available_executables(b, false);
					return 1;
				}
			} else {
				let mut non_test_count usize = 0;
				let mut non_test_first isize = -1;
				let mut total_count usize = 0;
				let mut total_first isize = -1;
				for let mut i usize = 0; i < arts.len; i += 1 {
					if arts[i].kind != .Executable {
						continue;
					}
					total_count += 1;
					if total_first < 0 {
						total_first = i cast isize;
					}
					if !is_test_artifact(b, i) {
						non_test_count += 1;
						if non_test_first < 0 {
							non_test_first = i cast isize;
						}
					}
				}
				if non_test_count == 1 {
					selected_idx = non_test_first;
				} else if non_test_count > 1 {
					std.io.eprint!(
						"stellabuild: multiple executable targets found; specify one with "
					);
					std.io.eprint!("`stellabuild run <target>`\n");
					print_available_executables(b, true);
					return 1;
				} else if total_count == 1 {
					selected_idx = total_first;
				} else if total_count == 0 {
					std.io.eprint!("stellabuild: no executable target defined in build script\n");
					return 1;
				} else {
					std.io.eprint!(
						"stellabuild: multiple executable targets found; specify one with "
					);
					std.io.eprint!("`stellabuild run <target>`\n");
					print_available_executables(b, false);
					return 1;
				}
			}
			let exe_path = artifact_output(b, arts[selected_idx cast usize]);
			let mut argv = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(&b.alloc);
			defer argv.deinit();
			let _ = argv.push(exe_path);
			let rargs = b.run_args.as_slice();
			for let mut i usize = 0; i < rargs.len; i += 1 {
				let _ = argv.push(rargs[i]);
			}
			let mut c_args = std.collections.Vector<?[*]u8, std.mem.page.Allocator>.init(&b.alloc);
			defer c_args.deinit();
			if !prepare_c_args(b, &argv, &c_args) {
				return if b.dry_run { 0 } else { 1 };
			}
			let st = std.proc.exec(build.fs.path.cstr(&b.alloc, exe_path), c_args.as_slice().ptr);
			if st < 0 { 1 } else { (st & 0xff) cast u8 }
		}

		/// Executes all registered test steps.
		pub fn tests(b *mut build.Builder) bool {
			let list = b.tests.as_slice();
			for let mut i usize = 0; i < list.len; i += 1 {
				let t = list[i];
				std.io.print!("Running test `{}`...\n", t.name);
				if !exec.argv(b, &t.argv) {
					std.io.eprint!("Test `{}` failed\n", t.name);
					return false;
				}
			}
			std.io.print!("All {} test(s) passed.\n", list.len);
			true
		}

		/// Installs all registered install items into `b.prefix`.
		pub fn install(b *mut build.Builder) bool {
			if b.prefix.len == 0 {
				std.io.eprint!(
					"stellabuild: install prefix not set (set in build.sl or --install.prefix=)\n"
				);
				return false;
			}
			let items = b.installs.as_slice();
			for let mut i usize = 0; i < items.len; i += 1 {
				let item = items[i];
				let dst_base = build.fs.path.join(&b.alloc, b.prefix, item.dest_rel);
				if item.kind == .Artifact {
					let art = b.artifacts.as_slice()[item.artifact_idx];
					let src = artifact_output(b, art);
					let dst = build.fs.path.join(
						&b.alloc,
						dst_base,
						build.fs.path.basename(src)
					);
					std.io.print!("Installing {}\n", dst);
					if !b.dry_run && !build.fs.file.copy(&b.alloc, src, dst) {
						return false;
					}
				} else if item.kind == .File {
					std.io.print!("Installing {}\n", dst_base);
					if !b.dry_run
						&& !build.fs.file.copy(&b.alloc, item.src_path, dst_base) {
						return false;
					}
				} else if item.kind == .Symlink {
					std.io.print!("Symlinking {} -> {}\n", dst_base, item.src_path);
					if !b.dry_run
						&& !build.fs.file.symlink(&b.alloc, item.src_path, dst_base) {
						return false;
					}
				} else {
					let mut files = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(
						&b.alloc
					);
					let _ = build.fs.dir.glob(
						&b.alloc,
						item.src_path,
						item.suffix,
						&files
					);
					let fslice = files.as_slice();
					for let mut j usize = 0; j < fslice.len; j += 1 {
						let f = fslice[j];
						let rel = relative_to_base(f, item.src_path);
						let dst = build.fs.path.join(&b.alloc, dst_base, rel);
						std.io.print!("Installing {}\n", dst);
						if !b.dry_run && !build.fs.file.copy(&b.alloc, f, dst) {
							files.deinit();
							return false;
						}
					}
					files.deinit();
				}
			}
			true
		}
	}

	mod flag {
		pub fn opt(opt build.OptMode) []u8 {
			match opt {
				.None => "--opt.base=none",
				.PerfLow => "--opt.base=perf.low",
				.PerfMedium => "--opt.base=perf.medium",
				.PerfHigh => "--opt.base=perf.high",
				.SizeCompact => "--opt.base=size.compact",
				.SizeMinimal => "--opt.base=size.minimal"
			}
		}

		pub fn join(alloc *mut std.mem.page.Allocator, prefix []u8, val []u8) []u8 {
			let total = prefix.len + val.len;
			let buf = alloc.alloc(total + 1, 1).unwrap() cast [*]mut u8;
			std.mem.copy(buf, prefix.ptr, prefix.len);
			if val.len > 0 {
				std.mem.copy(buf + prefix.len, val.ptr, val.len);
			}
			buf[total] = 0;
			buf[0..total]
		}
	}

	mod append {
		pub fn common_flags(
			b *mut build.Builder,
			art *build.Artifact,
			argv *mut std.collections.Vector<[]u8, std.mem.page.Allocator>
		) {
			if art.opt != .None {
				let _ = argv.push(flag.opt(art.opt));
			}
			match art.lto {
				.None => {}
				.Thin => {
					let _ = argv.push("--opt.lto=thin");
				}
				.Full => {
					let _ = argv.push("--opt.lto=full");
				}
			}
			if art.reloc == .Pic {
				let _ = argv.push("--tar.relocation=pic");
			}
			if art.function_sections {
				let _ = argv.push("--opt.function-sections");
			}
			if art.icf_all {
				let _ = argv.push("--link.icf=all");
			}
			if art.no_auto_include {
				let _ = argv.push("--src.no-auto-include");
			}
			if art.triple.len > 0 {
				let _ = argv.push(flag.join(&b.alloc, "--tar.triple=", art.triple));
			}
			if art.cpu.len > 0 {
				let _ = argv.push(flag.join(&b.alloc, "--tar.cpu=", art.cpu));
			}
			if art.tune.len > 0 {
				let _ = argv.push(flag.join(&b.alloc, "--tar.tune=", art.tune));
			}
			if art.rt_config.len > 0 {
				let _ = argv.push(flag.join(&b.alloc, "--rt.config=", art.rt_config));
			}
			if art.link_driver.len > 0 {
				let _ = argv.push(flag.join(&b.alloc, "--link.driver=", art.link_driver));
			}
			if art.link_program.len > 0 {
				let _ = argv.push(flag.join(&b.alloc, "--link.program=", art.link_program));
			}
			let incs = art.includes.as_slice();
			for let mut i usize = 0; i < incs.len; i += 1 {
				let _ = argv.push(flag.join(&b.alloc, "--src.include=", incs[i]));
			}
			let extras = art.extra_flags.as_slice();
			for let mut i usize = 0; i < extras.len; i += 1 {
				let _ = argv.push(extras[i]);
			}
			let cli_extras = b.compiler_args.as_slice();
			for let mut i usize = 0; i < cli_extras.len; i += 1 {
				let _ = argv.push(cli_extras[i]);
			}
		}

		pub fn batch_line(
			buf *mut std.collections.Vector<u8, std.mem.page.Allocator>,
			sl []u8,
			obj_path []u8,
			iface_path []u8,
			art *build.Artifact
		) {
			str_arg(buf, sl);
			str_arg(buf, "\t");
			str_arg(buf, obj_path);
			str_arg(buf, "\t");
			str_arg(buf, iface_path);
			str_arg(buf, "\t");
			str_arg(buf, if art.reloc == .Pic { "pic" } else { "static" });
			str_arg(buf, "\t");
			str_arg(buf, art.cpu);
			str_arg(buf, "\n");
		}

		pub fn str_arg(
			buf *mut std.collections.Vector<u8, std.mem.page.Allocator>,
			s []u8
		) {
			if s.len > 0 {
				let _ = buf.extend_from_slice(s);
			}
		}
	}

	fn relative_to_base(src []u8, base []u8) []u8 {
		if base.len > 0 && src.len > base.len
			&& std.str.eq(src[0..base.len], base) {
			let mut start = base.len;
			if start < src.len && src[start] == '/' {
				start += 1;
			}
			return src[start..src.len];
		}
		build.fs.path.basename(src)
	}

	/// Resolves the output path for `art`.
	pub fn artifact_output(b *mut build.Builder, art *build.Artifact) []u8 {
		if art.output_path.len > 0 {
			return art.output_path;
		}
		build.fs.path.join(&b.alloc, b.build_dir, art.name)
	}

	mod compile {
		pub fn single(b *mut build.Builder, art *build.Artifact) bool {
			let out_path = artifact_output(b, art);
			let _ = build.fs.dir.ensure(&b.alloc, build.fs.path.dirname(out_path));
			let dep_path = flag.join(&b.alloc, out_path, ".d");
			if !build.fs.file.depfile.needs_rebuild(&b.alloc, dep_path, out_path) {
				b.step_done += 1;
				return true;
			}
			let action = if art.kind == .Object { "Compiling" } else { "Building" };
			report_progress(b, action, out_path);
			let mut argv = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(&b.alloc);
			defer argv.deinit();
			let _ = argv.push(b.stellac);
			let _ = argv.push(art.root_source);
			if art.kind == .Object {
				let _ = argv.push("--build.compile-only");
			}
			let _ = argv.push(flag.join(&b.alloc, "--build.output=", out_path));
			let _ = argv.push(flag.join(&b.alloc, "--emit.depfile=", dep_path));
			append.common_flags(b, art, &argv);
			let libs = art.link_libs.as_slice();
			for let mut i usize = 0; i < libs.len; i += 1 {
				let _ = argv.push(flag.join(&b.alloc, "--link.lib=", libs[i]));
			}
			let lfiles = art.link_files.as_slice();
			for let mut i usize = 0; i < lfiles.len; i += 1 {
				let _ = argv.push(lfiles[i]);
			}
			exec.artifact(b, art, &argv)
		}

		/// Builds all registered artifacts using batched parallel `stellac` invocations.
		pub fn all(b *mut build.Builder) bool {
			let arts = b.artifacts.as_slice();
			let mut cache = build.fs.file.MtimeCache.init(&b.alloc, 2048);
			defer cache.deinit();

			let stellac_resolved = build.fs.path.resolve_in_path(&b.alloc, b.stellac);
			let stellac_cstr = build.fs.path.cstr(&b.alloc, stellac_resolved);
			let mut env_raw = std.collections.Vector<u8, std.mem.page.Allocator>.init(&b.alloc);
			let mut env_ptrs = std.collections.Vector<?[*]u8, std.mem.page.Allocator>.init(&b.alloc);
			defer env_raw.deinit();
			defer env_ptrs.deinit();
			let envp = load_envp(&env_raw, &env_ptrs);

			let mut batch_buf = std.collections.Vector<u8, std.mem.page.Allocator>.init(&b.alloc);
			defer batch_buf.deinit();
			let mut unified_buf = std.collections.Vector<u8, std.mem.page.Allocator>.init(&b.alloc);
			defer unified_buf.deinit();

			let mut plans = std.collections.Vector<MultiPlan, std.mem.page.Allocator>.init(&b.alloc);
			defer {
				let pslice = plans.as_mut_slice();
				for let mut i usize = 0; i < pslice.len; i += 1 {
					pslice[i].objs.deinit();
				}
				plans.deinit();
			}

			for let mut i usize = 0; i < arts.len; i += 1 {
				let art = arts[i];
				if art.kind == .Executable || (art.kind == .Object && art.root_source.len > 0) {
					continue;
				}
				let out_path = artifact_output(b, art);
				let _ = build.fs.dir.ensure(&b.alloc, build.fs.path.dirname(out_path));
				let obj_sub = if art.kind == .SharedLib { "obj-pic" } else { "obj" };
				let obj_root = build.fs.path.join(
					&b.alloc,
					build.fs.path.join(&b.alloc, b.build_dir, obj_sub),
					art.name
				);
				let batch_name = flag.join(&b.alloc, u_to_str(&b.alloc, i), ".batch");
				let batch_path = build.fs.path.join(
					&b.alloc,
					build.fs.path.join(&b.alloc, b.build_dir, "batch"),
					batch_name
				);
				let mut plan MultiPlan = .{
					art_idx = i,
					out_path = out_path,
					batch_path = batch_path,
					objs = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(&b.alloc),
					dirty_count = 0,
					any_rebuilt = false
				};
				batch_buf.clear();
				let srcs = art.sources.as_slice();
				for let mut j usize = 0; j < srcs.len; j += 1 {
					let sl = srcs[j];
					let rel = relative_to_base(sl, art.interface_base);
					let obj_rel = build.fs.path.replace_ext(&b.alloc, rel, ".o");
					let obj_path = build.fs.path.join(&b.alloc, obj_root, obj_rel);
					let _ = plan.objs.push(obj_path);
					let mut iface_path []u8 = "";
					if art.interface_dir.len > 0 {
						iface_path = build.fs.path.join(&b.alloc, art.interface_dir, rel);
					}
					let dep_path = build.fs.path.replace_ext(&b.alloc, obj_path, ".d");
					let need_obj = build.fs.file.depfile.needs_rebuild_cached(
						&b.alloc,
						&cache,
						dep_path,
						obj_path
					);
					let need_iface = iface_path.len > 0
						&& build.fs.file.needs_rebuild(&b.alloc, sl, iface_path);
					if !need_obj && !need_iface {
						continue;
					}
					plan.any_rebuilt = true;
					plan.dirty_count += 1;
					let _ = build.fs.dir.ensure(&b.alloc, build.fs.path.dirname(obj_path));
					if iface_path.len > 0 {
						let _ = build.fs.dir.ensure(
							&b.alloc,
							build.fs.path.dirname(iface_path)
						);
					}
					append.batch_line(&batch_buf, sl, obj_path, iface_path, art);
					append.batch_line(&unified_buf, sl, obj_path, iface_path, art);
				}
				if plan.dirty_count > 0 && !b.dry_run {
					if !write_batch_file(&b.alloc, batch_path, batch_buf.as_slice()) {
						plan.objs.deinit();
						return false;
					}
				}
				let _ = plans.push(plan);
			}

			let pslice = plans.as_slice();
			let mut dirty_batches usize = 0;
			let mut first_dirty isize = -1;
			let mut can_unify = true;
			for let mut i usize = 0; i < pslice.len; i += 1 {
				if arts[pslice[i].art_idx].sources.len() > 0 && pslice[i].dirty_count > 0 {
					dirty_batches += 1;
					if first_dirty < 0 {
						first_dirty = i cast isize;
					} else if !same_shared_flags(
						arts[pslice[first_dirty cast usize].art_idx],
						arts[pslice[i].art_idx]
					) {
						can_unify = false;
					}
				}
			}
			let total_jobs = if b.jobs > 0 { b.jobs } else { 1 };
			if can_unify && dirty_batches > 1 {
				let all_path = build.fs.path.join(
					&b.alloc,
					build.fs.path.join(&b.alloc, b.build_dir, "batch"),
					"all.batch"
				);
				if !b.dry_run && !write_batch_file(&b.alloc, all_path, unified_buf.as_slice()) {
					return false;
				}
				for let mut i usize = 0; i < pslice.len; i += 1 {
					let art = arts[pslice[i].art_idx];
					if art.sources.len() == 0 {
						continue;
					}
					if pslice[i].dirty_count == 0 {
						b.step_done += 1;
						continue;
					}
					report_progress(b, "Compiling", art.name);
				}
				let rep = arts[pslice[first_dirty cast usize].art_idx];
				let mut argv = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(&b.alloc);
				let _ = argv.push(stellac_resolved);
				let _ = argv.push("--build.compile-only");
				let _ = argv.push(flag.join(&b.alloc, "--build.batch=", all_path));
				let _ = argv.push(
					flag.join(&b.alloc, "--build.jobs=", u_to_str(&b.alloc, total_jobs))
				);
				let _ = argv.push("--emit.depfile");
				append.common_flags(b, rep, &argv);
				let mut c_args = std.collections.Vector<?[*]u8, std.mem.page.Allocator>.init(
					&b.alloc
				);
				let ready = prepare_c_args(b, &argv, &c_args);
				argv.deinit();
				if !ready {
					c_args.deinit();
					return b.dry_run;
				}
				let pid = std.os.proc.env.spawn(stellac_cstr, c_args.as_slice().ptr, envp);
				c_args.deinit();
				if pid < 0 || std.proc.wait.pid(pid) != 0 {
					return false;
				}
			} else {
				let per_batch_jobs = if dirty_batches > 1 {
					let q = (total_jobs + dirty_batches - 1) / dirty_batches;
					if q > 1 { q } else { 2 }
				} else {
					total_jobs
				};
				let jobs_str = u_to_str(&b.alloc, per_batch_jobs);
				let mut active_batches usize = 0;
				let mut batch_failed = false;
				for let mut i usize = 0; i < pslice.len; i += 1 {
					let p = pslice[i];
					let art = arts[p.art_idx];
					if art.sources.len() == 0 {
						continue;
					}
					if p.dirty_count == 0 {
						b.step_done += 1;
						continue;
					}
					report_progress(b, "Compiling", art.name);
					let mut argv = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(
						&b.alloc
					);
					let _ = argv.push(stellac_resolved);
					let _ = argv.push("--build.compile-only");
					let _ = argv.push(flag.join(&b.alloc, "--build.batch=", p.batch_path));
					let _ = argv.push(flag.join(&b.alloc, "--build.jobs=", jobs_str));
					let _ = argv.push("--emit.depfile");
					append.common_flags(b, art, &argv);
					let mut c_args = std.collections.Vector<?[*]u8, std.mem.page.Allocator>.init(
						&b.alloc
					);
					let ready = prepare_c_args(b, &argv, &c_args);
					argv.deinit();
					if !ready {
						c_args.deinit();
						if !b.dry_run {
							batch_failed = true;
							break;
						}
						continue;
					}
					let pid = std.os.proc.env.spawn(stellac_cstr, c_args.as_slice().ptr, envp);
					c_args.deinit();
					if pid < 0 {
						batch_failed = true;
						break;
					}
					active_batches += 1;
				}
				for active_batches > 0 {
					let mut done_pid isize = 0;
					let st = std.proc.wait.any(&done_pid);
					active_batches -= 1;
					if st != 0 {
						batch_failed = true;
					}
				}
				if batch_failed {
					return false;
				}
			}

			for let mut i usize = 0; i < pslice.len; i += 1 {
				let p = pslice[i];
				let art = arts[p.art_idx];
				if art.kind == .Object {
					continue;
				}
				if !p.any_rebuilt && build.fs.file.exists(&b.alloc, p.out_path) {
					b.step_done += 1;
					continue;
				}
				let link_action = if art.kind == .StaticLib { "Archiving" } else { "Linking" };
				report_progress(b, link_action, p.out_path);
				let mut link_argv = std.collections.Vector<[]u8, std.mem.page.Allocator>.init(
					&b.alloc
				);
				if art.kind == .StaticLib {
					let _ = link_argv.push(b.ar);
					let _ = link_argv.push("rcs");
					let _ = link_argv.push(p.out_path);
				} else {
					let _ = link_argv.push(b.lld);
					let _ = link_argv.push("-shared");
					if art.soname.len > 0 {
						let _ = link_argv.push("-soname");
						let _ = link_argv.push(art.soname);
					}
					let _ = link_argv.push("-o");
					let _ = link_argv.push(p.out_path);
				}
				let obj_slice = p.objs.as_slice();
				for let mut j usize = 0; j < obj_slice.len; j += 1 {
					let _ = link_argv.push(obj_slice[j]);
				}
				let ok = exec.argv(b, &link_argv);
				link_argv.deinit();
				if !ok {
					return false;
				}
				if art.kind == .SharedLib && build.fs.path.ends_with(p.out_path, ".so.0")
					&& !b.dry_run {
					let link_path = p.out_path[0..(p.out_path.len - 2)];
					if !build.fs.file.symlink(
						&b.alloc,
						build.fs.path.basename(p.out_path),
						link_path
					) {
						return false;
					}
				}
			}

			for let mut i usize = 0; i < arts.len; i += 1 {
				let art = arts[i];
				if art.kind == .Executable || (art.kind == .Object && art.root_source.len > 0) {
					if !single(b, art) {
						return false;
					}
				}
			}
			true
		}
	}

	fn load_envp(
		raw *mut std.collections.Vector<u8, std.mem.page.Allocator>,
		ptrs *mut std.collections.Vector<?[*]u8, std.mem.page.Allocator>
	) ?[*]?[*]u8 {
		match std.io.file.open(c"/proc/self/environ", .Read, 0) {
			.Ok(mut f) => {
				let mut chunk [4096]u8;
				for {
					match f.read(chunk[..]) {
						.Ok(n) => {
							if n == 0 {
								break;
							}
							let _ = raw.extend_from_slice(chunk[0..n]);
						}
						.Err(_) => break
					}
				}
				let _ = f.close();
				let buf = raw.as_mut_slice();
				let mut start usize = 0;
				for let mut i usize = 0; i < buf.len; i += 1 {
					if buf[i] == 0 {
						if i > start {
							let _ = ptrs.push((&buf[start]) cast [*]u8);
						}
						start = i + 1;
					}
				}
				if ptrs.len() > 0 {
					let _ = ptrs.push(null);
					return ptrs.as_slice().ptr;
				}
			}
			.Err(_) => {}
		}
		null
	}

	fn str_slice_eq(a [][]u8, b [][]u8) bool {
		if a.len != b.len {
			return false;
		}
		for let mut i usize = 0; i < a.len; i += 1 {
			if !std.str.eq(a[i], b[i]) {
				return false;
			}
		}
		true
	}

	fn same_shared_flags(a *build.Artifact, b *build.Artifact) bool {
		a.opt == b.opt
			&& a.lto == b.lto
			&& a.function_sections == b.function_sections
			&& a.no_auto_include == b.no_auto_include
			&& std.str.eq(a.triple, b.triple)
			&& std.str.eq(a.tune, b.tune)
			&& std.str.eq(a.library_path, b.library_path)
			&& str_slice_eq(a.includes.as_slice(), b.includes.as_slice())
			&& str_slice_eq(a.extra_flags.as_slice(), b.extra_flags.as_slice())
	}

	fn write_batch_file(
		alloc *mut std.mem.page.Allocator,
		batch_path []u8,
		content []u8
	) bool {
		let _ = build.fs.dir.ensure(alloc, build.fs.path.dirname(batch_path));
		let cpath = build.fs.path.cstr(alloc, batch_path);
		let raw_flags = (std.io.file.OpenFlags.Write cast u32)
			| (std.io.file.OpenFlags.Create cast u32)
			| (std.io.file.OpenFlags.Truncate cast u32);
		let flags = raw_flags cast std.io.file.OpenFlags;
		match std.io.file.open(cpath, flags, 420) {
			.Ok(mut f) => {
				let ok = std.io.all.write(&f, content) == .Success;
				let _ = f.close();
				ok
			}
			.Err(_) => false
		}
	}

	fn u_to_str(alloc *mut std.mem.page.Allocator, n usize) []u8 {
		if n == 0 {
			return "0";
		}
		let mut tmp [32]u8;
		let mut v = n;
		let mut idx usize = 32;
		for v > 0 {
			idx -= 1;
			tmp[idx] = ('0' cast u8) + ((v % 10) cast u8);
			v /= 10;
		}
		build.fs.path.dupe(alloc, tmp[idx..32])
	}

}
