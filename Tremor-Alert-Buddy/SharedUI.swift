import SwiftUI
import UIKit

struct AppScreenBackground: View {
    var body: some View {
        Color(uiColor: .systemGroupedBackground)
            .ignoresSafeArea()
    }
}

struct AppCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            content
        }
        .padding(14)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }
}

struct LineChartView: View {
    let values: [Double]
    let color: Color

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            let maxValue = values.max() ?? 1
            let minValue = values.min() ?? 0
            let range = max(maxValue - minValue, 1)

            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(color.opacity(0.08))

                Path { path in
                    for (index, value) in values.enumerated() {
                        let x = CGFloat(index) / CGFloat(max(values.count - 1, 1)) * width
                        let normalized = (value - minValue) / range
                        let y = height - (CGFloat(normalized) * (height - 10)) - 5
                        if index == 0 {
                            path.move(to: CGPoint(x: x, y: y))
                        } else {
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }
                }
                .stroke(color, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            }
        }
    }
}

struct MultiMetricChartView: View {
    let tremor: [Double]
    let stiffness: [Double]
    let balance: [Double]

    var body: some View {
        GeometryReader { proxy in
            let allValues = tremor + stiffness + balance
            let maxValue = allValues.max() ?? 1
            let minValue = allValues.min() ?? 0
            let range = max(maxValue - minValue, 1)

            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.blue.opacity(0.06))

                metricPath(values: tremor, size: proxy.size, minValue: minValue, range: range)
                    .stroke(Color.blue, style: StrokeStyle(lineWidth: 2.8, lineCap: .round))

                metricPath(values: stiffness, size: proxy.size, minValue: minValue, range: range)
                    .stroke(Color.orange, style: StrokeStyle(lineWidth: 2.8, lineCap: .round))

                metricPath(values: balance, size: proxy.size, minValue: minValue, range: range)
                    .stroke(Color.green, style: StrokeStyle(lineWidth: 2.8, lineCap: .round))
            }
        }
    }

    private func metricPath(values: [Double], size: CGSize, minValue: Double, range: Double) -> Path {
        Path { path in
            for (index, value) in values.enumerated() {
                let x = CGFloat(index) / CGFloat(max(values.count - 1, 1)) * size.width
                let normalized = (value - minValue) / range
                let y = size.height - (CGFloat(normalized) * (size.height - 12)) - 6
                if index == 0 {
                    path.move(to: CGPoint(x: x, y: y))
                } else {
                    path.addLine(to: CGPoint(x: x, y: y))
                }
            }
        }
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

enum PDFExporter {
    static func exportSymptomReport(profile: UserProfile, entries: [SymptomEntry], window: TrendWindow) -> URL? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("tremor-report-\(UUID().uuidString).pdf")
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 612, height: 792))

        do {
            try renderer.writePDF(to: url) { context in
                context.beginPage()

                let title = "Tremor Alert Report"
                let subtitle = "\(window.title) summary for \(profile.name.isEmpty ? "Patient" : profile.name)"
                let dateLine = "Generated: \(Date.now.formatted(date: .abbreviated, time: .shortened))"

                title.draw(at: CGPoint(x: 40, y: 36), withAttributes: [.font: UIFont.boldSystemFont(ofSize: 26)])
                subtitle.draw(at: CGPoint(x: 40, y: 70), withAttributes: [.font: UIFont.systemFont(ofSize: 16)])
                dateLine.draw(at: CGPoint(x: 40, y: 94), withAttributes: [.font: UIFont.systemFont(ofSize: 13), .foregroundColor: UIColor.secondaryLabel])

                var y: CGFloat = 130
                let header = "Date                      Tremor   Stiffness   Balance"
                header.draw(at: CGPoint(x: 40, y: y), withAttributes: [.font: UIFont.boldSystemFont(ofSize: 14)])
                y += 24

                for entry in entries.suffix(20) {
                    let line = "\(entry.date.formatted(date: .abbreviated, time: .omitted).padding(toLength: 25, withPad: " ", startingAt: 0))  \(format(entry.tremor))      \(format(entry.stiffness))         \(format(entry.balance))"
                    line.draw(at: CGPoint(x: 40, y: y), withAttributes: [.font: UIFont.monospacedSystemFont(ofSize: 12, weight: .regular)])
                    y += 18
                    if y > 740 {
                        context.beginPage()
                        y = 40
                    }
                }
            }
            return url
        } catch {
            return nil
        }
    }

    private static func format(_ value: Double) -> String {
        String(format: "%.1f", value)
    }
}
