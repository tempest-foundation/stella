mod std.net;

/// An IPv4 address and transport port in host byte order.
pub struct Ipv4Address {
	/// First IPv4 address octet in host order.
	pub a u8,
	/// Second IPv4 address octet in host order.
	pub b u8,
	/// Third IPv4 address octet in host order.
	pub c u8,
	/// Fourth IPv4 address octet in host order.
	pub d u8,
	/// Transport port in host byte order.
	pub port u16
}

/// Constructs an IPv4 address and port.
pub export fn ipv4(a u8, b u8, c u8, d u8, port u16) Ipv4Address {
	.{ a = a, b = b, c = c, d = d, port = port }
}
