import Foundation

/// The Mac's locked spaces on the phone (Discussion #929, not in Arc Search): which are locked now, when one locks again
/// and what stays hidden meanwhile. The lock comes with the Mac's sidebar (`Space.locked`); the phone can't add or remove
/// one. It hides a space from someone holding the phone and encrypts nothing.
public struct MobileSpaceLock: Equatable, Sendable {
    /// What is on screen, as far as the lock cares.
    public enum Place: Equatable, Sendable {
        /// A space in the Spaces sheet, or a tab that came from it.
        case space(UUID)
        /// The search, the tab switcher, or a tab that came from no space.
        case elsewhere
    }

    private var session = SpaceLockSession()
    /// The spaces with a lock, open or not, as the Mac's sidebar last said.
    public private(set) var withLock: Set<UUID>

    public init(withLock: Set<UUID> = []) { self.withLock = withLock }

    /// The ones that are locked now.
    public var locked: Set<UUID> { withLock.subtracting(session.open) }

    // MARK: When

    /// The Mac's sidebar was read. A lock added on the Mac holds at once; one removed there lets go.
    public mutating func read(_ document: SidebarDocument) {
        withLock = Set(document.spaces.filter(\.isLockable).map(\.id))
        for id in session.open.subtracting(withLock) { session.lock(id) }
    }

    /// Something else is on screen. Another space there locks the open ones at once; anywhere else they have
    /// `SpaceLockSession.awayLimit`.
    public mutating func go(to place: Place, at now: Date) {
        switch place {
        case .space(let id):
            for open in session.open where open != id { session.lock(open) }
            session.bringToFront(id, at: now)
        case .elsewhere:
            session.bringToFront(nil, at: now)
        }
    }

    /// Face ID, Touch ID or the passcode said it's them.
    public mutating func unlock(_ id: UUID, at now: Date) {
        guard withLock.contains(id) else { return }
        session.unlock(id, at: now)
    }

    /// Cra went to the background.
    public mutating func leaveApp() { session.lockAll() }

    /// Locks what has been away too long.
    public mutating func lockAway(at now: Date) { session.lockAway(at: now) }

    /// When the next one is due to lock, nil when none is away.
    public var nextLock: Date? { session.nextLock }
}
