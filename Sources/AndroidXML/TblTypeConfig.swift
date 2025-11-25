
// MARK: - TblTypeConfig

/**
 * Describes a particular resource configuration.
 */
/// Size: `64 Bytes`
public struct TblTypeConfig {
	/// Number of bytes in this structure.
	let size: UInt32
	/// mcc, mnc
	public let imsi: TblTypeConfigIMSI // UInt32
	/// language, country
	public let locale: TblTypeConfigLocale // UInt32
	/// orientation, touchscreen, density
	public let screenType: TblTypeConfigScreenType // UInt32
	/// keyboard, navigation, keysHidden, navHidden, input, grammaticalInflection
	public let inputType: TblTypeConfigInput // UInt32
	/// screenWidth, screenHeight
	public let screenSize: TblTypeConfigScreenSize // UInt32
	/// sdkVersion, minorVersion
	public let version: TblTypeConfigVersionSDK // UInt32
	/// screenLayoutSize, screenLayoutLong, screenLayoutRound, uiModeType, uiModeNight, smallestScreenWidthDp
	public let screenConfig: TblTypeConfigScreenConfig // UInt32
	/// screenWidthDp, screenHeightDp
	public let screenSizeDp: TblTypeConfigScreenSizeDp // UInt32
	/// The ISO-15924 short name for the script corresponding to this configuration. (eg. Hant, Latn, etc.).
	/// Interpreted in conjunction with the locale field.
	public let localeScript: String // fixed len: 4 * UInt8
	/// A single BCP-47 variant subtag.
	/// Will vary in length between 4 and 8 chars.
	/// Interpreted in conjunction with the locale field.
	public let localeVariant: String // fixed max-len: 8 * UInt8
	/// screenLayoutRound, colorModeWideGamut, colorModeHDR, screenConfigPad2
	public let screenConfig2: TblTypeConfigScreenConfig2 // UInt32
	/// If `false` and `localeScript` is set, it means that the script of the locale was explicitly provided.
	/// If `true`, it means that `localeScript` was automatically computed.
	/// `localeScript` may still not be set in this case, which means that we tried but could not compute a script.
	public let localeScriptWasComputed: Bool // UInt32??
	/// The value of BCP 47 Unicode extension for key 'nu' (numbering system).
	/// Varies in length from 3 to 8 chars.
	/// Zero-filled value.
	public let localeNumberingSystem: String // fixed max-len: 8 * UInt8
	
	init(_ br: inout RawBytes.Reader) {
		size = br.read32()
		imsi = TblTypeConfigIMSI(
			mcc: br.read16(),
			mnc: br.read16())
		locale = TblTypeConfigLocale(br.read32_be())
		screenType = TblTypeConfigScreenType(
			_orientation: br.read8(),
			_touchscreen: br.read8(),
			_density: br.read16())
		inputType = TblTypeConfigInput(rawValue: br.read32_be())
		screenSize = TblTypeConfigScreenSize(
			screenWidth: br.read16(),
			screenHeight: br.read16())
		version = TblTypeConfigVersionSDK(
			sdkVersion: br.read16(),
			minorVersion: br.read16())
		screenConfig = TblTypeConfigScreenConfig(
			screenLayout: br.read8(),
			uiMode: br.read8(),
			smallestScreenWidthDp: br.read16())
		screenSizeDp = TblTypeConfigScreenSizeDp(
			screenWidthDp: br.read16(),
			screenHeightDp: br.read16())
		localeScript = br.readStr8(len: 4)
		localeVariant = br.readStr8(len: 8)
		screenConfig2 = TblTypeConfigScreenConfig2(
			screenLayout2: br.read8(),
			colorMode: br.read8(),
			screenConfigPad2: br.read16())
		localeScriptWasComputed = br.read32() != 0 // ??? really 4 bytes?
		localeNumberingSystem = br.readStr8(len: 8)
	}
}


// Mark: - TblTypeConfigIMSI

/// mcc (UInt16), mnc (UInt16)
public struct TblTypeConfigIMSI {
	/// Mobile country code (from SIM). `0` means "any".
	public let mcc: UInt16
	/// Mobile network code (from SIM). `0` means "any".
	public let mnc: UInt16
}


// MARK: - TblTypeConfigLocale

/// language (UInt16), country (UInt16)
public struct TblTypeConfigLocale {
	/// This field can take three different forms:
	/// - `\0\0` means "any".
	///
	/// - Two 7 bit ascii values interpreted as ISO-639-1 language codes ('fr', 'en' etc. etc.).
	///   The high bit for both bytes is zero.
	///
	/// - A single 16 bit little endian packed value representing an ISO-639-2 3 letter language code.
	///   This will be of the form:
	///
	///   `{1, t, t, t, t, t, s, s, s, s, s, f, f, f, f, f}`
	///
	///   `bit[0, 4]` = first letter of the language code
	///   `bit[5, 9]` = second letter of the language code
	///   `bit[10, 14]` = third letter of the language code.
	///   `bit[15]` = 1 always
	///
	/// For backwards compatibility, languages that have unambiguous
	/// two letter codes are represented in that format.
	///
	/// The layout is always bigendian irrespective of the runtime architecture.
	let _language: UInt16
	/// This field can take three different forms:
	/// - `\0\0` means "any".
	///
	/// - Two 7 bit ascii values interpreted as 2 letter region codes ('US', 'GB' etc.).
	///   The high bit for both bytes is zero.
	///
	/// - An UN M.49 3 digit region code.
	///   For simplicity, these are packed in the same manner as the language codes,
	///   though we should need only 10 bits to represent them, instead of the 15.
	///
	/// The layout is always bigendian irrespective of the runtime architecture.
	let _country: UInt16
	
	/// Converts bit-pattern to String. Cache the result somewhere or else it will be regenerated all the time
	public var language: String? { convertBits(_language, 97) }
	/// Converts bit-pattern to String. Cache the result somewhere or else it will be regenerated all the time
	public var country: String? { convertBits(_country, 48) }
	
	init(_ bidEndian: UInt32) { // big-endian
		_language = UInt16((bidEndian & 0xFFFF0000) >> 16)
		_country = UInt16(bidEndian & 0xFFFF)
	}
	
	private func convertBits(_ bits: UInt16, _ chrStart: UInt8) -> String? {
		if bits == 0 {
			return nil // any
		}
		if bits & 0x8000 == 0 {
			let f = (bits & 0xFF00) >> 8
			let s = (bits & 0x00FF)
			return String(decoding: [UInt8(f), UInt8(s)], as: UTF8.self)
		}
		let f = (bits & 0b0111110000000000) >> 10
		let s = (bits & 0b0000001111100000) >> 5
		let t = (bits & 0b0000000000011111)
		return String(decoding: [chrStart + UInt8(f), chrStart + UInt8(s), chrStart + UInt8(t)], as: UTF8.self)
	}
}


// MARK: - TblTypeConfigScreenType

/// orientation (UInt8), touchscreen (UInt8), density (UInt16)
public struct TblTypeConfigScreenType {
	let _orientation: UInt8
	let _touchscreen: UInt8
	let _density: UInt16
	
	public var orientation: Orientation { .init(rawValue: _orientation)! }
	public var touchscreen: Touchscreen { .init(rawValue: _touchscreen)! }
	public var density: Density { .init(rawValue: _density)! }
	
	public enum Orientation: UInt8 {
		case any = 0
		case Port = 1
		case Land = 2
		case Square = 3
	}
	
	public enum Touchscreen: UInt8 {
		case any = 0
		case NoTouch = 1
		case Stylus = 2
		case Finger = 3
	}
	
	public enum Density: UInt16 {
		case Default = 0
		case Low = 120
		case Medium = 160
		case Tv = 213
		case High = 240
		case Xhigh = 320
		case XXhigh = 480
		case XXXhigh = 640
		case any = 0xfffe
		case None = 0xffff
	}
}


// MARK: - TblTypeConfigInput

// Union of either:
// keyboard (UInt8), navigation (UInt8), inputFlags (UInt8), inputFieldPad0 (UInt8)
// input :24 (UInt32), inputFullPad0 :8 (UInt32)
// grammaticalInflectionPad0[3] (UInt8), grammaticalInflection (UInt8)
public struct TblTypeConfigInput {
	let rawValue: UInt32 // big-endian
	
	public var keyboard: Keyboard {
		.init(rawValue: UInt8((rawValue & 0xFF000000) >> 24))!
	}
	public var navigation: Navigation {
		.init(rawValue: UInt8((rawValue & 0x00FF0000) >> 16))!
	}
	public var navHidden: Navhidden {
		.init(rawValue: UInt8((rawValue & 0x00000c00) >> 10))!
	}
	public var keysHidden: Keyshidden {
		.init(rawValue: UInt8((rawValue & 0x00000300) >> 8))!
	}
	public var input: UInt32 {
		UInt32((rawValue & 0xFFFFFF00) >> 8)
	}
	public var grammaticalInflection: GrammaticalGender {
		.init(rawValue: UInt8(rawValue & 0x00000003))!
	}
	
	public enum Keyboard: UInt8 {
		case any = 0
		case NoKeys = 1
		case Qwerty = 2
		case Key12 = 3
	}
	
	public enum Navigation: UInt8 {
		case any = 0
		case NoNav = 1
		case Dpad = 2
		case Trackball = 3
		case Wheel = 4
	}
	
	public enum Navhidden: UInt8 {
		case any = 0
		case No = 1
		case Yes = 2
	}
	
	public enum Keyshidden: UInt8 {
		case any = 0
		case No = 1
		case Yes = 2
		case Soft = 3
	}
	
	public enum GrammaticalGender: UInt8 {
		case any = 0
		case Neuter = 1
		case Feminine = 2
		case Masculine = 3
	}
}


// Mark: - TblTypeConfigScreenSize

/// screenWidth (UInt16), screenHeight (UInt16)
public struct TblTypeConfigScreenSize {
	/// `0` means any
	public let screenWidth: UInt16
	/// `0` means any
	public let screenHeight: UInt16
}


// Mark: - TblTypeConfigVersionSDK

/// sdkVersion (UInt16), minorVersion (UInt16)
public struct TblTypeConfigVersionSDK {
	/// `0` means any
	public let sdkVersion: UInt16
	/// `0` means any.  For now minorVersion must always be 0!!!  Its meaning is currently undefined.
	public let minorVersion: UInt16
}


// Mark: - TblTypeConfigScreenConfig

/// screenLayout (UInt8), uiMode (UInt8), smallestScreenWidthDp (UInt16)
public struct TblTypeConfigScreenConfig {
	/// direction, long, size
	let screenLayout: UInt8
	/// night, type
	let uiMode: UInt8
	/// `0` means any
	public let smallestScreenWidthDp: UInt16
	
	/// screenLayout bits for layout direction.
	public var screenLayoutDirection: LayoutDir {
		.init(rawValue: (screenLayout & 0xC0) >> 6)!
	}
	/// screenLayout bits for wide/long screen variation.
	public var screenLayoutLong: LayoutLong {
		.init(rawValue: (screenLayout & 0x30) >> 4)!
	}
	/// screenLayout bits for screen size class.
	public var screenLayoutSize: LayoutSize {
		.init(rawValue: (screenLayout & 0x0F))!
	}
	/// uiMode bits for the night switch.
	public var uiModeNight: UIModeNight {
		.init(rawValue: (uiMode & 0x30) >> 4)!
	}
	/// uiMode bits for the mode type.
	public var uiModeType: UIModeType {
		.init(rawValue: (uiMode & 0x0F))!
	}
	
	public enum LayoutDir: UInt8 {
		case any = 0
		case LTR = 1
		case RTL = 2
	}
	
	public enum LayoutLong: UInt8 {
		case any = 0
		case No = 1
		case Yes = 2
	}
	
	public enum LayoutSize: UInt8 {
		case any = 0
		case Small = 1
		case Normal = 2
		case Large = 3
		case Xlarge = 4
	}
	
	public enum UIModeNight: UInt8 {
		case any = 0
		case No = 1
		case Yes = 2
	}
	
	public enum UIModeType: UInt8 {
		case any = 0
		case Normal = 1
		case Desk = 2
		case Car = 3
		case Television = 4
		case Appliance = 5
		case Watch = 6
		case VrHeadset = 7
	}
}


// Mark: - TblTypeConfigScreenSizeDp

public struct TblTypeConfigScreenSizeDp {
	/// `0` means any
	public let screenWidthDp: UInt16
	/// `0` means any
	public let screenHeightDp: UInt16
}


// MARK: - TblTypeConfigScreenConfig2

/// screenLayout2 (UInt8), colorMode (UInt8), screenConfigPad2 (UInt16)
public struct TblTypeConfigScreenConfig2 {
	/// Contains round/notround qualifier.
	let screenLayout2: UInt8
	/// Wide-gamut, HDR, etc.
	let colorMode: UInt8
	/// Reserved padding.
	let screenConfigPad2: UInt16
	
	public var screenLayoutRound: LayoutRound { .init(rawValue: (screenLayout2 & 0x03))! }
	public var colorModeHDR: ColorModeHDR { .init(rawValue: (colorMode & 0x0c) >> 2)! }
	public var colorModeWideGamut: ColorModeWideColorGamut { .init(rawValue: (colorMode & 0x03))! }
	
	/// screenLayout2 bits for round/notround.
	public enum LayoutRound: UInt8 {
		case any = 0
		case No = 1
		case Yes = 2
	}
	
	/// colorMode bits for HDR/LDR.
	public enum ColorModeHDR: UInt8 {
		case any = 0
		case No = 1
		case Yes = 2
	}
	
	/// colorMode bits for wide-color gamut/narrow-color gamut.
	public enum ColorModeWideColorGamut: UInt8 {
		case any = 0
		case No = 1
		case Yes = 2
	}
}
