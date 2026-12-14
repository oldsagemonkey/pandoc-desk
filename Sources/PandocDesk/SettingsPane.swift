import AppKit
import PandocCore
import SwiftUI

struct SettingsPane: View {
    @Binding var options: ConversionOptions
    let engineReady: Bool
    let section: SettingsSection

    var body: some View {
        VStack(spacing: 15) {
            switch section {
            case .document: document
            case .format: format
            case .citations: citations
            case .advanced: advanced
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var document: some View {
        Group {
            SettingsCard("Metadata", symbol: "text.document") {
                HStack(alignment: .top, spacing: 14) {
                    field("Title", $options.title, prompt: "From Markdown if blank")
                    field("Subtitle", $options.subtitle)
                }
                lines("Authors", $options.authors, guidance: "One author per line")
                HStack(alignment: .top, spacing: 14) {
                    field("Date", $options.date, prompt: "2026-12-14")
                    field("Language", $options.language, prompt: "en-US")
                }
                path("YAML metadata file", $options.metadataFile)
            }
            SettingsCard("Markdown input", symbol: "text.alignleft") {
                HStack(alignment: .top, spacing: 14) {
                    labeled("Markdown flavor") {
                        Picker("Markdown flavor", selection: $options.reader) {
                            ForEach(MarkdownReader.allCases, id: \.self) { Text($0.title).tag($0) }
                        }
                        .labelsHidden()
                    }
                    labeled("Smart punctuation") {
                        Picker("Smart punctuation", selection: $options.smartPunctuation) {
                            ForEach(SmartPunctuation.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                        .labelsHidden()
                    }
                }
                Toggle("Parse each file separately", isOn: $options.fileScope)
                    .help("Preserves repeated footnote identifiers. Footnotes and references must stay within their own file.")
                Toggle("Resolve relative links and images per source folder", isOn: $options.rebasePaths)
                    .help("Applies when Markdown files are in different folders.")
                Toggle("Strip HTML comments", isOn: $options.stripComments)
                Stepper("Shift heading levels by \(options.headingShift)", value: $options.headingShift, in: -5...5)
                field("Markdown extensions", $options.readerExtensions, prompt: "+emoji -raw_html")
                lines("Extra resource folders", $options.resourceFolders, guidance: "One folder per line", browse: .folders)
            }
        }
    }

    private var format: some View {
        Group {
            if options.format == .pdf { pdf }
            else { epub }
            SettingsCard("Structure", symbol: "list.bullet.indent") {
                Toggle("Table of contents", isOn: $options.contents)
                    .help(options.format == .epub ? "Adds a visible contents page. EPUB navigation is built into the book." : "Adds a table of contents to the PDF.")
                if options.contents {
                    Stepper("Include up to heading level \(options.contentsDepth)", value: $options.contentsDepth, in: 1...6)
                }
                Toggle("Number sections", isOn: $options.numberSections)
                choice("Syntax highlighting", $options.highlightStyle, choices: [
                    ("default", "Pandoc default"), ("none", "Disabled"), ("pygments", "Pygments"),
                    ("tango", "Tango"), ("espresso", "Espresso"), ("zenburn", "Zenburn"),
                    ("kate", "Kate"), ("monochrome", "Monochrome"), ("breezedark", "Breeze Dark"),
                    ("haddock", "Haddock")
                ])
                HStack(alignment: .top, spacing: 14) {
                    choice("Figure captions", $options.figureCaptions, choices: captionPositions)
                    choice("Table captions", $options.tableCaptions, choices: captionPositions)
                }
            }
        }
    }

    private var pdf: some View {
        Group {
            SettingsCard("PDF engine", symbol: "doc.richtext") {
                labeled("Engine") {
                    Picker("Engine", selection: $options.engine) {
                        ForEach(PDFEngine.allCases, id: \.self) { engine in
                            Text(engine.rawValue + (Pandoc.executable(named: engine.rawValue) == nil ? " (not installed)" : ""))
                                .tag(engine)
                        }
                    }
                    .labelsHidden()
                }
                if !engineReady {
                    Label("Select an installed engine or install MacTeX for XeLaTeX.", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.secondary)
                }
                if options.engine.usesCSS {
                    lines("Stylesheets", $options.pdfCSS, guidance: "One CSS path or URL per line", browse: .files)
                }
            }
            if options.engine.usesLaTeX {
                SettingsCard("Page layout", symbol: "rectangle.portrait") {
                    HStack(alignment: .top, spacing: 14) {
                        choice("Paper size", $options.paperSize, choices: [
                            ("", "Template default"), ("letter", "US Letter"), ("legal", "US Legal"),
                            ("a4", "A4"), ("a5", "A5"), ("b5", "B5"), ("executive", "Executive")
                        ])
                        choice("Document class", $options.documentClass, choices: [
                            ("", "Template default"), ("article", "Article"), ("report", "Report"),
                            ("book", "Book"), ("memoir", "Memoir"),
                            ("scrartcl", "KOMA Article"), ("scrreprt", "KOMA Report"), ("scrbook", "KOMA Book")
                        ])
                    }
                    HStack(alignment: .top, spacing: 14) {
                        field("Uniform margins", $options.margin, prompt: "1in or 25mm")
                        choice("Top-level headings", $options.topLevelDivision, choices: [
                            ("default", "Automatic"), ("section", "Sections"), ("chapter", "Chapters"), ("part", "Parts")
                        ])
                    }
                    HStack {
                        Toggle("Landscape", isOn: $options.landscape)
                        Toggle("Colored links", isOn: $options.colorLinks)
                    }
                    HStack {
                        Toggle("List of figures", isOn: $options.listFigures)
                        Toggle("List of tables", isOn: $options.listTables)
                    }
                }
                SettingsCard("Typography", symbol: "textformat") {
                    HStack(alignment: .top, spacing: 14) {
                        field("Base font size", $options.fontSize, prompt: "11pt")
                        field("Line spacing multiplier", $options.lineStretch, prompt: "1.2")
                    }
                    if options.engine.supportsSystemFonts {
                        HStack(alignment: .top, spacing: 14) {
                            field("Main font", $options.mainFont, prompt: "Georgia")
                            field("Sans-serif font", $options.sansFont)
                        }
                        HStack(alignment: .top, spacing: 14) {
                            field("Monospace font", $options.monoFont)
                            field("Math font", $options.mathFont)
                        }
                    }
                }
            }
        }
    }

    private var epub: some View {
        SettingsCard("E-book", symbol: "book.closed") {
            HStack(alignment: .top, spacing: 14) {
                choice("EPUB version", $options.epubVersion, choices: [("epub3", "EPUB 3"), ("epub2", "EPUB 2")])
                choice("Math rendering", $options.epubMath, choices: [
                    ("mathml", "MathML"), ("webtex", "WebTeX (online images)"), ("plain", "Plain text")
                ])
            }
            Toggle("Include a title page", isOn: $options.epubTitlePage)
            Stepper("Split at heading level \(options.chapterDepth)", value: $options.chapterDepth, in: 1...6)
            path("Cover image", $options.cover)
            lines("Stylesheets", $options.epubCSS, guidance: "One CSS path or URL per line", browse: .files)
            lines("Embedded fonts", $options.epubFonts, guidance: "One font path per line", browse: .files)
            path("EPUB metadata XML", $options.epubMetadata)
        }
    }

    private var citations: some View {
        SettingsCard("Bibliography and citations", symbol: "quote.opening") {
            Toggle("Process citations with Pandoc citeproc", isOn: $options.processCitations)
            lines("Bibliography files", $options.bibliography, guidance: "One BibTeX, CSL JSON, or other bibliography path per line", browse: .files)
            if options.processCitations {
                path("Citation style (CSL)", $options.citationStyle)
                path("Citation abbreviations (JSON)", $options.citationAbbreviations)
            }
        }
    }

    private var advanced: some View {
        Group {
            SettingsCard("Template and includes", symbol: "doc.badge.gearshape") {
                path("Custom Pandoc template", $options.template)
                path("Include in header", $options.header)
                path("Include before body", $options.beforeBody)
                path("Include after body", $options.afterBody)
                lines("Template variables", $options.variables, guidance: "One key=value pair per line")
                lines("Additional metadata", $options.extraMetadata, guidance: "One key=value pair per line")
            }
            SettingsCard("Filters and diagnostics", symbol: "slider.horizontal.3") {
                lines("Lua filters", $options.luaFilters, guidance: "One script path per line", browse: .files)
                lines("Executable filters", $options.executableFilters, guidance: "One executable path per line", browse: .files)
                if options.format == .pdf {
                    lines("PDF engine arguments", $options.engineOptions, guidance: "One argument per line, such as -halt-on-error")
                }
                Toggle("Fail on Pandoc warnings", isOn: $options.failOnWarnings)
                Toggle("Verbose conversion log", isOn: $options.verbose)
            }
        }
    }

    private var captionPositions: [(String, String)] {
        [("default", "Pandoc default"), ("above", "Above"), ("below", "Below")]
    }

    private func labeled<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label).font(.subheadline.weight(.medium)).accessibilityHidden(true)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func field(_ title: String, _ value: Binding<String>, prompt: String = "Optional") -> some View {
        labeled(title) {
            TextField(title, text: value, prompt: Text(prompt))
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
        }
    }

    private func choice(_ title: String, _ value: Binding<String>, choices: [(String, String)]) -> some View {
        labeled(title) {
            Picker(title, selection: value) {
                ForEach(choices, id: \.0) { item in Text(item.1).tag(item.0) }
            }
            .labelsHidden()
        }
    }

    private func path(_ title: String, _ value: Binding<String>) -> some View {
        labeled(title) {
            HStack {
                TextField(title, text: value, prompt: Text("Optional"))
                    .labelsHidden()
                Button("Browse…") {
                    if let file = browseFiles().first { value.wrappedValue = file.path }
                }
                .accessibilityLabel("Browse for \(title)")
            }
        }
    }

    private enum Browse { case files, folders }

    private func lines(_ title: String, _ value: Binding<String>, guidance: String, browse: Browse? = nil) -> some View {
        labeled(title) {
            HStack(alignment: .top) {
                TextEditor(text: value)
                    .font(.system(.callout))
                    .frame(minHeight: 46, idealHeight: 50, maxHeight: 54)
                    .padding(3)
                    .background(.background, in: RoundedRectangle(cornerRadius: 5))
                    .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(.quaternary) }
                    .accessibilityLabel(title)
                    .accessibilityHint(guidance)
                if let browse {
                    Button("Add…") {
                        let urls = browseFiles(multiple: true, folders: browse == .folders)
                        if !urls.isEmpty {
                            let existing = value.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines)
                            value.wrappedValue = ([existing] + urls.map(\.path))
                                .filter { !$0.isEmpty }.joined(separator: "\n")
                        }
                    }
                    .accessibilityLabel("Add \(title)")
                }
            }
            Text(guidance).font(.caption).foregroundStyle(.secondary)
        }
    }

    private func browseFiles(multiple: Bool = false, folders: Bool = false) -> [URL] {
        let panel = NSOpenPanel()
        panel.canChooseFiles = !folders
        panel.canChooseDirectories = folders
        panel.allowsMultipleSelection = multiple
        return panel.runModal() == .OK ? panel.urls : []
    }
}

private struct SettingsCard<Content: View>: View {
    let title: String
    let symbol: String
    @ViewBuilder let content: Content

    init(_ title: String, symbol: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.symbol = symbol
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            Label(title, systemImage: symbol)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(15)
        .background(.background, in: RoundedRectangle(cornerRadius: 10))
        .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(.quaternary) }
    }
}
