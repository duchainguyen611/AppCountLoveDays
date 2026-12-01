#if DEBUG
import Foundation
import OurDaysCore

/// Demo data for Debug builds and previews only — never compiled into Release (spec §18.3).
/// Names are neutral placeholders; dates follow the spec example (start 2026-05-30).
enum SampleData {
    static let me = UserProfile(id: "user_001", displayName: "Bạn", nickname: nil)
    static let partner = UserProfile(id: "user_002", displayName: "Người ấy", nickname: nil)

    static let couple = Couple(
        id: "couple_demo",
        memberIDs: [me.id, partner.id],
        relationshipStartDate: LocalDate(isoString: "2026-05-30")!,
        timeZoneIdentifier: "Asia/Ho_Chi_Minh",
        name: "Our little world",
        status: .active
    )

    static var soloCouple: Couple {
        var c = couple
        c.memberIDs = [me.id]
        c.status = .solo
        return c
    }

    private static func date(_ s: String) -> LocalDate { LocalDate(isoString: s)! }

    static let memories: [Memory] = [
        Memory(id: "m1", authorID: me.id, title: "Buổi hẹn đầu tiên", body: "Cà phê ven hồ, nói chuyện tới khi quán đóng cửa.", occurredOn: date("2026-05-30"), mood: .love, locationText: "Hồ Tây", mediaCount: 3, type: .memory),
        Memory(id: "m2", authorID: partner.id, title: "Chuyến đi Đà Lạt", body: "Sương sớm, bánh căn và đồi thông.", occurredOn: date("2026-09-02"), mood: .excited, locationText: "Đà Lạt", mediaCount: 12, type: .memory),
        Memory(id: "m3", authorID: me.id, title: "Nấu ăn cùng nhau", body: "Lần đầu làm bánh flan, hơi rỗ nhưng ngon.", occurredOn: date("2026-11-20"), mood: .happy, locationText: nil, mediaCount: 2, type: .memory),
        Memory(id: "m4", authorID: partner.id, title: "Một tối bình yên", body: "Xem phim và nghe mưa.", occurredOn: date("2026-11-28"), mood: .calm, locationText: nil, mediaCount: 0, type: .journal),
    ]

    static let events: [CoupleEvent] = [
        CoupleEvent(id: "e1", authorID: me.id, title: "Giáng sinh cùng nhau", kind: .date, date: date("2026-12-24"), recurrence: .none, reminder: .oneDayBefore, notes: ""),
        CoupleEvent(id: "e2", authorID: partner.id, title: "Sinh nhật người ấy", kind: .birthday, date: date("2000-03-10"), recurrence: .yearly, reminder: .oneWeekBefore, notes: ""),
        CoupleEvent(id: "e3", authorID: me.id, title: "Kỷ niệm tháng", kind: .anniversary, date: date("2026-05-30"), recurrence: .monthly, reminder: .sameDay, notes: ""),
    ]

    static let goals: [Goal] = [
        Goal(id: "g1", authorID: me.id, title: "Ngắm hoàng hôn ở biển", note: "", category: .travel, dueDate: nil, isDone: false, completedAt: nil),
        Goal(id: "g2", authorID: partner.id, title: "Học nấu một món mới", note: "", category: .food, dueDate: nil, isDone: true, completedAt: nil),
        Goal(id: "g3", authorID: me.id, title: "Đi xem concert", note: "", category: .entertainment, dueDate: nil, isDone: false, completedAt: nil),
        Goal(id: "g4", authorID: partner.id, title: "Trồng một chậu cây chung", note: "", category: .future, dueDate: nil, isDone: false, completedAt: nil),
    ]

    static let inbox: [Interaction] = [
        Interaction(id: "i1", senderID: partner.id, recipientID: me.id, type: .goodMorning, createdAt: Date(timeIntervalSince1970: 1_796_087_400)),
        Interaction(id: "i2", senderID: partner.id, recipientID: me.id, type: .missYou, createdAt: Date(timeIntervalSince1970: 1_796_040_000)),
    ]
}
#endif
