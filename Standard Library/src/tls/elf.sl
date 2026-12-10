mod std.tls.elf;
import "std/io/file.sl";
import "std/mem/allocator.sl";

mod auxv {
	pub export const let NULL usize = 0;
	pub export const let PHDR usize = 3;
	pub export const let PHENT usize = 4;
	pub export const let PHNUM usize = 5;
}

mod pt {
	pub export const let PHDR u32 = 6;
	pub export const let TLS u32 = 7;
}

mod phdr {
	pub export const let SIZE usize = 56;
	pub export const let TYPE usize = 0;
	pub export const let VADDR usize = 16;
	pub export const let FILESZ usize = 32;
	pub export const let MEMSZ usize = 40;
	pub export const let ALIGN usize = 48;
}

fn read_at<T>(base usize, offset usize) T {
	let p ?*T = (base + offset) cast ?*T;
	if p == null {
		unreachable;
	}
	*p
}

/// Static TLS template metadata discovered from `PT_TLS`.
pub struct Image {
	/// Virtual address of the static TLS initialization template in memory.
	pub template_addr usize,
	/// Size in bytes of the initialized portion of the TLS template.
	pub filesz usize,
	/// Total size in bytes of the TLS block including zero-initialized `.tbss`.
	pub memsz usize,
	/// Required alignment in bytes of the TLS block.
	pub align usize,
	/// Remainder of the template virtual address modulo `align`.
	pub vaddr_mod usize,
	/// Whether a `PT_TLS` program header was found.
	pub found bool
}

/// Returns an empty `Image` descriptor.
pub export fn empty() Image {
	.{
		template_addr = 0,
		filesz = 0,
		memsz = 0,
		align = 16,
		vaddr_mod = 0,
		found = false
	}
}

fn parse_phdrs(at_phdr usize, at_phent usize, at_phnum usize) Image {
	let mut img = empty();
	if at_phdr == 0 || at_phent < phdr.SIZE || at_phnum == 0 {
		return img;
	}

	let mut load_bias usize = 0;
	let mut has_pt_phdr = false;
	let mut tls_vaddr usize = 0;
	let mut tls_filesz usize = 0;
	let mut tls_memsz usize = 0;
	let mut tls_align usize = 16;
	let mut has_pt_tls = false;

	for let mut i usize = 0; i < at_phnum; i += 1 {
		let addr = at_phdr + i * at_phent;
		let p_type = read_at<u32>(addr, phdr.TYPE);
		let p_vaddr = read_at<u64>(addr, phdr.VADDR);
		if p_type == pt.PHDR {
			load_bias = at_phdr -% (p_vaddr cast usize);
			has_pt_phdr = true;
		} else if p_type == pt.TLS {
			tls_vaddr = p_vaddr cast usize;
			tls_filesz = read_at<u64>(addr, phdr.FILESZ) cast usize;
			tls_memsz = read_at<u64>(addr, phdr.MEMSZ) cast usize;
			tls_align = read_at<u64>(addr, phdr.ALIGN) cast usize;
			has_pt_tls = true;
		}
	}

	if !has_pt_tls {
		return img;
	}
	if tls_align == 0 || !std.mem.is_valid_align(tls_align) {
		tls_align = 1;
	}
	if tls_filesz > tls_memsz {
		tls_filesz = tls_memsz;
	}
	if !has_pt_phdr {
		load_bias = 0;
	}
	img.template_addr = tls_vaddr + load_bias;
	img.filesz = tls_filesz;
	img.memsz = tls_memsz;
	img.align = tls_align;
	img.vaddr_mod = tls_vaddr & (tls_align - 1);
	img.found = true;
	img
}

/// Parses the Linux auxiliary vector from `(argc, argv)` and extracts `PT_TLS` metadata.
pub export fn find(argc usize, argv ?**u8) Image {
	if argv == null {
		return empty();
	}
	let word_size = @of.size(usize);
	let mut p [*]usize = ((argv cast [*]usize) + (argc + 1)) cast [*]usize;
	for p[0] != 0 {
		p = p + (1 cast usize);
	}
	p = p + (1 cast usize);

	let mut at_phdr usize = 0;
	let mut at_phent usize = 0;
	let mut at_phnum usize = 0;
	for p[0] != auxv.NULL {
		let key = p[0];
		let val = p[1];
		if key == auxv.PHDR {
			at_phdr = val;
		} else if key == auxv.PHENT {
			at_phent = val;
		} else if key == auxv.PHNUM {
			at_phnum = val;
		}
		p = p + (2 cast usize);
	}
	parse_phdrs(at_phdr, at_phent, at_phnum)
}

/// Reads `/proc/self/auxv` and extracts `PT_TLS` metadata.
pub export fn find_proc() Image {
	let mut file std.io.file.File;
	match std.io.file.open(c"/proc/self/auxv", .Read, 0) {
		.Ok(opened) => file = opened,
		.Err(_) => return empty()
	}

	let word_size = @of.size(usize);
	let entry_size = 2 * word_size;
	let mut buf [512]u8;
	let mut carried usize = 0;
	let mut at_phdr usize = 0;
	let mut at_phent usize = 0;
	let mut at_phnum usize = 0;
	let mut done = false;

	for !done {
		let mut n usize = 0;
		match file.read(buf[carried..512]) {
			.Ok(cnt) => n = cnt,
			.Err(e) => {
				if e == .InterruptedSystemCall {
					continue;
				}
				let _ = file.close();
				return empty();
			}
		}
		if n == 0 {
			break;
		}
		let total = carried + n;
		let mut offset usize = 0;
		for offset + entry_size <= total {
			let base = (&buf[offset]) cast usize;
			let key = read_at<usize>(base, 0);
			let val = read_at<usize>(base, word_size);
			if key == auxv.NULL {
				done = true;
				break;
			}
			if key == auxv.PHDR {
				at_phdr = val;
			} else if key == auxv.PHENT {
				at_phent = val;
			} else if key == auxv.PHNUM {
				at_phnum = val;
			}
			offset += entry_size;
		}
		carried = total - offset;
		if !done && carried > 0 {
			for let mut i usize = 0; i < carried; i += 1 {
				buf[i] = buf[offset + i];
			}
		}
	}

	let _ = file.close();
	parse_phdrs(at_phdr, at_phent, at_phnum)
}
