//
//  FrontCardView.swift
//  tori
//
//  Created by Fahad Munawar on 5/14/24.
//

import Foundation
import SwiftUI
import CoreLocation
import SDWebImageSwiftUI
import SwiftData


struct FrontBigCardView: View {
    
    var geoProx : GeometryProxy
    var activityCards: Activity
    @Binding var dragOffset: CGSize
    var swipeAction: (() -> Void)?
    
    @State private var isFavorite: Bool = false
    
    @Environment(\.modelContext) var modelContext
    @Query var userProfile: [Profile]
    
    var body: some View {
        
        Group {
            AnimatedImage(url: activityCards.imageURL)
                .resizable()
                .frame(width: geoProx.size.width/1.25, height: geoProx.size.height/1.25)
                .background(Color.gray)
                .overlay(
                    LinearGradient(gradient: Gradient(colors: [.black, .clear]), startPoint: .top, endPoint: .center)
                )
                .overlay(
                    VStack {
                        HStack {
                            VStack(alignment: .leading) {
                                if let name = activityCards.name {
                                    Text(name)
                                        .font(.title3)
                                }
                                if let city = activityCards.location?.city, let state = activityCards.location?.state {
                                    Text("\(city), \(state)")
                                }
                                if !activityCards.categoryTitles.isEmpty {
                                    Text(activityCards.categoryTitles)
                                        .font(.subheadline)
                                        .foregroundColor(.white)
                                }
                            }
                            .foregroundStyle(.white)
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
                        }
                        .padding(geoProx.size.height/30)
                        Spacer()
                        HStack {
                            Button {
                                dragOffset = CGSize(width: -500, height: 0)
                                swipeAction?()
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(.accent)
                                        .frame(width: geoProx.size.width*0.13)
                                    Image(systemName: "xmark")
                                        .font(.largeTitle)
                                        .foregroundStyle(.white)
                                }
                            }
                            Spacer()
                            Button {
                                dragOffset = CGSize(width: 500, height: 0)
                                swipeAction?()
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(.accent)
                                        .frame(width: geoProx.size.width*0.13)
                                    Image(systemName: "checkmark")
                                        .font(.largeTitle)
                                        .foregroundStyle(.white)
                                }
                            }
                        }
                        .padding(geoProx.size.height/30)
                    }
                    ,alignment: .topLeading
                )
                .onAppear {
                    checkIfFavorite()
                }
        }
    }
    
    private func toggleFavorite() {
        guard let profile = userProfile.first else { return }
        do {
            try PreferenceStore(context: modelContext).setHearted(!isFavorite, activityCards, profile: profile)
            isFavorite.toggle()
        } catch {
            print("Failed to update favorites: \(error)")
        }
    }
    
    func checkIfFavorite() {
        guard let profile = userProfile.first else { return }
        isFavorite = profile.mustTrys.contains(where: { $0.activity.placeKey == activityCards.placeKey })
    }
}

//#Preview {
//    FrontBigCardView()
//}
