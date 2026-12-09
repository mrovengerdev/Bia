import UIKit

/// Renders a `GeneticReport` as a multi-page US-letter PDF with Core Graphics.
enum ReportPDF {
    static func render(report: GeneticReport, profile: PatientProfile) -> URL {
        let bounds = CGRect(x: 0, y: 0, width: 612, height: 792)
        let meta = [kCGPDFContextTitle as String: "Bia genomic report \(report.id)",
                    kCGPDFContextCreator as String: "Bia"]
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = meta

        // Pass 1 counts pages so footers can read "n / total".
        var total = 0
        _ = UIGraphicsPDFRenderer(bounds: bounds, format: format).pdfData { ctx in
            total = Layout(ctx: ctx, bounds: bounds, totalPages: 0).draw(report: report, profile: profile)
        }
        let data = UIGraphicsPDFRenderer(bounds: bounds, format: format).pdfData { ctx in
            _ = Layout(ctx: ctx, bounds: bounds, totalPages: total).draw(report: report, profile: profile)
        }

        let safeID = report.id.filter { $0.isLetter || $0.isNumber || $0 == "-" }
        let url = FileManager.default.temporaryDirectory.appending(path: "Bia-Report-\(safeID).pdf")
        try? data.write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }

    // MARK: - Layout

    private final class Layout {
        let ctx: UIGraphicsPDFRendererContext
        let bounds: CGRect
        let totalPages: Int
        let margin: CGFloat = 54
        let footerHeight: CGFloat = 46
        var y: CGFloat = 0
        var page = 0

        static let ink = UIColor(red: 0.055, green: 0.059, blue: 0.055, alpha: 1)
        static let muted = UIColor(red: 0.369, green: 0.384, blue: 0.357, alpha: 1)
        static let green = UIColor(red: 0.169, green: 0.890, blue: 0.478, alpha: 1)
        static let rule = UIColor(red: 0.812, green: 0.808, blue: 0.776, alpha: 1)

        init(ctx: UIGraphicsPDFRendererContext, bounds: CGRect, totalPages: Int) {
            self.ctx = ctx
            self.bounds = bounds
            self.totalPages = totalPages
        }

        var contentWidth: CGFloat { bounds.width - margin * 2 }
        var limit: CGFloat { bounds.height - margin - footerHeight }

        func font(_ name: String, _ size: CGFloat) -> UIFont {
            UIFont(name: name, size: size) ?? .systemFont(ofSize: size)
        }
        func display(_ s: CGFloat) -> UIFont { font("ArchivoRoman-ExpandedBlack", s) }
        func body(_ s: CGFloat) -> UIFont { font("Inter-Regular", s) }
        func semibold(_ s: CGFloat) -> UIFont { font("Inter-SemiBold", s) }
        func mono(_ s: CGFloat) -> UIFont { font("JetBrainsMonoRoman-Regular", s) }

        func attributed(_ text: String, font: UIFont, color: UIColor = ink, kern: CGFloat = 0, lineSpacing: CGFloat = 2) -> NSAttributedString {
            let style = NSMutableParagraphStyle()
            style.lineSpacing = lineSpacing
            style.lineBreakMode = .byWordWrapping
            return NSAttributedString(string: text, attributes: [
                .font: font, .foregroundColor: color, .kern: kern, .paragraphStyle: style,
            ])
        }

        func height(_ s: NSAttributedString, width: CGFloat) -> CGFloat {
            ceil(s.boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
                                options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil).height)
        }

        func newPage() {
            ctx.beginPage()
            page += 1
            y = margin
            drawFooter()
        }

        func ensure(_ h: CGFloat) {
            if y + h > limit { newPage() }
        }

        /// Draws a paragraph, keeping it whole when it fits on a page.
        @discardableResult
        func text(_ s: NSAttributedString, x: CGFloat? = nil, width: CGFloat? = nil, gap: CGFloat = 0) -> CGFloat {
            let w = width ?? contentWidth
            let h = height(s, width: w)
            ensure(h)
            s.draw(with: CGRect(x: x ?? margin, y: y, width: w, height: h),
                   options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
            y += h + gap
            return h
        }

        func line(color: UIColor = ink, width: CGFloat = 0.75, gap: CGFloat = 0) {
            ensure(width + gap)
            color.setStroke()
            let p = UIBezierPath()
            p.lineWidth = width
            p.move(to: CGPoint(x: margin, y: y))
            p.addLine(to: CGPoint(x: bounds.width - margin, y: y))
            p.stroke()
            y += width + gap
        }

        func label(_ s: String, gap: CGFloat = 4) {
            text(attributed(s.uppercased(), font: mono(7.5), color: Layout.muted, kern: 1.2), gap: gap)
        }

        func drawFooter() {
            let ruleY = bounds.height - margin - footerHeight + 14
            Layout.rule.setStroke()
            let p = UIBezierPath()
            p.lineWidth = 0.5
            p.move(to: CGPoint(x: margin, y: ruleY))
            p.addLine(to: CGPoint(x: bounds.width - margin, y: ruleY))
            p.stroke()

            let disclaimer = attributed(
                "Educational information, not a diagnosis. Discuss these results with a licensed clinician or genetic counselor before making health decisions.",
                font: body(7), color: Layout.muted, lineSpacing: 1)
            let numberWidth: CGFloat = 70
            let w = contentWidth - numberWidth - 12
            disclaimer.draw(with: CGRect(x: margin, y: ruleY + 6, width: w, height: 30),
                            options: [.usesLineFragmentOrigin], context: nil)
            let number = attributed(totalPages > 0 ? "PAGE \(page) / \(totalPages)" : "PAGE \(page)",
                                    font: mono(7.5), color: Layout.muted, kern: 1)
            let nh = height(number, width: numberWidth)
            number.draw(with: CGRect(x: bounds.width - margin - numberWidth, y: ruleY + 6, width: numberWidth, height: nh),
                        options: [.usesLineFragmentOrigin], context: nil)
        }

        // MARK: Content

        func draw(report: GeneticReport, profile: PatientProfile) -> Int {
            newPage()
            drawHeader(report: report, profile: profile)
            for (index, finding) in report.findings.enumerated() {
                drawFinding(finding, index: index + 1)
            }
            return page
        }

        func drawHeader(report: GeneticReport, profile: PatientProfile) {
            let df = DateFormatter()
            df.dateFormat = "yyyy.MM.dd"
            df.locale = Locale(identifier: "en_US_POSIX")

            // Brand block + mono tag.
            Layout.green.setFill()
            UIBezierPath(rect: CGRect(x: margin, y: y, width: 34, height: 34)).fill()
            let b = attributed("B", font: display(20))
            b.draw(at: CGPoint(x: margin + 11, y: y + 7))
            let tag = attributed("GENOMIC REPORT // WHOLE GENOME", font: mono(8), color: Layout.muted, kern: 1.4)
            tag.draw(at: CGPoint(x: margin + 46, y: y + 13))
            y += 52

            text(attributed("BIA REPORT", font: display(26), kern: -0.3), gap: 14)
            line(width: 1.5, gap: 12)

            let name = profile.fullName.isEmpty ? "—" : profile.fullName
            let columns: [(String, String)] = [
                ("Patient", name),
                ("Date of birth", df.string(from: profile.dateOfBirth)),
                ("Report ID", report.id),
                ("Released", df.string(from: report.releasedAt)),
                ("Coverage", String(format: "%.0f× mean depth", report.coverage)),
                ("Variants called", report.variantsCalled.formatted()),
            ]
            let colWidth = (contentWidth - 24) / 2
            var rowY = y
            for (i, item) in columns.enumerated() {
                let x = margin + (i % 2 == 0 ? 0 : colWidth + 24)
                let l = attributed(item.0.uppercased(), font: mono(7.5), color: Layout.muted, kern: 1.2)
                let v = attributed(item.1, font: semibold(11))
                l.draw(with: CGRect(x: x, y: rowY, width: colWidth, height: 12), options: [.usesLineFragmentOrigin], context: nil)
                let vh = height(v, width: colWidth)
                v.draw(with: CGRect(x: x, y: rowY + 12, width: colWidth, height: vh), options: [.usesLineFragmentOrigin], context: nil)
                if i % 2 == 1 || i == columns.count - 1 { rowY += 12 + vh + 12 }
            }
            y = rowY
            line(width: 0.75, gap: 18)

            let count = report.findings.count
            text(attributed("\(count) \(count == 1 ? "FINDING" : "FINDINGS")", font: display(13), kern: -0.1), gap: 14)
        }

        func drawFinding(_ f: Finding, index: Int) {
            // Keep title block together with the start of its summary.
            let title = attributed(f.title.uppercased(), font: display(13), kern: -0.1)
            let meta = attributed("\(f.category.label)  //  \(f.gene)  \(f.variant)  //  \(f.zygosity)",
                                  font: mono(8), color: Layout.muted, kern: 0.4)
            let summary = attributed(f.summary, font: body(9.5), lineSpacing: 3)
            let lead = height(title, width: contentWidth - 22) + 6 + height(meta, width: contentWidth) + 24
                + min(height(summary, width: contentWidth), 40) + 20
            ensure(lead)

            line(color: Layout.rule, width: 0.75, gap: 14)

            // Index tag + title.
            let tagRect = CGRect(x: margin, y: y, width: 18, height: 14)
            Layout.green.setFill()
            UIBezierPath(rect: tagRect).fill()
            attributed(String(format: "%02d", index), font: mono(7.5), kern: 0.5)
                .draw(at: CGPoint(x: tagRect.minX + 3, y: tagRect.minY + 2))
            text(title, x: margin + 26, width: contentWidth - 26, gap: 6)
            text(meta, gap: 8)

            // Significance chip.
            let sig = attributed(f.significance.label.uppercased(), font: mono(8), kern: 1)
            let sw = ceil(sig.size().width) + 14
            ensure(20)
            (f.significance.isActionable ? Layout.green : Layout.rule).setFill()
            UIBezierPath(rect: CGRect(x: margin, y: y, width: sw, height: 16)).fill()
            Layout.ink.setStroke()
            let border = UIBezierPath(rect: CGRect(x: margin, y: y, width: sw, height: 16))
            border.lineWidth = 0.75
            border.stroke()
            sig.draw(at: CGPoint(x: margin + 7, y: y + 3.5))
            y += 26

            text(summary, gap: 10)

            if let l = f.likelihood {
                label("Likelihood")
                let yours = (l.yourRisk * 100).formatted(.number.precision(.fractionLength(0...1)))
                let pop = (l.populationRisk * 100).formatted(.number.precision(.fractionLength(0...1)))
                text(attributed("Your estimated lifetime risk: \(yours)%   ·   General population: \(pop)%",
                                font: semibold(9.5)), gap: 3)
                text(attributed(l.explanation, font: body(9.5), lineSpacing: 3), gap: 10)
            }
            bulletBlock("Preventive measures", f.preventiveMeasures)
            bulletBlock("Potential treatments", f.potentialTreatments)
            y += 8
        }

        func bulletBlock(_ title: String, _ items: [String]) {
            guard !items.isEmpty else { return }
            let first = attributed("•  " + items[0], font: body(9.5), lineSpacing: 3)
            ensure(12 + height(first, width: contentWidth - 12))
            label(title)
            for item in items {
                let s = attributed(item, font: body(9.5), lineSpacing: 3)
                let h = height(s, width: contentWidth - 14)
                ensure(h)
                attributed("•", font: body(9.5)).draw(at: CGPoint(x: margin + 2, y: y))
                s.draw(with: CGRect(x: margin + 14, y: y, width: contentWidth - 14, height: h),
                       options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
                y += h + 3
            }
            y += 7
        }
    }
}
