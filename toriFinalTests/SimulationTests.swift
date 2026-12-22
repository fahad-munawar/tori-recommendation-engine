import XCTest
@testable import toriFinal

/// Compares the old like counter with the engine on made-up people. This shows the engine
/// learns what it is meant to learn; it says nothing certain about real users.
final class SimulationTests: XCTestCase {
    
    private let categories = (0..<30).map { "c\($0)" }
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    
    /// The average chance that a made-up person likes what they are shown.
    private func run(swipes: Int, caresAboutQuality: Bool) -> (old: Double, familiar: Double, all: Double) {
        var random = SeededGenerator(42)
        let engine = RecommendationEngine()
        var old = 0.0, familiar = 0.0, all = 0.0
        let people = 400
        
        for _ in 0..<people {
            // Most categories are so-so and a few are loved.
            let love = Dictionary(uniqueKeysWithValues: categories.map {
                ($0, Double.random(in: 0..<1, using: &random) < 0.15 ? 0.85 : 0.2)
            })
            let places = (0..<150).map { index in
                Place(id: "\(index)", categories: [categories.randomElement(using: &random)!],
                      rating: Double(Int.random(in: 4...10, using: &random)) / 2,
                      reviewCount: Int.random(in: 1...800, using: &random),
                      distance: Double.random(in: 200...30_000, using: &random))
            }
            func chance(_ place: Place) -> Double {
                let taste = love[place.categories[0]]!
                guard caresAboutQuality else { return taste }
                return min(1, max(0, taste + (place.rating! - 3.5) * 0.1 - place.distance! / 30_000 * 0.1))
            }
            
            var likes: [String: Int] = [:], taste = TasteProfile()
            for _ in 0..<swipes {
                let place = places.randomElement(using: &random)!, category = place.categories[0]
                var evidence = taste.evidence[category] ?? Evidence(updatedAt: now)
                if Double.random(in: 0..<1, using: &random) < chance(place) {
                    likes[category, default: 0] += 1
                    evidence.positive += Reaction.liked.weight
                } else {
                    evidence.negative += Reaction.disliked.weight
                }
                taste.evidence[category] = evidence
            }
            
            // The old way: a random one of the three most liked categories, first three results.
            let top = categories.shuffled(using: &random).sorted { likes[$0, default: 0] > likes[$1, default: 0] }.prefix(3)
            let pick = top.randomElement(using: &random)!
            let shown = places.filter { $0.categories == [pick] }.prefix(3)
            old += shown.isEmpty ? 0.3 : shown.map(chance).reduce(0, +) / Double(shown.count)
            
            let picks = engine.suggest(from: places, for: taste, now: now, using: &random)
            familiar += picks.prefix(2).map { chance($0.place) }.reduce(0, +) / 2
            all += picks.map { chance($0.place) }.reduce(0, +) / Double(picks.count)
        }
        return (old / Double(people), familiar / Double(people), all / Double(people))
    }
    
    func testEngineBeatsTheOldCounter() {
        for caresAboutQuality in [false, true] {
            for swipes in [0, 10, 30, 100] {
                let result = run(swipes: swipes, caresAboutQuality: caresAboutQuality)
                print(String(format: "SIM quality=%d swipes=%d old=%.3f familiar=%.3f all=%.3f",
                             caresAboutQuality ? 1 : 0, swipes, result.old, result.familiar, result.all))
                // The third pick explores on purpose, so it is reported but not held to this.
                if swipes >= 30 { XCTAssertGreaterThan(result.familiar, result.old) }
            }
        }
    }
}
