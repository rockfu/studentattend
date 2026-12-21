import Foundation

enum SampleRosterLoader {
    static func load() -> SampleRoster {
        let bundles = [Bundle.main, Bundle(for: BundleToken.self)]
        for bundle in bundles {
            if let url = bundle.url(forResource: "sample-roster", withExtension: "json"),
               let data = try? Data(contentsOf: url),
               let roster = try? JSONDecoder().decode(SampleRoster.self, from: data) {
                return roster
            }
        }
        return SampleRoster(schoolName: "示範學校", students: [])
    }
}

private final class BundleToken {}
