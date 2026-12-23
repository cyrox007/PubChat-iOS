import Foundation

struct IdentityEnvelope: Decodable {
    let status: String
    let accessToken: String?
    let account: Account?
    let persona: Persona?
    let privacy: IdentityPrivacy?
    let user: LegacyUser?

    enum CodingKeys: String, CodingKey {
        case status, account, persona, privacy, user
        case accessToken = "access_token"
    }

    struct Account: Decodable {
        let uid: String
    }

    struct LegacyUser: Decodable {
        let displayName: String?
        let username: String?
        enum CodingKeys: String, CodingKey {
            case username
            case displayName = "display_name"
        }
    }

    struct Persona: Decodable {
        let uid: String
        let handle: String
        let displayName: String
        let bio: String?
        let socialIntent: String?
        let isPrimary: Bool?

        enum CodingKeys: String, CodingKey {
            case uid, handle, bio
            case displayName = "display_name"
            case socialIntent = "social_intent"
            case isPrimary = "is_primary"
        }
    }
}

/// Who may initiate a direct conversation is a server-owned privacy policy.
enum DMConsentPolicy: String, Codable, CaseIterable, Identifiable {
    case everyone
    case sharedSpaces = "shared_spaces"
    case mutual
    case nobody

    var id: String { rawValue }

    var title: String {
        switch self {
        case .everyone: return "Все участники"
        case .sharedSpaces: return "Из общих пространств"
        case .mutual: return "Только взаимные контакты"
        case .nobody: return "Никто"
        }
    }

    var explanation: String {
        switch self {
        case .everyone: return "Новые обращения возможны от участников платформы с учётом блокировок и серверных ограничений."
        case .sharedSpaces: return "Обратиться могут участники ваших общих пространств, если это разрешает сервер."
        case .mutual: return "Только участники с взаимной связью, подтверждённой сервером."
        case .nobody: return "Запретить новые обращения. Этот выбор не отменяет другие настройки безопасности."
        }
    }
}

struct IdentityPrivacy: Decodable {
    let dmPolicy: DMConsentPolicy

    enum CodingKeys: String, CodingKey {
        case dmPolicy = "dm_policy"
    }
}

/// Deliberately patch only DM policy, preserving all other privacy settings.
struct DMPrivacyUpdatePayload: Encodable {
    let dmPolicy: DMConsentPolicy

    enum CodingKeys: String, CodingKey {
        case dmPolicy = "dm_policy"
    }
}

struct PersonaListEnvelope: Decodable {
    let personas: [IdentityEnvelope.Persona]
    let activePersonaUid: String?
    enum CodingKeys: String, CodingKey {
        case personas
        case activePersonaUid = "active_persona_uid"
    }
}

struct PersonaCreatePayload: Encodable {
    let handle: String
    let displayName: String
    enum CodingKeys: String, CodingKey {
        case handle
        case displayName = "display_name"
    }
}

struct RefreshEnvelope: Decodable {
    let accessToken: String
    enum CodingKeys: String, CodingKey { case accessToken = "access_token" }
}

struct Space: Decodable, Identifiable {
    let uid: String
    let name: String
    let description: String?
    let categorySlugs: [String]?
    let ownerUID: String?
    let viewerMembership: SpaceViewerMembership?
    var id: String { uid }

    func owned(by accountUID: String?) -> Bool {
        guard let accountUID else { return false }
        return ownerUID == accountUID || viewerMembership?.role == "owner"
    }

    enum CodingKeys: String, CodingKey {
        case uid, name, description
        case categorySlugs = "category_slugs"
        case ownerUID = "owner_uid"
        case viewerMembership = "viewer_membership"
    }
}

struct SpaceViewerMembership: Decodable {
    let role: String?
    let status: String?
}

struct SpaceMutationEnvelope: Decodable {
    let space: Space
}

struct SpaceCreatePayload: Encodable {
    let name: String
    let description: String?
    let categorySlugs: [String]

    enum CodingKeys: String, CodingKey {
        case name, description
        case categorySlugs = "category_slugs"
    }
}

struct SpaceCategoryUpdatePayload: Encodable {
    let categorySlugs: [String]

    enum CodingKeys: String, CodingKey {
        case categorySlugs = "category_slugs"
    }
}

enum SpaceCategoryValidation {
    static func valid(_ slugs: [String]) -> Bool {
        slugs.count <= 3 &&
            Set(slugs).count == slugs.count &&
            slugs.allSatisfy { $0.range(of: "^[a-z][a-z0-9-]{1,39}$", options: .regularExpression) != nil }
    }
}

struct SpaceCategory: Decodable, Identifiable, Equatable {
    let slug: String
    let name: String
    let icon: String
    let description: String?
    let locale: String
    let position: Int
    var id: String { slug }
}

struct SpaceCategoryEnvelope: Decodable {
    let categories: [SpaceCategory]
}

struct SpaceListEnvelope: Decodable {
    let spaces: [Space]
}

struct Person: Decodable, Identifiable {
    let accountUid: String
    let displayName: String
    let handle: String?
    let bio: String?
    let socialIntent: String?
    var availability: SocialAvailability? = nil
    var id: String { accountUid }

    enum CodingKeys: String, CodingKey {
        case handle, bio
        case accountUid = "account_uid"
        case displayName = "display_name"
        case socialIntent = "social_intent"
        case availability
    }
}

struct SocialAvailability: Codable, Equatable {
    let intent: String
    let note: String?
    let expiresAt: String
    enum CodingKeys: String, CodingKey {
        case intent, note
        case expiresAt = "expires_at"
    }
}

struct SocialAvailabilityEnvelope: Decodable {
    let availability: SocialAvailability?
}

struct SocialAvailabilityPayload: Encodable {
    let intent: String
    let durationMinutes: Int
    let note: String?
    enum CodingKeys: String, CodingKey {
        case intent, note
        case durationMinutes = "duration_minutes"
    }
}

struct DiscoveryPage: Decodable {
    let people: [Person]
    let pagination: Pagination
    struct Pagination: Decodable {
        let total: Int
    }
}

struct PeopleEnvelope: Decodable {
    let people: [Person]
}

struct Relationship: Decodable, Equatable {
    let accountUid: String
    let following: Bool
    let followedBy: Bool
    let friends: Bool
    let friendRequest: String?
    let blockedByMe: Bool
    let blockedMe: Bool

    enum CodingKeys: String, CodingKey {
        case following, friends
        case accountUid = "account_uid"
        case followedBy = "followed_by"
        case friendRequest = "friend_request"
        case blockedByMe = "blocked_by_me"
        case blockedMe = "blocked_me"
    }

    var canInteract: Bool { !blockedByMe && !blockedMe }
    var friendAction: String {
        if friends || friendRequest == "outgoing" { return "remove" }
        if friendRequest == "incoming" { return "accept" }
        return "request"
    }
    var friendActionTitle: String {
        if friends { return "Удалить из друзей" }
        if friendRequest == "incoming" { return "Принять запрос" }
        if friendRequest == "outgoing" { return "Отменить запрос" }
        return "Предложить дружбу"
    }
}

struct RelationshipEnvelope: Decodable {
    let status: String
    let relationship: Relationship
}


struct FriendshipRow: Decodable, Identifiable {
    let accountUid: String
    let persona: PublicPersona?
    var id: String { accountUid }
    var displayName: String { persona?.displayName ?? persona?.handle ?? "Участник PubChat" }

    struct PublicPersona: Decodable {
        let handle: String?
        let displayName: String?
        let avatar: String?
        enum CodingKeys: String, CodingKey {
            case handle, avatar
            case displayName = "display_name"
        }
    }
    enum CodingKeys: String, CodingKey { case accountUid = "account_uid", persona }
}

struct FriendshipListEnvelope: Decodable {
    let friends: [FriendshipRow]
    let pagination: Pagination
    struct Pagination: Decodable { let total: Int }
}

struct FriendRequestsEnvelope: Decodable {
    let requests: [FriendshipRow]
    let direction: String
    let pagination: FriendshipListEnvelope.Pagination
}

struct FriendActionPayload: Encodable {
    let action: String
}

struct RegisterPayload: Encodable {
    let handle: String
    let displayName: String
    let password: String
    let email: String?
    let socialIntent: String

    enum CodingKeys: String, CodingKey {
        case handle, password, email
        case displayName = "display_name"
        case socialIntent = "social_intent"
    }
}

struct LoginPayload: Encodable {
    let identifier: String
    let password: String
}

struct NotificationEntry: Decodable, Identifiable {
    let uid: String
    let kind: String
    let title: String
    let body: String
    let isRead: Bool
    let createdAt: String
    var id: String { uid }

    enum CodingKeys: String, CodingKey {
        case uid, kind, title, body
        case isRead = "is_read"
        case createdAt = "created_at"
    }
}

struct NotificationInboxEnvelope: Decodable {
    let notifications: [NotificationEntry]
    let unread: Int
}

struct BirthdayNotificationPreferences: Decodable {
    let friendBirthdayReminders: Bool
    enum CodingKeys: String, CodingKey {
        case friendBirthdayReminders = "friend_birthday_reminders"
    }
}

struct BirthdayNotificationPreferenceEnvelope: Decodable {
    let preferences: BirthdayNotificationPreferences
}

struct BirthdayNotificationPreferencePayload: Encodable {
    let friendBirthdayReminders: Bool
    enum CodingKeys: String, CodingKey {
        case friendBirthdayReminders = "friend_birthday_reminders"
    }
}

struct RegistrationPolicy: Decodable, Equatable {
    let maxUtf8Bytes: Int?
    init(maxUtf8Bytes: Int?) { self.maxUtf8Bytes = maxUtf8Bytes }
    enum CodingKeys: String, CodingKey {
        case maxCharacters = "max_characters"
        case maxUtf8Bytes = "max_utf8_bytes"
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        guard try c.decode(Int.self, forKey: .maxCharacters) == 128,
              c.contains(.maxUtf8Bytes) else {
            throw DecodingError.dataCorruptedError(forKey: .maxCharacters, in: c, debugDescription: "Unknown registration policy")
        }
        let bytes = try c.decodeIfPresent(Int.self, forKey: .maxUtf8Bytes)
        guard bytes == nil || bytes == 72 else {
            throw DecodingError.dataCorruptedError(forKey: .maxUtf8Bytes, in: c, debugDescription: "Unknown registration policy")
        }
        maxUtf8Bytes = bytes
    }
    func violates(_ password: String) -> Bool {
        maxUtf8Bytes == 72 && (password.utf8.count > 72 || password.unicodeScalars.contains { $0.value == 0 })
    }
}

/// Ephemeral authentication fields; never encoded or saved in UserDefaults/Keychain.
struct AuthFormDraft {
    var registering=false
    var identifier=""
    var handle=""
    var displayName=""
    var email=""
    var password=""
    var passwordConfirmation=""
    var intent="open"

    var passwordsMatch:Bool {
        !passwordConfirmation.isEmpty && password.utf8.elementsEqual(passwordConfirmation.utf8)
    }
    var emailValid:Bool {
        let candidate=email.trimmingCharacters(in:.whitespacesAndNewlines)
        return candidate.isEmpty || (candidate.count<=254 &&
            candidate.range(of:"^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$",options:.regularExpression) != nil)
    }
    func canSubmit(policy:RegistrationPolicy?,handleAvailable:Bool?,checkingHandle:Bool)->Bool {
        if registering {
            return handle.range(of:"^[A-Za-z0-9_.]{3,32}$",options:.regularExpression) != nil &&
                handleAvailable != false && !checkingHandle && emailValid &&
                (8...128).contains(password.unicodeScalars.count) && passwordsMatch &&
                policy?.violates(password) != true
        }
        let trimmed=identifier.trimmingCharacters(in:.whitespacesAndNewlines)
        return !trimmed.isEmpty && identifier.unicodeScalars.count<=255 &&
            !password.isEmpty && password.unicodeScalars.count<=128
    }
    mutating func selectMode(_ registering:Bool) {
        guard self.registering != registering else { return }
        self.registering=registering
        password=""
        passwordConfirmation=""
    }
}

struct APIProblem: Error, LocalizedError {
    let status: Int
    let reason: String
    let retryAfter: TimeInterval?
    init(status: Int, reason: String, retryAfter: TimeInterval? = nil) {
        self.status = status
        self.reason = reason
        self.retryAfter = retryAfter
    }
    var errorDescription: String? {
        switch status {
        case 401: return "Неверные учётные данные или истекла сессия."
        case 403: return "Доступ ограничен сервером: \(reason)"
        case 409: return "Конфликт данных: \(reason)"
        case 422 where reason == "password_policy_temporarily_unavailable":
            return "Во время обновления сервера: до 72 байт UTF-8 (кириллица и emoji занимают несколько байтов), без нулевого символа. Сократите пароль или обновите требования."
        case 429, 503: return "Сервер временно занят. Повторите вручную после ожидания."
        case -1: return reason
        default: return "Ошибка сервера (\(status)): \(reason)"
        }
    }
}

enum APIErrorDecoder {
    static func retryAfter(_ header: String?, now: Date = Date()) -> TimeInterval {
        let raw=header?.trimmingCharacters(in:.whitespacesAndNewlines) ?? ""
        let maxMillis:TimeInterval=2_147_483_647
        if raw.range(of:"^[0-9]+$",options:.regularExpression) != nil {
            guard let seconds=UInt64(raw), seconds<=2_147_483 else { return 2 }
            return TimeInterval(seconds)
        }
        guard raw.range(of:"^[A-Z][a-z]{2}, [0-9]{2} [A-Z][a-z]{2} [0-9]{4} [0-9]{2}:[0-9]{2}:[0-9]{2} GMT$",options:.regularExpression) != nil else { return 2 }
        let formatter=DateFormatter()
        formatter.locale=Locale(identifier:"en_US_POSIX")
        formatter.calendar=Calendar(identifier:.gregorian)
        formatter.timeZone=TimeZone(secondsFromGMT:0)
        formatter.dateFormat="EEE, dd MMM yyyy HH:mm:ss 'GMT'"
        formatter.isLenient=false
        guard let date=formatter.date(from:raw),formatter.string(from:date)==raw else { return 2 }
        let remaining=max(0,date.timeIntervalSince(now))
        return remaining.isFinite && remaining<=maxMillis/1000 ? remaining : 2
    }
    static func reason(from data: Data) -> String {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return "Повторите попытку позже."
        }
        if let detail = json["detail"] as? String { return detail }
        if let detail = json["detail"] as? [String: Any],
           let code = detail["error_type"] as? String {
            return code
        }
        return "Повторите попытку позже."
    }
}
