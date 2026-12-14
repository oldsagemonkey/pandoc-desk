import AppKit
import PandocCore
import SwiftUI
import UniformTypeIdentifiers

// Use the property wrapper on toolchains that ship without the SwiftUI macro plugin.
private typealias ViewState<Value> = SwiftUI.State<Value>

@main
struct PandocDeskApp: App {
    var body: some Scene {
        Window("Pandoc Desk", id: "main") {
            WorkspaceView()
                .frame(minWidth: 840, minHeight: 590)
        }
        .defaultSize(width: 1040, height: 700)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }

        Settings {
            PandocSettings()
        }
    }
}

enum SettingsSection: String, CaseIterable {
    case document = "Document", format = "Format", citations = "Citations", advanced = "Advanced"
}

struct WorkspaceView: View {

    private struct Report: Identifiable {
        let id = UUID()
        let title: String
        let details: String
    }

    @Environment(\.openSettings) private var openSettings
    @AppStorage("pandocPath") private var pandocPath = ""
    @ViewState private var options: ConversionOptions = ConversionOptions()
    @ViewState private var inputs: [URL] = []
    @ViewState private var selection: URL? = nil
    @ViewState private var pane: SettingsSection = SettingsSection.document
    @ViewState private var converting: Bool = false
    @ViewState private var lastOutput: URL? = nil
    @ViewState private var lastLog: String = ""
    @ViewState private var report: Report? = nil
    @ViewState private var status: String = ""
    @ViewState private var dropTargeted: Bool = false

    private var pandoc: URL? { Pandoc.locate(override: pandocPath) }
    private var engineReady: Bool {
        options.format == .epub || Pandoc.executable(named: options.engine.rawValue) != nil
    }
    private var position: Int? { inputs.firstIndex(where: { $0 == selection }) }

    var body: some View {
        VStack(spacing: 0) {
            HSplitView {
                sourcePane
                    .frame(minWidth: 260, idealWidth: 296, maxWidth: 385)
                inspector
                    .frame(minWidth: 544, maxWidth: .infinity)
            }
            Divider()
            footer
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button(action: importMarkdown) { Label("Add Markdown", systemImage: "plus") }
                    .keyboardShortcut("o")
                    .disabled(converting)
                Button { openSettings() } label: { Label("Settings", systemImage: "gearshape") }
            }
        }
        .sheet(item: $report) { item in
            VStack(alignment: .leading, spacing: 14) {
                Text(item.title).font(.title2.bold())
                ScrollView {
                    Text(item.details)
                        .font(.system(.callout, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                }
                .background(.background, in: RoundedRectangle(cornerRadius: 8))
                HStack {
                    Button("Copy Details") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(item.details, forType: .string)
                    }
                    Spacer()
                    Button("Done") { report = nil }
                        .keyboardShortcut(.defaultAction)
                }
            }
            .padding(22)
            .frame(width: 660, height: 380)
        }
    }

    private var sourcePane: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Markdown files").font(.title3.bold())
                Text(inputs.isEmpty
                     ? "Add one or more files to export as one document."
                     : "\(inputs.count) \(inputs.count == 1 ? "file" : "files") in reading order")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 18)

            if inputs.isEmpty {
                VStack(spacing: 13) {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 29, weight: .light))
                        .foregroundStyle(Color.accentColor)
                        .accessibilityHidden(true)
                    Text("Drop Markdown files here")
                        .font(.headline)
                    Button("Choose Files…", action: importMarkdown)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(12)
                .background {
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(.secondary.opacity(0.45), style: StrokeStyle(dash: [5, 4]))
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            } else {
                List(inputs, id: \.self, selection: $selection) { file in
                    HStack(spacing: 10) {
                        Image(systemName: "doc.text").foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(file.lastPathComponent).font(.body.weight(.medium))
                                .lineLimit(1)
                            Text(file.deletingLastPathComponent().path(percentEncoded: false))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.head)
                        }
                    }
                    .padding(.vertical, 5)
                    .tag(file)
                    .help(file.path)
                    .contextMenu {
                        Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([file]) }
                        Button("Remove", role: .destructive) {
                            selection = file
                            removeSelected()
                        }
                    }
                }
                .listStyle(.sidebar)
                .scrollContentBackground(.hidden)
                .onDeleteCommand(perform: removeSelected)
            }

            HStack(spacing: 9) {
                iconButton("Add Markdown files", "plus", action: importMarkdown)
                iconButton("Remove selected file", "minus", action: removeSelected)
                    .disabled(selection == nil)
                Spacer()
                iconButton("Move selected file up", "arrow.up") { moveSelected(by: -1) }
                    .disabled(position == nil || position == 0)
                iconButton("Move selected file down", "arrow.down") { moveSelected(by: 1) }
                    .disabled(position == nil || position == inputs.count - 1)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .frame(maxHeight: .infinity)
        .background(dropTargeted ? Color.accentColor.opacity(0.12) : Color(nsColor: .underPageBackgroundColor))
        .dropDestination(for: URL.self) { urls, _ in
            guard !converting else { return false }
            return addFiles(urls)
        } isTargeted: {
            dropTargeted = $0
        }
        .disabled(converting)
    }

    private var inspector: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center) {
                    Text("Conversion settings").font(.title2.bold())
                    Spacer()
                    Picker("Output format", selection: $options.format) {
                        ForEach(OutputFormat.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 154)
                    .accessibilityLabel("Output format")
                }
                Picker("Settings section", selection: $pane) {
                    ForEach(SettingsSection.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .accessibilityLabel("Settings section")
            }
            .padding(.horizontal, 22)
            .padding(.top, 19)
            .padding(.bottom, 15)

            Divider()
            ScrollView {
                SettingsPane(options: $options, engineReady: engineReady, section: pane)
                    .padding(22)
            }
            .defaultScrollAnchor(.top)
            .id(pane)
        }
        .disabled(converting)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var footer: some View {
        HStack(spacing: 12) {
            if converting {
                ProgressView().controlSize(.small)
                Text("Converting to \(options.format.rawValue)…")
            } else if pandoc == nil {
                Label("Pandoc could not be found", systemImage: "exclamationmark.triangle")
                Button("Settings…") { openSettings() }
            } else if !status.isEmpty {
                Text(status).lineLimit(1).truncationMode(.middle)
            } else {
                Text(inputs.isEmpty ? "Add Markdown files to get started." : "Ready to export one \(options.format.rawValue) file.")
            }
            Spacer()
            if let lastOutput, !converting {
                if !lastLog.isEmpty {
                    Button("Log") { report = Report(title: "Pandoc log", details: lastLog) }
                }
                Button("Reveal") { NSWorkspace.shared.activateFileViewerSelecting([lastOutput]) }
                Button("Open") { NSWorkspace.shared.open(lastOutput) }
            }
            Button {
                startConversion()
            } label: {
                Label("Convert to \(options.format.rawValue)…", systemImage: "arrow.right.doc.on.clipboard")
                    .padding(.horizontal, 4)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
            .disabled(converting || inputs.isEmpty || pandoc == nil || !engineReady)
            .help(engineReady ? "Choose a name and destination for the output" : "Select an installed PDF engine in Format settings")
        }
        .font(.callout)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.bar)
    }

    private func iconButton(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol).frame(width: 16) }
            .accessibilityLabel(title)
            .help(title)
    }

    private func importMarkdown() {
        guard !converting else { return }
        let panel = NSOpenPanel()
        panel.title = "Add Markdown Files"
        panel.prompt = "Add"
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = Pandoc.markdownExtensions.compactMap { UTType(filenameExtension: $0) }
        if panel.runModal() == .OK { _ = addFiles(panel.urls) }
    }

    private func addFiles(_ urls: [URL]) -> Bool {
        let files = urls.filter(Pandoc.isMarkdown).map(\.standardizedFileURL)
        if files.count < urls.count { status = "Choose files with a Markdown extension, such as .md." }
        else { status = "" }
        for file in files where !inputs.contains(file) { inputs.append(file) }
        if let last = files.last { selection = last }
        return !files.isEmpty
    }

    private func removeSelected() {
        guard !converting, let index = position else { return }
        inputs.remove(at: index)
        selection = inputs.isEmpty ? nil : inputs[min(index, inputs.count - 1)]
        status = ""
    }

    private func moveSelected(by offset: Int) {
        guard let index = position, inputs.indices.contains(index + offset) else { return }
        inputs.swapAt(index, index + offset)
        status = ""
    }

    private func startConversion() {
        guard !converting, let first = inputs.first, let pandoc else { return }

        let panel = NSSavePanel()
        panel.title = "Export \(options.format.rawValue)"
        panel.prompt = "Convert"
        panel.allowedContentTypes = [options.format == .pdf ? .pdf : .epub]
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        panel.directoryURL = lastOutput?.deletingLastPathComponent() ?? first.deletingLastPathComponent()
        let title = options.title.trimmingCharacters(in: .whitespacesAndNewlines)
        panel.nameFieldStringValue = title.isEmpty
            ? first.deletingPathExtension().lastPathComponent
            : title.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")

        guard panel.runModal() == .OK, let destination = panel.url else { return }
        let request = ConversionRequest(inputs: inputs, destination: destination, options: options,
                                        pandoc: pandoc, replaceExisting: FileManager.default.fileExists(atPath: destination.path))
        converting = true
        status = ""
        lastOutput = nil
        lastLog = ""
        let conversion = Task.detached(priority: .userInitiated) { try request.run() }

        Task {
            defer { converting = false }
            do {
                lastLog = try await conversion.value
                lastOutput = destination
                status = "Saved \(destination.lastPathComponent)"
            } catch {
                status = "Conversion failed."
                report = Report(title: "Conversion failed", details: error.localizedDescription)
            }
        }
    }
}

struct PandocSettings: View {
    @AppStorage("pandocPath") private var pandocPath = ""

    var body: some View {
        Form {
            Section("Pandoc executable") {
                HStack {
                    TextField("Custom path", text: $pandocPath, prompt: Text("Automatically detect Pandoc"))
                    Button("Browse…") {
                        let panel = NSOpenPanel()
                        panel.prompt = "Use Executable"
                        if panel.runModal() == .OK { pandocPath = panel.url?.path ?? "" }
                    }
                }
                if let executable = Pandoc.locate(override: pandocPath) {
                    Label(executable.path, systemImage: "checkmark.circle")
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                } else {
                    Label("Install Pandoc or choose its executable.", systemImage: "exclamationmark.triangle")
                }
                if !pandocPath.isEmpty { Button("Use Automatic Detection") { pandocPath = "" } }
            }
        }
        .formStyle(.grouped)
        .frame(width: 550, height: 170)
    }
}
