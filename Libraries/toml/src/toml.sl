mod toml;
import "./parser.sl";
import "std/err.sl";
import "std/mem.sl";
pub import "./types.sl";

/// Parses a TOML 1.0 document from `src` using `allocator` for all document storage.
pub fn parse<A Allocator>(
	allocator *mut A,
	src []u8
) std.err.Result<Document<A>, Error> {
	toml.parser.parse.document(allocator, src)
}
