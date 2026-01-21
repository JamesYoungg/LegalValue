//
//  Item.swift
//  LegalValue
//
//  Created by James Young on 2026/1/21.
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
