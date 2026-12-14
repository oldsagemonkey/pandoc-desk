import Darwin
import Foundation

public enum OutputFormat: String, CaseIterable, Sendable {
    case pdf = "PDF", epub = "EPUB"

    public var fileExtension: String { rawValue.lowercased() }
}

public enum MarkdownReader: String, CaseIterable, Sendable {
    case pandoc = "markdown", github = "gfm", commonmark = "commonmark_x", multimarkdown = "markdown_mmd"

    public var title: String {
        switch self {
        case .pandoc: "Pandoc Markdown"
        case .github: "GitHub Flavored Markdown"
        case .commonmark: "CommonMark with extensions"
        case .multimarkdown: "MultiMarkdown"
        }
    }
}

public enum SmartPunctuation: String, CaseIterable, Sendable {
    case automatic = "Reader default", enabled = "On", disabled = "Off"
}

public enum PDFEngine: String, CaseIterable, Sendable {
    case xelatex, pdflatex, lualatex, latexmk, tectonic, typst, context, weasyprint, prince

    public var usesLaTeX: Bool {
        switch self {
        case .xelatex, .pdflatex, .lualatex, .latexmk, .tectonic: true
        default: false
        }
    }

    public var supportsSystemFonts: Bool {
        self == .xelatex || self == .lualatex || self == .tectonic
    }

    public var usesCSS: Bool { self == .weasyprint || self == .prince }
}

public struct ConversionOptions: Sendable {
    public var format: OutputFormat = .pdf

    public var title = ""
    public var subtitle = ""
    public var authors = ""
    public var date = ""
    public var language = ""
    public var metadataFile = ""
    public var extraMetadata = ""

    public var reader: MarkdownReader = .pandoc
    public var smartPunctuation: SmartPunctuation = .automatic
    public var fileScope = false
    public var rebasePaths = true
    public var stripComments = false
    public var headingShift = 0
    public var readerExtensions = ""
    public var resourceFolders = ""

    public var contents = false
    public var contentsDepth = 3
    public var numberSections = false
    public var highlightStyle = "default"
    public var figureCaptions = "default"
    public var tableCaptions = "default"
    public var processCitations = false
    public var bibliography = ""
    public var citationStyle = ""
    public var citationAbbreviations = ""

    public var engine: PDFEngine = .xelatex
    public var engineOptions = ""
    public var paperSize = ""
    public var documentClass = ""
    public var topLevelDivision = "default"
    public var fontSize = ""
    public var mainFont = ""
    public var sansFont = ""
    public var monoFont = ""
    public var mathFont = ""
    public var lineStretch = ""
    public var margin = ""
    public var landscape = false
    public var colorLinks = false
    public var listFigures = false
    public var listTables = false
    public var pdfCSS = ""

    public var epubVersion = "epub3"
    public var chapterDepth = 1
    public var epubTitlePage = true
    public var cover = ""
    public var epubCSS = ""
    public var epubFonts = ""
    public var epubMetadata = ""
    public var epubMath = "mathml"

    public var template = ""
    public var variables = ""
    public var header = ""
    public var beforeBody = ""
    public var afterBody = ""
    public var luaFilters = ""
    public var executableFilters = ""
    public var failOnWarnings = false
    public var verbose = false

    public init() {}

    public func arguments(inputs: [URL], output: URL) throws -> [String] {
        guard let first = inputs.first else { throw ConversionError("Add at least one Markdown file.") }
        var readerName = reader.rawValue
        if rebasePaths && inputs.contains(where: { $0.deletingLastPathComponent() != first.deletingLastPathComponent() }) {
            readerName += "+rebase_relative_paths"
        }
        if smartPunctuation != .automatic {
            readerName += smartPunctuation == .enabled ? "+smart" : "-smart"
        }
        let extensions = readerExtensions.split(whereSeparator: { $0.isWhitespace || $0 == "," }).joined()
        if !extensions.isEmpty {
            guard extensions.range(of: #"^([+-][a-zA-Z0-9_]+)+$"#, options: .regularExpression) != nil else {
                throw ConversionError("Enter Markdown extensions with a + or - before each name, such as +emoji -raw_html.")
            }
            readerName += extensions
        }

        var args = ["--from=\(readerName)", "--standalone", "--output=\(output.path)"]

        func option(_ name: String, _ value: String) {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { args.append("--\(name)=\(trimmed)") }
        }

        func flag(_ name: String, _ enabled: Bool) {
            if enabled { args.append("--\(name)") }
        }

        func metadata(_ name: String, _ value: String) {
            if !value.trimmed.isEmpty { option("metadata", "\(name)=\(value.trimmed)") }
        }

        func variable(_ name: String, _ value: String) {
            if !value.trimmed.isEmpty { option("variable", "\(name)=\(value.trimmed)") }
        }

        let folders = inputs.map { $0.deletingLastPathComponent().path } + resourceFolders.nonEmptyLines
        // Add one search list to preserve priority. A literal colon cannot be part of this option's paths.
        let searchableFolders = folders.filter { !$0.contains(":") }
        option("resource-path", (["."] + searchableFolders).uniqued().joined(separator: ":"))
        flag("file-scope", fileScope)
        flag("strip-comments", stripComments)
        if headingShift != 0 { option("shift-heading-level-by", String(headingShift)) }
        option("metadata-file", metadataFile)
        metadata("title", title)
        metadata("subtitle", subtitle)
        authors.nonEmptyLines.forEach { metadata("author", $0) }
        metadata("date", date)
        metadata("lang", language)
        extraMetadata.nonEmptyLines.forEach { option("metadata", $0) }
        flag("toc", contents)
        if contents { option("toc-depth", String(contentsDepth)) }
        flag("number-sections", numberSections)
        if highlightStyle != "default" { option("syntax-highlighting", highlightStyle) }
        if figureCaptions != "default" { option("figure-caption-position", figureCaptions) }
        if tableCaptions != "default" { option("table-caption-position", tableCaptions) }

        bibliography.nonEmptyLines.forEach { option("bibliography", $0) }
        if processCitations {
            option("csl", citationStyle)
            option("citation-abbreviations", citationAbbreviations)
        }
        option("template", template)
        option("include-in-header", header)
        option("include-before-body", beforeBody)
        option("include-after-body", afterBody)
        luaFilters.nonEmptyLines.forEach { option("lua-filter", $0) }
        executableFilters.nonEmptyLines.forEach { option("filter", $0) }
        flag("citeproc", processCitations)

        switch format {
        case .pdf:
            option("pdf-engine", engine.rawValue)
            engineOptions.nonEmptyLines.forEach { option("pdf-engine-opt", $0) }
            if engine.usesLaTeX {
                variable("papersize", paperSize)
                variable("documentclass", documentClass)
                if topLevelDivision != "default" { option("top-level-division", topLevelDivision) }
                variable("fontsize", fontSize)
                if engine.supportsSystemFonts {
                    variable("mainfont", mainFont)
                    variable("sansfont", sansFont)
                    variable("monofont", monoFont)
                    variable("mathfont", mathFont)
                }
                variable("linestretch", lineStretch)
                variable("geometry", margin.trimmed.isEmpty ? "" : "margin=\(margin.trimmed)")
                if landscape { option("variable", "geometry=landscape") }
                flag("list-of-figures", listFigures)
                flag("list-of-tables", listTables)
                if colorLinks { option("variable", "colorlinks") }
            }
            if engine.usesCSS {
                pdfCSS.nonEmptyLines.forEach { option("css", $0) }
            }
        case .epub:
            option("to", epubVersion)
            option("split-level", String(chapterDepth))
            if !epubTitlePage { option("epub-title-page", "false") }
            option("epub-cover-image", cover)
            epubCSS.nonEmptyLines.forEach { option("css", $0) }
            epubFonts.nonEmptyLines.forEach { option("epub-embed-font", $0) }
            option("epub-metadata", epubMetadata)
            option("math-method", epubMath)
        }

        variables.nonEmptyLines.forEach { option("variable", $0) }
        flag("fail-if-warnings", failOnWarnings)
        flag("verbose", verbose)
        args.append("--")
        args.append(contentsOf: inputs.map(\.path))
        return args
    }
}

struct ConversionError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var nonEmptyLines: [String] {
        split(whereSeparator: \.isNewline).map { String($0).trimmed }.filter { !$0.isEmpty }
    }
}

extension Array where Element: Hashable {
    func uniqued() -> Self {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}

public enum Pandoc {
    public static var environment: [String: String] {
        var environment = ProcessInfo.processInfo.environment
        let systemLocations = ["/opt/homebrew/bin", "/usr/local/bin", "/Library/TeX/texbin",
                               "/opt/local/bin", "/usr/bin", "/bin"]
        let userLocations = [".local/bin", ".cargo/bin"].map {
            FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent($0).path
        }
        let path = (environment["PATH"] ?? "").split(separator: ":").map(String.init)
        environment["PATH"] = (path + systemLocations + userLocations)
            .filter { $0.hasPrefix("/") }.uniqued().joined(separator: ":")
        return environment
    }

    public static func executable(named name: String) -> URL? {
        let paths = (environment["PATH"] ?? "").split(separator: ":")
        return paths.lazy.map { URL(fileURLWithPath: String($0)).appendingPathComponent(name) }
            .first(where: isExecutable)
    }

    public static func locate(override: String) -> URL? {
        if override.trimmed.isEmpty { return executable(named: "pandoc") }
        let url = URL(fileURLWithPath: (override.trimmed as NSString).expandingTildeInPath)
        return isExecutable(url) ? url : nil
    }

    private static func isExecutable(_ url: URL) -> Bool {
        let files = FileManager.default
        var isDirectory: ObjCBool = false
        return files.fileExists(atPath: url.path, isDirectory: &isDirectory)
            && !isDirectory.boolValue && files.isExecutableFile(atPath: url.path)
    }

    public static let markdownExtensions = ["md", "markdown", "mdown", "mkd", "mkdn", "mdwn", "mkdown", "mdtxt", "mdtext", "rmd", "qmd"]

    public static func isMarkdown(_ url: URL) -> Bool {
        url.isFileURL && markdownExtensions.contains(url.pathExtension.lowercased())
            && (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == false
    }
}

public struct ConversionRequest: Sendable {
    public let inputs: [URL]
    public let destination: URL
    public let options: ConversionOptions
    public let pandoc: URL
    public let replaceExisting: Bool

    public init(inputs: [URL], destination: URL, options: ConversionOptions, pandoc: URL, replaceExisting: Bool) {
        self.inputs = inputs
        self.destination = destination
        self.options = options
        self.pandoc = pandoc
        self.replaceExisting = replaceExisting
    }

    public func run() throws -> String {
        guard let first = inputs.first else { throw ConversionError("Add at least one Markdown file.") }
        guard destination.pathExtension.lowercased() == options.format.fileExtension else {
            throw ConversionError("Choose a destination ending in .\(options.format.fileExtension).")
        }
        if options.format == .pdf && Pandoc.executable(named: options.engine.rawValue) == nil {
            throw ConversionError("The PDF engine \(options.engine.rawValue) was not found. Choose an installed engine or install one, such as XeLaTeX via MacTeX.")
        }

        let files = FileManager.default
        let directory = destination.deletingLastPathComponent()
            .appendingPathComponent(".pandocdesk-\(UUID().uuidString)", isDirectory: true)
        try files.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? files.removeItem(at: directory) }

        let temporaryOutput = directory.appendingPathComponent(destination.lastPathComponent)
        let log = directory.appendingPathComponent("conversion.log")
        guard files.createFile(atPath: log.path, contents: nil) else {
            throw ConversionError("Could not create the conversion log in the destination folder.")
        }
        let handle = try FileHandle(forUpdating: log)
        defer { try? handle.close() }

        let process = Process()
        process.executableURL = pandoc
        process.arguments = try options.arguments(inputs: inputs, output: temporaryOutput)
        process.currentDirectoryURL = first.deletingLastPathComponent()
        process.environment = Pandoc.environment
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = handle
        process.standardError = handle
        try process.run()
        process.waitUntilExit()
        let logSize = try handle.seekToEnd()
        let logLimit: UInt64 = 128 * 1024
        try handle.seek(toOffset: logSize > logLimit ? logSize - logLimit : 0)
        let captured = String(decoding: try handle.readToEnd() ?? Data(), as: UTF8.self).trimmed
        let diagnostics = logSize > logLimit ? "Earlier output was omitted.\n\n" + captured : captured

        guard process.terminationStatus == 0 else {
            throw ConversionError("Pandoc exited with status \(process.terminationStatus)." +
                                  (diagnostics.isEmpty ? "" : "\n\n\(diagnostics)"))
        }

        let result = temporaryOutput.withUnsafeFileSystemRepresentation { source in
            destination.withUnsafeFileSystemRepresentation { target in
                renameatx_np(AT_FDCWD, source, AT_FDCWD, target, replaceExisting ? 0 : UInt32(RENAME_EXCL))
            }
        }
        if result != 0 {
            let code = errno
            if code == EEXIST {
                throw ConversionError("A file already exists at this destination. Choose another name or confirm replacing it.")
            }
            throw ConversionError("Could not save \(destination.lastPathComponent). \(String(cString: strerror(code)))")
        }
        return diagnostics
    }
}
