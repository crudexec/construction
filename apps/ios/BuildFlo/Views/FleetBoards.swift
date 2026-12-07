import SwiftUI

private enum IssueColumn: String, CaseIterable {
    case title = "Issue", asset = "Asset", reporter = "Reported by", status = "Status", urgency = "Urgency", date = "Reported", meter = "Meter"
    var width: CGFloat { self == .title || self == .asset ? 210 : 148 }
    func text(_ row: Repair) -> String {
        switch self {
        case .title: return row.title
        case .asset: return row.asset?.label ?? "—"
        case .reporter: return row.reporter ?? "—"
        case .status: return displayName(row.status)
        case .urgency: return displayName(row.urgency)
        case .date: return dateLabel(row.createdAt)
        case .meter: return row.meterReading.map { "\($0.value.formatted()) \($0.readingType.lowercased())" } ?? "—"
        }
    }
    func compare(_ a: Repair, _ b: Repair) -> ComparisonResult {
        switch self {
        case .meter: return NSNumber(value: a.meterReading?.value ?? -1).compare(NSNumber(value: b.meterReading?.value ?? -1))
        case .urgency: return NSNumber(value: repairPriorities.firstIndex(of: a.urgency) ?? -1).compare(NSNumber(value: repairPriorities.firstIndex(of: b.urgency) ?? -1))
        case .date: return (a.createdAt ?? "").compare(b.createdAt ?? "")
        default: return text(a).localizedStandardCompare(text(b))
        }
    }
}

struct IssueBoard: View {
    var asset: Asset?
    @EnvironmentObject private var session: SessionStore
    @State private var rows: [Repair] = []
    @State private var selected = Set<String>()
    @State private var search = ""
    @State private var status = ""
    @State private var urgency = ""
    @State private var assetFilter = ""
    @State private var reporter = ""
    @State private var meterType = ""
    @State private var minimum = ""
    @State private var maximum = ""
    @State private var useDates = false
    @State private var from = Date()
    @State private var through = Date()
    @State private var column = IssueColumn.date
    @State private var ascending = false
    @State private var filters = false
    @State private var report = false
    @State private var bundle = false
    @State private var error: String?
    @State private var loading = true
    @State private var busy = false
    private var filtered: [Repair] {
        let firstDay = useDates ? fleetDay(from) : ""
        let lastDay = useDates ? fleetDay(through) : ""
        return rows.filter { row in
            (assetFilter.isEmpty || row.asset?.id == assetFilter) && (status.isEmpty || row.status == status) && (urgency.isEmpty || row.urgency == urgency)
            && (reporter.isEmpty || row.reporter == reporter)
            && (meterType.isEmpty || row.meterReading?.readingType == meterType)
            && (minimum.isEmpty || row.meterReading.map { $0.value >= (Double(minimum) ?? .infinity) } == true)
            && (maximum.isEmpty || row.meterReading.map { $0.value <= (Double(maximum) ?? -.infinity) } == true)
            && (!useDates || row.createdAt.map { let day = String($0.prefix(10)); return day >= firstDay && day <= lastDay } == true)
            && (search.isEmpty || IssueColumn.allCases.contains { $0.text(row).localizedCaseInsensitiveContains(search) })
        }.sorted { a,b in let order = column.compare(a,b); return order == .orderedSame ? a.id < b.id : (ascending ? order == .orderedAscending : order == .orderedDescending) }
    }
    private var assets: [FleetAsset] { Array(Set(rows.compactMap(\.asset))).sorted { $0.label < $1.label } }
    private var picks: [Repair] { rows.filter { selected.contains($0.id) } }
    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Button("Filters") { filters = true }; Spacer()
                Button("Add to work order (\(selected.count))") { bundle = true }.disabled(selected.isEmpty)
            }.padding(.horizontal)
            if let error { ErrorNotice(message: error) { Task { await load() } }.padding() }
            if loading { ProgressView().frame(maxWidth: .infinity) }
            GeometryReader { viewport in
                ScrollView([.horizontal,.vertical]) {
                LazyVStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 0) { Color.clear.frame(width: 44, height: 1)
                        ForEach(IssueColumn.allCases, id: \.self) { col in Button {
                            ascending = column == col ? !ascending : true; column = col
                        } label: { Text(col.rawValue + (column == col ? (ascending ? " ↑" : " ↓") : "")) }.frame(width: col.width, alignment: .leading) }
                    }.font(.subheadline.bold()).frame(minHeight: 44)
                    ForEach(filtered) { row in Divider(); rowView(row) }
                }.padding(.horizontal, 6)
                .frame(minWidth: viewport.size.width, minHeight: viewport.size.height, alignment: .topLeading)
                }
            }
            if !loading && filtered.isEmpty { Text("No matching issues").frame(maxWidth: .infinity) }
        }.navigationTitle("Issues").navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, prompt: "Issue, reporter, date or meter")
        .toolbar { if asset != nil { Button { report = true } label: { Label("Add issue", systemImage: "plus") }.accessibilityIdentifier("issues.add") } }
        .task(id: session.revision) { await load() }.refreshable { await load() }
        .sheet(isPresented: $filters) { NavigationStack { Form {
            if asset == nil { Picker("Asset", selection: $assetFilter) { Text("All assets").tag(""); ForEach(assets) { Text($0.label).tag($0.id) } } }
            FleetChoices(label: "Status", choices: repairStates, value: $status, all: true)
            FleetChoices(label: "Urgency", choices: repairPriorities, value: $urgency, all: true)
            Picker("Reported by", selection: $reporter) { Text("All reporters").tag(""); ForEach(Array(Set(rows.compactMap { $0.reporter })).sorted(), id: \.self) { Text($0).tag($0) } }
            Section("Reported date") {
                Toggle("Use date range", isOn: $useDates)
                if useDates { DatePicker("From",selection:$from,displayedComponents:.date); DatePicker("Through",selection:$through,in:from...,displayedComponents:.date) }
            }
            Section("Reading at report") {
                FleetChoices(label:"Meter",choices:["HOURS","MILES"],value:$meterType,all:true)
                TextField("Minimum reading",text:$minimum).keyboardType(.decimalPad)
                TextField("Maximum reading",text:$maximum).keyboardType(.decimalPad)
            }
            Button("Reset filters") { reporter = ""; assetFilter = ""; status = ""; urgency = ""; minimum = ""; maximum = ""; meterType = ""; useDates = false }

        }.onChange(of: from) { _, value in if through < value { through = value } }.navigationTitle("Issue filters").toolbar { Button("Done") { filters = false } } } }
        .onChange(of: filtered.map(\.id)) { _, ids in selected.formIntersection(ids) }
        .sheet(isPresented: $report) { if let asset { AssetActionForm(asset: asset, kind: .issue) { session.revision += 1 } } }
        .sheet(isPresented: $bundle) { if let target = picks.first?.asset { IssueBundle(asset: target, issues: picks) { selected.removeAll(); session.revision += 1 } } }
    }
    private func rowView(_ row: Repair) -> some View {
        HStack(spacing: 0) {
            Button { if !selected.insert(row.id).inserted { selected.remove(row.id) } } label: { Image(systemName: selected.contains(row.id) ? "checkmark.square.fill" : "square") }.frame(width: 44, height: 44).accessibilityLabel("Select \(row.title)").disabled(!picks.isEmpty && picks.first?.asset?.id != row.asset?.id)
            ForEach(IssueColumn.allCases, id: \.self) { col in
                Group {
                    if col == .title { NavigationLink { RepairDetail(id: row.id) } label: { Text(row.title).strikethrough(row.closed) } }
                    else if col == .status || col == .urgency {
                        Menu(col.text(row)) { ForEach(col == .status ? repairStates : repairPriorities, id: \.self) { value in Button(displayName(value)) { Task { await update(row, col == .status ? "status" : "urgency", value) } } } }.disabled(busy)
                    } else { Text(col.text(row)) }
                }.frame(width: col.width, alignment: .leading)
            }
        }
    }
    private func update(_ row: Repair, _ key: String, _ value: String) async {
        busy = true; defer { busy = false }
        do { var body = [key: value]; body["expectedUpdatedAt"] = row.updatedAt; try await session.api.change("api/assets/issues/\(row.id)", "PATCH", body); session.revision += 1 }
        catch { await load(); self.error = error.localizedDescription }
    }
    private func load() async {
        loading = true; defer { loading = false }
        do { let result: [Repair] = try await session.api.request("api/assets/issues", query: asset.map { [.init(name: "assetId", value: $0.id)] } ?? []); try Task.checkCancellation(); rows = result; error = nil }
        catch { if !Task.isCancelled { self.error = error.localizedDescription } }
    }
}
struct IssueBundle: View {
    let asset: FleetAsset, issues: [Repair], saved: () -> Void
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var targets: [OrderTarget] = []
    @State private var target = ""
    @State private var createdOrder = false
    @State private var newOrder = false
    @State private var busy = false
    @State private var error: String?
    var body: some View {
        NavigationStack { Form {
            Section(asset.label) { ForEach(issues) { Text($0.title) } }
            Section("Work order") { Button("Create new work order") { newOrder = true }
                Picker("Existing order", selection: $target) { Text("Choose an order").tag(""); ForEach(targets) { Text($0.title).tag($0.id) } }
                Button("Add selected issues") { Task { busy = true; defer { busy = false }; do {
                    try await session.api.change("api/work-orders/\(target)/issues","POST",["issueIds":issues.map(\.id),"addMissing":true]); saved(); dismiss()
                } catch { self.error = error.localizedDescription } } }.disabled(target.isEmpty)
            }
            if let error { ErrorNotice(message: error) }
        }.disabled(busy).navigationTitle("Selected issues").toolbar { Button("Cancel") { dismiss() } }
            .task { do { targets = try await session.api.orderTargets(asset.id) } catch { self.error = error.localizedDescription } }
            .fullScreenCover(isPresented: $newOrder, onDismiss: { if createdOrder { saved(); dismiss() } }) { OrderEditor(asset: asset, reviewed: issues) { createdOrder = true } }
        }
    }
}

struct OrderBoard: View {
    var asset: FleetAsset?
    @EnvironmentObject private var session: SessionStore
    @State private var rows: [RepairOrder] = []
    @State private var search = ""
    @State private var status = ""
    @State private var assetId = ""
    @State private var sort = "Created"
    @State private var ascending = false
    @State private var create = false
    @State private var filters = false
    @State private var busy = false
    @State private var loaded = false
    @State private var error: String?
    @State private var completing: RepairOrder?
    private let sorts = ["Created","Updated","Start date","End date","Title","Asset","Status","Issues","Estimated cost","Assigned"]
    private func sortKey(_ row: RepairOrder) -> String {
        switch sort { case "Updated": return row.updatedAt; case "Start date": return row.scheduledDate ?? ""; case "End date": return row.scheduledEndDate ?? ""; case "Title": return row.title; case "Asset": return row.asset?.label ?? ""; case "Status": return row.status; case "Assigned": return row.assignedTo?.fullName ?? ""; default: return row.createdAt }
    }
    private var filtered: [RepairOrder] {
        rows.filter { row in
            let values = [row.title, row.asset?.label, row.assignedTo?.fullName, displayName(row.status), row.scheduledDate, row.scheduledEndDate]
            return (status.isEmpty || row.status == status) && (assetId.isEmpty || row.asset?.id == assetId)
                && (search.isEmpty || values.compactMap { $0 }.joined(separator: " ").localizedCaseInsensitiveContains(search))
        }.sorted { a, b in
            let result: ComparisonResult
            switch sort {
            case "Issues": result = NSNumber(value: a.issues?.count ?? 0).compare(NSNumber(value: b.issues?.count ?? 0))
            case "Estimated cost":
                guard let left = a.estimatedCost, let right = b.estimatedCost else {
                    return a.estimatedCost == nil && b.estimatedCost == nil ? a.id < b.id : a.estimatedCost != nil
                }
                result = NSNumber(value: left).compare(NSNumber(value: right))
            default: result = sortKey(a).localizedStandardCompare(sortKey(b))
            }
            return result == .orderedSame ? a.id < b.id : (ascending ? result == .orderedAscending : result == .orderedDescending)
        }
    }
    var body: some View {
        VStack(alignment: .leading) {
            if let error { ErrorNotice(message: error) { Task { await load() } }.padding() }
            if !loaded { ProgressView().frame(maxWidth: .infinity) }
            GeometryReader { viewport in
                ScrollView([.horizontal,.vertical]) {
                LazyVStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 0) {
                        ForEach(["Title","Asset","Status","Start date","End date","Created","Updated","Issues","Estimated cost","Assigned"], id: \.self) { field in
                            Button(field + (sort == field ? (ascending ? " ↑" : " ↓") : "")) {
                                ascending = sort == field ? !ascending : true; sort = field
                            }.frame(width: field == "Title" || field == "Asset" ? 208 : 146, alignment: .leading)
                        }
                    }.font(.subheadline.bold()).frame(minHeight: 44)
                    ForEach(filtered) { row in
                        Divider()
                        HStack(spacing: 0) {
                            NavigationLink { OrderDetail(id: row.id) } label: { Text(row.title) }.frame(width: 208, alignment: .leading)
                            Text(row.asset?.label ?? "Unassigned asset").frame(width: 208, alignment: .leading)
                            Menu(displayName(row.status)) { ForEach(orderStates, id: \.self) { value in Button(displayName(value)) {
                                if value == "COMPLETED" && row.status != value { completing = row } else { Task { await update(row,value) } }
                            } } }.disabled(busy).frame(width: 146, alignment: .leading)
                            Text(row.scheduledDate.map { String($0.prefix(10)) } ?? "—").frame(width: 146, alignment: .leading)
                            Text(row.scheduledEndDate.map { String($0.prefix(10)) } ?? "—").frame(width: 146, alignment: .leading)
                            Text(dateLabel(row.createdAt)).frame(width: 146, alignment: .leading)
                            Text(dateLabel(row.updatedAt)).frame(width: 146, alignment: .leading)
                            Text(String(row.issues?.count ?? 0)).frame(width: 146, alignment: .leading)
                            Text(row.estimatedCost.map { $0.formatted(.currency(code: session.user?.company.currency ?? "USD")) } ?? "—").frame(width: 146, alignment: .leading)
                            Text(row.assignedTo?.fullName ?? "—").frame(width: 146, alignment: .leading)
                        }.frame(minHeight: 48)
                    }
                }.padding(.horizontal)
                .frame(minWidth: viewport.size.width, minHeight: viewport.size.height, alignment: .topLeading)
                }
            }
            if loaded && filtered.isEmpty { Text("No matching work orders").frame(maxWidth: .infinity) }
        }.navigationTitle("Work orders").navigationBarTitleDisplayMode(.inline).searchable(text: $search, prompt: "Title, asset, status or assignee")
        .task(id: session.revision) { await load() }.refreshable { await load() }
        .toolbar { Button { filters = true } label: { Label("Sort and filter", systemImage: "line.3.horizontal.decrease.circle") }; Button { create = true } label: { Label("New work order", systemImage: "plus") } }
        .sheet(isPresented: $filters) { NavigationStack { Form {
            if asset == nil { Picker("Asset", selection: $assetId) { Text("All assets").tag(""); ForEach(Array(Set(rows.compactMap(\.asset))).sorted { $0.label < $1.label }) { Text($0.label).tag($0.id) } } }
            FleetChoices(label: "Status", choices: orderStates, value: $status, all: true)
            Picker("Sort by", selection: $sort) { ForEach(sorts, id: \.self) { Text($0) } }; Toggle("Ascending", isOn: $ascending)
        }.navigationTitle("Sort and filter").toolbar { Button("Done") { filters = false } } } }
        .fullScreenCover(isPresented: $create) { OrderEditor(asset: asset) { session.revision += 1 } }
        .confirmationDialog("Complete the order and resolve its open issues?", isPresented: Binding(get: { completing != nil }, set: { if !$0 { completing = nil } }), presenting: completing) { row in Button("Complete work order") { Task { await update(row,"COMPLETED") } } }
    }
    private func update(_ row: RepairOrder, _ status: String) async {
        busy = true; defer { busy = false }
        do { try await session.api.change("api/work-orders/\(row.id)","PATCH",["status":status,"expectedUpdatedAt":row.updatedAt]); session.revision += 1 }
        catch { await load(); self.error = error.localizedDescription }
    }
    private func load() async { do { rows = try await session.api.request("api/work-orders",query: asset.map { [.init(name: "assetId",value: $0.id)] } ?? []); error = nil } catch { self.error = error.localizedDescription }; loaded = true }
}
