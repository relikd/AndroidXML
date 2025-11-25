
extension UnsignedInteger {
	/// `Foundation` independent alternative to `String(format: "%x")`. Default: upper-case digits
	func hex(_ padding: Int = 1, upper: Bool = true) -> String {
		let rv = String(self, radix: 16, uppercase: upper)
		return rv.count >= padding
		? rv
		: String(repeating: "0", count: padding - rv.count) + rv
	}
}

public struct ColorComponents {
	let raw: UInt32
	public let a: UInt8, r: UInt8, g: UInt8, b: UInt8
	init(_ c: UInt32) {
		raw = c
		a = UInt8((c & 0xFF000000) >> 24)
		r = UInt8((c & 0xFF0000) >> 16)
		g = UInt8((c & 0xFF00) >> 8)
		b = UInt8((c & 0xFF))
	}
	
	/// alpha value as float
	public var fa: Float { Float(a) / 255 }
	/// red value as float
	public var fr: Float { Float(r) / 255 }
	/// green value as float
	public var fg: Float { Float(g) / 255 }
	/// blue value as float
	public var fb: Float { Float(b) / 255 }
	
	/// String with format `#AARRGGBB`
	public func argb8() -> String { "#" + raw.hex(8) }
	/// String with format `#RRGGBBAA`
	public func rgba8() -> String { "#" + (raw & 0xFFFFFF).hex(6) + a.hex(2) }
	/// String with format `#RRGGBB`
	public func rgb8() -> String { "#" + (raw & 0xFFFFFF).hex(6) }
	/// String with format `#ARGB`
	public func argb4() -> String { "#" + (a & 0xF).hex(1) + short.hex(3) }
	/// String with format `#RGBA`
	public func rgba4() -> String { "#" + short.hex(3) + (a & 0xF).hex(1) }
	/// String with format `#RGB`
	public func rgb4() -> String { "#" + short.hex(3) }
	
	/// If color can be represented as 3-letter string, prefer that over the 6-letter version.
	/// Alpha value is always ignored, even if set to transparent values.
	public func rgbAuto() -> String {
		(r >> 4 == r & 0xF) && (g >> 4 == g & 0xF) && (b >> 4 == b & 0xF)
		? rgb4() : rgb8()
	}
	
	// MARK: - Private methods
	
	private var short: UInt16 {
		UInt16((r & 0xF)) << 8 | UInt16((g & 0xF0) | (b & 0xF))
	}
}
