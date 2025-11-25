// MARK: - RawBytes

#if canImport(Foundation)
import Foundation
public typealias RawBytes = Data
#else
public typealias RawBytes = [UInt8]
#endif

extension RawBytes {
	/// Read `1 Byte` integer
	@inlinable func int8(_ idx: Index) -> UInt8 {
		self[idx]
	}
	
	/// Read and convert a `2 Bytes` little-endian integer
	@inlinable func int16(_ idx: Index) -> UInt16 {
		UInt16(self[idx + 1]) << 8 | UInt16(self[idx])
	}
	
	/// Read and convert a `4 Bytes` little-endian integer
	@inlinable func int32(_ idx: Index) -> UInt32 {
		UInt32(self[idx + 3]) << 24 | UInt32(self[idx + 2]) << 16 | UInt32(self[idx + 1]) << 8 | UInt32(self[idx])
	}
	
	/// Big-endian version of `int32()`
	@inlinable func int32be(_ idx: Index) -> UInt32 {
		UInt32(self[idx]) << 24 | UInt32(self[idx + 1]) << 16 | UInt32(self[idx + 2]) << 8 | UInt32(self[idx + 3])
	}
	
	/// Decode chunks of data with UTF16-LE encoding. `len` uses `UInt16` characters (* 2 Bytes)
	@inlinable func utf16(_ start: Index, fixedLen len: Int) -> String {
		let chars = (0 ..< len).map { i in int16(start + i * 2) }
		return String(decoding: chars, as: UTF16.self)
//		String(data: self[start ..< start + len * 2], encoding: .utf16LittleEndian)!
	}
	
	/// Decode chunks of data with UTF8  encoding. `len` uses `UInt8` characters (1 Byte)
	@inlinable func utf8(_ start: Index, fixedLen len: Int) -> String {
		String(decoding: self[start ..< start + len], as: UTF8.self)
//		String(data: self[start ..< start + len], encoding: .utf8)!
	}
	
	/// Search for first `\0` character. Upto `maxLen` UInt16 characters. Fallback to `maxLen`.
	@inlinable func utf16(_ start: Index, maxLen: Int) -> String {
		self.utf16(start, fixedLen: (0..<maxLen).first {
			self[start + $0 * 2] == 0 && self[start + $0 * 2 + 1] == 0
		} ?? maxLen)
	}
	
	/// Search for first `\0` character. Upto `maxLen` UInt8 characters. Fallback to `maxLen`.
	@inlinable func utf8(_ start: Index, maxLen: Int) -> String {
		self.utf8(start, fixedLen: (0..<maxLen).first {
			self[start + $0] == 0
		} ?? maxLen)
	}
	
	/**
	 * Strings in UTF-16 format have length indicated by a length encoded in the stored data.
	 * It is either 1 or 2 characters of length data.
	 * This allows a maximum length of `0x7FFFFFF` (2147483647 bytes),
	 * but if you're storing that much data in a string, you're abusing them.
	 *
	 * If the high bit is set, then there are two characters or 4 bytes of length data encoded.
	 * In that case, drop the high bit of the first character and add it together with the next character.
	 */
	@inline(__always) private func lenStr16(_ idx: Index) -> (Index, Int) {
		let len = Int(int16(idx))
		if len & 0x8000 != 0 {  // uses two chars for size
			return (idx + 4, (len & 0x7FFF) << 16 + Int(int16(idx + 2)))
		}
		return (idx + 2, len)
	}
	
	/**
	 * Strings in UTF-8 format have length indicated by a length encoded in the stored data.
	 * It is either 1 or 2 characters of length data.
	 * This allows a maximum length of `0x7FFF` (32767 bytes),
	 * but you should consider storing text in another way if you're using that much data in a single string.
	 *
	 * If the high bit is set, then there are two characters or 2 bytes of length data encoded.
	 * In that case, drop the high bit of the first character and add it together with the next character.
	 */
	@inline(__always) private func lenStr8(_ idx: Index) -> (Index, Int) {
		let len = Int(int8(idx))
		if len & 0x80 != 0 {  // uses two chars for size
			return (idx + 2, (len & 0x7F) << 8 + Int(int8(idx + 1)))
		}
		return (idx + 1, len)
	}
	
	/// Read an UTF16 string which has its length encoded just before the string.
	func stringUTF16(_ idx: Index) -> String {
		let (start, len) = lenStr16(idx)
		// validate string
		precondition(int16(start + len * 2) == 0, "String does not end with \0 (offset: \(start))")
		return self.utf16(start, fixedLen: len)
	}
	
	/// Read an UTF8 string which has its length encoded just before the string.
	func stringUTF8(_ idx: Index) -> String {
		let (next, _) = lenStr8(idx) // length of string when converted to UTF16
		let (start, len) = lenStr8(next) // length of raw UTF8 string
		// validate string
		precondition(int8(start + len) == 0, "String does not end with \0 (offset: \(idx))")
		return self.utf8(start, fixedLen: len)
	}
	
	/// Keeps an index while progressing over the data
	struct Reader {
		let data: RawBytes
		var index: Index
		
		/// Reads `1 Byte` integer
		mutating func read8() -> UInt8 { data.int8(incr(1)) }
		/// Reads `2 Bytes` little-endian integer
		mutating func read16() -> UInt16 { data.int16(incr(2)) }
		/// Reads `4 Bytes` little-endian integer
		mutating func read32() -> UInt32 { data.int32(incr(4)) }
		/// Reads `4 Bytes` big-endian integer
		mutating func read32_be() -> UInt32 { data.int32be(incr(4)) }
		/// Reads `N Bytes` of `UTF8` data, terminated by `\0` (1 Byte)
		mutating func readStr8(len: Int) -> String { data.utf8(incr(len), maxLen: len) }
		/// Reads `2*N Bytes` of `UTF16` data, terminated by `\0` (2 Bytes)
		mutating func readStr16(len: Int) -> String { data.utf16(incr(len * 2), maxLen: len) }
		
		/// return current index, then increment
		@discardableResult
		mutating func incr(_ len: Index) -> Index {
			let rv = index
			index += len
			return rv
		}
	}
}
