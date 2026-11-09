import SwiftUI

struct ProjectGanttView: View {
    let projectId: String
    @EnvironmentObject private var session: SessionStore
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var textSize
    @ScaledMetric(relativeTo: .body) private var rowHeight: CGFloat = 88
    @State private var entries: [TimelineEntry] = []
    @State private var project: Project?
    @State private var scale: TimelineScale = .weeks
    @State private var window = TimelineDay.today
    @State private var selected: TimelineEntry?
    @State private var error: String?
    @State private var scheduleError: String?
    @State private var loaded = false
    @State private var loading = false
    @State private var openOnly = false
    private var filtered: [TimelineEntry] { entries.filter { !openOnly || ($0.status != "COMPLETED" && $0.status != "CANCELLED") } }
    private var scheduled: [TimelineEntry] { filtered.filter(\.scheduled) }
    private var unscheduled: [TimelineEntry] { filtered.filter { !$0.scheduled } }
    private var labelWidth: CGFloat { sizeClass == .regular ? 220 : 146 }
    private var width: CGFloat { Double(scale.days) * scale.dayWidth }
    var body: some View {
        VStack(spacing: 0) {
            controls
            if loading && !loaded { ProgressView("Loading timeline…").frame(maxWidth: .infinity, maxHeight: .infinity) }
            else {
                ScrollView(.vertical) {
                    VStack(alignment: .leading, spacing: 16) {
                        if let error { ErrorNotice(message: error) { Task { await load() } }.padding(.horizontal) }
                        if let scheduleError { ErrorNotice(message: scheduleError) { Task { await load() } }.padding(.horizontal) }
                        if loaded {
                            if session.isDemo { Text("Demo timeline · sample data").font(.caption).foregroundStyle(.secondary).padding(.horizontal) }
                            Text(textSize.isAccessibilitySize ? "Tap a work item for details." : "Swipe dates sideways. Tap a work item for details.").font(.caption).foregroundStyle(.secondary).padding(.horizontal)
                            if !scheduled.isEmpty { if textSize.isAccessibilitySize { accessibleChart } else { chart } }
                            else { ContentUnavailableView("No dated items", systemImage: "calendar", description: Text("Set project dates, task due dates or milestone targets to see them on the timeline.")) }
                            if !unscheduled.isEmpty {
                                VStack(alignment: .leading, spacing: 0) {
                                    Text("Unscheduled (\(unscheduled.count))").font(.headline).padding(.vertical, 12)
                                    ForEach(unscheduled) { entry in
                                        Button { selected = entry } label: {
                                            HStack { VStack(alignment: .leading, spacing: 6) { Text(entry.title).foregroundStyle(.primary); Text(entry.kind.rawValue).font(.caption).foregroundStyle(.secondary) }; Spacer(); Image(systemName: "chevron.right") }.padding(.vertical, 12)
                                        }.accessibilityIdentifier("gantt.unscheduled.\(entry.id)")
                                        Divider()
                                    }
                                }.padding(.horizontal)
                            }
                            Text("Bars show planned dates. Circles mark task due dates; diamonds mark milestones. Solid fill shows reported progress; red bars mark critical work. The dashed line marks today.").font(.footnote).foregroundStyle(.secondary).padding(.horizontal).padding(.bottom, 20)
                        }
                    }.padding(.top, 12)
                }.refreshable { await load() }
            }
        }.background(Color(uiColor: .systemGroupedBackground)).navigationTitle("Gantt chart").navigationBarTitleDisplayMode(.inline)
            .toolbar { Menu { Toggle("Open items only", isOn: $openOnly); Button("First scheduled date") { jumpToStart() } } label: { Image(systemName: openOnly ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle") }.accessibilityLabel("Timeline options") }
            .task(id: session.revision) { await load() }
            .sheet(item: $selected) { entry in TimelineEntryDetails(entry: entry, project: project, projectId: projectId) }
    }
    private var controls: some View {
        VStack(spacing: 8) {
            Picker("Time scale", selection: $scale) { ForEach(TimelineScale.allCases, id: \.self) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented).accessibilityIdentifier("gantt.scale")
            HStack {
                Button { shift(-scale.days) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }.accessibilityLabel("Previous period")
                Text("\(TimelineDay.label(window, format: "MMM d, yyyy")) – \(TimelineDay.label(TimelineDay.adding(scale.days - 1, to: window), format: "MMM d, yyyy"))").font(.caption).multilineTextAlignment(.center).frame(maxWidth: .infinity).accessibilityIdentifier("gantt.range")
                Button { shift(scale.days) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 44) }.accessibilityLabel("Next period")
                Button("Today") { window = TimelineDay.adding(-3, to: TimelineDay.today) }.font(.subheadline).frame(minHeight: 44).accessibilityIdentifier("gantt.today")
            }
        }.padding(.horizontal).padding(.top, 8).background(.background)
    }
    private var accessibleChart: some View {
        VStack(spacing: 20) {
            ForEach(scheduled) { entry in
                VStack(alignment: .leading, spacing: 8) {
                    Button { selected = entry } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(entry.title).font(.headline).fixedSize(horizontal: false, vertical: true)
                            Text("\(entry.kind.rawValue) · \(statusText(entry.status))").font(.caption).foregroundStyle(.secondary)
                            Text(entry.dateSummary).font(.caption).foregroundStyle(.secondary)
                        }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                    }.buttonStyle(.plain).accessibilityIdentifier("gantt.row.\(entry.id)").accessibilityHint("Show details")
                    GeometryReader { proxy in timelineRow(entry, unitWidth: proxy.size.width / Double(scale.days), height: 44) }.frame(height: 44).accessibilityHidden(true)
                }
            }
        }.padding(.horizontal)
    }
    private func shortDates(_ entry: TimelineEntry) -> String {
        guard let start = entry.start, let finish = entry.finish else { return "Dates not set" }
        if start == finish { return TimelineDay.label(start) }
        return "\(TimelineDay.label(start)) – \(TimelineDay.label(finish))"
    }
    private var chart: some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(spacing: 0) {
                Text("Work item").font(.caption.weight(.semibold)).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).frame(height: 44)
                ForEach(scheduled) { entry in
                    Button { selected = entry } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(entry.title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary).lineLimit(2)
                            Text("\(entry.kind.rawValue) · \(statusText(entry.status))").font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                            Text(shortDates(entry)).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                        }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).padding(.horizontal, 12)
                    }.buttonStyle(.plain).frame(height: rowHeight).overlay(alignment: .bottom) { Divider() }
                        .accessibilityLabel("\(entry.title), \(entry.kind.rawValue), \(statusText(entry.status)), \(entry.dateSummary)")
                        .accessibilityHint("Show details").accessibilityIdentifier("gantt.row.\(entry.id)")
                }
            }.frame(width: labelWidth).background(.background)
            ScrollView(.horizontal) {
                VStack(spacing: 0) {
                    ZStack(alignment: .topLeading) {
                        ForEach(Array(stride(from: 0, to: scale.days, by: scale.tickDays)), id: \.self) { day in
                            Text(TimelineDay.label(TimelineDay.adding(day, to: window))).font(.caption2).foregroundStyle(.secondary).offset(x: CGFloat(day) * scale.dayWidth + 4, y: 12)
                        }
                    }.frame(width: width, height: 44, alignment: .topLeading).background(.background)
                    ForEach(scheduled) { entry in timelineRow(entry) }
                }.frame(width: width)
            }.frame(height: 44 + rowHeight * CGFloat(scheduled.count)).id("\(window.timeIntervalSince1970)-\(scale.rawValue)").accessibilityIdentifier("gantt.timeline")
        }.background(.background)
    }
    private func timelineRow(_ entry: TimelineEntry, unitWidth: CGFloat? = nil, height: CGFloat? = nil) -> some View {
        let dayWidth: CGFloat = unitWidth ?? CGFloat(scale.dayWidth)
        let chartWidth = CGFloat(scale.days) * dayWidth
        return ZStack(alignment: .leading) {
            Canvas { context, size in
                for day in stride(from: 0, to: scale.days, by: scale.tickDays) {
                    let x = CGFloat(day) * dayWidth
                    var line = Path(); line.move(to: CGPoint(x: x, y: 0)); line.addLine(to: CGPoint(x: x, y: size.height))
                    context.stroke(line, with: .color(.secondary.opacity(0.2)), lineWidth: 1)
                }
                let today = TimelineDay.distance(window, TimelineDay.today)
                if (0..<scale.days).contains(today) {
                    let x = (CGFloat(today) + 0.5) * dayWidth
                    var line = Path(); line.move(to: CGPoint(x: x, y: 0)); line.addLine(to: CGPoint(x: x, y: size.height))
                    context.stroke(line, with: .color(.orange), style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
                }
            }.accessibilityHidden(true)
            if let interval = entry.interval(in: window, days: scale.days) {
                let marker = entry.kind == .task || entry.kind == .milestone
                Button { selected = entry } label: {
                    if marker {
                        Image(systemName: entry.kind == .milestone ? "diamond.fill" : "circle.fill").font(.system(size: 16)).foregroundStyle(tint(entry)).frame(width: 44, height: 44)
                    } else {
                        RoundedRectangle(cornerRadius: 5).fill(tint(entry).opacity(0.2))
                            .overlay(alignment: .leading) { RoundedRectangle(cornerRadius: 5).fill(tint(entry)).frame(width: max(0, progressWidth(entry, interval: interval, dayWidth: dayWidth))) }
                            .overlay { RoundedRectangle(cornerRadius: 5).stroke(tint(entry), lineWidth: 1) }
                            .frame(width: max(3, CGFloat(interval.length) * dayWidth), height: 22).frame(height: 44)
                    }
                }.buttonStyle(.plain).offset(x: marker ? CGFloat(interval.start) * dayWidth + dayWidth / 2 - 22 : CGFloat(interval.start) * dayWidth)
                    .accessibilityHidden(true)
            }
        }.frame(width: chartWidth, height: height ?? rowHeight).overlay(alignment: .bottom) { Divider() }
    }
    private func progressWidth(_ entry: TimelineEntry, interval: (start: Int, length: Int), dayWidth: CGFloat) -> CGFloat {
        guard let start = entry.start, let finish = entry.finish else { return 0 }
        let progressEnd = Double(TimelineDay.distance(window, start)) + Double(TimelineDay.distance(start, finish) + 1) * progress(entry)
        return max(0, min(Double(interval.length), progressEnd - Double(interval.start))) * dayWidth
    }
    private func progress(_ entry: TimelineEntry) -> Double { if let value = entry.activity?.percentComplete { return min(1, max(0, value / 100)) }; return entry.status == "COMPLETED" ? 1 : 0 }
    private func tint(_ entry: TimelineEntry) -> Color { if entry.status == "COMPLETED" { return .green }; if entry.activity?.isCritical == true || entry.status == "OVERDUE" { return .red }; return .blue }
    private func statusText(_ value: String) -> String { value == "TODO" ? "To do" : displayName(value) }
    private func shift(_ days: Int) { window = TimelineDay.adding(days, to: window) }
    private func jumpToStart() { if let start = entries.filter(\.scheduled).compactMap(\.start).min() { window = TimelineDay.adding(-3, to: start) } }
    private func load() async {
        guard !loading else { return }; loading = true; error = nil; scheduleError = nil
        do {
            async let p: Project = session.api.request("api/project/\(projectId)")
            async let tasks: [ProjectTask] = session.api.request("api/project/\(projectId)/tasks")
            async let milestones: [ProjectMilestone] = session.api.request("api/project/\(projectId)/milestones")
            async let schedule = loadSchedule()
            let (project, taskRows, milestoneRows, activities) = try await (p, tasks, milestones, schedule)
            try Task.checkCancellation()
            self.project = project
            entries = TimelineEntry.build(project: project, tasks: taskRows, milestones: milestoneRows, activities: activities)
            if !loaded { jumpToStart() }; loaded = true
        } catch { if !Task.isCancelled { self.error = error.localizedDescription } }
        loading = false
    }
    private func loadSchedule() async -> [ScheduleActivity] {
        do { let result: ProjectSchedule = try await session.api.request("api/project/\(projectId)/schedule"); return result.activities }
        catch { if !Task.isCancelled { scheduleError = "The imported schedule couldn't be loaded. \(error.localizedDescription)" }; return [] }
    }
}

private struct TimelineEntryDetails: View {
    let entry: TimelineEntry
    let project: Project?
    let projectId: String
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text(entry.title).font(.title2.bold())
                    StatusLabel(status: entry.status)
                    Text(entry.dateSummary).font(.subheadline)
                }
                if let activity = entry.activity {
                    Section("Schedule activity") {
                        DetailLine(title: "Activity", value: activity.activityId)
                        DetailLine(title: "Progress", value: "\(Int(min(100, max(0, activity.percentComplete))))%")
                        DetailLine(title: "Work group", value: activity.wbs?.name)
                        DetailLine(title: "Actual start", value: calendarDateLabel(activity.actualStart))
                        DetailLine(title: "Actual finish", value: calendarDateLabel(activity.actualFinish))
                        if activity.isCritical == true { Label("Critical activity", systemImage: "exclamationmark.triangle").foregroundStyle(.red) }
                        if let id = activity.linkedTask?.id { NavigationLink("Open linked task") { ProjectTaskDetailView(projectId: projectId, taskId: id) } }
                    }
                }
                if let task = entry.task { NavigationLink("Open task") { ProjectTaskDetailView(projectId: projectId, taskId: task.id) } }
                if entry.milestone != nil { Button("Edit milestone") { editing = true } }
                if entry.kind == .project, project != nil { Button("Edit project dates") { editing = true } }
            }.navigationTitle(entry.kind.rawValue).navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
                .sheet(isPresented: $editing) {
                    if let milestone = entry.milestone { ProjectMilestoneEditor(projectId: projectId, milestone: milestone) { session.revision += 1; dismiss() } }
                    else if let project { ProjectEditor(project: project) { _ in session.revision += 1; dismiss() } }
                }
        }
    }
}
