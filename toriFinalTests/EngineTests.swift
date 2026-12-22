import XCTest
@testable import toriFinal

/// SplitMix64: the same seed always gives the same sequence.
struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    init(_ seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

let day: TimeInterval = 24 * 60 * 60

final class EngineTests: XCTestCase {
    
    private let engine = RecommendationEngine()
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    
    private func evidence(_ positive: Double, _ negative: Double = 0, daysAgo: Double = 0) -> Evidence {
        Evidence(positive: positive, negative: negative, updatedAt: now.addingTimeInterval(-daysAgo * day))
    }
    
    private func suggest(_ places: [Place], _ taste: TasteProfile = TasteProfile(), seed: UInt64 = 1) -> [Suggestion] {
        var generator = SeededGenerator(seed)
        return engine.suggest(from: places, for: taste, now: now, using: &generator)
    }
    
    private func rate(_ evidence: Evidence) -> Double {
        engine.likeRate(for: "x", taste: TasteProfile(evidence: ["x": evidence]), now: now)
    }
    
    // MARK: Taste
    
    func testNoHistoryIsNeutral() {
        XCTAssertEqual(engine.likeRate(for: "ramen", taste: TasteProfile(), now: now), 0.5)
        XCTAssertEqual(engine.tasteScore(Place(id: "a"), taste: TasteProfile(), now: now), 0.5)
    }
    
    func testMoreLikesMeanMoreConfidence() {
        XCTAssertGreaterThan(rate(evidence(1)), 0.5)
        XCTAssertLessThan(rate(evidence(1)), 0.7, "one like must not dominate")
        XCTAssertGreaterThan(rate(evidence(20)), rate(evidence(1)))
        XCTAssertLessThan(rate(evidence(1_000_000)), 1)
    }
    
    func testOnlyDislikesScoreBelowNeutralButAboveZero() {
        XCTAssertLessThan(rate(evidence(0, 5)), 0.5)
        XCTAssertGreaterThan(rate(evidence(0, 1_000)), 0)
    }
    
    func testEvidenceHalvesEverySixtyDays() {
        XCTAssertEqual(evidence(8, 4, daysAgo: 60).decayed(to: now, halfLife: 60 * day).positive, 4, accuracy: 1e-9)
        XCTAssertGreaterThan(rate(evidence(5)), rate(evidence(5, daysAgo: 120)))
        XCTAssertEqual(rate(evidence(5, daysAgo: 100_000)), 0.5, accuracy: 1e-6)
    }
    
    func testClockMovedBackwardsDoesNotInflateEvidence() {
        XCTAssertEqual(rate(evidence(5, daysAgo: -400)), rate(evidence(5)))
    }
    
    func testCorruptNegativeEvidenceIsIgnored() {
        XCTAssertEqual(rate(evidence(-50, -3)), 0.5)
    }
    
    func testLovedCategoryBeatsDislikedOne() {
        let taste = TasteProfile(evidence: ["ramen": evidence(5), "pizza": evidence(0, 5)])
        XCTAssertGreaterThan(engine.score(Place(id: "a", categories: ["ramen"]), for: taste, now: now),
                             engine.score(Place(id: "b", categories: ["pizza"]), for: taste, now: now))
    }
    
    // MARK: Other parts of the score
    
    func testManyGoodReviewsBeatOnePerfectReview() {
        XCTAssertGreaterThan(engine.qualityScore(rating: 4.6, reviews: 900), engine.qualityScore(rating: 5, reviews: 1))
    }
    
    func testQualityWithBadInput() {
        let average = engine.qualityScore(rating: nil, reviews: nil)
        XCTAssertEqual(engine.qualityScore(rating: 5, reviews: 0), average)
        XCTAssertEqual(engine.qualityScore(rating: 5, reviews: -10), average)
        XCTAssertEqual(engine.qualityScore(rating: .nan, reviews: 100), average, accuracy: 1e-9)
        XCTAssertLessThanOrEqual(engine.qualityScore(rating: 99, reviews: .max), 1)
        XCTAssertGreaterThanOrEqual(engine.qualityScore(rating: -99, reviews: .max), 0)
    }
    
    func testDistance() {
        XCTAssertEqual(engine.distanceScore(0), 1)
        XCTAssertEqual(engine.distanceScore(8_000), 0.5, accuracy: 1e-9)
        XCTAssertGreaterThan(engine.distanceScore(500), engine.distanceScore(5_000))
        for bad in [nil, -1, .nan, .infinity] as [Double?] { XCTAssertEqual(engine.distanceScore(bad), 0.5) }
    }
    
    func testEveryBudgetCombination() {
        for limit in 1...4 {
            for price in 1...4 {
                let score = engine.budgetScore(price: String(repeating: "$", count: price), limit: String(repeating: "$", count: limit))
                XCTAssertEqual(score, price <= limit ? 1 : [0.3, 0.1, 0][price - limit - 1])
            }
        }
        XCTAssertEqual(engine.budgetScore(price: "€€", limit: "$$"), 1)
        XCTAssertEqual(engine.budgetScore(price: nil, limit: "$"), 0.5)
        XCTAssertEqual(engine.budgetScore(price: "", limit: "$"), 0.5)
        XCTAssertEqual(engine.budgetScore(price: "$$$$", limit: ""), 0.5)
    }
    
    func testEveryDiet() {
        let cases: [(Dietary, good: String?, bad: String?)] = [
            (.everything, nil, nil), (.vegan, "vegan", "steak"), (.vegetarian, "vegetarian", "bbq"),
            (.pescetarian, "seafood", "steak"), (.halal, "halal", "bars"), (.carnivore, "steak", "vegan")
        ]
        for (diet, good, bad) in cases {
            if let good { XCTAssertEqual(engine.dietScore([good], diet: diet), 1, "\(diet)") }
            if let bad { XCTAssertEqual(engine.dietScore([bad], diet: diet), 0, "\(diet)") }
            XCTAssertEqual(engine.dietScore(["museums"], diet: diet), 0.5, "\(diet)")
            XCTAssertEqual(engine.dietScore([], diet: diet), 0.5, "\(diet)")
        }
        XCTAssertEqual(engine.dietScore(["burgers", "vegan"], diet: .vegan), 1)
    }
    
    func testWeightsAddUpToOne() {
        let c = engine.config
        XCTAssertEqual(c.tasteWeight + c.qualityWeight + c.distanceWeight + c.budgetWeight + c.dietWeight, 1, accuracy: 1e-9)
    }
    
    func testScoreIsAlwaysBetweenZeroAndOne() {
        let ratings: [Double?] = [nil, 0, 5, 1e308, -1e308, .nan, .infinity]
        let distances: [Double?] = [nil, 0, -5, 1e308, .nan]
        let evidences = [evidence(0), evidence(1e12), evidence(0, 1e12), evidence(3, daysAgo: 1e9)]
        for rating in ratings { for distance in distances { for item in evidences { for known in [true, false] {
            var taste = TasteProfile(evidence: ["x": item], diet: .vegan, priceLimit: "$")
            if known { taste.knownPlaces = ["a"] }
            let place = Place(id: "a", categories: ["x", "steak"], rating: rating, reviewCount: .max, distance: distance, price: "$$$$")
            let score = engine.score(place, for: taste, now: now)
            XCTAssertTrue(score.isFinite && (0...1).contains(score), "\(place) scored \(score)")
        } } } }
    }
    
    // MARK: Filters
    
    func testClosedDislikedAndDuplicatePlacesAreDropped() {
        let places = [Place(id: "open"), Place(id: "open"), Place(id: "shut", isClosed: true), Place(id: "no")]
        XCTAssertEqual(engine.eligible(places, for: TasteProfile(dislikedPlaces: ["no"])).map(\.id), ["open"])
    }
    
    func testDrinkingAndSmokingCombinations() {
        let places = [Place(id: "bar", categories: ["restaurants", "wine_bars"]), Place(id: "hookah", categories: ["hookah_bars"]),
                      Place(id: "cigar", categories: ["cigarbars"]), Place(id: "park", categories: ["parks"])]
        func visible(_ drinker: Bool, _ smoker: Bool) -> [String] {
            engine.eligible(places, for: TasteProfile(drinker: drinker, smoker: smoker)).map(\.id)
        }
        XCTAssertEqual(visible(false, false), ["park"])
        XCTAssertEqual(visible(true, false), ["bar", "park"])
        XCTAssertEqual(visible(false, true), ["hookah", "park"])
        XCTAssertEqual(visible(true, true), ["bar", "hookah", "cigar", "park"])
    }
    
    func testAdultVenuesNeverAppearEvenIfLiked() {
        for alias in CategoryCatalog.adult {
            let taste = TasteProfile(evidence: [alias: evidence(100)], drinker: true, smoker: true)
            XCTAssertTrue(suggest([Place(id: "x", categories: ["bars", alias])], taste).isEmpty)
            XCTAssertEqual(engine.topCategories(in: [alias], for: taste, limit: 5, now: now), [])
        }
    }
    
    // MARK: Picking
    
    private func places(_ count: Int) -> [Place] {
        (0..<count).map { Place(id: String(format: "%02d", $0), categories: ["c\($0 % 10)"], rating: 4, reviewCount: $0 * 10) }
    }
    
    func testPoolSizes() {
        for count in [0, 1, 2, 3, 50] {
            let picks = suggest(places(count))
            XCTAssertEqual(picks.count, min(3, count))
            XCTAssertEqual(Set(picks.map(\.place.id)).count, picks.count)
        }
    }
    
    func testEverythingFilteredOut() {
        XCTAssertTrue(suggest([Place(id: "a", isClosed: true), Place(id: "b", categories: ["bars"])]).isEmpty)
    }
    
    func testZeroOrNegativeSlots() {
        var generator = SeededGenerator(1)
        XCTAssertTrue(engine.suggest(from: places(5), for: TasteProfile(), familiar: 0, discoveries: 0, now: now, using: &generator).isEmpty)
        XCTAssertTrue(engine.suggest(from: places(5), for: TasteProfile(), familiar: -1, discoveries: -1, now: now, using: &generator).isEmpty)
    }
    
    func testTwoFamiliarAndOneNew() {
        let taste = TasteProfile(evidence: ["ramen": evidence(10), "thai": evidence(9)])
        let pool = [Place(id: "r", categories: ["ramen"]), Place(id: "t", categories: ["thai"]),
                    Place(id: "n1", categories: ["cuban"]), Place(id: "n2", categories: ["greek"])]
        for seed in 0..<50 {
            let picks = suggest(pool, taste, seed: UInt64(seed))
            XCTAssertEqual(picks.prefix(2).map(\.place.id), ["r", "t"])
            XCTAssertEqual(picks.map(\.isDiscovery), [false, false, true])
        }
        let discovered = Set((0..<50).map { suggest(pool, taste, seed: UInt64($0))[2].place.id })
        XCTAssertEqual(discovered, ["n1", "n2"], "discovery should vary")
    }
    
    func testDiscoverySlotFallsBackWhenNothingIsNew() {
        let taste = TasteProfile(evidence: ["ramen": evidence(10)])
        let picks = suggest((1...4).map { Place(id: "\($0)", categories: ["ramen"]) }, taste)
        XCTAssertEqual(picks.count, 3)
        XCTAssertFalse(picks.contains(where: \.isDiscovery))
    }
    
    func testPlacesWithoutCategoriesStillWork() {
        XCTAssertEqual(suggest((1...5).map { Place(id: "\($0)") }).count, 3)
    }
    
    func testVarietyBetweenEquallyLikedCategories() {
        let taste = TasteProfile(evidence: ["ramen": evidence(10), "thai": evidence(9)])
        let pool = [Place(id: "r1", categories: ["ramen"]), Place(id: "r2", categories: ["ramen"]), Place(id: "t", categories: ["thai"])]
        XCTAssertEqual(suggest(pool, taste).prefix(2).map(\.place.id), ["r1", "t"])
    }
    
    func testTiesAndInputOrderDoNotMatter() {
        let pool = places(20).map { Place(id: $0.id, categories: $0.categories) }
        let expected = suggest(pool, seed: 7)
        XCTAssertEqual(suggest(pool, seed: 7), expected)
        XCTAssertEqual(suggest(pool.reversed(), seed: 7), expected)
    }
    
    func testKnownPlacesRankLower() {
        let pool = [Place(id: "a", categories: ["x"]), Place(id: "b", categories: ["x"])]
        XCTAssertEqual(suggest(pool, TasteProfile(knownPlaces: ["a"])).first?.place.id, "b")
    }
    
    func testReplacementSkipsExcludedPlaces() {
        var generator = SeededGenerator(1)
        let picks = engine.suggest(from: places(4), for: TasteProfile(), familiar: 1, discoveries: 0,
                                   excluding: ["00", "01", "02"], now: now, using: &generator)
        XCTAssertEqual(picks.map(\.place.id), ["03"])
    }
    
    func testTopCategories() {
        let taste = TasteProfile(evidence: ["ramen": evidence(5), "thai": evidence(9), "pizza": evidence(0, 4),
                                            "hiking": evidence(20), "bars": evidence(9)])
        let food: Set = ["ramen", "thai", "pizza", "bars"]
        XCTAssertEqual(engine.topCategories(in: food, for: taste, limit: 5, now: now), ["thai", "ramen"])
        XCTAssertEqual(engine.topCategories(in: food, for: taste, limit: 1, now: now), ["thai"])
        XCTAssertEqual(engine.topCategories(in: food, for: taste, limit: -1, now: now), [])
        XCTAssertEqual(engine.topCategories(in: food, for: TasteProfile(), limit: 5, now: now), [])
    }
    
    func testBetaSamplesHaveTheRightMean() {
        var generator = SeededGenerator(3)
        for (a, b) in [(2.0, 2.0), (12, 2), (2, 30)] {
            let samples = (0..<20_000).map { _ in RecommendationEngine.sampleBeta(a, b, using: &generator) }
            XCTAssertTrue(samples.allSatisfy { (0...1).contains($0) })
            XCTAssertEqual(samples.reduce(0, +) / 20_000, a / (a + b), accuracy: 0.01)
        }
    }
}
