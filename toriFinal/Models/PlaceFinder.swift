//
//  PlaceFinder.swift
//  toriFinal
//
//  Fetches places from Yelp and lets the engine decide what the Suggestions
//  and Discover pages show.
//

import CoreLocation
import Foundation

enum LoadState: Equatable {
    case loading, loaded
    case message(String)
}

/// Where places come from. Tests swap both parts out.
struct PlaceSource {
    var client = YelpClient()
    var location: @MainActor () async throws -> CLLocation = { try await LocationDataManager.shared.currentLocation() }
    
    static var live: PlaceSource {
        #if DEBUG
        if StubYelp.isEnabled { return StubYelp.source }
        #endif
        return PlaceSource()
    }
}

/// The suggestions for one mood.
@MainActor
final class SuggestionModel: ObservableObject {
    
    @Published private(set) var state: LoadState = .loading
    @Published private(set) var activities: [Activity] = []
    
    let mood: yelpCategories
    private let source: PlaceSource
    private let engine = RecommendationEngine()
    private let now: () -> Date
    
    private var pool: [Activity] = []
    private var picks: [Suggestion] = []
    private var rejected: Set<String> = []
    private var latestLoad = 0
    
    init(mood: yelpCategories, source: PlaceSource = .live, now: @escaping () -> Date = Date.init) {
        self.mood = mood
        self.source = source
        self.now = now
    }
    
    func load(for taste: TasteProfile) async {
        latestLoad += 1
        let thisLoad = latestLoad
        state = .loading
        
        let result: Result<[Activity], Error>
        do { result = .success(try await candidates(for: taste)) } catch { result = .failure(error) }
        
        // A newer load has taken over, so this answer is out of date.
        guard thisLoad == latestLoad else { return }
        
        switch result {
        case .success(let found):
            pool = found
            rejected = []
            var generator = SystemRandomNumberGenerator()
            picks = engine.suggest(from: pool.map(\.place), for: taste, now: now(), using: &generator)
            publish()
        case .failure(let error):
            pool = []
            picks = []
            activities = []
            state = .message(error.localizedDescription)
        }
    }
    
    /// Swaps a rejected suggestion for the next best place, in the same position.
    func reject(_ activity: Activity, taste: TasteProfile) {
        guard let index = picks.firstIndex(where: { $0.place.id == activity.placeKey }) else { return }
        rejected.insert(activity.placeKey)
        let wasDiscovery = picks.remove(at: index).isDiscovery
        
        var generator = SystemRandomNumberGenerator()
        let replacement = engine.suggest(
            from: pool.map(\.place), for: taste,
            familiar: wasDiscovery ? 0 : 1, discoveries: wasDiscovery ? 1 : 0,
            excluding: rejected.union(picks.map(\.place.id)), alongside: picks.map(\.place),
            now: now(), using: &generator)
        picks.insert(contentsOf: replacement, at: index)
        publish()
    }
    
    private func publish() {
        let byKey = Dictionary(pool.map { ($0.placeKey, $0) }, uniquingKeysWith: { first, _ in first })
        activities = picks.compactMap { byKey[$0.place.id] }
        state = activities.isEmpty
            ? .message("Nothing nearby fits this mood right now. Try another one, or check back later.")
            : .loaded
    }
    
    /// Normally just the mood's own Yelp category. Most nightlife is bars, though, so for somebody
    /// who doesn't want those a broad search would fill up with places we then have to hide.
    private func moodCategories(for taste: TasteProfile) -> [String] {
        let all = CategoryCatalog.aliases(for: mood)
        let allowed = all.subtracting(engine.blockedCategories(for: taste))
        let mostlyBlocked = Double(allowed.count) < 0.75 * Double(all.count)
        return mostlyBlocked && !allowed.isEmpty ? allowed.sorted() : [mood.broadAlias]
    }
    
    /// The person's favourite categories plus the whole mood, so there is always something
    /// new to discover. Never leaves the mood, and makes at most three requests.
    private func candidates(for taste: TasteProfile) async throws -> [Activity] {
        let coordinate = try await source.location().coordinate
        let favourites = engine.topCategories(
            in: CategoryCatalog.aliases(for: mood), for: taste, limit: 5, now: now())
        
        let wholeMood = moodCategories(for: taste)
        
        var found: [Activity] = []
        if !favourites.isEmpty {
            found += try await source.client.search(categories: favourites, near: coordinate, openNow: true)
        }
        found += try await source.client.search(categories: wholeMood, near: coordinate, openNow: true)
        
        if engine.eligible(found.map(\.place), for: taste).count < 3 {
            // Too little is open: places that are closed right now beat an empty page.
            found += try await source.client.search(categories: wholeMood, near: coordinate, openNow: false)
        }
        return found
    }
}

/// The stack of cards on the Discover page. The last card is on top.
@MainActor
final class DiscoverModel: ObservableObject {
    
    @Published private(set) var state: LoadState = .loading
    @Published private(set) var cards: [Activity] = []
    
    private let source: PlaceSource
    private let engine = RecommendationEngine()
    private var isLoading = false
    /// Swiped away since launch, including while a search was still running.
    private var removed: Set<String> = []
    
    private let refillThreshold = 5
    private let maxAttempts = 3
    
    init(source: PlaceSource = .live) {
        self.source = source
    }
    
    func remove(_ activity: Activity) {
        removed.insert(activity.placeKey)
        cards.removeAll { $0 == activity }
    }
    
    /// Tops the stack up when it runs low. `reacted` are places not to show again.
    func refillIfNeeded(for taste: TasteProfile, reacted: Set<String>) async {
        guard cards.count <= refillThreshold, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        if cards.isEmpty { state = .loading }
        
        do {
            let coordinate = try await source.location().coordinate
            let categories = RandomCategory.pool(drinker: taste.drinker, smoker: taste.smoker)
            for _ in 0..<maxAttempts {
                // A few at once, because many categories have nothing nearby.
                let sample = Array(categories.shuffled().prefix(5))
                let found = try await source.client.search(categories: sample, near: coordinate, limit: 20, openNow: false)
                add(found, taste: taste, reacted: reacted)
                if !cards.isEmpty { break }
            }
            state = cards.isEmpty ? .message("We couldn't find anything new nearby. Check back later.") : .loaded
        } catch {
            // Keep any cards that are left; only a bare page needs an explanation.
            if cards.isEmpty { state = .message(error.localizedDescription) }
        }
    }
    
    private func add(_ found: [Activity], taste: TasteProfile, reacted: Set<String>) {
        let allowed = Set(engine.eligible(found.map(\.place), for: taste).map(\.id))
        var seen = reacted.union(removed).union(cards.map(\.placeKey))
        let new = found.filter { allowed.contains($0.placeKey) && seen.insert($0.placeKey).inserted }
        // New cards go to the bottom of the stack.
        cards.insert(contentsOf: new, at: 0)
    }
}
