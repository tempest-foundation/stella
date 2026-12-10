mod helper;

/// Adds two integers across a shared library boundary.
$link.name
pub export fn add(a i32, b i32) i32 {
	a + b
}

/// Returns a constant string slice from the helper module.
pub fn tag() []u8 {
	"helper-ok"
}
