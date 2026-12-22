import CoreLocation
import XCTest
@testable import toriFinal

/// Answers requests from a script and remembers them.
final class FakeYelp {
    var requests: [URLRequest] = []
    var respond: (_ categories: [String], _ openNow: Bool) throws -> (Int, Any) = { _, _ in (200, ["businesses": []]) }
    
    static func business(_ id: String, _ categories: [String]) -> [String: Any] {
        ["id": id, "name": id, "categories": categories.map { ["alias": $0, "title": $0] }]
    }
    
    func item(_ name: String, of request: URLRequest) -> String? {
        URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == name }?.value
    }
    
    var client: YelpClient {
        YelpClient(apiKey: "key") { [self] request in
            requests.append(request)
            let categories = (item("categories", of: request) ?? "").split(separator: ",").map(String.init)
            let (status, body) = try respond(categories, item("open_now", of: request) == "true")
            let data = try (body as? Data) ?? JSONSerialization.data(withJSONObject: body)
            return (data, HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
        }
    }
    
    var source: PlaceSource { PlaceSource(client: client, location: { CLLocation(latitude: 1, longitude: 2) }) }
}

@MainActor
final class FetchingTests: XCTestCase {
    
    private let yelp = FakeYelp()
    private let here = CLLocationCoordinate2D(latitude: 40.5, longitude: -74.25)
    
    private func search() async throws -> [Activity] {
        try await yelp.client.search(categories: ["ramen", "thai"], near: here, openNow: true)
    }
    
    private func assertSearchThrows(_ expected: SearchError) async {
        do { _ = try await search(); XCTFail("expected \(expected)") } catch { XCTAssertEqual(error as? SearchError, expected) }
    }
    
    func testRequest() {
        let request = yelp.client.request(categories: ["ramen", "thai"], near: here, limit: 500, openNow: true)
        XCTAssertEqual(yelp.item("categories", of: request), "ramen,thai")
        XCTAssertFalse(request.url!.absoluteString.contains("categories%3D"))
        XCTAssertEqual(yelp.item("limit", of: request), "50")
        XCTAssertEqual(yelp.item("latitude", of: request), "40.5")
        XCTAssertEqual(yelp.item("sort_by", of: request), "best_match")
        XCTAssertEqual(yelp.item("open_now", of: request), "true")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer key")
        XCTAssertNil(yelp.item("open_now", of: yelp.client.request(categories: [], near: here, limit: 0, openNow: false)))
    }
    
    func testErrors() async {
        for (status, error) in [(401, SearchError.unauthorized), (403, .unauthorized), (429, .rateLimited), (500, .server(500))] {
            yelp.respond = { _, _ in (status, [:]) }
            await assertSearchThrows(error)
        }
        for body in ["not json", "", "[]", "{}"] {
            yelp.respond = { _, _ in (200, Data(body.utf8)) }
            await assertSearchThrows(.badResponse)
        }
        yelp.respond = { _, _ in throw URLError(.timedOut) }
        await assertSearchThrows(.offline)
    }
    
    func testOneMalformedBusinessDoesNotLoseTheRest() async throws {
        yelp.respond = { _, _ in (200, ["businesses": [FakeYelp.business("a", ["ramen"]), ["id": 5, "rating": "?"], NSNull()]]) }
        let found = try await search()
        XCTAssertEqual(found.map(\.placeKey), ["a"])
    }
    
    // MARK: Suggestions
    
    func testNewUserSearchesTheWholeMood() async {
        yelp.respond = { _, _ in (200, ["businesses": (1...5).map { FakeYelp.business("\($0)", ["c\($0)"]) }]) }
        let model = SuggestionModel(mood: .food, source: yelp.source)
        await model.load(for: TasteProfile())
        XCTAssertEqual(model.state, .loaded)
        XCTAssertEqual(model.activities.count, 3)
        XCTAssertEqual(yelp.requests.map { yelp.item("categories", of: $0) }, ["restaurants"])
    }
    
    func testFavouritesOutsideTheMoodAreIgnored() async {
        yelp.respond = { asked, _ in (200, ["businesses": (1...5).map { FakeYelp.business("\(asked[0])\($0)", [asked[0]]) }]) }
        let liked = Evidence(positive: 5, updatedAt: Date())
        let model = SuggestionModel(mood: .food, source: yelp.source)
        await model.load(for: TasteProfile(evidence: ["thai": liked, "hiking": liked]))
        XCTAssertEqual(yelp.requests.map { yelp.item("categories", of: $0) }, ["thai", "restaurants"])
        XCTAssertEqual(model.activities.first?.categoryAliases, ["thai"])
    }
    
    func testNightOutForNonDrinkersSkipsTheBarSearch() async {
        let model = SuggestionModel(mood: .nightLife, source: yelp.source)
        await model.load(for: TasteProfile())
        let asked = Set(yelp.item("categories", of: yelp.requests[0])!.split(separator: ",").map(String.init))
        XCTAssertTrue(asked.contains("comedyclubs"))
        XCTAssertTrue(asked.isDisjoint(with: CategoryCatalog.alcohol.union(CategoryCatalog.smoking)))
        
        yelp.requests = []
        await model.load(for: TasteProfile(drinker: true, smoker: true))
        XCTAssertEqual(yelp.item("categories", of: yelp.requests[0]), "nightlife")
    }
    
    func testNothingFoundStopsAfterAFewRequestsWithAMessage() async {
        let model = SuggestionModel(mood: .localFlavor, source: yelp.source)
        await model.load(for: TasteProfile())
        guard case .message = model.state else { return XCTFail("\(model.state)") }
        XCTAssertEqual(yelp.requests.count, 2)
        XCTAssertTrue(yelp.requests.allSatisfy { yelp.item("categories", of: $0) == "localflavor" })
    }
    
    func testClosedPlacesAreUsedWhenLittleIsOpen() async {
        yelp.respond = { _, openNow in
            (200, ["businesses": openNow ? [] : (1...4).map { FakeYelp.business("\($0)", ["c\($0)"]) }])
        }
        let model = SuggestionModel(mood: .food, source: yelp.source)
        await model.load(for: TasteProfile())
        XCTAssertEqual(model.activities.count, 3)
    }
    
    func testFailuresShowAMessageAndRetryWorks() async {
        yelp.respond = { _, _ in (429, [:]) }
        let model = SuggestionModel(mood: .food, source: yelp.source)
        await model.load(for: TasteProfile())
        XCTAssertEqual(model.state, .message(SearchError.rateLimited.localizedDescription))
        yelp.respond = { _, _ in (200, ["businesses": [FakeYelp.business("a", ["thai"])]]) }
        await model.load(for: TasteProfile())
        XCTAssertEqual(model.state, .loaded)
    }
    
    func testNoLocation() async {
        let source = PlaceSource(client: yelp.client, location: { throw SearchError.locationDenied })
        let suggestions = SuggestionModel(mood: .food, source: source), discover = DiscoverModel(source: source)
        await suggestions.load(for: TasteProfile())
        await discover.refillIfNeeded(for: TasteProfile(), reacted: [])
        let message = LoadState.message(SearchError.locationDenied.localizedDescription)
        XCTAssertEqual(suggestions.state, message)
        XCTAssertEqual(discover.state, message)
        XCTAssertTrue(yelp.requests.isEmpty)
    }
    
    func testRejectingUntilNothingIsLeft() async {
        yelp.respond = { _, _ in (200, ["businesses": (1...5).map { FakeYelp.business("\($0)", ["c\($0)"]) }]) }
        let model = SuggestionModel(mood: .food, source: yelp.source)
        await model.load(for: TasteProfile())
        var rejected = Set<String>()
        for remaining in [3, 3, 2, 1, 0] {
            let victim = model.activities[0]
            let others = model.activities.dropFirst().map(\.placeKey)
            rejected.insert(victim.placeKey)
            model.reject(victim, taste: TasteProfile(dislikedPlaces: rejected))
            XCTAssertEqual(model.activities.count, remaining)
            XCTAssertTrue(rejected.isDisjoint(with: model.activities.map(\.placeKey)))
            XCTAssertEqual(Array(model.activities.map(\.placeKey).suffix(others.count)), others, "the other cards stay put")
        }
        guard case .message = model.state else { return XCTFail("\(model.state)") }
        model.reject(makeActivity(id: "never shown"), taste: TasteProfile())
    }
    
    // MARK: Discover
    
    func testDiscoverSkipsReactedDuplicateAndBlockedPlaces() async {
        yelp.respond = { _, _ in (200, ["businesses": [
            FakeYelp.business("new", ["parks"]), FakeYelp.business("new", ["parks"]), FakeYelp.business("old", ["parks"]),
            FakeYelp.business("bar", ["bars"]), FakeYelp.business("adult", ["stripclubs"])]]) }
        let model = DiscoverModel(source: yelp.source)
        await model.refillIfNeeded(for: TasteProfile(), reacted: ["old"])
        XCTAssertEqual(model.cards.map(\.placeKey), ["new"])
        
        model.remove(model.cards[0])
        await model.refillIfNeeded(for: TasteProfile(), reacted: [])
        XCTAssertFalse(model.cards.contains { $0.placeKey == "new" }, "a swiped card must not return")
    }
    
    func testDiscoverGivesUpAfterThreeEmptySearches() async {
        let model = DiscoverModel(source: yelp.source)
        await model.refillIfNeeded(for: TasteProfile(), reacted: [])
        XCTAssertEqual(yelp.requests.count, 3)
        guard case .message = model.state else { return XCTFail("\(model.state)") }
    }
    
    func testDiscoverKeepsCardsWhenARefillFailsAndOnlyRefillsWhenLow() async {
        yelp.respond = { _, _ in (200, ["businesses": (1...6).map { FakeYelp.business("\($0)", ["parks"]) }]) }
        let model = DiscoverModel(source: yelp.source)
        await model.refillIfNeeded(for: TasteProfile(), reacted: [])
        await model.refillIfNeeded(for: TasteProfile(), reacted: [])
        XCTAssertEqual(yelp.requests.count, 1, "six cards is enough")
        model.remove(model.cards[0])
        yelp.respond = { _, _ in throw URLError(.notConnectedToInternet) }
        await model.refillIfNeeded(for: TasteProfile(), reacted: [])
        XCTAssertEqual(model.cards.count, 5)
        XCTAssertEqual(model.state, .loaded)
    }
}
