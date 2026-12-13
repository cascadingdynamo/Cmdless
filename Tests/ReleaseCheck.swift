import Foundation

// Explicit network integration check. Never runs in the normal offline suite.
@main enum ReleaseCheck {
    static func main() async throws {
        let raw = try Data(contentsOf:URL(fileURLWithPath:CommandLine.arguments[1]))
        let info = try PropertyListSerialization.propertyList(from:raw,format:nil) as! [String:Any]
        let source = ReleaseSource(info["CmdlessReleasesURL"] as? String)!
        let current = info["CFBundleShortVersionString"] as! String
        let preview = Int(info["CmdlessPreview"] as! String)!
        let prior = try await source.check(current:current,preview:preview-1)
        let installed = try await source.check(current:current,preview:preview)
        print("Prior preview sees",prior ?? "nothing","and current preview sees",installed ?? "no newer version")
        guard prior == "v\(current)-preview.\(preview)", installed == nil else { exit(1) }
    }
}
