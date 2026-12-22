//
//  SuggestionView.swift
//  tori
//
//  Created by Fahad Munawar on 5/14/24.
//

import Foundation
import SwiftUI
import CoreLocation
import SDWebImageSwiftUI
import SwiftData

struct SuggestionView: View {
    
    @State private var selectedCategory: yelpCategories? = .food
    @StateObject private var active = SuggestionModel(mood: .activeLife)
    @StateObject private var leisure = SuggestionModel(mood: .arts)
    @StateObject private var relax = SuggestionModel(mood: .beauty)
    @StateObject private var food = SuggestionModel(mood: .food)
    @StateObject private var local = SuggestionModel(mood: .localFlavor)
    @StateObject private var night = SuggestionModel(mood: .nightLife)
    
    @Environment(\.modelContext) var modelContext
    @Query var userProfile: [Profile]
    
    /// What the person had reacted to when these suggestions were made.
    @State private var reactionsAtLoad: Set<String>?
    
    var body: some View {
        GeometryReader { geoProx in
            ZStack {
                Image("SuggestionBG")
                    .resizable()
                    .scaledToFit()
                    .frame(width: geoProx.size.width)
                    .ignoresSafeArea()
                VStack {
                    SearchBarView(geoProx: geoProx, selectedCategory: $selectedCategory)
                        .padding()
                    FilterView(selectedCategory: $selectedCategory, geoProx: geoProx)
                        .frame(width: geoProx.size.width*0.85)
                    Spacer(minLength: geoProx.size.height*0.03)
                    ScrollView {
                        Spacer()
                        if let selectedCategory {
                            suggestions(for: selectedCategory, geoProx: geoProx)
                        } else {
                            MessageView(text: "Pick a mood above to see suggestions.")
                        }
                        Spacer()
                    }
                }
                .foregroundStyle(.white)
                // alex sucks at coding
            }
        }
        .onChange(of: selectedCategory) {
            fetchActivities(for: selectedCategory)
        }
        .onAppear {
            // Coming back after swiping on Discover: put what was learned to use.
            if reactionsAtLoad == nil || reactionsAtLoad != reactions {
                fetchActivities(for: selectedCategory)
            }
        }
    }
    
    @ViewBuilder
    private func suggestions(for category: yelpCategories, geoProx: GeometryProxy) -> some View {
        let model = model(for: category)
        switch model.state {
        case .loading:
            LoadingView()
        case .message(let text):
            MessageView(text: text) { fetchActivities(for: category) }
        case .loaded:
            switch category {
            case .activeLife:
                activeView(geoProx: geoProx, suggestedActive: model.activities, onReject: reject)
            case .arts:
                leisureView(geoProx: geoProx, suggestedLeisure: model.activities, onReject: reject)
            case .beauty:
                relaxView(geoProx: geoProx, suggestedRelax: model.activities, onReject: reject)
            case .food:
                foodView(geoProx: geoProx, suggestedFood: model.activities, onReject: reject)
            case .nightLife:
                nightView(geoProx: geoProx, suggestedNight: model.activities, onReject: reject)
            case .localFlavor:
                localView(geoProx: geoProx, suggestedLocal: model.activities, onReject: reject)
            }
        }
    }
    
    private func model(for category: yelpCategories) -> SuggestionModel {
        switch category {
        case .activeLife: active
        case .arts: leisure
        case .beauty: relax
        case .food: food
        case .nightLife: night
        case .localFlavor: local
        }
    }
    
    private var store: PreferenceStore { PreferenceStore(context: modelContext) }
    
    private var taste: TasteProfile { (try? store.tasteProfile(for: userProfile.first)) ?? TasteProfile() }
    
    private var reactions: Set<String> { (try? store.reactedPlaces()) ?? [] }
    
    private func fetchActivities(for category: yelpCategories?) {
        guard let category else { return }
        reactionsAtLoad = reactions
        Task { await model(for: category).load(for: taste) }
    }
    
    private func reject(_ activity: Activity) {
        guard let selectedCategory else { return }
        do {
            try store.dislike(activity)
        } catch {
            print("Failed to save the dislike: \(error)")
        }
        withAnimation {
            model(for: selectedCategory).reject(activity, taste: taste)
        }
        reactionsAtLoad = reactions
    }
}

//#Preview {
//    SuggestionView()
//}


