import Foundation

struct ImageMetrics: Codable {
    let image: String
    let cropped: Bool
    let predictedWords: Int
    let groundTruthWords: Int
    let matches: Int
    let precision: Double
    let recall: Double
    let f1: Double
    let cer: Double
}

struct AggregateMetrics: Codable {
    let images: Int
    let predictedWords: Int
    let groundTruthWords: Int
    let matches: Int
    let precision: Double
    let recall: Double
    let f1: Double
    let cer: Double
    let cropSuccessRate: Double
}

struct EvaluationReport: Codable {
    let generatedAt: String
    let environment: String
    let dataset: String
    let baseline: Bool
    let aggregate: AggregateMetrics
    let images: [ImageMetrics]
}

enum ReportWriter {

    static func round(_ value: Double) -> Double {
        (value * 10_000).rounded() / 10_000
    }

    static func makeReport(
        datasetPath: String,
        environment: String,
        images: [ImageMetrics],
        aggregate: AggregateMetrics
    ) -> EvaluationReport {
        let formatter = ISO8601DateFormatter()
        return EvaluationReport(
            generatedAt: formatter.string(from: Date()),
            environment: environment,
            dataset: datasetPath,
            baseline: true,
            aggregate: aggregate,
            images: images
        )
    }

    @discardableResult
    static func write(_ report: EvaluationReport, to url: URL) throws -> URL {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(report)
        try data.write(to: url, options: .atomic)
        return url
    }

    static func printSummary(_ report: EvaluationReport, reportURL: URL) {
        let aggregate = report.aggregate
        print("WordPick OCR evaluation — baseline run (no hard threshold)")
        print("Environment: \(report.environment)")
        print("Dataset: \(aggregate.images) images, \(aggregate.groundTruthWords) ground-truth words")
        print("Pipeline: document-crop + word-ocr")
        print(String(format: "Crop success: %.0f%%", aggregate.cropSuccessRate * 100))
        print(
            String(
                format: "Word-level  P=%.3f  R=%.3f  F1=%.3f  (matches %d/%d, predicted %d)",
                aggregate.precision,
                aggregate.recall,
                aggregate.f1,
                aggregate.matches,
                aggregate.groundTruthWords,
                aggregate.predictedWords
            )
        )
        print(String(format: "Line-level  CER=%.3f", aggregate.cer))
        print("Report: \(reportURL.path)")
    }
}
