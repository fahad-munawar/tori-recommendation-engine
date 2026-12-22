//
//  StubYelp.swift
//  toriFinal
//
//  Made-up places for UI tests, so they run without a network, a key or a location.
//  Only in debug builds, and only with the `-stubYelp` launch argument.
//

#if DEBUG
import CoreLocation
import Foundation

enum StubYelp {
    
    static let isEnabled = ProcessInfo.processInfo.arguments.contains("-stubYelp")
    static let shouldReset = ProcessInfo.processInfo.arguments.contains("-resetStore")
    
    /// Kept apart from the real data.
    static let storeURL = URL.applicationSupportDirectory.appending(path: "uitest.store")
    
    static var source: PlaceSource {
        PlaceSource(
            client: YelpClient(apiKey: "stub", transport: respond),
            location: { CLLocation(latitude: 40.7128, longitude: -74.0060) }
        )
    }
    
    private static func respond(to request: URLRequest) async throws -> (Data, URLResponse) {
        let url = request.url!
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let asked = query.first { $0.name == "categories" }?.value?.split(separator: ",").map(String.init) ?? []
        
        let businesses: [[String: Any]] = asked.flatMap { alias in
            let mood = yelpCategories.allCases.first { $0.broadAlias == alias }
            let categories = mood.map { CategoryCatalog.entries(for: $0).prefix(12).map(\.alias) } ?? [alias]
            return categories.flatMap { category in
                (1...2).map { number -> [String: Any] in
                    [
                        "id": "\(category)-\(number)",
                        "name": "\(category) \(number)",
                        "categories": [["alias": category, "title": category.capitalized]],
                        "rating": 4.0, "review_count": 100 * number, "distance": 1000.0 * Double(number),
                        "price": "$$", "is_closed": false,
                        "location": ["address1": "\(number) Main St", "city": "New York", "state": "NY"]
                    ]
                }
            }
        }
        let data = try JSONSerialization.data(withJSONObject: ["businesses": businesses])
        return (data, HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
    }
}
#endif
