import SwiftUI

private extension Category {
    var symbol:String {
        switch self {
        case .standard: return "scissors"
        case .text: return "text.cursor"
        case .browser: return "globe"
        case .files: return "folder"
        case .system: return "macwindow"
        }
    }
}

struct RulesView: View {
    @Environment(\.shortcutLayout) private var layout
    @Binding var settings: Settings
    let app: String?
    var readOnly = false
    @ViewState private var search = ""
    @ViewState private var category: Category?
    @ViewState private var filter = "All"
    @ViewState private var editing: Rule?
    @ViewState private var confirm = false

    private var overrides: Overrides {
        get { if readOnly { return Overrides() }; if let app { return settings.apps[app]?.rules ?? Overrides() }; return settings.global }
        nonmutating set {
            guard !readOnly else { return }
            if let app { settings.apps[app,default:Profile(mode:.custom)].rules = newValue }
            else { settings.global = newValue }
        }
    }
    func enabled(_ group:Category) -> Bool {
        overrides.categories[group.key] ?? settings.global.categories[group.key] ?? (group != .system)
    }
    func checked(_ rule:Rule) -> Bool {
        overrides.enabled[rule.id] ?? settings.global.enabled[rule.id] ?? rule.enabled
    }
    func output(_ rule:Rule) -> Action? {
        layout.output(rule,app:app,global:settings.global,local:overrides)
    }
    func available(_ rule:Rule) -> Bool { layout.resolve(rule.input) != nil && output(rule) != nil }
    func target(_ rule:Rule) -> Chord? {
        if case .send(let c) = output(rule) { return c }
        return nil
    }
    func editorTarget(_ rule:Rule) -> Chord? {
        if let mapped = target(rule) { return mapped }
        if case .send(let c) = rule.destination(app:app,global:settings.global,local:overrides) { return c }
        return nil
    }
    func inputLabel(_ rule:Rule) -> String {
        guard let key = layout.resolve(rule.input) else { return rule.input.windows }
        return layout.label(key,windows:true)
    }
    func outputLabel(_ rule:Rule) -> String {
        guard available(rule) else { return "Unavailable" }
        if rule.isFileCut { return "Copy → Move" }
        if let target = target(rule) { return layout.label(target) }
        switch output(rule) {
        case .activityMonitor: return "Activity Monitor"
        case .systemSettings: return "System Settings"
        default: return "Finder"
        }
    }
    func spokenOutput(_ rule:Rule) -> String {
        if rule.isFileCut && available(rule) { return "Copy now, then Control V to move in Finder" }
        return target(rule).map { layout.spoken($0) } ?? outputLabel(rule)
    }
    func modified(_ rule:Rule) -> Bool {
        overrides.enabled[rule.id] != nil || overrides.targets[rule.id] != nil
    }
    func matches(_ group:Category) -> [Rule] {
        guard category == nil || group == category else { return [] }
        let needle = ShortcutQuery(search)
        return Rule.all.filter { r in
            guard r.group == group, r.applies(to:app) else { return false }
            if filter == "Modified" && !modified(r) && overrides.categories[group.key] == nil { return false }
            if filter == "Enabled" && !(enabled(group) && checked(r) && available(r)) { return false }
            if needle.empty { return true }
            if needle.text.isEmpty || needle.key == "+" { return r.matches(needle,app:app,global:settings.global,local:overrides) }
            if Chord.normalized(inputLabel(r)).contains(needle.text) ||
                Chord.normalized(outputLabel(r)).contains(needle.text) { return true }
            return r.matches(needle,app:app,global:settings.global,local:overrides)
        }
    }
    private var groups: [Category] {
        Category.allCases.filter { group in Rule.all.contains { $0.group == group && $0.applies(to:app) } }
    }
    @ViewState private var selection: String?
    @ViewState private var systemPrompt = false
    @FocusState private var tableFocused: Bool
    private var sidebar: some View {
        List(selection:Binding<String?>(get:{ category?.key ?? "all" },set:{ key in
            guard let key else { return }
            category = groups.first { $0.key == key }
            selection = nil
        })) {
            Section("Library") {
                SettingsRow(title:"All Shortcuts",symbol:"keyboard").tag("all")
            }
            Section("Categories") {
                ForEach(groups,id:\.self) { group in
                    SettingsRow(title:group.rawValue,symbol:group.symbol,off:!enabled(group))
                        .tag(group.key)
                }
            }
        }.accessibilityLabel("Shortcut categories")
        .background(StableScrollGutter())
    }
    var body: some View {
        if app == nil {
            SettingsSplit(search:$search,placeholder:"Search shortcuts") {
                sidebar
            } detail: {
                HStack {
                    Text(category?.rawValue ?? "All Shortcuts").font(.title3.bold()).lineLimit(1)
                    if let category { categoryControls(category) }
                    Spacer()
                    filterPicker
                }
                editor
            }
        } else {
            editor.onChange(of:readOnly) { locked in
                if locked && filter == "Modified" { filter = "All" }
            }
        }
    }
    @ViewBuilder private func categoryControls(_ group:Category) -> some View {
        Toggle("Enabled",isOn:groupBinding(group)).toggleStyle(.checkbox)
            .accessibilityLabel("Enable "+group.rawValue).disabled(readOnly)
        if overrides.categories[group.key] != nil {
            Button(app == nil ? "Reset Category" : "Inherit Category") {
                overrides.categories[group.key] = nil
            }
        }
    }
    private var filterPicker: some View {
        Picker("Show",selection:$filter) {
            ForEach(["All","Enabled","Modified"],id:\.self) { option in
                Text(option).tag(option).disabled(readOnly && option == "Modified")
            }
        }.labelsHidden().accessibilityLabel("Shortcut filter").frame(width:110)
    }
    private var editor: some View {
        let rows = groups.flatMap { matches($0) }
        let selected = rows.first { $0.id == selection }
        return Group {
            VStack(spacing:10) {
                if app != nil {
                    HStack {
                        SettingsSearch(text:$search,placeholder:"Filter shortcuts")
                        Picker("Category",selection:$category) {
                            Text("All Categories").tag(nil as Category?)
                            ForEach(groups,id:\.self) { Text($0.rawValue).tag(Optional($0)) }
                        }.labelsHidden().accessibilityLabel("Shortcut category").frame(width:155)
                        filterPicker
                    }
                }
                Table(rows,selection:$selection) {
                    TableColumn("Action") { rule in
                        HStack(spacing:4) {
                            if readOnly {
                                Toggle(rule.title,isOn:.constant(checked(rule) && enabled(rule.group)))
                                    .toggleStyle(.checkbox).labelsHidden().disabled(true)
                                    .accessibilityHidden(true)
                                Text(rule.title)
                                    .accessibilityValue(checked(rule) && enabled(rule.group) ? "Enabled" : "Disabled")
                                    .help("Choose Custom to edit this shortcut")
                            } else {
                                Toggle(rule.title,isOn:Binding(get:{ checked(rule) && enabled(rule.group) },
                                    set:{ overrides.enabled[rule.id] = $0 }))
                                    .toggleStyle(.checkbox)
                                    .disabled(!enabled(rule.group))
                                    .help(enabled(rule.group) ? rule.title : "Select "+rule.group.rawValue+" to enable it")
                            }
                            if modified(rule) {
                                Image(systemName:"pencil").font(.caption).foregroundStyle(.secondary)
                                    .accessibilityLabel("Modified").help("Modified here. Reset to restore this shortcut.")
                            }
                        }
                    }.width(min:160,ideal:230)
                    TableColumn("Windows") { rule in
                        Text(inputLabel(rule)).accessibilityLabel(layout.resolve(rule.input).map { layout.spoken($0,windows:true) } ?? "Unavailable").foregroundStyle(enabled(rule.group) ? .primary : .secondary)
                    }.width(min:104,ideal:145)
                    TableColumn("macOS") { rule in
                        Text(outputLabel(rule)).accessibilityLabel(available(rule) ? spokenOutput(rule) : "Unavailable, original keys pass through").foregroundStyle(enabled(rule.group) && available(rule) ? .primary : .secondary)
                            .help(available(rule) ? outputLabel(rule) : "No safe, unambiguous mapping for this layout. The original keys pass through.")
                    }.width(min:86,ideal:110)
                }
                .background(StableScrollGutter())
                .focused($tableFocused)
                .modifier(TableKeys(focused:tableFocused && !readOnly, toggle:{
                    guard let selected, enabled(selected.group) else { return }
                    overrides.enabled[selected.id] = !checked(selected)
                }, edit:{
                    if let selected, selected.editable { editing = selected }
                }))
                .accessibilityLabel("Shortcuts")
                .contextMenu(forSelectionType:String.self) { ids in
                    if !readOnly, let rule = rows.first(where:{ ids.contains($0.id) }) {
                        Button("Edit Shortcut…") { editing = rule }.disabled(!rule.editable)
                        Button("Reset Shortcut") { overrides.reset(rule) }.disabled(!modified(rule))
                    }
                } primaryAction: { ids in
                    if !readOnly, let rule = rows.first(where:{ ids.contains($0.id) }), rule.editable { editing = rule }
                }
                .overlay {
                    if rows.isEmpty {
                        VStack(spacing:8) {
                            Text("No matching shortcuts").font(.headline)
                            Button("Clear Filters") { search = ""; category = nil; filter = "All" }
                        }
                    }
                }
                HStack(spacing:8) {
                    if let category, app != nil {
                        categoryControls(category)
                    } else if readOnly {
                        Text("Using global shortcuts").font(.caption).foregroundStyle(.secondary)
                    } else if app == nil && (category == .browser || selected?.group == .browser) {
                        Text("Chrome defaults").font(.caption).foregroundStyle(.secondary)
                            .help("Safari and Firefox use their own shortcuts unless customized.")
                    } else if app == nil, let selected, !selected.variants.isEmpty, overrides.targets[selected.id] == nil {
                        Text("Varies by app").font(.caption).foregroundStyle(.secondary)
                            .help("Check Applications to see the shortcut used in each app.")
                    } else if let selected {
                        Text(modified(selected) ? "Modified" : app == nil ? "Default" : "Inherited")
                            .font(.caption).foregroundStyle(.secondary)
                    } else {
                        Text("\(rows.count) shortcuts").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength:0)
                    Button("Reset") { if let selected { overrides.reset(selected) } }
                        .disabled(readOnly || selected.map(modified) != true)
                    Button("Edit…") { editing = selected }.disabled(readOnly || selected?.editable != true)
                    Button(app == nil ? "Restore Shortcuts…" : "Clear Overrides…") { confirm = true }
                        .disabled(readOnly || overrides.isEmpty)
                }.frame(height:26)
            }
        }
        .alert("Enable Windows system shortcuts?",isPresented:$systemPrompt) {
            Button("Cancel",role:.cancel) {}
            Button("Enable") { overrides.categories[Category.system.key] = true }
        } message: {
            Text("This replaces ⌘E, ⌘L, ⌘D and ⇧⌘S on every keyboard in affected apps. Activity Monitor, System Settings and F14 screen capture have separate switches.")
        }
        .alert(app == nil ? "Restore global shortcuts?" : "Clear shortcut overrides?",isPresented:$confirm) {
            Button("Cancel",role:.cancel) {}
            Button("Restore Shortcuts",role:.destructive) { overrides = Overrides() }
        } message: {
            Text(app == nil ? "Custom app profiles and General settings stay unchanged." : "This app keeps its mode and follows your global shortcuts.")
        }
        .sheet(item:$editing) { rule in
            if let chord = editorTarget(rule) {
                Editor(rule:rule, layout:layout, initial:chord, chord:chord,
                       conflicts:Rule.all.filter { $0.id != rule.id && $0.applies(to:app) && enabled($0.group) && checked($0) }
                        .compactMap { r in target(r).map { (r.title,$0) } }) {
                    overrides.targets[rule.id] = $0
                }
            }
        }
    }
    func groupBinding(_ group:Category) -> Binding<Bool> {
        Binding(get:{ enabled(group) },set:{ value in
            if group == .system && value { systemPrompt = true }
            else { overrides.categories[group.key] = value }
        })
    }
}

private struct TableKeys: ViewModifier {
    let focused: Bool
    let toggle: () -> Void
    let edit: () -> Void

    func body(content:Content) -> some View {
        if #available(macOS 14, *) {
            content.onKeyPress(keys:[.space,.return],phases:.down) { press in
                guard focused, press.modifiers.isEmpty else { return .ignored }
                if press.key == .space { toggle() } else { edit() }
                return .handled
            }
        } else {
            content.background {
                if focused {
                    Button("Toggle selected shortcut",action:toggle).keyboardShortcut(.space,modifiers:[])
                        .frame(width:0,height:0).clipped().accessibilityHidden(true)
                    Button("Edit selected shortcut",action:edit).keyboardShortcut(.return,modifiers:[])
                        .frame(width:0,height:0).clipped().accessibilityHidden(true)
                }
            }
        }
    }
}

struct SettingsSearch: NSViewRepresentable {
    @Binding var text: String
    let placeholder: String
    var primary = false
    static let primaryID = NSUserInterfaceItemIdentifier("Cmdless.primarySearch")
    final class Coordinator: NSObject, NSSearchFieldDelegate {
        var binding: Binding<String>
        init(_ text:Binding<String>) { binding = text }
        func controlTextDidChange(_ notification:Notification) {
            if let field = notification.object as? NSSearchField { binding.wrappedValue = field.stringValue }
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator($text) }
    func makeNSView(context:NSViewRepresentableContext<Self>) -> NSSearchField {
        let field = NSSearchField()
        field.identifier = primary ? Self.primaryID : nil
        field.placeholderString = placeholder
        field.setAccessibilityLabel(placeholder)
        field.delegate = context.coordinator
        field.setContentHuggingPriority(.defaultLow,for:.horizontal)
        field.setContentCompressionResistancePriority(.defaultLow,for:.horizontal)
        return field
    }
    func updateNSView(_ field:NSSearchField,context:NSViewRepresentableContext<Self>) {
        if field.stringValue != text { field.stringValue = text }
    }
}

private struct Editor: View {
    let rule: Rule
    let layout: KeyLayout
    let initial: Chord
    @ViewState var chord: Chord
    let conflicts: [(String,Chord)]
    let save: (Chord?) -> Void
    @Environment(\.dismiss) var dismiss
    var body: some View {
        VStack(alignment:.leading,spacing:16) {
            Text(rule.title+" · "+(layout.resolve(rule.input).map { layout.label($0,windows:true) } ?? rule.input.windows)).font(.headline)
            HStack {
                Picker("Modifiers",selection:$chord.mods) {
                    if !Settings.allowedMods.contains(initial.mods) {
                        Text(String(Chord(0,initial.mods).label.dropLast())+" (default)").tag(initial.mods)
                    }
                    ForEach(Settings.allowedMods,id:\.self) { mod in
                        Text(String(Chord(0,mod).label.dropLast())).tag(mod)
                    }
                }
                Picker("Key",selection:$chord.key) {
                    if Chord.names[initial.key] == nil || Rule.inputOnly.contains(initial.key) {
                        Text(layout.keyName(initial.key)+" (default)").tag(initial.key)
                    }
                    ForEach(Chord.names.keys.filter { !Rule.inputOnly.contains($0) }.sorted { layout.keyName($0) < layout.keyName($1) },id:\.self) { key in
                        Text(layout.keyName(key)).tag(key)
                    }
                }
            }
            Text("Physical override · "+layout.label(chord)+" on "+layout.name)
                .font(.callout).foregroundStyle(.secondary)
            Group {
                if chord != initial && (!rule.accepts(chord) || !layout.safe(chord,for:rule)) {
                    Text("This combination is reserved or unavailable on this layout.")
                } else if chord != initial, let match = conflicts.first(where:{ $0.1 == chord }) {
                    let others = conflicts.filter { $0.1 == chord }.count - 1
                    Text("Also used for "+match.0+(others > 0 ? " and "+String(others)+" more." : "."))
                } else { Color.clear.accessibilityHidden(true) }
            }.font(.callout).foregroundStyle(.orange)
                .frame(maxWidth:.infinity,alignment:.leading).frame(height:32,alignment:.topLeading)
            Text(rule.variants.isEmpty ? "The active app decides what this shortcut does." :
                "Custom outputs replace browser defaults. Reset to use the inherited shortcut for each browser.")
                .font(.callout).foregroundStyle(.secondary)
            HStack {
                Button("Reset Output") { save(nil); dismiss() }
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Save") { if chord != initial { save(chord) }; dismiss() }
                    .disabled(!rule.accepts(chord) || !layout.safe(chord,for:rule) || chord == initial).keyboardShortcut(.defaultAction)
            }
        }.padding(24).frame(width:460)
    }
}
