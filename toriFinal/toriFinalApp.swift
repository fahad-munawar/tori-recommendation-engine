//
//  toriApp.swift
//  tori
//
//  Created by Fahad Munawar on 5/14/24.
//

import Foundation
import SwiftUI
import CoreLocation
import SDWebImageSwiftUI
import SwiftData

@main
struct DreamTeamApp: App {
    var body: some Scene {
        WindowGroup {
            SplashScreenView()
        }
        .modelContainer(container)
    }
    
    private let container: ModelContainer = {
        let schema = Schema([
            Profile.self,
            ActivityRoot.self,
            swiftActivity.self,
            swiftCategory.self,
            swiftCoordinates.self,
            swiftLocation.self,
            swiftAttributes.self,
            swiftRegion.self,
            YelpCategory.self,
            SubCategory.self,
            CategoryManager.self,
            CategoryAffinity.self,
            PlaceInteraction.self
        ])
        do {
            #if DEBUG
            if StubYelp.isEnabled {
                let container = try ModelContainer(for: schema, configurations: ModelConfiguration(url: StubYelp.storeURL))
                if StubYelp.shouldReset {
                    try container.mainContext.delete(model: Profile.self)
                    try container.mainContext.delete(model: CategoryAffinity.self)
                    try container.mainContext.delete(model: PlaceInteraction.self)
                    try container.mainContext.save()
                }
                return container
            }
            #endif
            return try ModelContainer(for: schema)
        } catch {
            fatalError("Couldn't open the database: \(error)")
        }
    }()
}
