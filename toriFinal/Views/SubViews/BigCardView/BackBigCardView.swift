//
//  BackCardView.swift
//  tori
//
//  Created by Fahad Munawar on 5/14/24.
//

import Foundation
import SwiftUI
import SwiftData
import SDWebImageSwiftUI

struct BackBigCardView: View {
    
    var geoProx : GeometryProxy
    var activityCards: Activity
    
    var body: some View {
        VStack {
            Group {
                AnimatedImage(url: activityCards.imageURL)
                    .resizable()
                    .frame(width: geoProx.size.width/1.25, height: geoProx.size.height/1.25)
                    .background(Color.gray)
                    .overlay(
                        LinearGradient(gradient: Gradient(colors: [.black, .clear]), startPoint: .top, endPoint: .center)
                    )
                    .overlay(
                        VStack {
                            HStack {
                                VStack(alignment: .leading) {
                                    if let name = activityCards.name {
                                        Text(name)
                                            .font(.title3)
                                    }
                                    if let city = activityCards.location?.city, let state = activityCards.location?.state {
                                        Text("\(city), \(state)")
                                    }
                                    if let distance = activityCards.distance {
                                        let miles = distance * 0.000621371
                                        Text(String(format: "%.2f mi", miles))
                                    }
                                }
                                .foregroundStyle(.white)
                                Spacer()
                            }
                            .padding(geoProx.size.height/30)
                            RoundedRectangle(cornerRadius: 25.0)
                                .fill(.white.opacity(0.75))
                                .frame(width: geoProx.size.width*0.7, height: geoProx.size.height*0.55)
                                .overlay (
                                    VStack(alignment: .leading) {
                                        VStack(alignment: .leading) {
                                            Text("Hours")
                                                .fontWeight(.bold)
                                            Text("Sunday")
                                            Text("Monday")
                                            Text("Tuesday")
                                            Text("Wednesday")
                                            Text("Thursday")
                                            Text("Friday")
                                            Text("Saturday")
                                        }
                                        .padding(.bottom)
                                        VStack(alignment: .leading) {
                                            
                                                Text("Address")
                                                    .fontWeight(.bold)
                                            if let address = activityCards.location?.address1, let city = activityCards.location?.city, let state = activityCards.location?.state {
                                                    Text("\(address), \(city), \(state)")
                                                        .font(.subheadline)
                                                }
                                            
                                        }
                                        .padding(.bottom)
                                        VStack(alignment: .leading) {
                                            Text("Phone")
                                                .fontWeight(.bold)
                                            if let phone = activityCards.display_phone, !phone.isEmpty {
                                                Button {
                                                    // Spaces and brackets aren't allowed in a tel: link.
                                                    let digits = (activityCards.phone ?? phone).filter { $0.isNumber || $0 == "+" }
                                                    guard let url = URL(string: "tel://\(digits)") else { return }
                                                    UIApplication.shared.open(url)
                                                } label: {
                                                    Text(phone)
                                                        .font(.subheadline)
                                                }
                                            } else {
                                                Text("Not available")
                                                    .font(.subheadline)
                                            }
                                        }
                                        .padding(.bottom)
                                        VStack(alignment: .leading) {
                                            Text("Website")
                                                .fontWeight(.bold)
                                            Text(activityCards.attributes?.business_url ?? "Not available")
                                                .font(.subheadline)
                                        }
                                    }
                                        .padding()
                                    , alignment: .leading)
                        }
                        ,alignment: .topLeading
                            
                    )
            }
        }
        .rotation3DEffect(Angle(degrees: 180), axis: (x: 0.0, y: 1.0, z: 0.0))
    }
}

//#Preview {
//    BackBigCardView()
//}
