//
//  leisureView.swift
//  toriFinal
//
//  Created by Fahad Munawar on 6/4/24.
//

import SwiftUI

struct leisureView: View {
    
    var geoProx: GeometryProxy
    var suggestedLeisure: [Activity] = []
    var onReject: (Activity) -> Void = { _ in }
    
    var body: some View {
        if suggestedLeisure == [] {
            LoadingView()
        } else {
            StackedCardView(geoProx: geoProx, suggestedCategories: suggestedLeisure, onReject: onReject)
        }
    }
}

//#Preview {
//    leisureView()
//}
