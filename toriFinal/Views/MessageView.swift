//
//  MessageView.swift
//  tori
//
//  Created by Fahad Munawar on 5/14/24.
//

import Foundation
import SwiftUI

/// Shown when there is nothing to display, with a way to try again.
struct MessageView: View {
    var text: String
    var retry: (() -> Void)? = nil
    
    var body: some View {
        VStack(spacing: 20) {
            Text(text)
                .font(.system(.title3, design: .serif))
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
            if let retry {
                Button("Try again", action: retry)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview {
    MessageView(text: "Nothing nearby fits this mood right now.") {}
        .background(.black)
}
