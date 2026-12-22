//
//  DiscoverView.swift
//  DreamTeam
//
//  Created by Alexander Washington on 5/11/24.
//

import Foundation
import SwiftUI
import CoreLocation
import SDWebImageSwiftUI
import SwiftData

extension View {
    func cardStack(at position: Int, in total : Int) -> some View {
        let offset = Double(total - position)
        if(offset == 0) {
            return self.offset(y: 0)
        } else {
            return self.offset(y: -40)
        }
    }
    
    func cardScale(at position: Int, in total : Int) -> some View {
        let scale = Double(total - position)
        return self.scaleEffect(1.1 - scale * 0.05)
    }
    
    func cardZOffest(at position: Int, in total : Int) -> some View {
        let zOffset = Double(total - position)
        return self.zIndex(zOffset * -1)
    }
}

struct DiscoverView: View {
    
    @StateObject private var model = DiscoverModel()
    
    @Environment(\.modelContext) var modelContext
    @Query var userProfile: [Profile]
    
    @Binding var selectedTab: Int
    
    var body: some View {
        GeometryReader{ geoProx in
            ZStack {
                Image("discoveryBG")
                    .resizable()
                    .scaledToFit()
                    .frame(width: geoProx.size.width)
                    .ignoresSafeArea()
                VStack {
                    switch model.state {
                    case .loading:
                        LoadingView()
                    case .message(let text):
                        MessageView(text: text) { refill() }
                    case .loaded:
                        ZStack {
                            ForEach(Array(model.cards.enumerated()), id: \.element.placeKey) { index, activity in
                                CardView(geoProx: geoProx, activityCards: activity) {
                                    withAnimation {
                                        model.remove(activity)
                                    }
                                    refill()
                                }
                                .cardStack(at: index, in: model.cards.count - 1)
                                .cardScale(at: index, in: model.cards.count - 1)
                                .cardZOffest(at: index, in: model.cards.count - 1)
                                .allowsHitTesting(index == model.cards.count - 1)
                            }
                        }
                    }
                }
            }
            .onAppear(perform: refill)
        }
    }
    
    private func refill() {
        let store = PreferenceStore(context: modelContext)
        Task {
            await model.refillIfNeeded(
                for: (try? store.tasteProfile(for: userProfile.first)) ?? TasteProfile(),
                reacted: (try? store.reactedPlaces()) ?? [])
        }
    }
}

//#Preview {
//    DiscoverView()
//}
