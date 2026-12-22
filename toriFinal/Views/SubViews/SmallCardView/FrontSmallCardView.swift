//
//  FrontSmallCardView.swift
//  tori
//
//  Created by Fahad Munawar on 5/14/24.
//

import Foundation
import SwiftUI
import CoreLocation
import SDWebImageSwiftUI
import SwiftData

struct FrontSmallCardView: View {
    
    var geoProx: GeometryProxy
    var activity: ActivityRoot
    var test: Tag { Tag(name: activity.activity.name ?? "", price: activity.activity.price, categories: activity.activity.categories?.first?.title) }
    
    @Environment(\.modelContext) var modelContext
    @Query var userProfile: [Profile]
    
    var body: some View {
        
        Group {
            
            AnimatedImage(url: activity.activity.imageURL)
                .resizable()
                .frame(width: geoProx.size.width*0.9, height: geoProx.size.height*0.3)
                .background(Color.gray)
                .overlay(
                    VStack {
                        HStack {
                            TagListView(tags: [test], geoProx: geoProx)
                                .padding(.leading, geoProx.size.width*0.2)
                                .frame(width: geoProx.size.width*0.8)
//                            Button {
//                                deleteActivityFromMustTry()
//                            } label: {
//                                Image(systemName: "trash")
//                                    .resizable()
//                                    .foregroundStyle(.red)
//                                    .frame(width: geoProx.size.width*0.05, height: geoProx.size.height*0.05)
//                            }
                        }
                        Spacer()
                    }
                    ,alignment: .topLeading
                )
        }
    }
}
