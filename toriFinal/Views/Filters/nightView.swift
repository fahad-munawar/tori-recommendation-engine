//
//  nightView.swift
//  toriFinal
//
//  Created by Fahad Munawar on 6/4/24.
//

import SwiftUI

struct nightView: View {
    
    var geoProx: GeometryProxy
    var suggestedNight: [Activity] = []
    var onReject: (Activity) -> Void = { _ in }
    
    var body: some View {
        if suggestedNight == [] {
            LoadingView()
        } else {
            StackedCardView(geoProx: geoProx, suggestedCategories: suggestedNight, onReject: onReject)
        }
    }
}

//#Preview {
//    nightView()
//}
