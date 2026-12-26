import CraCore
import Foundation
import LocalAuthentication

/// iOS's own Face ID or Touch ID prompt for a locked space (Discussion #929). `deviceOwnerAuthentication` takes the
/// passcode wherever Face ID is missing, off, locked out or fails, so nobody is kept out by a sensor. Cra never sees it.
enum SpaceUnlock {
    /// `-CraSpaceLockAnswer yes|no|noPasscode`: what a UI test answers in place of a person; `no,yes` answers the first
    /// prompt no and the rest yes. Only with a data folder of the test's own.
    private enum TestAnswer: String { case yes, no, noPasscode }
    private static var testAnswers: [TestAnswer] = LaunchOptions.value("CraDataDir") == nil ? []
        : (LaunchOptions.value("CraSpaceLockAnswer") ?? "").split(separator: ",").compactMap { TestAnswer(rawValue: String($0)) }

    /// The prompt on screen: a second tap on Unlock doesn't stack another.
    private static var asking: LAContext?

    private static func check() -> SpaceLock.Check {
        switch testAnswers.first {
        case .noPasscode: return .noPassword
        case .yes, .no: return .canAsk
        case nil: break
        }
        var error: NSError?
        if LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) { return .canAsk }
        return error?.domain == LAError.errorDomain && error?.code == LAError.passcodeNotSet.rawValue ? .noPassword : .failed
    }

    /// `opened` runs when the person proved it's them, and at once on a phone with no passcode to ask for.
    static func ask(_ reason: String, opened: @escaping () -> Void) {
        if SpaceLock.opensUnasked(check()) { return opened() }
        if let answer = testAnswers.first {
            if testAnswers.count > 1 { testAnswers.removeFirst() }
            if answer == .yes { opened() }
            return
        }
        guard asking == nil else { return }
        let context = LAContext()
        asking = context
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { passed, _ in
            DispatchQueue.main.async {
                asking = nil
                if passed { opened() }
            }
        }
    }
}
