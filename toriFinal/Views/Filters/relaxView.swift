//
//  relaxView.swift
//  toriFinal
//
//  Created by Fahad Munawar on 6/4/24.
//

import SwiftUI

struct relaxView: View {
    
    var geoProx: GeometryProxy
    var suggestedRelax: [Activity] = []
    var onReject: (Activity) -> Void = { _ in }
    
    var body: some View {
        if suggestedRelax == [] {
            LoadingView()
        } else {
            StackedCardView(geoProx: geoProx, suggestedCategories: suggestedRelax, onReject: onReject)
        }
    }
}

//#Preview {
//    relaxView()
//}
