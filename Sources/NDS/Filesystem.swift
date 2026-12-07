//===----------------------------------------------------------------------===//
// Filesystem.swift -- libfat (SD / flashcart) and NitroFS access.
//
// libfat is variadic-stdio heavy, so the shim provides fixed-arity helpers:
// mount the default filesystem, then write a buffer to a file.
//===----------------------------------------------------------------------===//

public enum Filesystem {
    /// Mount the default filesystem (SD card / flashcart). Returns true on
    /// success (`nds_fat_init` -> `fatInitDefault`).
    @discardableResult
    @inline(__always) public static func initialize() -> Bool { nds_fat_init() != 0 }

    /// Write `data` (of `length` bytes) to a file, replacing it. Returns true on
    /// success (`nds_write_file`, libfat-backed stdio).
    @discardableResult
    @inline(__always)
    public static func write(_ data: UnsafeRawPointer, length: UInt32, to path: UnsafePointer<CChar>) -> Bool {
        nds_write_file(path, data, length) != 0
    }

    /// The size of a file in bytes, or nil if the file can't be opened
    /// (`nds_file_size`, stdio).
    @inline(__always)
    public static func size(of path: UnsafePointer<CChar>) -> Int? {
        let size = nds_file_size(path)
        return size < 0 ? nil : Int(size)
    }

    /// Read at most `capacity` bytes from the start of a file. Returns the
    /// number of bytes read, or nil if the file can't be opened
    /// (`nds_read_file`, stdio).
    @inline(__always)
    public static func read(_ path: UnsafePointer<CChar>, into buffer: UnsafeMutableRawPointer, capacity: Int) -> Int? {
        let count = nds_read_file(path, buffer, UInt32(capacity))
        return count < 0 ? nil : Int(count)
    }

    /// Read a line from stdin (the on-screen keyboard), stripping the newline.
    /// Returns the length, or -1 on EOF (`nds_read_line`).
    @inline(__always)
    public static func readLine(into buffer: UnsafeMutablePointer<CChar>, size: Int32) -> Int32 {
        nds_read_line(buffer, size)
    }
}

/// The read-only file system inside the .nds file. ndstool puts a folder into
/// the ROM with its `-d` option (NITROFSDIR in the makefile).
public enum NitroFS {
    /// Mount the file system. After this, `Filesystem.read` opens its files
    /// with a path such as "/name.bin". Returns true on success
    /// (`nds_nitrofs_init` -> `nitroFSInit`). BlocksDS only.
    @discardableResult
    @inline(__always) public static func initialize() -> Bool { nds_nitrofs_init() != 0 }
}
