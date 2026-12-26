import CraCore
import Foundation
import Testing

/// The Mac's locked spaces on the phone (Discussion #929).
struct MobileSpaceLockTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func tab(_ name: String, space: UUID? = nil, incognito: Bool = false) -> MobileTab {
        MobileTab(url: "https://\(name).example/", title: name, lastActive: now, isIncognito: incognito, space: space)
    }

    @Test(.bug("https://github.com/crabrowser/cra/issues/929")) func aTabsSpaceIsSaved() throws {
        let space = UUID()
        var document = MobileTabsDocument(tabs: [tab("a", space: space), tab("b"), tab("c", space: space, incognito: true)])
        document.archive(document.tabs[0].id)
        let saved = try JSONDecoder().decode(MobileTabsDocument.self, from: JSONEncoder().encode(document.forDisk))
        #expect(saved.archived.map(\.space) == [space] && saved.tabs.map(\.space) == [nil])
        document.restore(document.archived[0].id, now: now)
        #expect(document.selectedTab?.space == space)
    }

    /// A `tabs.json` from before, and one whose new values a later build changed, both open with their tabs.
    @Test(.bug("https://github.com/crabrowser/cra/issues/929")) func olderAndNewerTabFilesOpen() throws {
        let id = UUID().uuidString
        for extra in ["", #","space":5"#] {
            let tab = #"{"id":"\#(id)","url":"https://a.example/","lastActive":0\#(extra)}"#
            let json = #"{"tabs":[\#(tab)],"archived":[]}"#
            let document = try JSONDecoder().decode(MobileTabsDocument.self, from: Data(json.utf8))
            #expect(document.tabs.count == 1 && document.tabs[0].space == nil)
        }
    }
}
