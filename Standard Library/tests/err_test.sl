mod tests.err;
import "harness.sl";
import "std/err.sl";
import "std/str.sl";

fn double_i32(x i32) i32 {
	x * 2
}

fn default_99() i32 {
	99
}

fn is_even(x *i32) bool {
	(*x % 2) == 0
}

fn checked_half(x i32) std.err.Option<i32> {
	if (x % 2) == 0 { .Some(x / 2) } else { .None }
}

fn fallback_opt() std.err.Option<i32> {
	.Some(77)
}

fn err_to_val(e std.err.Code) i32 {
	if e == .EndOfFile { -1 } else { -2 }
}

fn err_to_u32(e std.err.Code) u32 {
	e cast u32
}

fn checked_inc(x i32) std.err.Result<i32, std.err.Code> {
	if x < 0 {
		return .Err(.InvalidArgument);
	}
	.Ok(x + 1)
}

fn recover_res(_e std.err.Code) std.err.Result<i32, u32> {
	.Ok(55)
}

fn make_eof() std.err.Code {
	.EndOfFile
}

mod prop {
	pub fn opt(a std.err.Option<i32>, b std.err.Option<i32>) std.err.Option<i32> {
		let x = std.err.try_opt!(a);
		let y = std.err.try_opt!(b);
		.Some(x + y)
	}

	pub fn res(
		a std.err.Result<i32, std.err.Code>,
		b std.err.Result<i32, std.err.Code>
	) std.err.Result<i32, std.err.Code> {
		let x = std.err.try!(a);
		let y = std.err.try!(b);
		.Ok(x + y)
	}

	pub fn code(c std.err.Code, reached *mut bool) std.err.Code {
		std.err.try_code!(c);
		*reached = true;
		.Success
	}
}

/// Runs unit tests for `std.err.Code`, `Option`, `Result`, and propagation macros.
pub fn run(s *mut tests.harness.Suite) {
	// Code methods & tag names.
	s.check(std.err.Code.Success.is_ok(), "err: Success.is_ok()");
	s.check(!std.err.Code.Success.is_err(), "err: !Success.is_err()");
	s.check(std.err.Code.EndOfFile.is_err(), "err: EndOfFile.is_err()");
	s.check(!std.err.Code.Overflow.is_ok(), "err: !Overflow.is_ok()");
	s.check(std.str.eq(std.err.Code.Success.name(), "Success"), "err: Code.name(Success)");
	s.check(
		std.str.eq(std.err.Code.ConnectionRefused.name(), "ConnectionRefused"),
		"err: Code.name(ConnectionRefused)"
	);
	s.check(std.str.eq(std.err.Code.EndOfFile.name(), "EndOfFile"), "err: Code.name(EndOfFile)");
	s.check(
		std.str.eq(std.err.Code.InvalidUtf8.name(), "InvalidUtf8"),
		"err: Code.name(InvalidUtf8)"
	);

	// Option methods & combinators.
	let some std.err.Option<i32> = .Some(20);
	let none std.err.Option<i32> = .None;
	s.check(some.is_some() && !some.is_none(), "err: Option.is_some");
	s.check(none.is_none() && !none.is_some(), "err: Option.is_none");
	s.check(some.unwrap() == 20, "err: Option.unwrap");
	s.check(some.unwrap_or(5) == 20 && none.unwrap_or(5) == 5, "err: Option.unwrap_or");
	s.check(none.unwrap_or_else(default_99) == 99, "err: Option.unwrap_or_else");
	s.check(some.map<i32>(double_i32).unwrap() == 40, "err: Option.map Some");
	s.check(none.map<i32>(double_i32).is_none(), "err: Option.map None");
	s.check(some.and_then<i32>(checked_half).unwrap() == 10, "err: Option.and_then");
	s.check(none.or_else(fallback_opt).unwrap() == 77, "err: Option.or_else");
	s.check(some.filter(is_even).is_some(), "err: Option.filter match");
	let odd std.err.Option<i32> = .Some(21);
	s.check(odd.filter(is_even).is_none(), "err: Option.filter miss");
	s.check(some.ok_or<std.err.Code>(.EndOfFile).unwrap() == 20, "err: Option.ok_or Some");
	s.check(
		none.ok_or_else<std.err.Code>(make_eof).unwrap_err() == .EndOfFile,
		"err: Option.ok_or_else None"
	);

	// Result methods & combinators.
	let ok_v std.err.Result<i32, std.err.Code> = .Ok(12);
	let err_v std.err.Result<i32, std.err.Code> = .Err(.EndOfFile);
	s.check(ok_v.is_ok() && !ok_v.is_err(), "err: Result.is_ok");
	s.check(err_v.is_err() && !err_v.is_ok(), "err: Result.is_err");
	s.check(ok_v.unwrap() == 12, "err: Result.unwrap");
	s.check(err_v.unwrap_err() == .EndOfFile, "err: Result.unwrap_err");
	s.check(ok_v.unwrap_or(3) == 12 && err_v.unwrap_or(3) == 3, "err: Result.unwrap_or");
	s.check(err_v.unwrap_or_else(err_to_val) == -1, "err: Result.unwrap_or_else");
	s.check(ok_v.ok().unwrap() == 12 && err_v.ok().is_none(), "err: Result.ok");
	s.check(ok_v.err().is_none() && err_v.err().unwrap() == .EndOfFile, "err: Result.err");
	s.check(ok_v.map<i32>(double_i32).unwrap() == 24, "err: Result.map");
	s.check(
		err_v.map_err<u32>(err_to_u32).unwrap_err() == (std.err.Code.EndOfFile cast u32),
		"err: Result.map_err"
	);
	s.check(ok_v.and_then<i32>(checked_inc).unwrap() == 13, "err: Result.and_then");
	s.check(err_v.or_else<u32>(recover_res).unwrap() == 55, "err: Result.or_else");

	// Propagation macros.
	s.check(prop.opt(.Some(4), .Some(6)).unwrap() == 10, "err: try_opt! Some");
	s.check(prop.opt(.Some(4), .None).is_none(), "err: try_opt! None");
	s.check(prop.res(.Ok(3), .Ok(7)).unwrap() == 10, "err: try! Ok");
	s.check(prop.res(.Ok(3), .Err(.Overflow)).unwrap_err() == .Overflow, "err: try! Err");

	let mut reached = false;
	s.check(prop.code(.Success, &reached).is_ok() && reached, "err: try_code! Success");
	reached = false;
	s.check(
		prop.code(.InvalidArgument, &reached) == .InvalidArgument && !reached,
		"err: try_code! Err short-circuits"
	);
}
