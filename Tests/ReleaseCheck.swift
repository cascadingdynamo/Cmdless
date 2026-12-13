import Foundation

// Explicit network integration check. Never runs in the normal offline suite.
@main enum ReleaseCheck {
    struct Build: Decodable {
        let CFBundleShortVersionString: String
        let CmdlessPreview: String?
        let CmdlessReleasesURL: String
        var preview: Int? { CmdlessPreview.flatMap(Int.init) }
        var tag: String { "v" + CFBundleShortVersionString + (CmdlessPreview.map { "-preview." + $0 } ?? "") }
        func check() async throws -> String? {
            guard let source = ReleaseSource(CmdlessReleasesURL) else { throw URLError(.badURL) }
            return try await source.check(current:CFBundleShortVersionString,preview:preview)
        }
    }
    static func main() async {
        do {
            let builds = try CommandLine.arguments.dropFirst().map {
                try PropertyListDecoder().decode(Build.self,from:Data(contentsOf:URL(fileURLWithPath:$0)))
            }
            guard let current = builds.first, builds.count <= 2 else {
                print("Usage: release-check current.plist [previous.plist]")
                exit(2)
            }
            if builds.count == 2 {
                let prior = try await builds[1].check()
                print(builds[1].tag,"sees",prior ?? "no update")
                guard prior == current.tag else { exit(1) }
            }
            let result = try await current.check()
            print(current.tag,"sees",result ?? "no update")
            guard result == nil else { exit(1) }
        } catch {
            print("Release check failed",error.localizedDescription)
            exit(1)
        }
    }
}
