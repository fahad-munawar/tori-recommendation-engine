//
//  FrontSmallSuggestion.swift
//  toriFinal
//
//  Created by Fahad Munawar on 6/6/24.
//

import Foundation
import SwiftUI
import CoreLocation
import SDWebImageSwiftUI
import SwiftData

struct FrontSmallSuggestion: View {
    
    var geoProx: GeometryProxy
    var activity: Activity
    var onReject: () -> Void = {}
    var test: Tag { Tag(name: activity.name ?? "", price: activity.price, categories: activity.categories?.first?.title) }
    
    @Environment(\.modelContext) var modelContext
    @Query var userProfile: [Profile]
    
    @State private var isFavorite: Bool = false
    @State private var isVisited: Bool = false
    
    var body: some View {
        
        Group {
            
            AnimatedImage(url: activity.imageURL)
                .resizable()
                .frame(width: geoProx.size.width*0.9, height: geoProx.size.height*0.25)
                .background(Color.gray)
                .overlay(
                    VStack {
                        HStack {
                            TagListView(tags: [test], geoProx: geoProx)
                                .padding(.leading, geoProx.size.width*0.2)
                                .frame(width: geoProx.size.width*0.8)
                            Spacer() 
                            Button {
                                toggleFavorite()
                            } label: {
                                Image(systemName: isFavorite ? "heart.fill" : "heart")
                                    .foregroundStyle(.white)
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .accessibilityLabel(isFavorite ? "Remove from favorites" : "Add to favorites")
                            // Keeps the larger tap area from pushing the layout around.
                            .padding(-12)
                            Spacer()
                        }
                        Spacer()
                        HStack {
                            Button {
                                onReject()
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(.accent)
                                        .frame(width: geoProx.size.width*0.1)
                                    Image(systemName: "xmark")
                                        .font(.subheadline)
                                        .foregroundStyle(.white)
                                }
                            }
                            .accessibilityLabel("Not for me")
                            Spacer()
                            Button {
                                toggleVisited()
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(isVisited ? Color.green : Color.accentColor)
                                        .frame(width: geoProx.size.width*0.1)
                                    Image(systemName: "checkmark")
                                        .font(.subheadline)
                                        .foregroundStyle(.white)
                                }
                            }
                            .accessibilityLabel(isVisited ? "Remove from visited" : "Mark as visited")
                        }
                        .padding(geoProx.size.height/50)
                    }
                    ,alignment: .topLeading
                )
                .onAppear(perform: checkSavedState)
        }
    }
    
    private func toggleFavorite() {
        guard let profile = userProfile.first else { return }
        do {
            try PreferenceStore(context: modelContext).setHearted(!isFavorite, activity, profile: profile)
            isFavorite.toggle()
        } catch {
            print("Failed to update favorites: \(error)")
        }
    }
    
    private func toggleVisited() {
        guard let profile = userProfile.first else { return }
        let store = PreferenceStore(context: modelContext)
        do {
            if isVisited {
                try store.removeFromVisited(placeID: activity.placeKey, profile: profile)
            } else {
                try store.markVisited(activity, profile: profile)
            }
            isVisited.toggle()
        } catch {
            print("Failed to update visited places: \(error)")
        }
    }
    
    private func checkSavedState() {
        guard let profile = userProfile.first else { return }
        isFavorite = profile.mustTrys.contains { $0.activity.placeKey == activity.placeKey }
        isVisited = profile.visited.contains { $0.activity.placeKey == activity.placeKey }
    }
}
