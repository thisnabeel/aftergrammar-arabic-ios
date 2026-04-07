import Foundation

struct ChangelogItem: Identifiable, Hashable {
    let id: String
    let title: String
}

enum ChangelogAPIError: LocalizedError {
    case missingAirtableToken
    case invalidResponse
    case httpStatus(Int)
    case decoding(Error)

    var errorDescription: String? {
        switch self {
        case .missingAirtableToken:
            return "Changelog requires AIRTABLE_PAT in the run environment."
        case .invalidResponse:
            return "Unexpected changelog response."
        case .httpStatus(let code):
            return "Changelog request failed (\(code))."
        case .decoding(let err):
            return "Could not decode changelog data: \(err.localizedDescription)"
        }
    }
}

enum ChangelogAPI {
    private static var jsonDecoder: JSONDecoder {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }

    static func fetchChangelog() async throws -> [ChangelogItem] {
        let token = APIConfiguration.airtableToken
        guard !token.isEmpty else { throw ChangelogAPIError.missingAirtableToken }

        var components = URLComponents()
        components.scheme = "https"
        components.host = "api.airtable.com"
        components.path = "/v0/\(APIConfiguration.airtableBaseID)/\(APIConfiguration.airtableChangelogTable)"
        let url = components.url!

        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ChangelogAPIError.invalidResponse }
        guard (200 ... 299).contains(http.statusCode) else { throw ChangelogAPIError.httpStatus(http.statusCode) }

        do {
            let decoded = try jsonDecoder.decode(AirtableRecordsResponse.self, from: data)
            return decoded.records.compactMap { rec in
                guard let title = rec.fields.title?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty else {
                    return nil
                }
                return ChangelogItem(id: rec.id, title: title)
            }
        } catch {
            throw ChangelogAPIError.decoding(error)
        }
    }
}

private struct AirtableRecordsResponse: Decodable {
    let records: [AirtableRecord]
}

private struct AirtableRecord: Decodable {
    let id: String
    let fields: AirtableRecordFields
}

private struct AirtableRecordFields: Decodable {
    let title: String?

    private enum CodingKeys: String, CodingKey {
        case title
        case titleUpper = "Title"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        title = try container.decodeIfPresent(String.self, forKey: .title)
            ?? container.decodeIfPresent(String.self, forKey: .titleUpper)
    }
}
