//
//  PreferenceStore.swift
//  toriFinal
//
//  Records what somebody likes and turns it into the TasteProfile the engine reads.
//

import Foundation
import SwiftData

@Model
class CategoryAffinity {
    var alias: String
    var positive: Double
    var negative: Double
    var updatedAt: Date
    
    init(alias: String, positive: Double = 0, negative: Double = 0, updatedAt: Date) {
        self.alias = alias
        self.positive = positive
        self.negative = negative
        self.updatedAt = updatedAt
    }
}

@Model
class PlaceInteraction {
    var placeID: String
    var kind: String
    var date: Date
    /// Kept so the interaction can be undone exactly, even if Yelp changes the place.
    var categories: [String]
    
    init(placeID: String, kind: String, date: Date, categories: [String]) {
        self.placeID = placeID
        self.kind = kind
        self.date = date
        self.categories = categories
    }
}

enum Reaction: String, CaseIterable {
    case liked, hearted, visited, disliked
    
    var weight: Double {
        switch self {
        case .visited: 2
        case .hearted: 1.5
        case .liked: 1
        // Disliking one place isn't disliking everything like it.
        case .disliked: 0.5
        }
    }
}

@MainActor
struct PreferenceStore {
    
    let context: ModelContext
    var halfLife = RecommendationEngine.Config().halfLife
    var now: () -> Date = Date.init
    
    init(context: ModelContext, now: @escaping () -> Date = Date.init) {
        self.context = context
        self.now = now
    }
    
    // MARK: - Reacting to places
    
    func like(_ activity: Activity) throws {
        try record(.liked, placeID: activity.placeKey, categories: activity.categoryAliases)
        try context.save()
    }
    
    func dislike(_ activity: Activity) throws {
        try record(.disliked, placeID: activity.placeKey, categories: activity.categoryAliases)
        try context.save()
    }
    
    func setHearted(_ hearted: Bool, _ activity: Activity, profile: Profile) throws {
        if hearted {
            try record(.hearted, placeID: activity.placeKey, categories: activity.categoryAliases)
            if !profile.mustTrys.contains(where: { $0.activity.placeKey == activity.placeKey }) {
                profile.mustTrys.append(savedCopy(of: activity))
            }
            try context.save()
        } else {
            try removeFromMustTrys(placeID: activity.placeKey, profile: profile)
        }
    }
    
    func markVisited(_ activity: Activity, profile: Profile) throws {
        try record(.visited, placeID: activity.placeKey, categories: activity.categoryAliases)
        if !profile.visited.contains(where: { $0.activity.placeKey == activity.placeKey }) {
            profile.visited.append(savedCopy(of: activity))
        }
        try context.save()
    }
    
    func removeFromMustTrys(placeID: String, profile: Profile) throws {
        try undo(.hearted, placeID: placeID)
        remove(placeID, from: \.mustTrys, of: profile)
        try context.save()
    }
    
    func removeFromVisited(placeID: String, profile: Profile) throws {
        try undo(.visited, placeID: placeID)
        remove(placeID, from: \.visited, of: profile)
        try context.save()
    }
    
    // MARK: - Reading
    
    func tasteProfile(for profile: Profile?) throws -> TasteProfile {
        var taste = TasteProfile()
        for affinity in try context.fetch(FetchDescriptor<CategoryAffinity>()) {
            taste.evidence[affinity.alias] = Evidence(
                positive: affinity.positive, negative: affinity.negative, updatedAt: affinity.updatedAt)
        }
        for interaction in try context.fetch(FetchDescriptor<PlaceInteraction>()) {
            switch Reaction(rawValue: interaction.kind) {
            case .disliked: taste.dislikedPlaces.insert(interaction.placeID)
            case .hearted, .visited: taste.knownPlaces.insert(interaction.placeID)
            case .liked, nil: break
            }
        }
        if let profile {
            taste.diet = profile.diet
            taste.priceLimit = profile.priceLimit
            taste.drinker = profile.drinker
            taste.smoker = profile.smoker
            // Places saved before interactions were recorded.
            taste.knownPlaces.formUnion((profile.mustTrys + profile.visited).map(\.activity.placeKey))
        }
        return taste
    }
    
    /// Every place somebody has already reacted to, so Discover doesn't show it again.
    func reactedPlaces() throws -> Set<String> {
        Set(try context.fetch(FetchDescriptor<PlaceInteraction>()).map(\.placeID))
    }
    
    // MARK: - Importing old data
    
    /// Older versions only counted likes per category title. Moves those counts over, then
    /// clears them so this can safely run on every launch.
    func importLegacyCounts(from profile: Profile) throws {
        var likes: [String: Int] = [:]
        for category in profile.likedCategories.categories {
            for sub in category.subCategories where sub.count > 0 {
                if let alias = CategoryCatalog.alias(forTitle: sub.title) {
                    // One swipe raised the same title in every mood that lists it, so don't add them up.
                    likes[alias] = max(likes[alias] ?? 0, sub.count)
                }
                sub.count = 0
            }
        }
        guard !likes.isEmpty else { return }
        for (alias, count) in likes {
            try adjust(alias, positive: Double(count) * Reaction.liked.weight, negative: 0)
        }
        try context.save()
    }
    
    // MARK: - Internals
    
    private func record(_ reaction: Reaction, placeID: String, categories: [String]) throws {
        // Liking and disliking the same place contradict each other: the latest one wins.
        if reaction == .disliked {
            try undo(.liked, placeID: placeID)
        } else {
            try undo(.disliked, placeID: placeID)
        }
        guard try interaction(reaction, placeID: placeID) == nil else { return }
        
        let categories = Array(Set(categories).subtracting(CategoryCatalog.adult)).sorted()
        context.insert(PlaceInteraction(placeID: placeID, kind: reaction.rawValue, date: now(), categories: categories))
        try apply(reaction, to: categories, scale: 1)
    }
    
    private func undo(_ reaction: Reaction, placeID: String) throws {
        guard let interaction = try interaction(reaction, placeID: placeID) else { return }
        // Remove what is left of it, not what it was worth on the day.
        let remaining = Evidence.decay(from: interaction.date, to: now(), halfLife: halfLife)
        try apply(reaction, to: interaction.categories, scale: -remaining)
        context.delete(interaction)
    }
    
    private func apply(_ reaction: Reaction, to categories: [String], scale: Double) throws {
        let amount = reaction.weight * scale
        for alias in categories {
            try adjust(alias, positive: reaction == .disliked ? 0 : amount, negative: reaction == .disliked ? amount : 0)
        }
    }
    
    private func adjust(_ alias: String, positive: Double, negative: Double) throws {
        let date = now()
        let descriptor = FetchDescriptor<CategoryAffinity>(predicate: #Predicate { $0.alias == alias })
        let affinity: CategoryAffinity
        if let existing = try context.fetch(descriptor).first {
            affinity = existing
        } else {
            affinity = CategoryAffinity(alias: alias, updatedAt: date)
            context.insert(affinity)
        }
        let current = Evidence(positive: affinity.positive, negative: affinity.negative, updatedAt: affinity.updatedAt)
            .decayed(to: date, halfLife: halfLife)
        affinity.positive = max(0, current.positive + positive)
        affinity.negative = max(0, current.negative + negative)
        affinity.updatedAt = date
    }
    
    private func interaction(_ reaction: Reaction, placeID: String) throws -> PlaceInteraction? {
        let kind = reaction.rawValue
        return try context.fetch(FetchDescriptor<PlaceInteraction>(
            predicate: #Predicate { $0.placeID == placeID && $0.kind == kind })).first
    }
    
    private func savedCopy(of activity: Activity) -> ActivityRoot {
        let root = ActivityRoot(activity: swiftActivity(from: activity))
        context.insert(root)
        return root
    }
    
    private func remove(_ placeID: String, from list: ReferenceWritableKeyPath<Profile, [ActivityRoot]>, of profile: Profile) {
        // Older versions could save the same place more than once.
        let matches = profile[keyPath: list].filter { $0.activity.placeKey == placeID }
        profile[keyPath: list].removeAll { root in matches.contains { $0 === root } }
        matches.forEach(context.delete)
    }
}
