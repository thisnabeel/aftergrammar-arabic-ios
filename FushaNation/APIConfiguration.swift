import Foundation

enum APIConfiguration {
    nonisolated static let baseURL = URL(string: "https://expressfeel-rails-api-production.up.railway.app/")!
    nonisolated static let readerLanguageID = 6
    nonisolated static let airtableBaseID = "appcILGE09fjG4clQ"
    nonisolated static let airtableChangelogTable = "Changelog"
    /// Set `AIRTABLE_PAT` in the Run scheme’s Environment Variables (or the process environment). Never commit tokens.
    nonisolated static var airtableToken: String {
        ProcessInfo.processInfo.environment["AIRTABLE_PAT"].flatMap { $0.isEmpty ? nil : $0 } ?? ""
    }
}
