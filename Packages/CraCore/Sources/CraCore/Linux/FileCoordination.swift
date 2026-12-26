#if !canImport(Darwin)
import Foundation

/// `NSFileCoordinator`, which Foundation on Linux doesn't have. It runs the block at once: the iPhone's share
/// extension is the only other writer `MobileShareInbox` coordinates with, and there is none on Linux.
final class NSFileCoordinator {
    struct WritingOptions: OptionSet {
        let rawValue: Int
    }

    func coordinate(writingItemAt url: URL, options: WritingOptions, error: inout NSError?, byAccessor write: (URL) -> Void) {
        write(url)
    }
}
#endif
