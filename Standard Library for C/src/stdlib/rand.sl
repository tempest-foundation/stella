mod stdlib.rand;
import "../types.sl";

let mut g_seed u64 = 1;

/// Seeds the pseudo-random number generator used by `rand`.
$[fn.abi(c), link.name]
export fn srand(seed types.uint) {
	g_seed = if seed == 0 { 1 } else { seed cast u64 };
}

/// Returns a pseudo-random integer in `[0, RAND_MAX]`.
$[fn.abi(c), link.name]
export fn rand() types.int {
	g_seed = g_seed *% 6364136223846793005 +% 1442695040888963407;
	((g_seed >> 33) & 0x7fffffff) cast _
}
