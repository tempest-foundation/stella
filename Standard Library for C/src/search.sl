mod search;
import "errno.sl";
import "stdlib/alloc.sl";
import "types.sl";

const let ENOMEM types.int = 12;

const let ACTION_ENTER types.int = 1;

mod visit {
	pub const let PREORDER types.int = 0;
	pub const let POSTORDER types.int = 1;
	pub const let ENDORDER types.int = 2;
	pub const let LEAF types.int = 3;
}

$mem.repr(c)
struct Qelem {
	q_forw ?*mut Self,
	q_back ?*mut Self
}

$mem.repr(c)
struct Entry {
	key ?[*]u8,
	data ?*mut opaque
}

$mem.repr(c)
struct HsearchData {
	table ?*mut opaque,
	size types.uint,
	filled types.uint
}

$mem.repr(c)
struct TNode {
	key ?*opaque,
	left ?*mut Self,
	right ?*mut Self
}

let mut g_htab HsearchData = .{ table = null, size = 0, filled = 0 };

mod str_key {
	pub fn eq(a [*]u8, b [*]u8) bool {
		let mut i usize = 0;
		for a[i] != 0 && a[i] == b[i] {
			i += 1;
		}
		a[i] == b[i]
	}

	pub fn hash(s [*]u8) usize {
		let mut h usize = 5381;
		let mut i usize = 0;
		for s[i] != 0 {
			h = ((h << 5) + h) + (s[i] cast usize);
			i += 1;
		}
		h
	}
}

/// Inserts `elem` into a doubly-linked list immediately after `prev`.
$[fn.abi(c), link.name]
export fn insque(elem ?*mut opaque, prev ?*mut opaque) {
	if elem == null { return; }
	let e = elem cast *mut Qelem;
	if prev == null {
		e.q_forw = null;
		e.q_back = null;
		return;
	}
	let p = prev cast *mut Qelem;
	let next = p.q_forw;
	e.q_forw = next;
	e.q_back = p;
	p.q_forw = e;
	if next != null {
		(next cast *mut Qelem).q_back = e;
	}
}

/// Removes `elem` from a doubly-linked list.
$[fn.abi(c), link.name]
export fn remque(elem ?*mut opaque) {
	if elem == null { return; }
	let e = elem cast *mut Qelem;
	let back = e.q_back;
	let forw = e.q_forw;
	if back != null {
		(back cast *mut Qelem).q_forw = forw;
	}
	if forw != null {
		(forw cast *mut Qelem).q_back = back;
	}
}

/// Linearly searches `base` of `*nmemb` elements of `size` bytes for `key`.
$[fn.abi(c), link.name]
export fn lfind(
	key ?*opaque,
	base ?*opaque,
	nmemb ?*mut types.size_t,
	size types.size_t,
	compar $[fn.abi(c)] fn(*opaque, *opaque) types.int
) ?*mut opaque {
	if key == null || base == null || nmemb == null { return null; }
	let k = key cast *opaque;
	let np = nmemb cast *mut types.size_t;
	let n = *np;
	let bytes = base cast [*]u8;
	let mut i types.size_t = 0;
	for i < n {
		let elem = (bytes + i * size) cast *opaque;
		if compar(k, elem) == 0 {
			return elem mutcast;
		}
		i += 1;
	}
	null
}

/// Linearly searches `base` for `key`, appending a copy if not found.
$[fn.abi(c), link.name]
export fn lsearch(
	key ?*opaque,
	base ?*mut opaque,
	nmemb ?*mut types.size_t,
	size types.size_t,
	compar $[fn.abi(c)] fn(*opaque, *opaque) types.int
) ?*mut opaque {
	let found = lfind(key, base cast ?*opaque, nmemb, size, compar);
	if found != null {
		return found;
	}
	if key == null || base == null || nmemb == null { return null; }
	let np = nmemb cast *mut types.size_t;
	let n = *np;
	let dst = ((base cast [*]mut u8) + n * size);
	let src = key cast [*]u8;
	let mut i types.size_t = 0;
	for i < size {
		dst[i] = src[i];
		i += 1;
	}
	*np = n + 1;
	dst cast *mut opaque
}

/// Allocates a global hash table with capacity for at least `nel` entries.
$[fn.abi(c), link.name]
export fn hcreate(nel types.size_t) types.int {
	if g_htab.table != null {
		stdlib.alloc.free(g_htab.table);
		g_htab.table = null;
	}
	let cap = if nel < 16 { 16 } else { nel * 2 };
	let bytes = cap * @of.size(Entry);
	let mem = stdlib.alloc.malloc(bytes);
	if mem == null {
		*errno.__errno_location() = ENOMEM;
		return 0;
	}
	let slots = mem cast [*]mut Entry;
	let mut i types.size_t = 0;
	for i < cap {
		slots[i].key = null;
		slots[i].data = null;
		i += 1;
	}
	g_htab.table = mem;
	g_htab.size = cap cast _;
	g_htab.filled = 0;
	1
}

/// Searches or inserts `item` into the global hash table.
$[fn.abi(c), link.name]
export fn hsearch(item Entry, action types.int) ?*mut Entry {
	let tbl = g_htab.table;
	let ikey = item.key;
	if tbl == null || ikey == null { return null; }
	let k = ikey cast [*]u8;
	let cap = g_htab.size cast usize;
	if cap == 0 { return null; }
	let slots = tbl cast [*]mut Entry;
	let start = str_key.hash(k) % cap;
	let mut idx = start;
	for true {
		let skey = slots[idx].key;
		if skey != null {
			if str_key.eq(skey cast [*]u8, k) {
				return &slots[idx];
			}
		} else {
			if action == ACTION_ENTER {
				slots[idx].key = item.key;
				slots[idx].data = item.data;
				g_htab.filled += 1;
				return &slots[idx];
			}
			return null;
		}
		idx = (idx + 1) % cap;
		if idx == start {
			return null;
		}
	}
	null
}

/// Frees the hash table associated with `htab`.
$[fn.abi(c), link.name]
export fn hdestroy_r(htab ?*mut HsearchData) {
	if htab == null { return; }
	let h = htab cast *mut HsearchData;
	if h.table != null {
		stdlib.alloc.free(h.table);
		h.table = null;
	}
	h.size = 0;
	h.filled = 0;
}

/// Searches or inserts `key` into the binary search tree at `*rootp`.
$[fn.abi(c), link.name]
export fn tsearch(
	key ?*opaque,
	rootp ?*mut ?*mut opaque,
	compar $[fn.abi(c)] fn(*opaque, *opaque) types.int
) ?*mut opaque {
	if rootp == null || key == null { return null; }
	let k = key cast *opaque;
	let mut link = rootp cast *mut ?*mut opaque;
	for true {
		let cur = *link;
		if cur == null {
			let raw = stdlib.alloc.malloc(@of.size(TNode));
			if raw == null { return null; }
			let node = raw cast *mut TNode;
			node.key = k;
			node.left = null;
			node.right = null;
			*link = raw;
			return raw;
		}
		let cur_p = cur cast *mut opaque;
		let node = cur_p cast *mut TNode;
		let nkey = node.key;
		if nkey == null { return null; }
		let cmp = compar(k, nkey cast *opaque);
		if cmp == 0 {
			return cur_p;
		}
		if cmp < 0 {
			link = (&node.left) cast *mut ?*mut opaque;
		} else {
			link = (&node.right) cast *mut ?*mut opaque;
		}
	}
	null
}

mod rec {
	pub fn tfind(
		cur ?*TNode,
		k *opaque,
		compar $[fn.abi(c)] fn(*opaque, *opaque) types.int
	) ?*mut opaque {
		if cur == null { return null; }
		let node = cur cast *TNode;
		let nkey = node.key;
		if nkey == null { return null; }
		let cmp = compar(k, nkey cast *opaque);
		if cmp == 0 {
			return (node cast *opaque) mutcast;
		}
		if cmp < 0 {
			return tfind(node.left cast ?*TNode, k, compar);
		}
		tfind(node.right cast ?*TNode, k, compar)
	}

	pub fn twalk(
		node ?*TNode,
		action $[fn.abi(c)] fn(*opaque, types.int, types.int),
		depth types.int
	) {
		if node == null { return; }
		let n = node cast *TNode;
		let np = n cast *opaque;
		if n.left == null && n.right == null {
			action(np, visit.LEAF, depth);
			return;
		}
		action(np, visit.PREORDER, depth);
		twalk(n.left cast ?*TNode, action, depth + 1);
		action(np, visit.POSTORDER, depth);
		twalk(n.right cast ?*TNode, action, depth + 1);
		action(np, visit.ENDORDER, depth);
	}
}

/// Searches for `key` in the binary search tree at `*rootp`.
$[fn.abi(c), link.name]
export fn tfind(
	key ?*opaque,
	rootp ?*?*opaque,
	compar $[fn.abi(c)] fn(*opaque, *opaque) types.int
) ?*mut opaque {
	if rootp == null || key == null { return null; }
	let root = *(rootp cast *?*opaque);
	rec.tfind(root cast ?*TNode, key cast *opaque, compar)
}

/// Deletes `key` from the binary search tree at `*rootp`, returning its parent or null.
$[fn.abi(c), link.name]
export fn tdelete(
	key ?*opaque,
	rootp ?*mut ?*mut opaque,
	compar $[fn.abi(c)] fn(*opaque, *opaque) types.int
) ?*mut opaque {
	if rootp == null || key == null { return null; }
	let k = key cast *opaque;
	let mut link = rootp cast *mut ?*mut opaque;
	let mut parent ?*mut opaque = null;
	for *link != null {
		let cur = *link;
		if cur == null { break; }
		let cp = cur cast *mut opaque;
		let node = cp cast *mut TNode;
		let nkey = node.key;
		if nkey == null { return null; }
		let cmp = compar(k, nkey cast *opaque);
		if cmp == 0 {
			if node.left == null {
				*link = node.right cast ?*mut opaque;
			} else if node.right == null {
				*link = node.left cast ?*mut opaque;
			} else {
				let mut succ_link = (&node.right) cast *mut ?*mut opaque;
				let mut cur_succ = node.right;
				if cur_succ != null {
					let mut sp = cur_succ cast *mut TNode;
					for true {
						let left = sp.left;
						if left == null { break; }
						succ_link = (&sp.left) cast *mut ?*mut opaque;
						sp = left cast *mut TNode;
					}
					*succ_link = sp.right cast ?*mut opaque;
					sp.left = node.left;
					sp.right = node.right;
					*link = sp cast *mut opaque;
				}
			}
			stdlib.alloc.free(cp);
			return if parent != null { parent } else { *link };
		}
		parent = cp;
		if cmp < 0 {
			link = (&node.left) cast *mut ?*mut opaque;
		} else {
			link = (&node.right) cast *mut ?*mut opaque;
		}
	}
	null
}

/// Traverses the binary search tree rooted at `root`, invoking `action`.
$[fn.abi(c), link.name]
export fn twalk(root ?*opaque, action $[fn.abi(c)] fn(*opaque, types.int, types.int)) {
	rec.twalk(root cast ?*TNode, action, 0);
}
