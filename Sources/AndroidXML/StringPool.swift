
/// Index into the string pool table (`UInt32`-offset from the indices immediately after `StringPool`)
/// at which to find the location of the string data in the pool.
public typealias StringPoolRef = UInt32

/**
 * Definition for a pool of strings.
 *
 * The data of this chunk is an array of `UInt32` providing indices into the pool, relative to `stringsStart`.
 * At `stringsStart` are all of the UTF-16 strings concatenated together;
 * each starts with a `UInt16`of the string's length and each ends with a `0x0000` terminator.
 * If a string is `> 32767` characters, the high bit of the length is set meaning to take
 * those 15 bits as a high word and it will be followed by another `UInt16`containing the low word.
 *
 * If `styleCount` is not zero, then immediately following the array of `UInt32` indices into the
 * string table is another array of indices into a style table starting at `stylesStart`.
 * Each entry in the style table is an array of `StringPoolSpan` structures.
 */
/// Header size: `ChunkHeader` (8B) + `20 Bytes`
public struct StringPool {
	let header: ChunkHeader
	/// Number of strings in this pool (number of `UInt32` indices that follow in the data).
	public let stringCount: UInt32
	/// Number of style span arrays in the pool (number of `UInt32` indices follow the string indices).
	public let styleCount: UInt32
	/// Flags.
	let flags: Flags // UInt32
	struct Flags: OptionSet {
		let rawValue: UInt32
		/// If set, the string index is sorted by the string values (based on `strcmp16()`).
		static let Sorted = Flags(rawValue: 1 << 0)
		/// String pool is encoded in UTF-8
		static let Utf8 = Flags(rawValue: 1 << 8)
	}
	/// Index from header of the string data.
	let stringsStart: UInt32
	/// Index from header of the style data. (will be `0` if `styleCount == 0`)
	let stylesStart: UInt32
	
	// then:
	// string indices (stringCount * UInt32)
	// style indices (styleCount * UInt32)
	// strings (variable size)
	// styles (styleCount * 16) followed by 0xFFFFFFFF 0xFFFFFFFF
	
	public var isSorted: Bool { flags.contains(.Sorted) }
	
	// INTERNAL USAGE. No correspondence in data:
	private let _offset: Indices
	struct Indices {
		let indicesString: Index
		let indicesStyle: Index
		let dataString: Index
		let dataStyle: Index
	}
	private var _lookupTable: [StringPoolRef: String] = [:]
	
	init(_ idx: Index, _ bytes: RawBytes) throws {
		self.init(try ChunkHeader(idx, bytes, expect: .StringPool))
	}
	
	init(_ chunk: ChunkHeader) {
		header = chunk
		var br = header.byteReader(at: .startOfHeader)
		stringCount = br.read32()
		styleCount = br.read32()
		flags = Flags(rawValue: br.read32())
		stringsStart = br.read32()
		stylesStart = br.read32()
		// internal
		let idxChunk = header.index(.startOfChunk)
		let idxData = header.index(.startOfData)
		_offset = Indices(
			indicesString: idxData,
			indicesStyle: idxData + Index(stringCount) * 4,
			dataString: idxChunk + Index(stringsStart),
			dataStyle: idxChunk + Index(stylesStart))
	}
	
	// MARK: - Public methods
	
	/// Retrieve string for given `StringPoolRef` index
	public func getString(_ idx: StringPoolRef) -> String {
		precondition(idx < stringCount, "Index out of bounds for string-pool string[\(idx) > \(stringCount)]")
		if let cached = _lookupTable[idx] {
			return cached
		}
		let offset = header._bytes.int32(_offset.indicesString + Index(idx) * 4)
		let dataOffset = _offset.dataString + Index(offset)
		return flags.contains(.Utf8)
		? header._bytes.stringUTF8(dataOffset)
		: header._bytes.stringUTF16(dataOffset)
	}
	
	/// Retrieve styles for given `StringPoolRef` index
	public func getStyle(_ idx: StringPoolRef) -> StringPoolSpan {
		precondition(idx < styleCount, "Index out of bounds for string-pool style[\(idx) > \(styleCount)]")
		let offset = header._bytes.int32(_offset.indicesStyle + Index(idx) * 4)
		let dataOffset = _offset.dataStyle + Index(offset)
		return StringPoolSpan(dataOffset, header._bytes)
	}
	
	/// Performs `getString()` and caches the results in a lookup-table.
	/// For memory-efficiency you should use this only on keys which are expected to repeat.
	public mutating func getStringCached(_ index: StringPoolRef) -> String {
		if let cached = _lookupTable[index] {
			return cached
		}
		let val = self.getString(index)
		_lookupTable[index] = val
		return val
	}
}
