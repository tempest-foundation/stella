mod front.parser;
import "front/aosoa.sl";
import "front/log.sl";
import "front/token.sl";
import "std/mem.sl";
import "std/str.sl";

impl Parser {
	/// Parses a full expression starting at assignment precedence.
	pub fn parse_expr(self *mut Parser) front.aosoa.ExprId {
		let first = self.peek(0).loc;
		let start = self.idx;
		let expr = self.parse_assign();
		if expr.is_valid() && self.idx > start {
			let tokens []front.token.Token = self.toks.as_slice();
			let last = tokens[self.idx - 1];
			self.aosoa.set_expr_span(expr, .{ start = first, end = last.span().end });
		}
		expr
	}

	/// Executes `parse_assign` (parse assign).
	pub fn parse_assign(self *mut Parser) front.aosoa.ExprId {
		let lhs = self.parse_logic_or();
		if self.at(front.token.TokenKind.Assign) {
			let loc = self.peek(0).loc;
			self.consume();
			let rhs = self.parse_expr();
			let e = self.aosoa.alloc_expr(front.aosoa.ExprKind.Assign, loc);
			self.aosoa.set_expr_lhs(e, lhs);
			self.aosoa.set_expr_rhs(e, rhs);
			return e;
		}
		let t = self.peek(0);
		if t.kind == front.token.TokenKind.Operator && t.compound_assignment {
			self.consume();
			let rhs = self.parse_expr();
			let bin = self.aosoa.alloc_expr(front.aosoa.ExprKind.Binary, t.loc);
			self.aosoa.set_expr_op(bin, t.op);
			self.aosoa.set_expr_op_variant(bin, t.variant);
			self.aosoa.set_expr_lhs(bin, front.aosoa.clone.expr(self.aosoa, lhs));
			self.aosoa.set_expr_rhs(bin, rhs);
			self.aosoa.set_expr_span(bin, self.aosoa.expr_span(rhs));
			let e = self.aosoa.alloc_expr(front.aosoa.ExprKind.Assign, t.loc);
			self.aosoa.set_expr_flag(e, front.aosoa.expr_flag.is_kind.COMPOUND_ASSIGN, true);
			self.aosoa.set_expr_lhs(e, lhs);
			self.aosoa.set_expr_rhs(e, bin);
			return e;
		}
		lhs
	}

	/// Executes `parse_logic_or` (parse logic or).
	pub fn parse_logic_or(self *mut Parser) front.aosoa.ExprId {
		let mut lhs = self.parse_logic_and();
		for self.at_binop(front.token.Op.LogicalOr) {
			let op_tok = self.consume();
			let rhs = self.parse_logic_and();
			lhs = make_binary(self.aosoa, op_tok, lhs, rhs);
		}
		lhs
	}

	/// Executes `parse_logic_and` (parse logic and).
	pub fn parse_logic_and(self *mut Parser) front.aosoa.ExprId {
		let mut lhs = self.parse_bitor();
		for self.at_binop(front.token.Op.LogicalAnd) {
			let op_tok = self.consume();
			let rhs = self.parse_bitor();
			lhs = make_binary(self.aosoa, op_tok, lhs, rhs);
		}
		lhs
	}

	/// Executes `parse_bitor` (parse bitor).
	pub fn parse_bitor(self *mut Parser) front.aosoa.ExprId {
		let mut lhs = self.parse_bitxor();
		for self.at_binop(front.token.Op.BitOr) {
			let op_tok = self.consume();
			let rhs = self.parse_bitxor();
			lhs = make_binary(self.aosoa, op_tok, lhs, rhs);
		}
		lhs
	}

	/// Executes `parse_bitxor` (parse bitxor).
	pub fn parse_bitxor(self *mut Parser) front.aosoa.ExprId {
		let mut lhs = self.parse_bitand();
		for self.at_binop(front.token.Op.BitXor) {
			let op_tok = self.consume();
			let rhs = self.parse_bitand();
			lhs = make_binary(self.aosoa, op_tok, lhs, rhs);
		}
		lhs
	}

	/// Executes `parse_bitand` (parse bitand).
	pub fn parse_bitand(self *mut Parser) front.aosoa.ExprId {
		let mut lhs = self.parse_equality();
		for self.at_binop(front.token.Op.BitAnd) {
			let op_tok = self.consume();
			let rhs = self.parse_equality();
			lhs = make_binary(self.aosoa, op_tok, lhs, rhs);
		}
		lhs
	}

	/// Executes `parse_equality` (parse equality).
	pub fn parse_equality(self *mut Parser) front.aosoa.ExprId {
		let mut lhs = self.parse_relational();
		for self.at_binop(front.token.Op.Eq) || self.at_binop(front.token.Op.Ne) {
			let op_tok = self.consume();
			let rhs = self.parse_relational();
			lhs = make_binary(self.aosoa, op_tok, lhs, rhs);
		}
		lhs
	}

	/// Executes `parse_relational` (parse relational).
	pub fn parse_relational(self *mut Parser) front.aosoa.ExprId {
		let mut lhs = self.parse_shift();
		for self.at_binop(front.token.Op.Lt)
			|| ((!self.parsing_generic_arg || self.generic_arg_nesting != 0)
			&& self.at_binop(front.token.Op.Gt))
			|| self.at_binop(front.token.Op.Le) || self.at_binop(front.token.Op.Ge) {
			let op_tok = self.consume();
			let rhs = self.parse_shift();
			lhs = make_binary(self.aosoa, op_tok, lhs, rhs);
		}
		lhs
	}

	/// Executes `parse_shift` (parse shift).
	pub fn parse_shift(self *mut Parser) front.aosoa.ExprId {
		let mut lhs = self.parse_additive();
		for self.at_binop(front.token.Op.Shl)
			|| ((!self.parsing_generic_arg || self.generic_arg_nesting != 0)
			&& self.at_binop(front.token.Op.Shr)) {
			let op_tok = self.consume();
			let rhs = self.parse_additive();
			lhs = make_binary(self.aosoa, op_tok, lhs, rhs);
		}
		lhs
	}

	/// Executes `parse_additive` (parse additive).
	pub fn parse_additive(self *mut Parser) front.aosoa.ExprId {
		let mut lhs = self.parse_multiplicative();
		for self.at_binop(front.token.Op.Add) || self.at_binop(front.token.Op.Sub) {
			let op_tok = self.consume();
			let rhs = self.parse_multiplicative();
			lhs = make_binary(self.aosoa, op_tok, lhs, rhs);
		}
		lhs
	}

	/// Executes `parse_multiplicative` (parse multiplicative).
	pub fn parse_multiplicative(self *mut Parser) front.aosoa.ExprId {
		let mut lhs = self.parse_unary();
		for self.at_binop(front.token.Op.Mul) || self.at_binop(front.token.Op.Div)
			|| self.at_binop(front.token.Op.Mod) {
			let op_tok = self.consume();
			let rhs = self.parse_unary();
			lhs = make_binary(self.aosoa, op_tok, lhs, rhs);
		}
		lhs
	}

	/// Executes `parse_unary` (parse unary).
	pub fn parse_unary(self *mut Parser) front.aosoa.ExprId {
		if self.at_binop(front.token.Op.Mul) {
			let loc = self.peek(0).loc;
			self.consume();
			let e = self.aosoa.alloc_expr(front.aosoa.ExprKind.Deref, loc);
			self.aosoa.set_expr_lhs(e, self.parse_unary());
			return e;
		}
		if self.at_binop(front.token.Op.BitAnd) {
			let loc = self.peek(0).loc;
			self.consume();
			let e = self.aosoa.alloc_expr(front.aosoa.ExprKind.AddrOf, loc);
			self.aosoa.set_expr_lhs(e, self.parse_unary());
			return e;
		}
		if self.at(front.token.TokenKind.Bang) {
			let loc = self.peek(0).loc;
			self.consume();
			let e = self.aosoa.alloc_expr(front.aosoa.ExprKind.Unary, loc);
			self.aosoa.set_expr_unary_op(e, "!");
			self.aosoa.set_expr_rhs(e, self.parse_unary());
			return e;
		}
		if self.at(front.token.TokenKind.Tilde) {
			let loc = self.peek(0).loc;
			self.consume();
			let e = self.aosoa.alloc_expr(front.aosoa.ExprKind.Unary, loc);
			self.aosoa.set_expr_unary_op(e, "~");
			self.aosoa.set_expr_rhs(e, self.parse_unary());
			return e;
		}
		if self.at_binop(front.token.Op.Sub) {
			let loc = self.peek(0).loc;
			self.consume();
			let e = self.aosoa.alloc_expr(front.aosoa.ExprKind.Unary, loc);
			self.aosoa.set_expr_unary_op(e, "-");
			self.aosoa.set_expr_rhs(e, self.parse_unary());
			return e;
		}
		self.parse_postfix()
	}

	/// Executes `parse_builtin_call` (parse builtin call).
}
