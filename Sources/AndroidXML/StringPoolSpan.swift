/**
 * This structure defines a span of style information associated with a string in the pool.
 */
/// Size: `12 Bytes`
public struct StringPoolSpan {
	/// This is the name of the span -- that is, the name of the XML tag that defined it.
	/// The special value END (`0xFFFFFFFF`) indicates the end of an array of spans.
	public let name: StringPoolRef // UInt32
	/// The range of characters in the string that this span applies to.
	public let firstChar: UInt32
	public let lastChar: UInt32
	
	// then:
	// fixed 0xFFFFFFFF ?
	
	init(_ idx: Index, _ bytes: RawBytes) {
		name = bytes.int32(idx)
		firstChar = bytes.int32(idx + 4)
		lastChar = bytes.int32(idx + 8)
		// _ff = bytes.int32(idx + 12)
	}
}
