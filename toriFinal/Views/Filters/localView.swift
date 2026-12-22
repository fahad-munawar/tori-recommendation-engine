//
//  localView.swift
//  toriFinal
//
//  Created by Fahad Munawar on 6/4/24.
//

import SwiftUI

struct localView: View {
    
    var geoProx: GeometryProxy
    var suggestedLocal: [Activity] = []
    var onReject: (Activity) -> Void = { _ in }
    
    var body: some View {
        if suggestedLocal == [] {
            LoadingView()
        } else {
            StackedCardView(geoProx: geoProx, suggestedCategories: suggestedLocal, onReject: onReject)
        }
    }
}

//#Preview {
//    localView()
//}
