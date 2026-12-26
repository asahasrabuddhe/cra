#if !canImport(Darwin)
import Foundation

/// `RelativeDateTimeFormatter`, which Foundation on Linux doesn't have. This one writes English only ("3 minutes
/// ago", "yesterday"): other languages need ICU's relative formatter and are open work for the Linux build.
public final class RelativeDateTimeFormatter {
    public enum UnitsStyle { case full, spellOut, short, abbreviated }
    public enum DateTimeStyle { case numeric, named }

    public var locale: Locale = .current
    public var calendar: Calendar = .current
    public var unitsStyle: UnitsStyle = .full
    public var dateTimeStyle: DateTimeStyle = .numeric

    public init() {}

    public func localizedString(for date: Date, relativeTo reference: Date) -> String {
        localizedString(fromTimeInterval: date.timeIntervalSince(reference))
    }

    /// The largest unit `components` sets, as its own count: "3 days ago" for day -3.
    public func localizedString(from components: DateComponents) -> String {
        let units: [(Int?, Double)] = [(components.year, 365 * 86_400), (components.month, 30 * 86_400),
                                       (components.weekOfMonth ?? components.weekOfYear, 7 * 86_400),
                                       (components.day, 86_400), (components.hour, 3600), (components.minute, 60),
                                       (components.second, 1)]
        guard let (count, size) = units.first(where: { ($0.0 ?? 0) != 0 }), let count else {
            return localizedString(fromTimeInterval: 0)
        }
        return localizedString(fromTimeInterval: Double(count) * size)
    }

    public func localizedString(fromTimeInterval interval: TimeInterval) -> String {
        let seconds = abs(interval)
        let steps: [(limit: Double, size: Double, name: String)] = [
            (60, 1, "second"), (3600, 60, "minute"), (86_400, 3600, "hour"), (7 * 86_400, 86_400, "day"),
            (30 * 86_400, 7 * 86_400, "week"), (365 * 86_400, 30 * 86_400, "month"), (.infinity, 365 * 86_400, "year"),
        ]
        let step = steps.first { seconds < $0.limit }!
        let count = Int(seconds / step.size)
        if dateTimeStyle == .named {
            if count == 0 { return step.name == "second" ? "now" : "this \(step.name)" }
            if count == 1, step.name == "day" { return interval < 0 ? "yesterday" : "tomorrow" }
            if count == 1, ["week", "month", "year"].contains(step.name) {
                return interval < 0 ? "last \(step.name)" : "next \(step.name)"
            }
        }
        let unit = count == 1 ? step.name : step.name + "s"
        return interval <= 0 ? "\(count) \(unit) ago" : "in \(count) \(unit)"
    }
}
#endif
