import Foundation

struct ProjectSchedule: Codable { let activities: [ScheduleActivity] }
struct ScheduleActivity: Codable, Identifiable {
    let id: String
    let activityId: String
    let name: String
    let status: String
    let percentComplete: Double
    var plannedStart: String?
    var plannedFinish: String?
    var actualStart: String?
    var actualFinish: String?
    var isCritical: Bool?
    var wbs: NamedRecord?
    var linkedTask: NamedRecord?
    var linkedMilestone: NamedRecord?
}

/// Gregorian calendar days in UTC: DST and device time zones must not change bar lengths.
enum TimelineDay {
    static var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(secondsFromGMT: 0)!; return c }
    static func parse(_ value: String?) -> Date? {
        guard let value, value.count >= 10 else { return nil }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.calendar = calendar; f.timeZone = calendar.timeZone; f.dateFormat = "yyyy-MM-dd"; f.isLenient = false
        let text = String(value.prefix(10))
        guard let date = f.date(from: text), f.string(from: date) == text else { return nil }
        return date
    }
    static var today: Date { parse(CalendarDay.today)! }
    static func adding(_ days: Int, to date: Date) -> Date { calendar.date(byAdding: .day, value: days, to: date)! }
    static func distance(_ from: Date, _ to: Date) -> Int { calendar.dateComponents([.day], from: from, to: to).day ?? 0 }
    static func label(_ date: Date, format: String = "MMM d") -> String { let f = DateFormatter(); f.calendar = calendar; f.timeZone = calendar.timeZone; f.dateFormat = format; return f.string(from: date) }
}

enum TimelineScale: String, CaseIterable { case weeks = "Weeks", months = "Months", year = "Year"
    var days: Int { switch self { case .weeks: return 42; case .months: return 126; case .year: return 366 } }
    var dayWidth: Double { switch self { case .weeks: return 28; case .months: return 12; case .year: return 5 } }
    var tickDays: Int { switch self { case .weeks: return 7; case .months: return 14; case .year: return 60 } }
}
struct TimelineEntry: Identifiable {
    enum Kind: String { case project = "Project", activity = "Schedule", task = "Task due", milestone = "Milestone" }
    let id: String
    let title: String
    let status: String
    let kind: Kind
    let start: Date?
    let finish: Date?
    var activity: ScheduleActivity?
    var task: ProjectTask?
    var milestone: ProjectMilestone?
    var scheduled: Bool { guard let start, let finish else { return false }; return finish >= start }
    var dateSummary: String {
        guard scheduled, let start, let finish else { return "Dates not set or invalid" }
        if kind == .task { return "Due \(TimelineDay.label(finish, format: "MMM d, yyyy"))" }
        if start == finish { return TimelineDay.label(start, format: "MMM d, yyyy") }
        return "\(TimelineDay.label(start, format: "MMM d, yyyy")) – \(TimelineDay.label(finish, format: "MMM d, yyyy"))"
    }
    /// Half-open day coordinates, clipped to the window. An inclusive one-day bar occupies one day.
    func interval(in window: Date, days: Int) -> (start: Int, length: Int)? {
        guard scheduled, let start, let finish else { return nil }
        let lower = max(0, TimelineDay.distance(window, start))
        let upper = min(days, TimelineDay.distance(window, finish) + 1)
        return upper > lower ? (lower, upper - lower) : nil
    }
    static func build(project: Project, tasks: [ProjectTask], milestones: [ProjectMilestone], activities: [ScheduleActivity]) -> [TimelineEntry] {
        var rows = [TimelineEntry(id: "project-\(project.id)", title: project.title, status: project.status, kind: .project, start: TimelineDay.parse(project.startDate), finish: TimelineDay.parse(project.endDate))]
        rows += activities.map { TimelineEntry(id: "activity-\($0.id)", title: $0.name, status: $0.status, kind: .activity, start: TimelineDay.parse($0.plannedStart), finish: TimelineDay.parse($0.plannedFinish), activity: $0) }
        rows += tasks.map { TimelineEntry(id: "task-\($0.id)", title: $0.title, status: $0.status, kind: .task, start: TimelineDay.parse($0.dueDate), finish: TimelineDay.parse($0.dueDate), task: $0) }
        rows += milestones.map { TimelineEntry(id: "milestone-\($0.id)", title: $0.title, status: $0.status, kind: .milestone, start: TimelineDay.parse($0.targetDate), finish: TimelineDay.parse($0.targetDate), milestone: $0) }
        return rows
    }
}
