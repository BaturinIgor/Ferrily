import UIKit

/// Draws the report on A4 or US Letter, whichever the user's region prints on.
@MainActor
enum ReportPDF {
    static var page: CGRect {
        let letter = ["US", "CA", "MX", "PH", "CL", "CO"].contains(Locale.current.region?.identifier ?? "")
        return letter ? CGRect(x: 0, y: 0, width: 612, height: 792) : CGRect(x: 0, y: 0, width: 595, height: 842)
    }

    static let margin: CGFloat = 48
    private static let ink = UIColor(red: 0.16, green: 0.10, blue: 0.08, alpha: 1)
    private static let muted = UIColor(red: 0.43, green: 0.35, blue: 0.32, alpha: 1)
    private static let accent = UIColor(red: 0.66, green: 0.22, blue: 0.10, alpha: 1)
    private static let faint = UIColor(red: 0.90, green: 0.86, blue: 0.83, alpha: 1)

    static func file(_ report: ReportData, plan: Plan) throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("Reports", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("Ferrily-report-\(DayKey.of(Date(), calendar: .current)).pdf")
        try render(report, plan: plan).write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }

    static func render(_ report: ReportData, plan: Plan) -> Data {
        let page = page
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [kCGPDFContextTitle as String: String(localized: "Iron report"), kCGPDFContextCreator as String: "Ferrily"]
        return UIGraphicsPDFRenderer(bounds: page, format: format).pdfData { context in
            var y = margin
            let width = page.width - margin * 2

            func newPage() {
                context.beginPage()
                y = margin
                draw(String(localized: "Made with Ferrily from the user's own log. Not a medical record."), at: page.height - margin + 12, size: 8, color: muted)
            }
            /// Draws wrapped text at `y` and moves `y` below it, starting a new page when needed.
            func text(_ string: String, size: CGFloat = 11, weight: UIFont.Weight = .regular, color: UIColor = ink, gap: CGFloat = 6) {
                let attributes: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color]
                let box = (string as NSString).boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
                                                            options: [.usesLineFragmentOrigin], attributes: attributes, context: nil)
                if y + box.height > page.height - margin - 10 { newPage() }
                (string as NSString).draw(with: CGRect(x: margin, y: y, width: width, height: box.height),
                                          options: [.usesLineFragmentOrigin], attributes: attributes, context: nil)
                y += ceil(box.height) + gap
            }
            func room(_ height: CGFloat) { if y + height > page.height - margin - 10 { newPage() } }

            newPage()
            let r = report.visit
            text(String(localized: "Iron report"), size: 22, weight: .heavy, gap: 2)
            text("\(r.from.formatted(date: .long, time: .omitted)) – \(r.to.formatted(date: .long, time: .omitted))", color: muted, gap: 14)
            let medicine = [plan.medicine, plan.dose, plan.notes].filter { !$0.isEmpty }.joined(separator: " · ")
            if !medicine.isEmpty { text(medicine, weight: .semibold, gap: 14) }

            text(String(localized: "Doses"), size: 14, weight: .bold)
            for line in ReportText.lines(report).prefix(3) { text(line) }
            y += 6
            room(CGFloat((report.days.count + 30) / 31) * 15 + 30)
            y = drawDays(report.days, in: context.cgContext, at: y, width: width) + 16

            if !r.effects.isEmpty || !report.notes.isEmpty {
                text(String(localized: "Side effects"), size: 14, weight: .bold)
                for line in ReportText.lines(report).dropFirst(3).prefix(r.effects.count) { text(line) }
                for note in report.notes { text(note, color: muted) }
                y += 10
            }

            for marker in BloodMarker.allCases {
                let own = report.allTests.filter { $0.marker == marker }.sorted { $0.at < $1.at }
                guard let unit = own.last?.unit else { continue }
                room(150)
                text("\(marker.label), \(unit.rawValue)", size: 14, weight: .bold)
                let points = own.map { ($0.at, $0.unit.convert($0.value, to: unit)) }
                y = drawLine(points, in: context.cgContext, at: y, width: width, labels: true) + 6
                text(own.map { "\($0.at.formatted(date: .numeric, time: .omitted)): \($0.unit.convert($0.value, to: unit).formatted())" }.joined(separator: "   "),
                     size: 9, color: muted, gap: 14)
            }

            let feelings = Feeling.allCases.filter { !FeelingTrend.points($0, in: report.checkIns).isEmpty }
            if !feelings.isEmpty {
                room(120)
                text(String(localized: "Weekly check-ins (own rating, 1 bad week to 5 good week)"), size: 14, weight: .bold)
                for feeling in feelings {
                    let scores = FeelingTrend.points(feeling, in: report.checkIns)
                    text("\(feeling.label): " + scores.map { String($0.score) }.joined(separator: "  "))
                }
                y += 10
            }

            let questions = plan.questions.trimmingCharacters(in: .whitespacesAndNewlines)
            if !questions.isEmpty {
                text(String(localized: "Questions"), size: 14, weight: .bold)
                text(questions)
            }
        }
    }

    private static func draw(_ string: String, at y: CGFloat, size: CGFloat, color: UIColor) {
        (string as NSString).draw(at: CGPoint(x: margin, y: y), withAttributes: [.font: UIFont.systemFont(ofSize: size), .foregroundColor: color])
    }

    /// One square per day, 31 to a row. Returns the y below the legend.
    private static func drawDays(_ days: [DayStatus], in cg: CGContext, at top: CGFloat, width: CGFloat) -> CGFloat {
        let columns = 31
        let cell = min(13, (width - CGFloat(columns - 1) * 3) / CGFloat(columns))
        for (index, status) in days.enumerated() {
            let rect = CGRect(x: margin + CGFloat(index % columns) * (cell + 3), y: top + CGFloat(index / columns) * (cell + 3),
                              width: cell, height: cell)
            let path = CGPath(roundedRect: rect, cornerWidth: 3, cornerHeight: 3, transform: nil)
            cg.addPath(path)
            switch status {
            case .taken:
                cg.setFillColor(accent.cgColor); cg.fillPath()
            case .partly:
                cg.setFillColor(accent.withAlphaComponent(0.4).cgColor); cg.fillPath()
            case .skipped, .missed:
                cg.setFillColor(faint.cgColor); cg.fillPath()
            case .rest, .open, .outside:
                cg.setStrokeColor(faint.cgColor); cg.setLineWidth(1); cg.strokePath()
            }
        }
        var y = top + CGFloat((days.count + columns - 1) / columns) * (cell + 3) + 4
        let legend = [String(localized: "Filled: taken"), String(localized: "Pale: partly"), String(localized: "Grey: skipped or not logged"),
                      String(localized: "Outline: no iron planned")].joined(separator: "   ")
        draw(legend, at: y, size: 8, color: muted)
        y += 12
        return y
    }

    /// A simple line chart. Returns the y below it.
    private static func drawLine(_ points: [(Date, Double)], in cg: CGContext, at top: CGFloat, width: CGFloat, labels: Bool) -> CGFloat {
        let box = CGRect(x: margin + 36, y: top + 4, width: width - 36, height: 90)
        guard let low = points.map(\.1).min(), let high = points.map(\.1).max(),
              let first = points.first?.0, let last = points.last?.0 else { return top }
        let pad = max(0.5, (high - low) * 0.2)
        let bottom = max(0, low - pad), ceiling = high + pad
        let span = max(1, last.timeIntervalSince(first))
        func place(_ point: (Date, Double)) -> CGPoint {
            let x = points.count == 1 ? box.midX : box.minX + CGFloat(point.0.timeIntervalSince(first) / span) * box.width
            return CGPoint(x: x, y: box.maxY - CGFloat((point.1 - bottom) / (ceiling - bottom)) * box.height)
        }
        cg.setStrokeColor(faint.cgColor)
        cg.setLineWidth(0.75)
        for step in 0...2 {
            let y = box.minY + box.height * CGFloat(step) / 2
            cg.move(to: CGPoint(x: box.minX, y: y)); cg.addLine(to: CGPoint(x: box.maxX, y: y)); cg.strokePath()
            if labels {
                let value = ceiling - (ceiling - bottom) * Double(step) / 2
                draw(value.formatted(.number.precision(.fractionLength(0...1))), at: y - 5, size: 8, color: muted)
            }
        }
        cg.setStrokeColor(accent.cgColor)
        cg.setLineWidth(2)
        cg.setLineJoin(.round)
        if points.count > 1 { cg.addLines(between: points.map(place)); cg.strokePath() }
        cg.setFillColor(accent.cgColor)
        for point in points {
            let p = place(point)
            cg.fillEllipse(in: CGRect(x: p.x - 3, y: p.y - 3, width: 6, height: 6))
        }
        return box.maxY + 4
    }
}
