//
//  CardView.swift
//  DreamTeam
//
//  Created by Alexander Washington on 5/11/24.
//

import Foundation
import SwiftUI
import CoreLocation
import SDWebImageSwiftUI
import SwiftData

struct CardView: View {
    
    var geoProx : GeometryProxy
    var activityCards: Activity
    
    @Environment(\.modelContext) var modelContext
    @Query var userProfile: [Profile]
    
    @State private var cardFlipped: Bool = false
    @State private var dragOffset: CGSize = CGSize.zero
    @State private var colorOverlay: Color = .white.opacity(0.2)
    var removal: (( )-> Void)? = nil
    
    var body: some View {
        
        ZStack {
            VStack {
                HStack {
                    if !cardFlipped {
                        FrontBigCardView(
                            geoProx: geoProx,
                            activityCards: activityCards,
                            dragOffset: $dragOffset,
                            swipeAction: { swipeCard(width: dragOffset.width) }
                        )
                    } else {
                        BackBigCardView(geoProx: geoProx, activityCards: activityCards)
                    }
                }
                .frame(width: geoProx.size.width/1.25, height: geoProx.size.height/1.25)
                .background(Color.white)
                .clipShape(
                    RoundedRectangle(cornerRadius: /*@START_MENU_TOKEN@*/25.0/*@END_MENU_TOKEN@*/, style: .continuous)
                )
                .shadow(color: colorOverlay, radius: 10)
                .rotation3DEffect(
                    cardFlipped ? Angle(degrees: 180) : .zero,
                    axis: (x: 0.0, y: -1.0, z: 0.0)
                )
                .animation(.default, value: cardFlipped)
            }
            .onTapGesture {
                cardFlipped.toggle()
            }
            .animation(.bouncy, value: dragOffset)
            .offset(x: dragOffset.width, y: dragOffset.height * 0.4)
            .rotationEffect(.degrees(Double(dragOffset.width / 40)))
            .gesture(
                DragGesture()
                    .onChanged { value in
                        dragOffset = value.translation
                        withAnimation {
                            changeColor(width: dragOffset.width)
                        }
                    }
                    .onEnded { _ in
                        withAnimation {
                            if abs(dragOffset.width) >= 150 {
                                swipeCard(width: dragOffset.width)
                            } else {
                                dragOffset = .zero
                                changeColor(width: 0)
                            }
                        }                    }
            )
        }
    }
    
    func swipeCard(width: CGFloat) {
        guard abs(width) >= 150 else {
            dragOffset = .zero
            return
        }
        let liked = width > 0
        dragOffset = CGSize(width: liked ? 500 : -500, height: 0)
        
        let store = PreferenceStore(context: modelContext)
        do {
            if liked {
                try store.like(activityCards)
            } else {
                try store.dislike(activityCards)
            }
        } catch {
            print("Failed to save the swipe: \(error)")
        }
        removal?()
    }
    
    func changeColor(width: CGFloat) {
        switch width {
        case ...(-130):
            colorOverlay = .red
        case 130...:
            colorOverlay = .green
        default:
            colorOverlay = .white.opacity(0.20)
        }
    }
    
}

//#Preview {
//    CardView()
//}
