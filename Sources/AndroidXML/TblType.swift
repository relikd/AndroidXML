
/// Just a name alias to better understand which index is used for what purpose.
public typealias TblDataIndex = Index

/**
 * A collection of resource entries for a particular resource data type.
 *
 * If the flag `Flags.Sparse` is not set in `flags`, then this struct is followed by an array of `UInt32`
 * defining the resource values, corresponding to the array of type strings in the `TblPackage::typeStrings` string block.
 * Each of these hold an index from `entriesStart`.
 * A value of `0xFFFFFFFF` (NO_ENTRY) means that entry is not defined.
 *
 * If the flag `Flags.Sparse` is set in `flags`, then this struct is followed by an array of `TblType.SparseIndex`
 * defining only the entries that have values for this type.
 * Each entry is sorted by their entry ID such that a binary search can be performed over the entries.
 * The ID and offset are encoded in a `UInt32`.
 * See `TblType.SparseIndex`.
 *
 * There may be multiple of these chunks for a particular resource type,
 * supply different configuration variations for the resource values of that type.
 *
 * It would be nice to have an additional ordered index of entries, so
 * we can do a binary search if trying to find a resource by string name.
 */
/// Header size: `ChunkHeader` (8B) + `12 Bytes` + `TblTypeConfig` (64B)
public struct TblType {
	let header: ChunkHeader
	
	/// The type identifier this chunk is holding.
	/// Type IDs start at 1 (corresponding to the value of the type bits in a resource identifier).
	/// `0` is invalid.
	public let id: UInt8
	/// Flags.
	let flags: Flags // UInt8
	struct Flags: OptionSet {
		let rawValue: UInt8
		/// If set, the entry is sparse, and encodes both the entry ID and offset into each entry, and a binary search is used to find the key.
		/// Only available on platforms `>= O`.
		/// Mark any types that use this with a v26 qualifier to prevent runtime issues on older platforms.
		static let Sparse = Flags(rawValue: 0x01)
		/// If set, the offsets to the entries are encoded in 16-bit, `real_offset = offset * 4`
		/// An 16-bit offset of `0xFFFF` means a NO_ENTRY
		static let Offset16 = Flags(rawValue: 0x02)
	}
	/// Must be `0`.
	let reserved: UInt16
	/// Number of `UInt32` entry indices that follow.
	public let entryCount: UInt32
	/// Offset from header where `TblEntry` data starts.
	let entriesStart: UInt32
	/// Configuration this collection of entries is designed for.
	/// This must always be last.
	public let config: TblTypeConfig // 64 Bytes
	
	init(_ chunk: ChunkHeader) {
		header = chunk
		var br = header.byteReader(at: .startOfHeader)
		id = br.read8()
		flags = Flags(rawValue: br.read8())
		reserved = br.read16()
		entryCount = br.read32()
		entriesStart = br.read32()
		config = TblTypeConfig(&br)
		
		// TODO: check indexing defined by flags
		assert(flags.rawValue == 0, "TODO: TblType flags encountered \(flags.rawValue)")
	}
	
	
	// MARK: - Private methods
	
	/**
	 * An entry in a `TblType` with the flag `Flags.Sparse` set.
	 */
	private struct SparseIndex {
		/// The index of the entry.
		let idx: UInt16
		/// The offset from `TblType::entriesStart`, divided by 4.
		let offset: UInt16
	}
	
	/// Iterate over all data indices (respecting flags). If `Flags.Sparse` is not set, `idx` is strictly incrementing `0..<entryCount`
	private func entryOffsets() -> [(UInt16, TblDataIndex)] {
		let start = header.index(.startOfChunk) + Index(entriesStart)
		var br = header.byteReader(at: .startOfData)
		let range = (0 ..< UInt16(entryCount)) // downcast should be fine because type indices can only be UInt16
		// more efficient to do flags-then-loop instead of loop-then-flags
		if flags.contains(.Sparse) {
			return range.map { _ in
				let sparse = SparseIndex(idx: br.read16(), offset: br.read16())
				return (sparse.idx, start + Index(sparse.offset) * 4)
			}
		} else if flags.contains(.Offset16) {
			return range.compactMap {
				let val = br.read16()
				return val == 0xFFFF ? nil : ($0, start + Index(val) * 4)
			}
		} else {
			return range.compactMap {
				let val = br.read32()
				return val == 0xFFFFFFFF ? nil : ($0, start + Index(val))
			}
		}
	}
	
	/// Get data entry index (absolute) by calculating offset from index (relative)
	private func entryOffset(for idx: Int) -> TblDataIndex? {
		precondition(idx < entryCount, "Index out of bounds for TblType entry[\(idx) > \(entryCount)]")
		
		if flags.contains(.Sparse) {
			return binarySearchSparse(idx)
		}
		
		let offsetIndices = header.index(.startOfData)
		
		if flags.contains(.Offset16) {
			let offset = header._bytes.int16(offsetIndices + idx * 2)
			guard offset != 0xFFFF else { // NO_ENTRY
				return nil
			}
			return entryIndex(at: UInt32(offset) * 4)
		}
		
		let offset = header._bytes.int32(offsetIndices + idx * 4)
		guard offset != 0xFFFFFFFF else { // NO_ENTRY
			return nil
		}
		return entryIndex(at: offset)
	}
	
	/// Index where data entries start
	private func entryIndex(at offset: UInt32) -> TblDataIndex {
		let absOffset = header.index(.startOfChunk) + Index(entriesStart) + Index(offset)
		assert(absOffset < header.index(.afterChunk), "entryIndex > .afterChunk, \(absOffset) > \(header.index(.afterChunk))")
		return absOffset
	}
	
	/// Perform binary search on data indices if `Flags.Sparse` is set.
	private func binarySearchSparse(_ needleIdx: Int) -> TblDataIndex? {
		let start = header.index(.startOfData)
		var low = 0, high = Int(entryCount) - 1
		while low < high {
			let mid = (low + high) / 2
			let index = start + mid * 4
			// we could use `TblType.SparseIndex` but that would perform unnecessary reads for offset
			let currentIdx = Int(header._bytes.int16(index))
			if currentIdx < needleIdx {
				low = mid + 1
			} else if currentIdx > needleIdx {
				high = mid - 1
			} else {
				let offset = UInt32(header._bytes.int16(index + 2)) * 4
				return entryIndex(at: offset)
			}
		}
		return nil
	}
	
	// MARK: - Public methods
	
	/// Lookup specific `TblEntry` from type. E.g., by using `TblTableRef.entry`
	public func getValue(_ idx: UInt16) throws -> TblEntry? {
		guard let offset = entryOffset(for: Int(idx)) else {
			return nil
		}
		var br = RawBytes.Reader(data: header._bytes, index: offset)
		return try TblEntry(&br)
	}
	
	/// Iterate over all type entries.
	public func iterValues(_ block: (_ idx: UInt16, _ entry: TblEntry) throws -> Void) throws {
		var br = RawBytes.Reader(data: header._bytes, index: 0)
		for (idx, offset) in entryOffsets() {
			br.index = offset
			try block(idx, try TblEntry(&br))
		}
	}
}

