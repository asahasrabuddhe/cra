import CraCore
import UIKit

/// The Mac's spaces the phone's tabs came from (Discussion #929).
extension BrowserViewController {
    /// The Mac's space `page`'s tab came from, which a tab opened from it takes on.
    func space(of page: WebPage) -> UUID? { store.tabs.first { $0.id == page.tabID }?.space }
}
