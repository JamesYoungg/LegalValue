import Foundation
import EventKit
import UIKit

class CalendarManager {
    static let shared = CalendarManager()
    private let eventStore = EKEventStore()
    
    // 1. 请求日历权限
    func requestAccess() async -> Bool {
        if #available(iOS 17.0, *) {
            return await withCheckedContinuation { continuation in
                eventStore.requestFullAccessToEvents { granted, error in
                    continuation.resume(returning: granted)
                }
            }
        } else {
            return await withCheckedContinuation { continuation in
                eventStore.requestAccess(to: .event) { granted, error in
                    continuation.resume(returning: granted)
                }
            }
        }
    }
    
    // 2. 同步事件 (新增或更新)
    // 返回: 系统生成的 eventIdentifier
    func syncEvent(title: String, startDate: Date, location: String, notes: String?, savedEventId: String?) async -> String? {
        let granted = await requestAccess()
        guard granted else { return nil }
        
        var event: EKEvent
        
        // 尝试查找已有事件
        if let identifier = savedEventId, let existingEvent = eventStore.event(withIdentifier: identifier) {
            event = existingEvent
        } else {
            event = EKEvent(eventStore: eventStore)
            event.calendar = eventStore.defaultCalendarForNewEvents
        }
        
        event.title = title
        event.startDate = startDate
        event.endDate = startDate.addingTimeInterval(3600) // 默认1小时
        event.location = location
        event.notes = notes
        
        // 添加提醒：1天前和1小时前
        let alarm1 = EKAlarm(relativeOffset: -86400)
        let alarm2 = EKAlarm(relativeOffset: -3600)
        event.alarms = [alarm1, alarm2]
        
        do {
            try eventStore.save(event, span: .thisEvent)
            return event.eventIdentifier
        } catch {
            print("日历同步失败: \(error.localizedDescription)")
            return nil
        }
    }
    
    // 3. 删除事件
    func removeEvent(identifier: String) {
        // 删除操作不需要等待 async，但在 iOS17+ 最好也检查权限，这里简化处理，直接尝试获取并删除
        guard let event = eventStore.event(withIdentifier: identifier) else { return }
        do {
            try eventStore.remove(event, span: .thisEvent)
        } catch {
            print("删除日历事件失败: \(error)")
        }
    }
}
