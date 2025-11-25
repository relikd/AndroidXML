/**
 * Extended XML tree node for CDATA tags -- includes the CDATA string.
 * Appears `header.headerSize` bytes after a `XmlNode`.
 */
/// Header size: `ChunkHeader` (8B) + `XmlNode` (8B) + `4 Bytes` + `ResValue` (8B)
public struct XmlCDATA: XmlNode {
	let header: ChunkHeader
	
	/// The raw CDATA character data.
	public let data: StringPoolRef // UInt32
	/// The typed value of the character data if this is a CDATA node.
	public let typedData: ResValue // 8 Bytes
	
	init(_ chunk: ChunkHeader) throws {
		header = chunk
		var br = header.byteReader(at: .startOfData) // skips XmlNode header
		data = br.read32()
		typedData = try ResValue(&br)
	}
}
