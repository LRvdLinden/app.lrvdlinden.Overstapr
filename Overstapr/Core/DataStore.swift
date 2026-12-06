import Foundation
import Observation

// MARK: - Remote data (data/overstapr.json)

struct Provider: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let category: Category
    let logo: URL?
    let url: URL?
    let displayUrl: String?
}

enum ContractType: String, Codable, CaseIterable, Identifiable {
    case fixed1, fixed3, variable, dynamic
    var id: String { rawValue }
    var label: String {
        switch self {
        case .fixed1: "1 jaar"
        case .fixed3: "3 jaar"
        case .variable: "Variabel"
        case .dynamic: "Dynamisch"
        }
    }
    var longLabel: String {
        switch self {
        case .fixed1: "Vast 1 jaar"
        case .fixed3: "Vast 3 jaar"
        case .variable: "Variabel"
        case .dynamic: "Dynamisch"
        }
    }
}

struct EnergyOffer: Codable, Identifiable, Hashable {
    let id: String
    let providerId: String?
    let providerName: String
    let productName: String
    let contractType: ContractType
    let green: Bool
    let kwhPrice: Double?
    let kwhPriceLow: Double?
    let gasPrice: Double?
    let fixedYearly: Double?
    let url: URL?

    /// Geschatte jaarkosten bij het opgegeven verbruik.
    func yearlyCost(kwh: Double, gas: Double) -> Double {
        (kwhPrice ?? 0) * kwh + (gasPrice ?? 0) * gas + (fixedYearly ?? 0)
    }
}

struct EnergyData: Codable, Hashable {
    let status: String
    let updatedAt: Date?
    let offers: [EnergyOffer]
    var isLive: Bool { status == "live" && !offers.isEmpty }
}

struct Comparators: Codable, Hashable {
    let internet: String?
    let mobiel: String?
    let zorg: String?
    let energie: String?

    func url(for category: Category, postcode: String = "", houseNumber: String = "") -> URL? {
        let raw: String? = switch category {
        case .internet: internet
        case .mobiel: mobiel
        case .zorg: zorg
        case .energie: energie
        }
        guard var s = raw?.trimmingCharacters(in: .whitespaces), !s.isEmpty else { return nil }
        let pc = postcode.replacingOccurrences(of: " ", with: "").uppercased()
        s = s.replacingOccurrences(of: "{postcode}", with: pc.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? pc)
        s = s.replacingOccurrences(of: "{huisnummer}", with: houseNumber.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? houseNumber)
        return URL(string: s)
    }
}

struct OverstaprData: Codable, Hashable {
    let version: Int
    let generatedAt: Date?
    let providers: [Provider]
    let energy: EnergyData
    let comparators: Comparators

    static let empty = OverstaprData(version: 1, generatedAt: nil, providers: [],
                                     energy: EnergyData(status: "pending", updatedAt: nil, offers: []),
                                     comparators: Comparators(internet: nil, mobiel: nil, zorg: nil, energie: nil))
}

// MARK: - Store

@MainActor
@Observable
final class DataStore {
    enum LoadState: Equatable { case idle, loading, loaded, failed(String) }

    private(set) var data: OverstaprData = .empty
    private(set) var state: LoadState = .idle
    private(set) var isOffline = false

    private let cacheURL: URL = {
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("overstapr-data.json")
    }()

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { decoder in
            let s = try decoder.singleValueContainer().decode(String.self)
            let f = ISO8601DateFormatter()
            f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = f.date(from: s) { return date }
            f.formatOptions = [.withInternetDateTime]
            if let date = f.date(from: s) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Ongeldige datum"))
        }
        return d
    }()

    init() {
        if let cached = try? Data(contentsOf: cacheURL),
           let decoded = try? Self.decoder.decode(OverstaprData.self, from: cached) {
            data = decoded
        }
    }

    func providers(in category: Category) -> [Provider] {
        data.providers.filter { $0.category == category }
    }

    func provider(id: String?) -> Provider? {
        guard let id else { return nil }
        return data.providers.first { $0.id == id }
    }

    func provider(named name: String) -> Provider? {
        let n = name.lowercased()
        return data.providers.first { $0.name.lowercased() == n }
    }

    func refresh() async {
        if state == .loading { return }
        state = .loading
        do {
            var request = URLRequest(url: Config.dataURL)
            request.cachePolicy = .reloadRevalidatingCacheData
            request.timeoutInterval = 20
            let (bytes, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let decoded = try Self.decoder.decode(OverstaprData.self, from: bytes)
            data = decoded
            try? bytes.write(to: cacheURL, options: .atomic)
            isOffline = false
            state = .loaded
        } catch {
            isOffline = (error as? URLError)?.code == .notConnectedToInternet
            state = .failed(isOffline ? "Je bent offline." : "De gegevens konden niet worden geladen.")
        }
    }
}
