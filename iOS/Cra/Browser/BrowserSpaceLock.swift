import CraCore
import UIKit

/// The Mac's locked spaces on the phone (Discussion #929, not in Arc Search): `MobileSpaceLock` decides, this puts it on
/// screen.
extension BrowserViewController {
    var spaceLock: MobileSpaceLock { store.spaceLock }

    /// The tab on screen, as the store has it.
    private var shownTab: MobileTab? { shownPage.flatMap { page in store.tabs.first { $0.id == page.tabID } } }

    /// The Mac's space `page`'s tab came from, which a tab opened from it takes on.
    func space(of page: WebPage) -> UUID? { store.tabs.first { $0.id == page.tabID }?.space }

    // MARK: When it locks

    /// `-CraSpaceLockSpeed <n>`: the lock's clock runs n times as fast, so a UI test needn't wait out the 15 minutes.
    private static let lockSpeed = LaunchOptions.value("CraSpaceLockSpeed").flatMap(Double.init) ?? 1
    private static let launchedAt = Date()
    private var lockNow: Date {
        Self.lockSpeed == 1 ? Date() : Self.launchedAt.addingTimeInterval(Date().timeIntervalSince(Self.launchedAt) * Self.lockSpeed)
    }

    /// The Spaces sheet's space, or the one the page on screen came from; the search and the tab switcher are neither.
    private var placeOnScreen: MobileSpaceLock.Place {
        if let space = spacesModel?.selected { return .space(space) }
        guard !isSearching, switcher == nil, let space = shownTab?.space else { return .elsewhere }
        return .space(space)
    }

    /// Something else came on screen: another space locks the open one, anywhere else starts its 15 minutes.
    func noteSpaceOnScreen() {
        changeSpaceLock { $0.go(to: placeOnScreen, at: lockNow) }
    }

    func changeSpaceLock(_ change: (inout MobileSpaceLock) -> Void) {
        let before = spaceLock.locked
        change(&store.spaceLock)
        spaceLockTimer?.invalidate()
        spaceLockTimer = spaceLock.nextLock.map { due in
            Timer.scheduledTimer(withTimeInterval: max(0.05, due.timeIntervalSince(lockNow) / Self.lockSpeed), repeats: false) { [weak self] _ in
                guard let self else { return }
                changeSpaceLock { $0.lockAway(at: self.lockNow) }
            }
        }
        if spaceLock.locked != before { spaceLockChanged() }
    }

    func unlockSpace(_ id: UUID) {
        SpaceUnlock.ask(spaceName(id).map { L10n.tr("Unlock “\($0)”") } ?? L10n.tr("Unlock")) { [weak self] in
            guard let self else { return }
            changeSpaceLock { $0.unlock(id, at: self.lockNow) }
            noteSpaceOnScreen()
        }
    }

    private func spaceName(_ id: UUID) -> String? { SyncedSidebar.mac?.document.spaces.first { $0.id == id }?.title }

    /// A space locked or opened: what is on screen is drawn again.
    private func spaceLockChanged() {
        refreshTabStack(animated: false)
        spacesModel?.refresh()
        refreshMenu()
    }

    /// Cra went to the background: every space locks.
    func lockSpacesForBackground() {
        changeSpaceLock { $0.leaveApp() }
    }
}
