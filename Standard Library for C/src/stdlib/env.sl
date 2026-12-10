mod stdlib.env;
import "errno.sl";
import "stdlib/alloc.sl";
import "types.sl";

const let EINVAL types.int = 22;

const let ENOMEM types.int = 12;

/// POSIX process environment pointer array.
$[link.name]
pub export let mut environ ?[*]mut ?[*]u8 = null;

let mut g_env_cap usize = 0;
let mut g_env_owned bool = false;

/// Initializes `environ` from the process startup `envp`.
$[fn.abi(c), link.name]
export fn __stellalib_c_init_env(envp ?[*]mut ?[*]u8) {
	environ = envp;
	g_env_cap = 0;
	g_env_owned = false;
}

/// Searches the environment list for `name` and returns a pointer to its value.
$[fn.abi(c), link.name]
pub export fn getenv(name ?[*]u8) ?[*]u8 {
	let env_opt = environ;
	if name == null || env_opt == null {
		return null;
	}
	let nptr = name cast [*]u8;
	let mut nlen usize = 0;
	for nptr[nlen] != 0; nlen += 1 {
		if nptr[nlen] == ('=' cast u8) {
			return null;
		}
	}
	if nlen == 0 {
		return null;
	}
	let env = env_opt cast [*]?[*]u8;
	for let mut i usize = 0; ; i += 1 {
		let entry_opt = env[i];
		if entry_opt == null {
			break;
		}
		let entry = entry_opt cast [*]u8;
		let mut matched = true;
		for let mut j usize = 0; j < nlen; j += 1 {
			if entry[j] != nptr[j] {
				matched = false;
				break;
			}
		}
		if matched && entry[nlen] == ('=' cast u8) {
			return (&entry[nlen + 1]) cast ?[*]u8;
		}
	}
	null
}

fn match_key(entry [*]u8, key [*]u8, key_len usize) bool {
	for let mut i usize = 0; i < key_len; i += 1 {
		if entry[i] != key[i] {
			return false;
		}
	}
	entry[key_len] == ('=' cast u8)
}

/// Changes or adds the environment variable specified by `string` (`NAME=VALUE`).
$[fn.abi(c), link.name]
pub export fn putenv(string ?[*]u8) types.int {
	if string == null {
		*errno.__errno_location() = EINVAL;
		return -1;
	}
	let sptr = string cast [*]u8;
	let mut eq_idx usize = 0;
	let mut has_eq = false;
	for sptr[eq_idx] != 0; eq_idx += 1 {
		if sptr[eq_idx] == ('=' cast u8) {
			has_eq = true;
			break;
		}
	}
	if has_eq && eq_idx == 0 {
		*errno.__errno_location() = EINVAL;
		return -1;
	}
	let env_opt = environ;
	if !has_eq {
		if env_opt == null {
			return 0;
		}
		let env = env_opt cast [*]mut ?[*]u8;
		let mut read_i usize = 0;
		let mut write_i usize = 0;
		for ; ; read_i += 1 {
			let entry_opt = env[read_i];
			if entry_opt == null {
				break;
			}
			let entry = entry_opt cast [*]u8;
			if !match_key(entry, sptr, eq_idx) {
				env[write_i] = entry_opt;
				write_i += 1;
			}
		}
		env[write_i] = null;
		return 0;
	}
	let mut count usize = 0;
	if env_opt != null {
		let env = env_opt cast [*]mut ?[*]u8;
		for ; ; count += 1 {
			let entry_opt = env[count];
			if entry_opt == null {
				break;
			}
			let entry = entry_opt cast [*]u8;
			if match_key(entry, sptr, eq_idx) {
				env[count] = string;
				return 0;
			}
		}
	}
	if !g_env_owned || count + 2 > g_env_cap {
		let new_cap = if g_env_cap == 0 { count + 16 } else { g_env_cap * 2 };
		let ptr_size = @of.size(usize);
		let raw = stdlib.alloc.malloc(new_cap * ptr_size);
		if raw == null {
			*errno.__errno_location() = ENOMEM;
			return -1;
		}
		let new_env = (raw cast *mut opaque) cast [*]mut ?[*]u8;
		if env_opt != null {
			let old_env = env_opt cast [*]?[*]u8;
			for let mut i usize = 0; i < count; i += 1 {
				new_env[i] = old_env[i];
			}
		}
		environ = new_env cast ?[*]mut ?[*]u8;
		g_env_cap = new_cap;
		g_env_owned = true;
	}
	let dst_opt = environ;
	if dst_opt != null {
		let dst = dst_opt cast [*]mut ?[*]u8;
		dst[count] = string;
		dst[count + 1] = null;
	}
	0
}
