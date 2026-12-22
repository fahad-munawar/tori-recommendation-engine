//
//  activeView.swift
//  toriFinal
//
//  Created by Fahad Munawar on 6/4/24.
//

import SwiftUI

struct activeView: View {
    
    var geoProx: GeometryProxy
    var suggestedActive: [Activity] = []
    var onReject: (Activity) -> Void = { _ in }
    
    var body: some View {
        if suggestedActive == [] {
            LoadingView()
        } else {
            StackedCardView(geoProx: geoProx, suggestedCategories: suggestedActive, onReject: onReject)
        }
    }
}

//#Preview {
//    activeView()
//}
