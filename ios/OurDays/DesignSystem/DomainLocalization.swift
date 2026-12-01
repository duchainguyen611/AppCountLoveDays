import SwiftUI

// Display keys for domain enums. Literal keys (no string building) so that
// scripts/check-localization.mjs can verify every key exists in vi and en.

extension Mood {
    var titleKey: LocalizedStringKey {
        switch self {
        case .love: "mood.love"
        case .happy: "mood.happy"
        case .calm: "mood.calm"
        case .excited: "mood.excited"
        case .nostalgic: "mood.nostalgic"
        }
    }
}

extension GoalCategory {
    var titleKey: LocalizedStringKey {
        switch self {
        case .travel: "goal.category.travel"
        case .food: "goal.category.food"
        case .experience: "goal.category.experience"
        case .entertainment: "goal.category.entertainment"
        case .future: "goal.category.future"
        }
    }
}

extension InteractionType {
    var titleKey: LocalizedStringKey {
        switch self {
        case .loveYou: "interaction.loveYou"
        case .hug: "interaction.hug"
        case .missYou: "interaction.missYou"
        case .kiss: "interaction.kiss"
        case .goodMorning: "interaction.goodMorning"
        case .goodNight: "interaction.goodNight"
        }
    }

    /// Short label for tiles (spec §5.3: Tim / Ôm / Nhớ / Chúc).
    var shortTitleKey: LocalizedStringKey {
        switch self {
        case .loveYou: "interaction.short.loveYou"
        case .hug: "interaction.short.hug"
        case .missYou: "interaction.short.missYou"
        case .kiss: "interaction.short.kiss"
        case .goodMorning: "interaction.short.goodMorning"
        case .goodNight: "interaction.short.goodNight"
        }
    }
}

extension EventKind {
    var titleKey: LocalizedStringKey {
        switch self {
        case .birthday: "event.kind.birthday"
        case .anniversary: "event.kind.anniversary"
        case .date: "event.kind.date"
        case .custom: "event.kind.custom"
        }
    }
}

extension PairingFailureReason {
    /// User-facing message. Never shows raw server text (spec §14).
    var messageKey: LocalizedStringKey {
        switch self {
        case .invalidInput: "pairing.error.invalidCode"
        case .invalidStartDate: "pairing.error.invalidStartDate"
        case .invalidTimezone: "pairing.error.invalidTimezone"
        case .alreadyHasSpace: "pairing.error.alreadyHasSpace"
        case .noCouple: "pairing.error.noCouple"
        case .alreadyPaired: "pairing.error.alreadyPaired"
        case .notPaired: "pairing.error.notPaired"
        case .inviteNotFound: "pairing.error.inviteNotFound"
        case .inviteExpired, .requestExpired: "pairing.error.expired"
        case .inviteUsed, .requestClosed: "pairing.error.inviteUsed"
        case .selfPair: "pairing.error.selfPair"
        case .soloSpaceExists: "pairing.error.soloSpaceExists"
        case .issuerUnavailable, .requesterUnavailable: "pairing.error.unavailable"
        case .rateLimited: "pairing.error.rateLimited"
        case .unauthenticated: "pairing.error.unauthenticated"
        case .offline: "error.offline"
        case .requestNotFound, .notIssuer, .notRequester, .codeCollision, .unknown: "error.generic"
        }
    }
}

extension Error {
    /// Pairing-aware variant of `userMessageKey`.
    var pairingMessageKey: LocalizedStringKey {
        (self as? PairingFailure)?.reason.messageKey ?? userMessageKey
    }
}
