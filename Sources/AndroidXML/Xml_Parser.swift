/**
 * XML tree header. This appears at the front of an XML tree, describing its content.
 *
 * It is followed by a flat array of `XmlNode` structures; the hierarchy of the XML document is described
 * by the occurrance of `XmlStartElement` and corresponding `XmlEndElement` nodes in the array.
 */
/// Header size: `ChunkHeader` (8B)
public struct Xml_Parser {
	let header: ChunkHeader
	/// Global `StringPool` for `StringPoolRef` lookup.
	public let stringPool: StringPool
	
	init(_ bytes: RawBytes) throws {
		header = try ChunkHeader(0, bytes, expect: .XmlTree)
		// StringPool must follow first chunk
		stringPool = try StringPool(header.index(.startOfData), bytes)
	}
	
	// MARK: - Public methods
	
	/// Retrieve `.XmlResourceMap` (if there is one)
	public func getResourceMap() throws -> XmlResourceMap? {
		var rv: XmlResourceMap? = nil
		try header.iterChildren { abort, chunk in
			if chunk.type == .XmlResourceMap {
				abort = true
				rv = XmlResourceMap(chunk)
			}
		}
		return rv
	}
	
	// MARK: Iterate Elements
	
	/// Helper struct for delayed attribute processing
	public struct AttributesDict {
		private let element: XmlStartElement
		private let lookupFn: (StringPoolRef) -> String
		private let namespaces: [StringPoolRef: String]
		private let nsNeedsAppend: StringPoolRef?
		private let stringPool: StringPool
		
		fileprivate init(_ elem: XmlStartElement, _ pool: StringPool, lookupFn: @escaping (StringPoolRef) -> String, namespaces: [StringPoolRef : String], nsNeedsAppend: StringPoolRef?) {
			self.element = elem
			self.stringPool = pool
			self.lookupFn = lookupFn
			self.namespaces = namespaces
			self.nsNeedsAppend = nsNeedsAppend
		}
		
		/// Create new list of attributes (keeping original order)
		public func asList() throws -> [(String, ResValue)] {
			var rv: [(String, ResValue)] = []
			// if tag is preceded by a namespace, apply ns-attribute
			if let uri = nsNeedsAppend, let prefix = namespaces[uri] {
				rv.append(("xmlns:\(prefix)", ResValue(type: .String, data: uri)))
			}
			// generate attributes
			for attr in try element.attributes() {
				var key = lookupFn(attr.name)
				if let prefix = namespaces[attr.ns] {
					key = prefix + ":" + key
				}
				rv.append((key, attr.typedValue))
			}
			return rv
		}
		
		/// Create new dictionary of attributes (loosing original order)
		public func asDict() throws -> [String: ResValue] {
			var rv: [String: ResValue] = [:]
			// if tag is preceded by a namespace, apply ns-attribute
			if let uri = nsNeedsAppend, let prefix = namespaces[uri] {
				rv["xmlns:\(prefix)"] = ResValue(type: .String, data: uri)
			}
			// generate attributes
			for attr in try element.attributes() {
				var key = lookupFn(attr.name)
				if let prefix = namespaces[attr.ns] {
					key = prefix + ":" + key
				}
				rv[key] = attr.typedValue
			}
			return rv
		}
		
		/// Same as `asDict()` but calls `resolve()` on all values.
		/// @Note String-values will contain unescaped quotes (`""`).
		public func asDictStr() throws -> [String: String] {
			// No `lookupFn` because attribute values are likely unique
			try asDict().mapValues { $0.resolve(stringPool)}
		}
		
		/// Convenience method If you just need a single attribute.
		/// This is slightly more efficient than generating `asDict()` and then throwing away everything else.
		/// But if you need two or more values, you should use `asDict()`.
		public func get(_ attrName: String) throws -> ResValue? {
			for attr in try element.attributes() {
				var key = lookupFn(attr.name)
				if let prefix = namespaces[attr.ns] {
					key = prefix + ":" + key
				}
				if key == attrName {
					return attr.typedValue
				}
			}
			return nil
		}
	}
	
	/// Iterate over whole tree and call `start` and `end` blocks for each element.
	/// Each `start` block contains the `tag` name and its attribute `(name, value)` pairs.
	public func iterElements(_ start: (_ startTag: String, _ attributes: AttributesDict) throws -> Void, _ end: (_ endTag: String) throws -> Void) throws {
		var pool = stringPool
		func lookup(_ index: StringPoolRef) -> String {
			pool.getStringCached(index)
		}
		// cache namespace prefix strings
		var namespaces: [StringPoolRef: String] = [:]
		var nsOnNextTag: StringPoolRef? = nil
		
		try header.iterChildren { _, chunk in
			switch chunk.type {
			case .StringPool, .XmlResourceMap:
				break // ignore
				
			case .XmlCDATA:
				// let cdata = try XmlCDATA(chunk)
				break // ignore
				
			case .XmlStartNamespace:
				let ns = XmlNamespace(chunk)
				namespaces[ns.uri] = pool.getStringCached(ns.prefix)
				nsOnNextTag = ns.uri
				
			case .XmlEndNamespace:
				namespaces.removeValue(forKey: XmlNamespace(chunk).uri)
				nsOnNextTag = nil
				
			case .XmlStartElement:
				let elem = XmlStartElement(chunk)
				let attrs = AttributesDict(elem, stringPool, lookupFn: lookup(_:), namespaces: namespaces, nsNeedsAppend: nsOnNextTag)
				nsOnNextTag = nil
				try start(pool.getStringCached(elem.name), attrs)
				
			case .XmlEndElement:
				try end(pool.getStringCached(XmlEndElement(chunk).name))
				
			default:
				throw AXMLError("Dont know how to handle \(chunk.type) (offset: \(chunk.index(.startOfChunk)))")
			}
		}
	}
}


// MARK: - XML string

extension Xml_Parser {
	/// Convenience getter to return data as XML string.
	public func xmlString(prettyPrint: Bool = true, collapseEmptyElements: Bool = true, indent: String = "    ") throws -> String {
		var rv = #"<?xml version="1.0" encoding="utf-8"?>"#
		func newLine() -> String {
			prettyPrint ? "\n" + String(repeating: indent, count: lvl) : ""
		}
		
		var lvl = 0
		var lastOpen = false
		
		try iterElements({ startTag, attrs in
			if lastOpen {
				rv.append(">")
			}
			rv.append(newLine() + "<" + startTag)
			for (key, attr) in try attrs.asList() {
				// yes, strings can contain quotes. Thus we must escape them.
				// Hint: no `replace` because that is only available with Foundation
				let val = attr.dataType == .String
				? stringPool.getString(attr.asStringRef)
					.split(separator: #"""#).joined(separator: #"\""#)
				: attr.resolve(nil)
				rv.append(" \(key)=\"\(val)\"")
			}
			lvl += 1
			if collapseEmptyElements {
				lastOpen = true
			} else {
				rv.append(">")
			}
		}) { closeTag in
			lvl -= 1
			if lastOpen {
				rv.append("/>")
				lastOpen = false
			} else {
				rv.append(newLine() + "</" + closeTag + ">")
			}
		}
		return rv
	}
}


// MARK: - SVG converter

extension Xml_Parser {
	/// Same as `xmlString()` but converts tag names and attribute names to SVG standard.
	@available(*, deprecated, message: "Much more work needed for a proper SVG parser. This is just a very rudimentary converter for a quick preview.")
	public func svgString() throws -> String {
		var rv = #"<?xml version="1.0" encoding="utf-8"?>"#
		func newLine() -> String {
			"\n" + String(repeating: "  ", count: lvl)
		}
		func unitless(_ val: ResValue) -> String {
			switch val.dataType {
			case .Dimension, .Fraction: "\(val.asDimension.value)"
			default: val.resolve(stringPool)
			}
		}
		
		var lvl = 0
		var lastOpen = false
		
		try iterElements({ startTag, attrs in
			if lastOpen {
				rv.append(">")
			}
			var dict = try attrs.asDict()
			if startTag == "vector" {
				rv.append(newLine() + #"<svg version="1.1" xmlns="http://www.w3.org/2000/svg""#)
				if let val = dict.removeValue(forKey: "android:height") {
					rv.append(" height=\"\(unitless(val))\"")
				}
				if let val = dict.removeValue(forKey: "android:width") {
					rv.append(" width=\"\(unitless(val))\"")
				}
				let vpw = dict.removeValue(forKey: "android:viewportWidth")
				let vph = dict.removeValue(forKey: "android:viewportHeight")
				if let vpw, let vph {
					rv.append(" viewBox=\"0 0 \(unitless(vpw)) \(unitless(vph))\"")
				}
			} else {
				rv.append(newLine() + "<" + startTag)
				if let val = dict.removeValue(forKey: "android:fillColor") {
					if val.dataType.isColor {
						let col = val.asColor
						rv.append(" fill=\"\(col.rgb8())\"")
						if col.a != 255 {
							rv.append(" fill-opacity=\"\(col.fa)\"")
						}
					} else {
						// TODO: other resource lookup & gradient converter
						rv.append(" fill=\"\(val.resolve(stringPool))\"")
					}
				}
				if let val = dict.removeValue(forKey: "android:pathData") {
					rv.append(" d=\"\(val.resolve(stringPool))\"")
				}
			}
			// append remaining attributes
			for (k, v) in dict {
				rv.append(" \(k)=\"\(v.resolve(stringPool))\"")
			}
			lvl += 1
			lastOpen = true
		}) { closeTag in
			lvl -= 1
			if lastOpen {
				rv.append("/>")
				lastOpen = false
			} else {
				if closeTag == "vector" {
					rv.append(newLine() + "</svg>")
				} else {
					rv.append(newLine() + "</" + closeTag + ">")
				}
			}
		}
		return rv
	}
}
