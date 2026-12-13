import Foundation

// Present only in builds that declare a public GitHub releases page.
struct ReleaseSource {
    let page: URL
    let endpoint: URL
    let releases: URL

    init?(_ raw: String?) {
        guard let raw, raw.range(of:"^https://github[.]com/[A-Za-z0-9-]+/[A-Za-z0-9_-][A-Za-z0-9_.-]*/releases/?\\z",options:.regularExpression) != nil,
              let page = URL(string:raw) else { return nil }
        let parts = page.pathComponents
        guard parts.count == 4,
              let endpoint = URL(string:"https://api.github.com/repos/\(parts[1])/\(parts[2])/releases/latest") else { return nil }
        self.page = page
        self.endpoint = endpoint
        self.releases = URL(string:String(endpoint.absoluteString.dropLast("/latest".count)))!
    }

    private struct Release: Decodable {
        let tag_name: String
        let draft: Bool?
        let prerelease: Bool?
    }
    private func version(_ value:String) throws -> [Int] {
        let raw = value.hasPrefix("v") ? String(value.dropFirst()) : value
        let numbers = raw.components(separatedBy:".").compactMap { Int($0) }
        guard numbers.count == 3, numbers.allSatisfy({ $0 >= 0 }),
              numbers.map(String.init).joined(separator:".") == raw else { throw URLError(.cannotParseResponse) }
        return numbers
    }

    func newerTag(in data:Data, current:String) throws -> String? {
        let tag = try JSONDecoder().decode(Release.self,from:data).tag_name
        return try version(current).lexicographicallyPrecedes(version(tag)) ? tag : nil
    }

    // GitHub's latest endpoint excludes prereleases. Only preview builds
    // consult the list, and only Cmdless's numbered previews are eligible.
    func newerPreview(in data:Data,current:String,preview:Int) throws -> String? {
        let releases = try JSONDecoder().decode([Release].self,from:data)
        var highest = try version(current) + [0,preview]
        var result:String?
        for release in releases where release.draft != true {
            let parts = release.tag_name.components(separatedBy:"-preview.")
            guard var next = try? version(parts[0]) else { continue }
            if parts.count == 1 && release.prerelease == false {
                next += [1,0]
            } else if parts.count == 2, release.prerelease == true,
                      let number = Int(parts[1]), number > 0, String(number) == parts[1] {
                next += [0,number]
            } else { continue }
            if highest.lexicographicallyPrecedes(next) {
                highest = next
                result = release.tag_name
            }
        }
        return result
    }

    private final class NoRedirects: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session:URLSession, task:URLSessionTask, willPerformHTTPRedirection response:HTTPURLResponse,
                        newRequest request:URLRequest, completionHandler:@escaping (URLRequest?) -> Void) {
            completionHandler(nil)
        }
    }

    func check(current:String,preview:Int? = nil) async throws -> String? {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForResource = 15
        let session = URLSession(configuration:config)
        defer { session.invalidateAndCancel() }
        var request = URLRequest(url:preview == nil ? endpoint : releases)
        request.setValue("Cmdless",forHTTPHeaderField:"User-Agent")
        let (data,response) = try await session.data(for:request,delegate:NoRedirects())
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        if let preview { return try newerPreview(in:data,current:current,preview:preview) }
        return try newerTag(in:data,current:current)
    }
}
