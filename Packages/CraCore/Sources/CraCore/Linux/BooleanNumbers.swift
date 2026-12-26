#if !canImport(Darwin)
import Foundation

// CraCore tells a JSON or plist boolean from a number with `CFGetTypeID(number) == CFBooleanGetTypeID()`: Foundation
// bridges both to `NSNumber`. Swift on Linux doesn't expose those two functions, but its booleans are the two shared
// `NSNumber(value: true)` and `NSNumber(value: false)` objects, so the same question is an identity check there.
// These keep the call sites as they are.

func CFBooleanGetTypeID() -> UInt { 1 }

func CFGetTypeID(_ value: Any) -> UInt {
    guard let number = value as? NSNumber else { return 0 }
    return number === NSNumber(value: true) || number === NSNumber(value: false) ? 1 : 0
}

/// `CFNumberIsFloatType` for an `NSNumber`, which doesn't pass as a `CFNumber` on Linux.
func CFNumberIsFloatType(_ number: NSNumber) -> Bool {
    let type = String(cString: number.objCType)
    return type == "d" || type == "f"
}

/// `autoreleasepool`, which only means something where Objective-C runs: it calls the block.
public func autoreleasepool<Result>(invoking body: () throws -> Result) rethrows -> Result { try body() }
#endif
