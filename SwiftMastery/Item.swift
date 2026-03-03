//
//  Item.swift
//  SwiftMastery
//
//  Created by Armando Cáceres on 3/3/26.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
