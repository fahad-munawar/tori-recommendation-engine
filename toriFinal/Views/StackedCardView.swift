//
//  StackedCardView.swift
//  tori
//
//  Created by Alexander Washington on 5/28/24.
//

import SwiftUI

struct StackedCardView: View {

    @State private var selectedCard: String? = nil
    
    var geoProx: GeometryProxy
    var suggestedCategories: [Activity]
    var onReject: (Activity) -> Void = { _ in }
    
    var body: some View {
        ZStack {
            ForEach(Array(suggestedCategories.enumerated()), id: \.element.placeKey) { index, activity in
                createStackedView(for: activity, at: index)
            }
        }
        .edgesIgnoringSafeArea(.all)
    }
    
    @ViewBuilder
    func createStackedView(for activity: Activity, at index: Int) -> some View {
        let isSelected = selectedCard == activity.placeKey
        SmallCardSuggestion(activities: activity, isExpanded: isSelected, geoProx: geoProx, onReject: { onReject(activity) })
            .offset(y: isSelected ? 0 : CGFloat(index) * geoProx.size.height*0.275)
            .rotation3DEffect(
                .degrees(isSelected ? 180 : 0),
                axis: (x: 0, y: 2, z: 0)
            )
            .animation(.spring(), value: isSelected)
            .onTapGesture {
                withAnimation {
                    selectedCard = isSelected ? nil : activity.placeKey
                }
            }
            .zIndex(isSelected ? 1 : 0)
    }
    
}

//#Preview {
//    StackedCardView()
//}
