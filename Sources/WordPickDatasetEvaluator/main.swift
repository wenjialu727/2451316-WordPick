import CoreGraphics
import Foundation
import ImageIO
import WordPickCore
import WordPickVision

// 数据集评估入口：逐图跑 document-crop + word-ocr，计算词级 P/R/F1 与行级 CER，
// 写出 evaluation-report.json 并打印摘要。首次运行只记录 baseline，不设硬门槛。

func loadCGImage(at url: URL) -> CGImage? {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(source, 0, nil)
}

func run() -> Int32 {
    let fileManager = FileManager.default
    let datasetRoot = URL(fileURLWithPath: fileManager.currentDirectoryPath)
        .appendingPathComponent("dataset")
    let groundTruthURL = datasetRoot.appendingPathComponent("ground-truth.json")

    guard let groundTruthData = try? Data(contentsOf: groundTruthURL) else {
        print("error: cannot read \(groundTruthURL.path)")
        return 1
    }

    let groundTruth: GroundTruthFile
    do {
        groundTruth = try JSONDecoder().decode(GroundTruthFile.self, from: groundTruthData)
    } catch {
        print("error: cannot decode ground truth: \(error)")
        return 1
    }

    var imageMetrics: [ImageMetrics] = []
    var totalPredicted = 0
    var totalTruth = 0
    var totalMatches = 0
    var totalDistance = 0
    var totalCharacters = 0
    var croppedCount = 0

    for entry in groundTruth.images {
        let imageURL = datasetRoot
            .appendingPathComponent("images")
            .appendingPathComponent(entry.image)
        guard let image = loadCGImage(at: imageURL) else {
            print("error: cannot load image \(imageURL.path)")
            return 1
        }

        let crop = DocumentCropper.rectify(image)
        if crop.cropped { croppedCount += 1 }

        let tokens: [WordToken]
        do {
            tokens = try WordOCR.recognizeWords(in: crop.image)
        } catch {
            print("error: OCR failed on \(entry.image): \(error)")
            return 1
        }

        let matches = Metrics.matchCount(predicted: tokens, truth: entry.words)
        // 召回率分母只算已人工核对的真值词，`unknown` 行 / 词不参与。
        let verifiedTruthCount = Metrics.verifiedWordCount(entry.words)
        let precision = tokens.isEmpty ? 0 : Double(matches) / Double(tokens.count)
        let recall = verifiedTruthCount == 0 ? 0 : Double(matches) / Double(verifiedTruthCount)
        let f1 = (precision + recall) > 0 ? 2 * precision * recall / (precision + recall) : 0

        let lines = Metrics.groupIntoLines(tokens)
        let cer = Metrics.characterErrorRate(predicted: lines, truth: entry.lines)

        totalPredicted += tokens.count
        totalTruth += verifiedTruthCount
        totalMatches += matches
        totalDistance += cer.distance
        totalCharacters += cer.characters

        imageMetrics.append(
            ImageMetrics(
                image: entry.image,
                cropped: crop.cropped,
                predictedWords: tokens.count,
                groundTruthWords: verifiedTruthCount,
                matches: matches,
                precision: ReportWriter.round(precision),
                recall: ReportWriter.round(recall),
                f1: ReportWriter.round(f1),
                cer: ReportWriter.round(cer.rate)
            )
        )

        print(
            String(
                format: "  %@  cropped=%@  words=%d/%d  P=%.3f R=%.3f F1=%.3f  CER=%.3f",
                entry.image,
                crop.cropped ? "yes" : "no",
                tokens.count,
                verifiedTruthCount,
                precision,
                recall,
                f1,
                cer.rate
            )
        )
    }

    let precision = totalPredicted > 0 ? Double(totalMatches) / Double(totalPredicted) : 0
    let recall = totalTruth > 0 ? Double(totalMatches) / Double(totalTruth) : 0
    let f1 = (precision + recall) > 0 ? 2 * precision * recall / (precision + recall) : 0
    let aggregate = AggregateMetrics(
        images: imageMetrics.count,
        predictedWords: totalPredicted,
        groundTruthWords: totalTruth,
        matches: totalMatches,
        precision: ReportWriter.round(precision),
        recall: ReportWriter.round(recall),
        f1: ReportWriter.round(f1),
        cer: ReportWriter.round(totalCharacters > 0 ? Double(totalDistance) / Double(totalCharacters) : 0),
        cropSuccessRate: ReportWriter.round(
            imageMetrics.isEmpty ? 0 : Double(croppedCount) / Double(imageMetrics.count)
        )
    )

    let report = ReportWriter.makeReport(
        datasetPath: datasetRoot.path,
        environment: ProcessInfo.processInfo.operatingSystemVersionString,
        images: imageMetrics,
        aggregate: aggregate
    )
    let reportURL = URL(fileURLWithPath: fileManager.currentDirectoryPath)
        .appendingPathComponent("evaluation-report.json")
    do {
        try ReportWriter.write(report, to: reportURL)
    } catch {
        print("error: cannot write report: \(error)")
        return 1
    }

    ReportWriter.printSummary(report, reportURL: reportURL)
    return 0
}

exit(run())
