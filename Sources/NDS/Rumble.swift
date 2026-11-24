//===----------------------------------------------------------------------===//
// Rumble.swift -- the Slot-2 rumble pak.
//===----------------------------------------------------------------------===//

public enum Rumble {
    /// Whether a rumble pak is inserted in Slot-2 (`rumbleIsInserted`).
    #if BLOCKSDS
    @inline(__always) public static var isInserted: Bool { isRumbleInserted() }
    #else
    @inline(__always) public static var isInserted: Bool { rumbleIsInserted() }
    #endif
    /// Set the rumble motor on or off (`rumbleSet`).
    #if BLOCKSDS
    @inline(__always) public static func set(_ on: Bool) { setRumble(on ? rumbleGetMaxRawStrength() : 0) }
    #else
    @inline(__always) public static func set(_ on: Bool) { rumbleSet(on) }
    #endif
}
