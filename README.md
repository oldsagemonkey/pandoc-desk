# Pandoc Desk

Pandoc Desk is a native macOS SwiftUI app for turning Markdown into one PDF or EPUB. It requires macOS 14 or newer and Pandoc 3.14 or newer. PDF export also requires an installed PDF engine. The default is XeLaTeX, available with MacTeX. EPUB export only needs Pandoc.

## Convert a document

1. Drop Markdown files into the left pane or use **Add Markdown**. Use the arrow buttons below the list to put the files in reading order.
2. Select **PDF** or **EPUB**. The **Document** tab controls metadata and Markdown parsing. **Format** controls layout and output settings. **Citations** and **Advanced** contain bibliography, template, resource, and filter settings.
3. Select **Convert to PDF…** or **Convert to EPUB…** and choose where to save the result. Use **Open** or **Reveal** when the conversion finishes. Use **Log** to read any messages Pandoc produced.

Pandoc reads the files in list order. Enable **Parse each file separately** if chapters reuse footnote identifiers. Keep that option off when files share footnotes or link references. The app starts Pandoc in the first source's folder. By default it also resolves relative Markdown links and images from their individual source folders when there are sources in multiple folders. For shared resources, add search folders in **Document**.

Pandoc Desk searches the inherited PATH and common Homebrew, MacPorts, MacTeX, and local installation paths. Set a custom Pandoc executable in **Pandoc Desk › Settings** if needed.

## Build

Run `./build-app.sh` with Swift 6 or newer to build the ad-hoc-signed bundle in `.build`. To build directly into your Applications folder, run `./build-app.sh ~/Applications`. The build packages the app icon from `Resources/PandocDesk.png`.

[Pandoc User’s Guide](https://pandoc.org/MANUAL.html)
