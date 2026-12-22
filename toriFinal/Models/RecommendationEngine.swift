//
//  RecommendationEngine.swift
//  toriFinal
//
//  Scores places against a person's taste and picks what to suggest.
//  No UI, network or database here: the clock and the random generator are passed in,
//  so the same inputs always give the same answer.
//

import Foundation

/// The parts of a Yelp business the engine looks at.
struct Place: Equatable {
    var id: String
    var categories: [String] = []
    var rating: Double?
    var reviewCount: Int?
    var distance: Double?
    var price: String?
    var isClosed = false
}

/// How strongly somebody has reacted to a category, as of `updatedAt`.
struct Evidence: Equatable {
    var positive: Double = 0
    var negative: Double = 0
    var updatedAt: Date
    
    /// Old reactions count for less: half as much after every half-life.
    func decayed(to now: Date, halfLife: TimeInterval) -> Evidence {
        let factor = Evidence.decay(from: updatedAt, to: now, halfLife: halfLife)
        return Evidence(positive: max(0, positive) * factor, negative: max(0, negative) * factor, updatedAt: now)
    }
    
    static func decay(from start: Date, to now: Date, halfLife: TimeInterval) -> Double {
        // A clock that moved backwards must not make evidence grow.
        pow(0.5, max(0, now.timeIntervalSince(start)) / halfLife)
    }
}

/// Everything the engine knows about one person.
struct TasteProfile {
    var evidence: [String: Evidence] = [:]
    var diet: Dietary = .everything
    /// "$" to "$$$$", or empty when unknown.
    var priceLimit = ""
    var drinker = false
    var smoker = false
    var dislikedPlaces: Set<String> = []
    /// Already saved or visited: still allowed, but ranked a little lower.
    var knownPlaces: Set<String> = []
}

struct Suggestion: Equatable {
    var place: Place
    var score: Double
    /// True when this fills the "something new" slot.
    var isDiscovery: Bool
}

struct RecommendationEngine {
    
    struct Config {
        // How much each part counts. These add up to 1.
        var tasteWeight = 0.45
        var qualityWeight = 0.25
        var distanceWeight = 0.15
        var budgetWeight = 0.10
        var dietWeight = 0.05
        
        /// Imaginary likes and dislikes everybody starts with, so one swipe can't dominate.
        var priorPositive = 1.0
        var priorNegative = 1.0
        var halfLife: TimeInterval = 60 * 24 * 60 * 60
        
        /// A rating is pulled toward this average until it has plenty of reviews.
        var averageRating = 3.7
        var averageRatingReviews = 50.0
        
        /// The distance, in metres, at which the distance score drops to one half.
        var halfDistance = 8_000.0
        
        var similarityPenalty = 0.15
        var knownPlacePenalty = 0.10
        
        /// With less evidence than this, a category still counts as little-seen.
        var familiarEvidence = 1.0
    }
    
    var config = Config()
    
    private let neutral = 0.5
    
    // MARK: - Picking
    
    /// The best `familiar` places, then `discoveries` from categories the person has rarely seen.
    /// A slot that can't be filled as intended goes to the next best place.
    func suggest<G: RandomNumberGenerator>(
        from places: [Place],
        for taste: TasteProfile,
        familiar: Int = 2,
        discoveries: Int = 1,
        excluding excluded: Set<String> = [],
        alongside shown: [Place] = [],
        now: Date,
        using generator: inout G
    ) -> [Suggestion] {
        var pool = eligible(places, for: taste)
            .filter { !excluded.contains($0.id) }
            .map { (place: $0, score: score($0, for: taste, now: now)) }
            .sorted { $0.score != $1.score ? $0.score > $1.score : $0.place.id < $1.place.id }
        var picks: [Suggestion] = []
        
        func takeBest() {
            let chosen = shown + picks.map(\.place)
            func adjusted(_ item: (place: Place, score: Double)) -> Double {
                item.score - config.similarityPenalty * (chosen.map { overlap($0, item.place) }.max() ?? 0)
            }
            var best: (index: Int, value: Double)?
            for index in pool.indices {
                let value = adjusted(pool[index])
                if best == nil || value > best!.value { best = (index, value) }
            }
            guard let best else { return }
            let item = pool.remove(at: best.index)
            picks.append(Suggestion(place: item.place, score: item.score, isDiscovery: false))
        }
        
        for _ in 0..<max(0, familiar) { takeBest() }
        
        for _ in 0..<max(0, discoveries) {
            let seen = Set((shown + picks.map(\.place)).flatMap(\.categories))
            if let index = discoveryIndex(in: pool.map(\.place), avoiding: seen, taste: taste, now: now, using: &generator) {
                let item = pool.remove(at: index)
                picks.append(Suggestion(place: item.place, score: item.score, isDiscovery: true))
            } else {
                takeBest()
            }
        }
        return picks
    }
    
    /// Thompson sampling: draw a plausible like-rate for every little-seen category, take the
    /// category with the best draw, then the best place in it. `places` must be sorted best first.
    private func discoveryIndex<G: RandomNumberGenerator>(
        in places: [Place], avoiding seen: Set<String>, taste: TasteProfile, now: Date, using generator: inout G
    ) -> Int? {
        let candidates = places.indices.filter { index in
            let categories = places[index].categories
            return !categories.isEmpty && categories.allSatisfy {
                !seen.contains($0) && isLittleSeen($0, taste: taste, now: now)
            }
        }
        // Sorted, because Set order changes between launches and would break repeatability.
        let categories = Set(candidates.flatMap { places[$0].categories }).sorted()
        var best: (category: String, draw: Double)?
        for category in categories {
            let (positive, negative) = counts(for: category, taste: taste, now: now)
            let draw = Self.sampleBeta(positive, negative, using: &generator)
            if best == nil || draw > best!.draw { best = (category, draw) }
        }
        guard let best else { return nil }
        return candidates.first { places[$0].categories.contains(best.category) }
    }
    
    /// The categories this person likes most within `allowed`, best first.
    func topCategories(in allowed: Set<String>, for taste: TasteProfile, limit: Int, now: Date) -> [String] {
        let blocked = blockedCategories(for: taste)
        var liked: [(alias: String, rate: Double)] = []
        for alias in taste.evidence.keys where allowed.contains(alias) && !blocked.contains(alias) {
            let rate = likeRate(for: alias, taste: taste, now: now)
            if rate > neutral + 0.01 { liked.append((alias, rate)) }
        }
        liked.sort { $0.rate != $1.rate ? $0.rate > $1.rate : $0.alias < $1.alias }
        return liked.prefix(max(0, limit)).map(\.alias)
    }
    
    // MARK: - Filtering
    
    func blockedCategories(for taste: TasteProfile) -> Set<String> {
        var blocked = CategoryCatalog.adult
        if !taste.drinker { blocked.formUnion(CategoryCatalog.alcohol) }
        if !taste.smoker { blocked.formUnion(CategoryCatalog.smoking) }
        return blocked
    }
    
    /// Drops duplicates and anything this person should never be shown.
    func eligible(_ places: [Place], for taste: TasteProfile) -> [Place] {
        let blocked = blockedCategories(for: taste)
        var seen = Set<String>()
        return places.filter { place in
            !place.isClosed
                && !taste.dislikedPlaces.contains(place.id)
                && blocked.isDisjoint(with: place.categories)
                && seen.insert(place.id).inserted
        }
    }
    
    // MARK: - Scoring
    
    /// Always between 0 and 1. Anything Yelp didn't tell us counts as neutral.
    func score(_ place: Place, for taste: TasteProfile, now: Date) -> Double {
        var total = config.tasteWeight * tasteScore(place, taste: taste, now: now)
        total += config.qualityWeight * qualityScore(rating: place.rating, reviews: place.reviewCount)
        total += config.distanceWeight * distanceScore(place.distance)
        total += config.budgetWeight * budgetScore(price: place.price, limit: taste.priceLimit)
        total += config.dietWeight * dietScore(place.categories, diet: taste.diet)
        if taste.knownPlaces.contains(place.id) { total -= config.knownPlacePenalty }
        return min(1, max(0, total))
    }
    
    func tasteScore(_ place: Place, taste: TasteProfile, now: Date) -> Double {
        let rates = place.categories.map { likeRate(for: $0, taste: taste, now: now) }
        guard let best = rates.max() else { return neutral }
        // Mostly the best match, tempered by the rest: a loved category isn't hidden by a
        // neutral one, but a disliked one still counts against the place.
        return 0.6 * best + 0.4 * rates.reduce(0, +) / Double(rates.count)
    }
    
    func likeRate(for category: String, taste: TasteProfile, now: Date) -> Double {
        let (positive, negative) = counts(for: category, taste: taste, now: now)
        return positive / (positive + negative)
    }
    
    func qualityScore(rating: Double?, reviews: Int?) -> Double {
        let count = Double(max(0, reviews ?? 0))
        let rating = rating.flatMap { $0.isFinite ? min(5, max(1, $0)) : nil } ?? config.averageRating
        let adjusted = (config.averageRating * config.averageRatingReviews + rating * count)
            / (config.averageRatingReviews + count)
        return (adjusted - 1) / 4
    }
    
    func distanceScore(_ metres: Double?) -> Double {
        guard let metres, metres.isFinite, metres >= 0 else { return neutral }
        return pow(0.5, metres / config.halfDistance)
    }
    
    /// Counts symbols, so "€€" works as well as "$$".
    func budgetScore(price: String?, limit: String) -> Double {
        guard let price, !price.isEmpty, !limit.isEmpty else { return neutral }
        switch price.count - limit.count {
        case ...0: return 1
        case 1: return 0.3
        case 2: return 0.1
        default: return 0
        }
    }
    
    func dietScore(_ categories: [String], diet: Dietary) -> Double {
        let meat: Set = ["steak", "bbq", "burgers", "chicken_wings", "cheesesteaks", "hotdog", "hotdogs",
                         "smokehouse", "meats", "butcher", "gamemeat", "chickenshop", "rotisserie_chicken"]
        let fish: Set = ["seafood", "sushi", "poke", "fishnchips", "seafoodmarkets", "conveyorsushi"]
        let suits: Set<String>, conflicts: Set<String>
        switch diet {
        case .everything: return neutral
        case .vegan: (suits, conflicts) = (["vegan"], meat.union(fish))
        case .vegetarian: (suits, conflicts) = (["vegan", "vegetarian"], meat.union(fish))
        case .pescetarian: (suits, conflicts) = (fish.union(["vegan", "vegetarian"]), meat)
        case .halal: (suits, conflicts) = (["halal"], CategoryCatalog.alcohol.union(["salumerie", "norcinerie"]))
        case .carnivore: (suits, conflicts) = (meat, ["vegan", "vegetarian"])
        }
        // A halal grill or a vegan burger place suits the diet despite the other label.
        if !suits.isDisjoint(with: categories) { return 1 }
        if !conflicts.isDisjoint(with: categories) { return 0 }
        return neutral
    }
    
    // MARK: - Helpers
    
    private func counts(for category: String, taste: TasteProfile, now: Date) -> (Double, Double) {
        let evidence = taste.evidence[category]?.decayed(to: now, halfLife: config.halfLife)
        return (config.priorPositive + (evidence?.positive ?? 0), config.priorNegative + (evidence?.negative ?? 0))
    }
    
    private func isLittleSeen(_ category: String, taste: TasteProfile, now: Date) -> Bool {
        guard let evidence = taste.evidence[category]?.decayed(to: now, halfLife: config.halfLife) else { return true }
        return evidence.positive + evidence.negative < config.familiarEvidence
    }
    
    /// Shared categories as a fraction of all categories of both places.
    private func overlap(_ a: Place, _ b: Place) -> Double {
        let union = Set(a.categories).union(b.categories)
        guard !union.isEmpty else { return 0 }
        return Double(Set(a.categories).intersection(b.categories).count) / Double(union.count)
    }
    
    static func sampleBeta<G: RandomNumberGenerator>(_ a: Double, _ b: Double, using generator: inout G) -> Double {
        let x = sampleGamma(a, using: &generator)
        let y = sampleGamma(b, using: &generator)
        return x / (x + y)
    }
    
    /// Marsaglia and Tsang's method. Needs `shape` >= 1, which the priors guarantee.
    private static func sampleGamma<G: RandomNumberGenerator>(_ shape: Double, using generator: inout G) -> Double {
        let d = max(1, shape) - 1.0 / 3.0
        let c = 1 / (9 * d).squareRoot()
        while true {
            let u1 = Double.random(in: Double.leastNonzeroMagnitude..<1, using: &generator)
            let u2 = Double.random(in: 0..<1, using: &generator)
            let normal = (-2 * log(u1)).squareRoot() * cos(2 * .pi * u2)
            let v = pow(1 + c * normal, 3)
            guard v > 0 else { continue }
            let u = Double.random(in: Double.leastNonzeroMagnitude..<1, using: &generator)
            if log(u) < 0.5 * normal * normal + d - d * v + d * log(v) { return d * v }
        }
    }
}
