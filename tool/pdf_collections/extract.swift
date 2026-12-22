// Extracts the text of a Gurbani PDF (old ASCII Gurmukhi fonts like GurbaniAkhar) page by page.
//
//   swift tool/pdf_collections/extract.swift <in.pdf> <out.txt>
//
// Output: "=== page N" before each page, then the page text, still in the ASCII font encoding.
// bin/pdf_collections.dart cleans it (many of these PDFs draw every glyph 2-4 times for a
// bold look, so the text repeats), converts it to Gurmukhi and matches it with the database.
import Foundation
import PDFKit

let args = CommandLine.arguments
guard args.count == 3, let doc = PDFDocument(url: URL(fileURLWithPath: args[1])) else {
  FileHandle.standardError.write("usage: swift extract.swift <in.pdf> <out.txt>\n".data(using: .utf8)!)
  exit(1)
}

var out = ""
for p in 0..<doc.pageCount {
  out += "=== page \(p + 1)\n"
  out += (doc.page(at: p)?.string ?? "") + "\n"
}
try! out.write(toFile: args[2], atomically: true, encoding: .utf8)
print("\(doc.pageCount) pages -> \(args[2])")
