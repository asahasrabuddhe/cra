import Foundation

/// A folder entry that `readdir` returned.
public enum DirectoryEntry {
    /// The entry's name, read as far as its length and no further. readdir packs entries only as long as their names, so
    /// `d_name` is rarely its declared 1024 bytes: copying it whole read past the last entry of readdir's buffer, which
    /// crashed when that buffer ended at the end of mapped memory.
    public static func name(_ entry: UnsafePointer<dirent>) -> String {
        let start = UnsafeRawPointer(entry) + MemoryLayout<dirent>.offset(of: \dirent.d_name)!
        #if canImport(Darwin)
        let length = Int(entry.pointee.d_namlen)
        #else
        // Linux's dirent has no d_namlen: the name ends at its NUL, inside the entry's own d_reclen bytes.
        let length = strlen(start.assumingMemoryBound(to: CChar.self))
        #endif
        let bytes = UnsafeRawBufferPointer(start: start, count: length)
        return String(decoding: bytes, as: UTF8.self)
    }
}
