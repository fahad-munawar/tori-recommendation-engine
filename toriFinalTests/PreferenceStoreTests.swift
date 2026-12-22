import SwiftData
import XCTest
@testable import toriFinal

/// Builds an Activity the way the app does: from Yelp's JSON.
func makeActivity(id: String?, name: String = "Place", categories: [String] = ["ramen"], address: String? = nil,
                  closed: Bool = false) -> Activity {
    var json: [String: Any] = ["name": name, "is_closed": closed, "categories": categories.map { ["alias": $0, "title": $0] }]
    json["id"] = id
    if let address { json["location"] = ["address1": address] }
    return try! JSONDecoder().decode(Activity.self, from: JSONSerialization.data(withJSONObject: json))
}

@MainActor
final class PreferenceStoreTests: XCTestCase {
    
    private var container: ModelContainer!
    private var profile: Profile!
    private var clock = Date(timeIntervalSince1970: 1_800_000_000)
    private var store: PreferenceStore!
    
    override func setUp() async throws {
        container = try ModelContainer(
            for: Profile.self, ActivityRoot.self, CategoryAffinity.self, PlaceInteraction.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        profile = Profile()
        container.mainContext.insert(profile)
        store = PreferenceStore(context: container.mainContext, now: { [unowned self] in self.clock })
    }
    
    private func evidence(_ alias: String) throws -> Evidence? { try store.tasteProfile(for: profile).evidence[alias] }
    
    func testLikeIsCountedOncePerPlace() throws {
        for _ in 0..<3 { try store.like(makeActivity(id: "a")) }
        XCTAssertEqual(try evidence("ramen")?.positive, 1)
        try store.like(makeActivity(id: "b"))
        XCTAssertEqual(try evidence("ramen")?.positive, 2)
    }
    
    func testLatestOfLikeAndDislikeWins() throws {
        let place = makeActivity(id: "a")
        try store.like(place)
        try store.dislike(place)
        XCTAssertEqual(try evidence("ramen")?.positive, 0)
        XCTAssertEqual(try evidence("ramen")?.negative, 0.5)
        XCTAssertEqual(try store.tasteProfile(for: profile).dislikedPlaces, ["a"])
        try store.like(place)
        XCTAssertEqual(try evidence("ramen")?.positive, 1)
        XCTAssertEqual(try evidence("ramen")?.negative, 0)
        XCTAssertEqual(try store.tasteProfile(for: profile).dislikedPlaces, [])
    }
    
    func testHeartAndUndo() throws {
        let place = makeActivity(id: "a")
        try store.setHearted(true, place, profile: profile)
        try store.setHearted(true, place, profile: profile)
        XCTAssertEqual(profile.mustTrys.count, 1)
        XCTAssertEqual(try evidence("ramen")?.positive, 1.5)
        try store.setHearted(false, place, profile: profile)
        XCTAssertTrue(profile.mustTrys.isEmpty)
        XCTAssertEqual(try evidence("ramen")?.positive, 0)
        XCTAssertEqual(try store.tasteProfile(for: profile).knownPlaces, [])
    }
    
    func testUndoAfterTimeRemovesOnlyWhatIsLeft() throws {
        let place = makeActivity(id: "a")
        try store.setHearted(true, place, profile: profile)
        clock += 60 * day
        try store.like(makeActivity(id: "b"))
        try store.setHearted(false, place, profile: profile)
        XCTAssertEqual(try XCTUnwrap(evidence("ramen")?.positive), 1, accuracy: 1e-9)
    }
    
    func testVisitedAndRemove() throws {
        let place = makeActivity(id: "a")
        try store.markVisited(place, profile: profile)
        try store.markVisited(place, profile: profile)
        XCTAssertEqual(profile.visited.count, 1)
        XCTAssertEqual(try evidence("ramen")?.positive, 2)
        try store.removeFromVisited(placeID: "a", profile: profile)
        XCTAssertTrue(profile.visited.isEmpty)
        XCTAssertEqual(try evidence("ramen")?.positive, 0)
    }
    
    func testUndoingSomethingThatNeverHappened() throws {
        try store.removeFromVisited(placeID: "ghost", profile: profile)
        try store.setHearted(false, makeActivity(id: "ghost"), profile: profile)
        XCTAssertNil(try evidence("ramen"))
    }
    
    func testChainBranchesAreSeparate() throws {
        let first = makeActivity(id: "1", name: "Chipotle"), second = makeActivity(id: "2", name: "Chipotle")
        try store.setHearted(true, first, profile: profile)
        try store.setHearted(true, second, profile: profile)
        try store.setHearted(false, first, profile: profile)
        XCTAssertEqual(profile.mustTrys.map(\.activity.placeKey), ["2"])
    }
    
    func testPlacesWithoutAnIDUseNameAndAddress() {
        let a = makeActivity(id: nil, name: "Cafe", address: "1 Main"), b = makeActivity(id: nil, name: "Cafe", address: "2 Main")
        XCTAssertNotEqual(a.placeKey, b.placeKey)
        let saved = ActivityRoot(activity: swiftActivity(from: a))
        container.mainContext.insert(saved)
        XCTAssertEqual(a.placeKey, saved.activity.placeKey)
        XCTAssertNotEqual(makeActivity(id: "").placeKey, "")
    }
    
    func testUnknownMissingAndAdultCategories() throws {
        try store.like(makeActivity(id: "a", categories: ["brand_new_category", "stripclubs"]))
        try store.like(makeActivity(id: "b", categories: []))
        try store.like(makeActivity(id: "c", categories: ["thai", "thai"]))
        let known = try store.tasteProfile(for: profile).evidence
        XCTAssertEqual(Set(known.keys), ["brand_new_category", "thai"])
        XCTAssertEqual(known["thai"]?.positive, 1)
    }
    
    func testPreferencesReachTheEngine() throws {
        profile.diet = .halal; profile.priceLimit = "$$"; profile.drinker = true; profile.smoker = true
        let taste = try store.tasteProfile(for: profile)
        XCTAssertEqual(taste.diet, .halal)
        XCTAssertEqual(taste.priceLimit, "$$")
        XCTAssertTrue(taste.drinker && taste.smoker)
        XCTAssertFalse(try store.tasteProfile(for: nil).drinker)
    }
    
    func testOldCountsAreImportedOnce() throws {
        func sub(_ title: String, _ count: Int) -> SubCategory { SubCategory(title: title, alias: "old", count: count) }
        profile.likedCategories = CategoryManager(categories: [
            YelpCategory(name: "Food", subCategories: [sub("American (New)", 3), sub("Thai", 0), sub("Not Real", 9)]),
            YelpCategory(name: "Night", subCategories: [sub("Jazz & Blues", 4), sub("Strip Clubs", 5)]),
            YelpCategory(name: "Leisure", subCategories: [sub("Jazz & Blues", 4)])
        ])
        for _ in 0..<2 {
            try store.importLegacyCounts(from: profile)
            let known = try store.tasteProfile(for: profile).evidence
            XCTAssertEqual(known.mapValues(\.positive), ["newamerican": 3, "jazzandblues": 4])
        }
    }
}
