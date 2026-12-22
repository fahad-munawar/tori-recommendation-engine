import XCTest
@testable import toriFinal

final class CatalogTests: XCTestCase {
    
    func testEveryAliasIsConfirmed() {
        for mood in yelpCategories.allCases {
            let entries = CategoryCatalog.entries(for: mood)
            XCTAssertFalse(entries.isEmpty, "\(mood)")
            XCTAssertEqual(Set(entries.map(\.alias)).count, entries.count, "duplicates in \(mood)")
            XCTAssertEqual(Set(entries.map(\.alias)).subtracting(confirmedAliases), [], "\(mood)")
            XCTAssertTrue(confirmedAliases.contains(mood.broadAlias))
        }
        XCTAssertEqual(CategoryCatalog.alcohol.subtracting(confirmedAliases), [])
        XCTAssertEqual(CategoryCatalog.smoking.subtracting(confirmedAliases), [])
    }
    
    func testNoAdultCategoriesAnywhere() {
        for mood in yelpCategories.allCases {
            XCTAssertTrue(CategoryCatalog.aliases(for: mood).isDisjoint(with: CategoryCatalog.adult))
        }
        XCTAssertTrue(CategoryCatalog.adult.isDisjoint(with: RandomCategory.pool(drinker: true, smoker: true)))
    }
    
    func testDiscoverPoolRespectsPreferences() {
        let strict = Set(RandomCategory.pool(drinker: false, smoker: false))
        XCTAssertGreaterThan(strict.count, 200)
        XCTAssertTrue(strict.isDisjoint(with: CategoryCatalog.alcohol.union(CategoryCatalog.smoking)))
        XCTAssertTrue(RandomCategory.pool(drinker: true, smoker: false).contains("bars"))
        XCTAssertTrue(RandomCategory.pool(drinker: false, smoker: true).contains("hookah_bars"))
    }
    
    func testTitlesMapToYelpAliases() {
        XCTAssertEqual(CategoryCatalog.alias(forTitle: "American (New)"), "newamerican")
        XCTAssertEqual(CategoryCatalog.alias(forTitle: "breakfast & brunch"), "breakfast_brunch")
        XCTAssertNil(CategoryCatalog.alias(forTitle: "Strip Clubs"))
        XCTAssertNil(CategoryCatalog.alias(forTitle: ""))
    }
    
    /// The diet lists are only useful if they use real aliases.
    func testDietAliasesAreConfirmed() {
        let engine = RecommendationEngine()
        let unknown = ["steak", "bbq", "burgers", "chicken_wings", "cheesesteaks", "hotdog", "hotdogs", "smokehouse", "meats",
                       "butcher", "gamemeat", "chickenshop", "rotisserie_chicken", "seafood", "sushi", "poke", "fishnchips",
                       "seafoodmarkets", "conveyorsushi", "vegan", "vegetarian", "halal", "salumerie", "norcinerie"]
            .filter { !confirmedAliases.contains($0) }
        XCTAssertEqual(unknown, [])
        XCTAssertEqual(engine.dietScore(["conveyorsushi"], diet: .pescetarian), 1)
    }
}
