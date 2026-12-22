//
//  Yelp Fusion.swift
//  DreamTeam
//
//  Created by Fahad Munawar on 5/6/24.
//

import Foundation
import CoreLocation

struct ActivityResponse: Decodable {
    var businesses: [Activity]
    
    private enum CodingKeys: String, CodingKey { case businesses }
    
    /// One malformed business shouldn't cost us the whole page.
    private struct Lossy: Decodable {
        let activity: Activity?
        init(from decoder: Decoder) { activity = try? Activity(from: decoder) }
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        businesses = try container.decode([Lossy].self, forKey: .businesses).compactMap(\.activity)
    }
}

class Activity: Decodable, Hashable, Equatable {
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(placeKey)
    }
    
    static func == (lhs: Activity, rhs: Activity) -> Bool {
        return lhs.placeKey == rhs.placeKey
    }
    
    var id: String?
    var alias: String?
    var name: String?
    var image_url: String?
    var is_closed: Bool?
    var url: String?
    var review_count: Int?
    var categories: [Category]?
    var rating: Double?
    var coordinates: Coordinates?
    var transactions: [String]?
    var price: String?
    var location: Location?
    var phone: String?
    var display_phone: String?
    var distance: Double?
    var attributes: Attributes?
    
    var categoryTitles: String {
            return categories?.compactMap { $0.title }.joined(separator: ", ") ?? ""
    }
    
    /// Identifies the place. Names don't: two branches of a chain share one.
    var placeKey: String { makePlaceKey(id: id, alias: alias, name: name, address: location?.address1) }
    
    var categoryAliases: [String] { (categories ?? []).compactMap(\.alias) }
    
    var imageURL: URL? { image_url.flatMap(URL.init(string:)) }
    
    var place: Place {
        Place(id: placeKey, categories: categoryAliases, rating: rating, reviewCount: review_count,
              distance: distance, price: price, isClosed: is_closed ?? false)
    }
}

func makePlaceKey(id: String?, alias: String?, name: String?, address: String?) -> String {
    if let id, !id.isEmpty { return id }
    if let alias, !alias.isEmpty { return alias }
    return "\(name ?? "")|\(address ?? "")"
}

class Category: Decodable {
    var alias: String?
    var title: String?
}

class Coordinates: Decodable {
    var latitude: Double?
    var longitude: Double?
}

class Location: Decodable {
    var address1: String?
    var address2: String?
    var address3: String?
    var city: String?
    var zipCode: String?
    var country: String?
    var state: String?
    var display_address: [String]?
}

class Attributes: Decodable {
    var business_url: String?
    var businessTempClosed: Bool?
    var waitlistReservation: Bool?
}

class Region: Decodable {
    var center: Coordinates?
}

/// Something that stopped us from finding places, in words we can show.
enum SearchError: LocalizedError, Equatable {
    case locationDenied, locationUnavailable
    case offline, unauthorized, rateLimited, badResponse
    case server(Int)
    
    var errorDescription: String? {
        switch self {
        case .locationDenied: "Tori needs your location to find places nearby. You can allow it in Settings."
        case .locationUnavailable: "We couldn't work out where you are. Try again in a moment."
        case .offline: "We couldn't reach Yelp. Check your connection and try again."
        case .unauthorized: "Yelp didn't accept the app's API key."
        case .rateLimited: "Yelp's request limit has been reached. Try again later."
        case .badResponse: "Yelp sent back something we couldn't read. Try again later."
        case .server(let code): "Yelp had a problem (error \(code)). Try again later."
        }
    }
}

struct YelpClient {
    
    typealias Transport = (URLRequest) async throws -> (Data, URLResponse)
    
    /// Yelp's own upper limits.
    static let maxResults = 50
    static let maxRadius = 40_000
    
    var apiKey = Constants.APIKey
    var transport: Transport = { try await URLSession.shared.data(for: $0) }
    
    func request(categories: [String], near coordinate: CLLocationCoordinate2D, limit: Int, openNow: Bool) -> URLRequest {
        var components = URLComponents(string: "https://api.yelp.com/v3/businesses/search")!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(coordinate.latitude)),
            URLQueryItem(name: "longitude", value: String(coordinate.longitude)),
            URLQueryItem(name: "categories", value: categories.joined(separator: ",")),
            URLQueryItem(name: "limit", value: String(min(Self.maxResults, max(1, limit)))),
            URLQueryItem(name: "radius", value: String(Self.maxRadius)),
            URLQueryItem(name: "sort_by", value: "best_match")
        ]
        if openNow { components.queryItems?.append(URLQueryItem(name: "open_now", value: "true")) }
        
        var request = URLRequest(url: components.url!)
        request.timeoutInterval = 10
        request.allHTTPHeaderFields = ["Authorization": "Bearer \(apiKey)", "accept": "application/json"]
        return request
    }
    
    func search(categories: [String], near coordinate: CLLocationCoordinate2D, limit: Int = maxResults, openNow: Bool) async throws -> [Activity] {
        let data: Data, response: URLResponse
        do {
            (data, response) = try await transport(
                request(categories: categories, near: coordinate, limit: limit, openNow: openNow))
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw SearchError.offline
        }
        
        switch (response as? HTTPURLResponse)?.statusCode ?? 0 {
        case 200..<300: break
        case 401, 403: throw SearchError.unauthorized
        case 429: throw SearchError.rateLimited
        case let code: throw SearchError.server(code)
        }
        do {
            return try JSONDecoder().decode(ActivityResponse.self, from: data).businesses
        } catch {
            throw SearchError.badResponse
        }
    }
}
