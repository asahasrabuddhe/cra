#if !canImport(os)
import Foundation

/// `OSAllocatedUnfairLock` for systems without Apple's `os` module: the same two calls CraCore uses, on an `NSLock`.
struct OSAllocatedUnfairLock<State>: @unchecked Sendable {
    private final class Storage {
        var state: State
        let lock = NSLock()
        init(_ state: State) { self.state = state }
    }

    private let storage: Storage

    init(initialState: State) { storage = Storage(initialState) }

    func withLock<R>(_ body: (inout State) throws -> R) rethrows -> R {
        storage.lock.lock()
        defer { storage.lock.unlock() }
        return try body(&storage.state)
    }
}
#endif
