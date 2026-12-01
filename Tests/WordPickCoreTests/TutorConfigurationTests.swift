import XCTest
@testable import WordPickCore

final class TutorConfigurationTests: XCTestCase {
    private var suiteName = ""

    private func makeDefaults(_ value: String?) -> UserDefaults {
        suiteName = "TutorConfigurationTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        if let value {
            defaults.set(value, forKey: TutorConfiguration.defaultsKey)
        }
        return defaults
    }

    override func tearDown() {
        if !suiteName.isEmpty {
            UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
        }
        super.tearDown()
    }

    func testLaunchArgumentWinsOverEnvironmentAndDefaults() {
        let configuration = TutorConfiguration.resolve(
            arguments: ["WordPick", TutorConfiguration.launchArgumentFlag, "from-launch"],
            environment: [TutorConfiguration.environmentKey: "from-environment"],
            defaults: makeDefaults("from-defaults")
        )
        XCTAssertEqual(configuration?.apiKey, "from-launch")
    }

    func testEnvironmentWinsOverDefaults() {
        let configuration = TutorConfiguration.resolve(
            arguments: ["WordPick"],
            environment: [TutorConfiguration.environmentKey: " from-environment "],
            defaults: makeDefaults("from-defaults")
        )
        XCTAssertEqual(configuration?.apiKey, "from-environment")
    }

    func testDefaultsAreUsedWhenOthersAreAbsent() {
        let configuration = TutorConfiguration.resolve(
            arguments: ["WordPick"],
            environment: [:],
            defaults: makeDefaults("from-defaults")
        )
        XCTAssertEqual(configuration?.apiKey, "from-defaults")
    }

    func testAllSourcesMissingResolveToNil() {
        let configuration = TutorConfiguration.resolve(
            arguments: ["WordPick"],
            environment: [:],
            defaults: makeDefaults(nil)
        )
        XCTAssertNil(configuration)
    }

    func testBlankValuesAreTreatedAsMissing() {
        let configuration = TutorConfiguration.resolve(
            arguments: ["WordPick", TutorConfiguration.launchArgumentFlag, "   "],
            environment: [TutorConfiguration.environmentKey: "\n"],
            defaults: makeDefaults("  ")
        )
        XCTAssertNil(configuration)
    }

    func testLaunchArgumentWithoutValueIsIgnored() {
        let configuration = TutorConfiguration.resolve(
            arguments: ["WordPick", TutorConfiguration.launchArgumentFlag],
            environment: [TutorConfiguration.environmentKey: "from-environment"],
            defaults: makeDefaults(nil)
        )
        XCTAssertEqual(configuration?.apiKey, "from-environment")
    }
}
