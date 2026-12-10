import CoreTransferable
import StayCore
import UIKit
import UniformTypeIdentifiers

/// Travel history report (PDF) and spreadsheet (CSV), generated when shared.
struct TravelExport: Transferable {
    let trips: [Trip]
    let rules: [StayRule]

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .pdf) { $0.pdf() }
            .suggestedFileName("StayCount Travel Report.pdf")
    }

    func csv() -> Data {
        let today = Day.today()
        func esc(_ s: String) -> String { "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }
        var lines = ["Country code,Country,Entry,Exit,Days,Note"]
        for t in trips.sorted(by: { $0.entry < $1.entry }) {
            lines.append([t.country, esc(Countries.name(t.country)), t.entry.iso, t.exit?.iso ?? "",
                          String(t.length(today: today)), esc(t.note)].joined(separator: ","))
        }
        return Data(lines.joined(separator: "\n").utf8)
    }

    func pdf() -> Data {
        let engine = StayEngine(trips: trips)
        let today = engine.today
        var text: [(String, UIFont)] = []
        let h1 = UIFont.boldSystemFont(ofSize: 20), h2 = UIFont.boldSystemFont(ofSize: 14)
        let body = UIFont.systemFont(ofSize: 10), mono = UIFont.monospacedDigitSystemFont(ofSize: 10, weight: .regular)

        text.append(("Travel Day Report", h1))
        text.append(("Generated \(today.formatted) by StayCount. Entry and exit days both count as days present.", body))
        text.append(("", body))

        text.append(("Rule status", h2))
        for rule in rules {
            let s = engine.status(rule)
            let h = s.headline(rule.kind)
            var line = "\(rule.name): \(h.value) \(h.caption) (period from \(s.periodStart.formatted))"
            if let v = s.firstViolation { line += " — exceeds limit on \(v.formatted)" }
            text.append((line, body))
        }
        text.append(("", body))

        let year = Day(year: today.year, month: 1, day: 1)
        for (title, from) in [("Days per country, \(today.year)", year), ("Days per country, last 365 days", today.advanced(by: -364))] {
            text.append((title, h2))
            for row in engine.daysPerCountry(from: from, to: today) {
                text.append(("\(row.country)  \(Countries.name(row.country)): \(row.days)", mono))
            }
            text.append(("", body))
        }

        text.append(("All trips", h2))
        for t in trips.sorted(by: { $0.entry < $1.entry }) {
            let exit = t.exit?.iso ?? "present"
            let note = t.note.isEmpty ? "" : "  — \(t.note)"
            text.append(("\(t.entry.iso) → \(exit)  \(t.country) \(Countries.name(t.country))  (\(t.length(today: today)) days)\(note)", mono))
        }
        text.append(("", body))
        text.append(("Informational only. Not legal or tax advice. Verify with the relevant authority.", body))

        let page = CGRect(x: 0, y: 0, width: 612, height: 792)
        let margin: CGFloat = 48
        return UIGraphicsPDFRenderer(bounds: page).pdfData { ctx in
            ctx.beginPage()
            var y = margin
            for (line, font) in text {
                let str = NSAttributedString(string: line.isEmpty ? " " : line, attributes: [.font: font])
                let height = str.boundingRect(with: CGSize(width: page.width - 2 * margin, height: .greatestFiniteMagnitude),
                                              options: .usesLineFragmentOrigin, context: nil).height + 4
                if y + height > page.height - margin {
                    ctx.beginPage()
                    y = margin
                }
                str.draw(with: CGRect(x: margin, y: y, width: page.width - 2 * margin, height: height),
                         options: .usesLineFragmentOrigin, context: nil)
                y += height
            }
        }
    }
}

/// CSV flavour for spreadsheets / accountants.
struct CSVExport: Transferable {
    let export: TravelExport
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { $0.export.csv() }
            .suggestedFileName("StayCount Trips.csv")
    }
}
