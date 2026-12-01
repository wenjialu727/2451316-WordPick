import Foundation

public enum VocabResourceError: Error, Equatable {
    case missingResource(String)
}

/// Core 资源统一入口；App 必须显式传入 `Bundle.main`，SwiftPM 测试使用模块 bundle。
public enum VocabResourceLoader {
    #if SWIFT_PACKAGE
    public static var moduleBundle: Bundle { Bundle.module }
    #endif

    // SwiftPM 不同版本对 `.process` 目录的打包结构不一致；3c-2 App 端 Xcode Resources phase 的结构同样不可预知，
    // 因此加载器必须对 bundle 内的子目录布局无假设，按下列顺序尝试第一个存在的候选。
    static func data(named name: String, extension fileExtension: String, bundle: Bundle) throws -> Data {
        let candidates: [String?] = ["Vocab", nil, "Resources/Vocab"]
        for subdirectory in candidates {
            if let url = bundle.url(forResource: name, withExtension: fileExtension, subdirectory: subdirectory) {
                return try Data(contentsOf: url)
            }
        }
        throw VocabResourceError.missingResource("Vocab/\(name).\(fileExtension)")
    }
}

/// 已加载且不可变的词表、考试标签和来源变形映射。
public struct VocabularyIndex: Sendable {
    public static let examBandOrder: [WordBand] = [.cet4, .cet6, .ielts, .c2]

    public let basic: Set<String>
    public let bands: [WordBand: Set<String>]
    public let lemmas: [String: String]
    public let knownWords: Set<String>

    public init(
        basic: Set<String>,
        bands: [WordBand: Set<String>] = [:],
        lemmas: [String: String] = [:],
        knownWords: Set<String> = []
    ) {
        self.basic = Set(basic.map(VocabularyText.normalizeLookup))
        var normalizedBands: [WordBand: Set<String>] = [:]
        for band in Self.examBandOrder {
            normalizedBands[band] = Set((bands[band] ?? []).map(VocabularyText.normalizeLookup))
        }
        self.bands = normalizedBands
        self.lemmas = Dictionary(uniqueKeysWithValues: lemmas.map {
            (VocabularyText.normalizeLookup($0.key), VocabularyText.normalizeLookup($0.value))
        })
        let examWords = normalizedBands.values.reduce(into: Set<String>()) { $0.formUnion($1) }
        self.knownWords = Set(knownWords.map(VocabularyText.normalizeLookup))
            .union(self.basic)
            .union(examWords)
    }

    public init(bundle: Bundle) throws {
        let basicData = try VocabResourceLoader.data(named: "basic", extension: "txt", bundle: bundle)
        let basicText = String(decoding: basicData, as: UTF8.self)
        let basic = Set(basicText.split(whereSeparator: \.isNewline).map(String.init))

        let bandsData = try VocabResourceLoader.data(named: "bands", extension: "json", bundle: bundle)
        let storedBands = try JSONDecoder().decode([String: [String]].self, from: bandsData)
        var bands: [WordBand: Set<String>] = [:]
        for band in Self.examBandOrder {
            bands[band] = Set(storedBands[band.rawValue] ?? [])
        }

        let lemmasData = try VocabResourceLoader.data(named: "lemmas", extension: "json", bundle: bundle)
        let storedLemmas = try JSONDecoder().decode([String: StoredLemma].self, from: lemmasData)
        let lemmas = storedLemmas.mapValues(\.lemma)

        let dictionaryData = try VocabResourceLoader.data(named: "dictionary", extension: "json", bundle: bundle)
        let dictionary = try JSONDecoder().decode([String: StoredDictionaryEntry].self, from: dictionaryData)
        self.init(basic: basic, bands: bands, lemmas: lemmas, knownWords: Set(dictionary.keys))
    }

    public func band(for lemma: String) -> WordBand {
        let normalized = VocabularyText.normalizeLookup(lemma)
        if basic.contains(normalized) { return .basic }
        for band in Self.examBandOrder where bands[band]?.contains(normalized) == true {
            return band
        }
        return .unknown
    }

    public func contains(_ word: String) -> Bool {
        knownWords.contains(VocabularyText.normalizeLookup(word))
    }

    public func sourceLemma(for surfaceForm: String) -> String? {
        lemmas[VocabularyText.normalizeLookup(surfaceForm)]
    }
}

private struct StoredLemma: Decodable {
    let lemma: String
}

private struct StoredDictionaryEntry: Decodable {}

enum VocabularyText {
    private static let edgePunctuation = CharacterSet(charactersIn: ".,!?;:\"“”()[]{}")

    static func normalize(_ surfaceForm: String) -> String {
        let trimmed = surfaceForm
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: edgePunctuation)
        return asciiLowercased(trimmed)
    }

    static func normalizeLookup(_ value: String) -> String {
        asciiLowercased(value.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private static func asciiLowercased(_ value: String) -> String {
        let scalars = value.unicodeScalars.map { scalar -> UnicodeScalar in
            guard scalar.value >= 65, scalar.value <= 90 else { return scalar }
            return UnicodeScalar(scalar.value + 32)!
        }
        return String(String.UnicodeScalarView(scalars))
    }

    static func stableUnique(_ values: [String]) -> [String] {
        var seen = Set<String>()
        return values.compactMap { value in
            let cleaned = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty, seen.insert(cleaned).inserted else { return nil }
            return cleaned
        }
    }
}
