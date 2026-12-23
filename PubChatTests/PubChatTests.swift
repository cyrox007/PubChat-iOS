import XCTest
@testable import PubChat

final class PubChatTests: XCTestCase {
    func testAPNsConfigurationAndPreferenceResponseDecodeExactServerContract() throws {
        let config = try JSONDecoder().decode(APNsConfigurationEnvelope.self, from: Data(
            #"{"status":"ok","android":{"provider":"fcm","enabled":true},"ios":{"provider":"apns","enabled":true},"privacy":{"message_content_in_push":false}}"#.utf8
        ))
        XCTAssertEqual(config.ios.provider, "apns")
        XCTAssertTrue(config.ios.enabled)
        let projection = try JSONDecoder().decode(NativePushRegistrationEnvelope.self, from: Data(
            #"{"status":"ok","device":{"installation_uid":"11111111-1111-4111-8111-111111111111","provider":"apns","platform":"ios"}}"#.utf8
        ))
        XCTAssertEqual(projection.device.installationUID, "11111111-1111-4111-8111-111111111111")
        XCTAssertEqual(projection.device.provider, "apns")
        let preferences = try JSONDecoder().decode(MessagePushPreferencesEnvelope.self, from: Data(
            #"{"status":"ok","preferences":{"native_push_messenger":true,"native_push_space":true}}"#.utf8
        ))
        XCTAssertTrue(preferences.preferences.nativePushMessenger)
        XCTAssertTrue(preferences.preferences.nativePushSpace)
    }

    func testDistinctAPNsNotificationSoundsAreBundled() {
        let privateURL = Bundle.main.url(forResource: "pubchat_private", withExtension: "wav")
        let spaceURL = Bundle.main.url(forResource: "pubchat_space", withExtension: "wav")
        XCTAssertNotNil(privateURL, "iOS push sound for personal messages must be packaged")
        XCTAssertNotNil(spaceURL, "iOS push sound for Space replies must be packaged")
        XCTAssertNotEqual(privateURL, spaceURL)
    }

    func testNativePushOptInNeverLeaksBetweenAccounts() throws {
        let a = "11111111-1111-4111-8111-111111111111"
        let b = "22222222-2222-4222-8222-222222222222"
        XCTAssertNotEqual(NativePushPreferences.key(for: a), NativePushPreferences.key(for: b))
        NativePushPreferences.remember(true, accountUID: a)
        NativePushPreferences.remember(false, accountUID: b)
        XCTAssertTrue(NativePushPreferences.optedIn(accountUID: a))
        XCTAssertFalse(NativePushPreferences.optedIn(accountUID: b))
        NativePushPreferences.remember(false, accountUID: a)
    }

    func testSpaceOwnerDetectionUsesAuthenticatedAccountOrOwnerMembership() throws {
        let json = """
        {"uid":"00000000-0000-4000-8000-000000000001","name":"Дизайн",
         "description":null,"category_slugs":["design"],
         "owner_uid":"00000000-0000-4000-8000-000000000099",
         "viewer_membership":{"role":"owner","status":"active"}}
        """
        let space = try JSONDecoder().decode(Space.self, from: Data(json.utf8))
        XCTAssertTrue(space.owned(by: "00000000-0000-4000-8000-000000000099"))
        XCTAssertTrue(space.owned(by: "different-current-account"))
        XCTAssertFalse(space.owned(by: nil))
    }

    func testSpaceCategoryEditorNeverSendsInvalidSelections() throws {
        XCTAssertTrue(SpaceCategoryValidation.valid([]))
        XCTAssertTrue(SpaceCategoryValidation.valid(["design", "technology", "games"]))
        XCTAssertFalse(SpaceCategoryValidation.valid(["design", "design"]))
        XCTAssertFalse(SpaceCategoryValidation.valid(["design", "technology", "games", "art"]))
        XCTAssertFalse(SpaceCategoryValidation.valid(["../other"]))
        XCTAssertFalse(SpaceCategoryValidation.valid(["bad slug"]))
    }

    func testSpaceCreationAndOwnerPatchPayloadsUseCategorySlugContract() throws {
        let create = try JSONEncoder().encode(
            SpaceCreatePayload(name: "Новый клуб", description: "Описание", categorySlugs: ["design"])
        )
        let createdObject = try XCTUnwrap(
            JSONSerialization.jsonObject(with: create) as? [String: Any]
        )
        XCTAssertEqual(createdObject["category_slugs"] as? [String], ["design"])
        XCTAssertNil(createdObject["categorySlugs"])

        let patch = try JSONEncoder().encode(
            SpaceCategoryUpdatePayload(categorySlugs: [])
        )
        let patchObject = try XCTUnwrap(
            JSONSerialization.jsonObject(with: patch) as? [String: Any]
        )
        XCTAssertEqual(patchObject["category_slugs"] as? [String], [])
    }

    func testNativeSpacesDecodeServerManagedCategoriesWithoutRequiringOldDataMigration() throws {
        let json = """
        {"spaces":[
          {"uid":"one","name":"Дизайн","description":"UX","category_slugs":["design","technology"]},
          {"uid":"two","name":"Без категории","description":null}
        ]}
        """
        let envelope = try JSONDecoder().decode(SpaceListEnvelope.self, from: Data(json.utf8))
        XCTAssertEqual(envelope.spaces[0].categorySlugs, ["design", "technology"])
        XCTAssertNil(envelope.spaces[1].categorySlugs)
    }

    func testSpaceCategoriesAreServerOwnedAndDecodedBySlug() throws {
        let json = """
        {"categories":[{"slug":"design","name":"Дизайн","icon":"palette",
          "description":null,"locale":"ru","position":10,"is_active":true}]}
        """
        let catalog = try JSONDecoder().decode(SpaceCategoryEnvelope.self, from: Data(json.utf8))
        XCTAssertEqual(catalog.categories.first?.slug, "design")
        XCTAssertEqual(catalog.categories.first?.name, "Дизайн")
    }

    func testMessengerDialogIsAccountScopedAndDoesNotInterpretCiphertextPreview() throws {
        let json = """
        {"status":"ok","dialogs":[{"partner_id":"8d56084c-5cb8-4756-861a-3254873e0e07",
          "last_message":"encrypted-opaque-string","last_message_time":"2026-10-19T07:00:00",
          "unread_count":2,"partner":{"username":"friend","avatar":null}}]}
        """
        let result = try JSONDecoder().decode(MessengerDialogsEnvelope.self, from: Data(json.utf8))
        XCTAssertEqual(result.dialogs.first?.partnerID, "8d56084c-5cb8-4756-861a-3254873e0e07")
        XCTAssertEqual(result.dialogs.first?.title, "friend")
        XCTAssertEqual(result.dialogs.first?.unreadCount, 2)
    }

    func testMessengerEncryptionPolicyFailsClosedForE2EE() throws {
        let json = """
        {"status":"ok","encryption":{"effective_mode":"e2ee","system_policy":"required"}}
        """
        let policy = try JSONDecoder().decode(MessengerEncryptionEnvelope.self, from: Data(json.utf8))
        XCTAssertFalse(policy.encryption.allowsPlaintext)
        XCTAssertEqual(policy.encryption.systemPolicy, "required")
    }

    func testMessengerFrontIdIsStableAcrossOptimisticAndCanonicalAck() throws {
        let server = """
        {"uid":"server-uid","frontId":"stable-abc","content":"hello","content_type":"text",
        "sender_uid":"account-a","receiver_uid":"account-b","is_read":false,
        "created_at":"2026-10-27T07:00:00"}
        """
        let decoded = try JSONDecoder().decode(MessengerMessage.self, from: Data(server.utf8))
        XCTAssertEqual(decoded.uid, "server-uid")
        XCTAssertEqual(decoded.frontId, "stable-abc")
        XCTAssertEqual(decoded.id, "stable-abc")
        XCTAssertFalse(decoded.isOptimistic)

        let pending = MessengerMessage(
            uid: "local:stable-abc", frontId: "stable-abc",
            content: "hello", contentType: "text", senderUID: "account-a",
            receiverUID: "account-b", isRead: false,
            createdAt: "2026-10-27T07:00:00"
        )
        XCTAssertTrue(pending.isOptimistic)
        XCTAssertEqual(pending.id, decoded.id)
    }

    func testMessengerServerConfirmedMessagesHaveSafeTypeProjection() throws {
        let encrypted = """
        {"uid":"m1","content":"ciphertext-not-to-be-shown","content_type":"e2ee",
        "sender_uid":"account-a","receiver_uid":"account-b","is_read":false,
        "created_at":"2026-10-19T07:00:00"}
        """
        let message = try JSONDecoder().decode(MessengerMessage.self, from: Data(encrypted.utf8))
        XCTAssertFalse(message.supportsText)
        XCTAssertFalse(message.visibleText.contains("ciphertext-not-to-be-shown"))

        let plain = """
        {"uid":"m2","content":"Привет!","content_type":"text",
        "sender_uid":"account-b","receiver_uid":"account-a","is_read":true,
        "created_at":"2026-10-19T07:01:00"}
        """
        let decoded = try JSONDecoder().decode(MessengerMessage.self, from: Data(plain.utf8))
        XCTAssertTrue(decoded.supportsText)
        XCTAssertEqual(decoded.visibleText, "Привет!")
        XCTAssertTrue(decoded.isRead)
    }

    func testPrivacyMinimalBirthdayInboxDecodesNativeClient() throws {
        let json = """
        {"status":"ok","notifications":[{"uid":"abbbaaaa-bbbb-cccc-dddd-eeeeeeeeeeee",
          "kind":"friend_birthday","title":"Сегодня день рождения у друга",
          "body":"Можете поздравить друга в PubChat.","is_read":false,
          "created_at":"2026-10-18T09:00:00"}],"pagination":{"total":1},"unread":1}
        """
        let inbox = try JSONDecoder().decode(NotificationInboxEnvelope.self, from: Data(json.utf8))
        XCTAssertEqual(inbox.notifications.count, 1)
        XCTAssertEqual(inbox.unread, 1)
        XCTAssertEqual(inbox.notifications[0].kind, "friend_birthday")
        XCTAssertFalse(inbox.notifications[0].isRead)
    }

    func testBirthdayConsentPayloadIsExplicitBoolean() throws {
        let data = try JSONEncoder().encode(BirthdayNotificationPreferencePayload(friendBirthdayReminders: true))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(json["friend_birthday_reminders"] as? Bool, true)
    }

    func testLiveAvailabilityAndDiscoveryPrivacyProjection() throws {
        let json = """
        {"people":[{"account_uid":"visible-a","display_name":"Знакомый",
        "handle":"friend","bio":null,"social_intent":"meet",
        "availability":{"intent":"meet","note":"Ищу компанию","expires_at":"2026-10-18T20:00:00"}}],
        "pagination":{"limit":30,"offset":0,"count":1,"total":1}}
        """
        let result = try JSONDecoder().decode(DiscoveryPage.self, from: Data(json.utf8))
        XCTAssertEqual(result.people.count, 1)
        XCTAssertEqual(result.people[0].availability?.intent, "meet")
        XCTAssertEqual(result.people[0].availability?.note, "Ищу компанию")
    }

    func testExpiredAvailabilityCanBeAbsentWithoutBreakingPerson() throws {
        let json = """
        {"account_uid":"visible-b","display_name":"Друг","handle":"fox",
        "social_intent":"friends","availability":null}
        """
        let person = try JSONDecoder().decode(Person.self, from: Data(json.utf8))
        XCTAssertNil(person.availability)
        XCTAssertEqual(person.socialIntent, "friends")
    }

    func testSocialAvailabilityUpdateContract() throws {
        let payload = SocialAvailabilityPayload(intent: "open", durationMinutes: 120, note: "Привет!")
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(payload)) as? [String: Any])
        XCTAssertEqual(object["intent"] as? String, "open")
        XCTAssertEqual(object["duration_minutes"] as? Int, 120)
        XCTAssertEqual(object["note"] as? String, "Привет!")
    }

    func testIncomingFriendRequestsDecodeNestedPersonaAndMissingPersona() throws {
        let json = """
        {"status":"ok","direction":"incoming","requests":[
          {"account_uid":"account-a","persona":{"uid":"account-a","persona_uid":"persona-a","handle":"f1","display_name":"Друг","avatar":null}},
          {"account_uid":"account-b","persona":null}
        ],"pagination":{"limit":50,"offset":0,"count":2,"total":2}}
        """
        let result = try JSONDecoder().decode(FriendRequestsEnvelope.self, from: Data(json.utf8))
        XCTAssertEqual(result.direction, "incoming")
        XCTAssertEqual(result.requests.count, 2)
        XCTAssertEqual(result.requests[0].id, "account-a")
        XCTAssertEqual(result.requests[0].displayName, "Друг")
        XCTAssertEqual(result.requests[1].displayName, "Участник PubChat")
        XCTAssertEqual(result.pagination.total, 2)
    }

    func testFriendListDistinguishesAccountUidFromPersonaUid() throws {
        let json = """
        {"status":"ok","friends":[
          {"account_uid":"account-id","persona":{"uid":"account-id","persona_uid":"public-persona-id","handle":"friendly","display_name":"Друг"}}
        ],"pagination":{"limit":50,"offset":0,"count":1,"total":1}}
        """
        let result = try JSONDecoder().decode(FriendshipListEnvelope.self, from: Data(json.utf8))
        XCTAssertEqual(result.friends.first?.accountUid, "account-id")
        XCTAssertEqual(result.friends.first?.persona?.handle, "friendly")
        XCTAssertEqual(result.pagination.total, 1)
    }

    func testIdentityV2ProjectionDecodesWithoutLeakingHiddenAccountFields() throws {
        let json = """
        {
          "status":"ok",
          "access_token":"dummy-access",
          "account":{"uid":"account-id"},
          "persona":{"uid":"persona-id","handle":"space_fox","display_name":"Space Fox","social_intent":"friends"},
          "user":{"username":"space_fox"}
        }
        """
        let identity = try JSONDecoder().decode(IdentityEnvelope.self, from: Data(json.utf8))
        XCTAssertEqual(identity.account?.uid, "account-id")
        XCTAssertEqual(identity.persona?.handle, "space_fox")
        XCTAssertEqual(identity.persona?.displayName, "Space Fox")
        XCTAssertEqual(identity.persona?.socialIntent, "friends")
    }

    func testRefreshCookieIsExtractedWithoutAttributes() throws {
        let url = try XCTUnwrap(URL(string: "https://pubchat.ru/api/identity/v2/login"))
        let response = try XCTUnwrap(HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: nil,
            headerFields: ["Set-Cookie": "refresh_token=dummy.jwt.value; HttpOnly; Secure; Path=/; SameSite=Lax"]
        ))
        XCTAssertEqual(PubChatAPI.refreshCookie(from: response), "refresh_token=dummy.jwt.value")
    }

    func testRefreshCookieMustBePresent() throws {
        let url = try XCTUnwrap(URL(string: "https://pubchat.ru/api/identity/v2/login"))
        let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: [:]))
        XCTAssertNil(PubChatAPI.refreshCookie(from: response))
    }

    func testRegistrationPayloadUsesServerContract() throws {
        let payload = RegisterPayload(
            handle: "space_fox",
            displayName: "Space Fox",
            password: "safePassword2026",
            email: nil,
            socialIntent: "friends"
        )
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(payload)) as? [String: Any])
        XCTAssertEqual(object["handle"] as? String, "space_fox")
        XCTAssertEqual(object["display_name"] as? String, "Space Fox")
        XCTAssertEqual(object["social_intent"] as? String, "friends")
        XCTAssertNil(object["email"])
    }

    func testRelationshipProjectsAccountPrivacyAndFriendRequest() throws {
        let json = """
        {"status":"ok","relationship":{"account_uid":"f6aabbcf-18ab-48ce-aa10-e21745df04a1",
          "following":false,"followed_by":true,"friends":false,"friend_request":"incoming",
          "blocked_by_me":false,"blocked_me":false}}
        """
        let decoded = try JSONDecoder().decode(RelationshipEnvelope.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.relationship.friendRequest, "incoming")
        XCTAssertEqual(decoded.relationship.friendAction, "accept")
        XCTAssertEqual(decoded.relationship.friendActionTitle, "Принять запрос")
        XCTAssertTrue(decoded.relationship.followedBy)
        XCTAssertTrue(decoded.relationship.canInteract)
    }

    func testPendingAndConfirmedFriendshipActions() throws {
        let source = """
        {"account_uid":"some-other-account","following":true,"followed_by":false,
         "friends":true,"friend_request":null,"blocked_by_me":false,"blocked_me":false}
        """
        let friends = try JSONDecoder().decode(Relationship.self, from: Data(source.utf8))
        XCTAssertEqual(friends.friendAction, "remove")
        let outgoing = try JSONDecoder().decode(
            Relationship.self,
            from: Data(source.replacingOccurrences(of: "\"friends\":true", with: "\"friends\":false")
                .replacingOccurrences(of: "\"friend_request\":null", with: "\"friend_request\":\"outgoing\"").utf8)
        )
        XCTAssertEqual(outgoing.friendAction, "remove")
        XCTAssertEqual(outgoing.friendActionTitle, "Отменить запрос")
    }

    func testBlockStateDoesNotOfferLocalPermission() throws {
        let source = """
        {"account_uid":"other","following":false,"followed_by":false,
         "friends":false,"friend_request":null,"blocked_by_me":false,"blocked_me":true}
        """
        let relation = try JSONDecoder().decode(Relationship.self, from: Data(source.utf8))
        XCTAssertFalse(relation.canInteract)
        XCTAssertEqual(relation.friendAction, "request")
        // UI must suppress actions when canInteract is false.
    }

    func testFriendPayloadUsesExistingBackendActionContract() throws {
        let encoded = try JSONEncoder().encode(FriendActionPayload(action: "accept"))
        let dictionary = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: String])
        XCTAssertEqual(dictionary, ["action": "accept"])
    }

    func testSessionScopedPersonaListDecodes() throws {
        let source = """
        {"status":"ok","active_persona_uid":"persona-b","personas":[
          {"uid":"persona-a","handle":"original","display_name":"Primary","is_primary":true},
          {"uid":"persona-b","handle":"alt","display_name":"Secondary","is_primary":false}]}
        """
        let parsed = try JSONDecoder().decode(PersonaListEnvelope.self, from: Data(source.utf8))
        XCTAssertEqual(parsed.personas.count, 2)
        XCTAssertEqual(parsed.activePersonaUid, "persona-b")
        XCTAssertEqual(parsed.personas[0].isPrimary, true)
        XCTAssertEqual(parsed.personas[1].isPrimary, false)
    }

    func testPersonaCreationDoesNotSupplyAccountPrivilegeFields() throws {
        let data = try JSONEncoder().encode(PersonaCreatePayload(
            handle: "alt", displayName: "Another"
        ))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: String])
        XCTAssertEqual(json["handle"], "alt")
        XCTAssertEqual(json["display_name"], "Another")
        XCTAssertNil(json["account_uid"])
        XCTAssertNil(json["is_primary"])
    }

    func testDMConsentProjectionUsesServerOwnedPrimaryPersonaPolicy() throws {
        let json = """
        {"status":"ok","account":{"uid":"account-a"},
         "persona":{"uid":"persona-a","handle":"main","display_name":"Main","is_primary":true},
         "privacy":{"profile_visibility":"public","dm_policy":"shared_spaces"}}
        """
        let decoded = try JSONDecoder().decode(IdentityEnvelope.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.privacy?.dmPolicy, .sharedSpaces)
        XCTAssertEqual(decoded.persona?.isPrimary, true)
    }

    func testDMConsentPatchSendsOnlyRequestedField() throws {
        for policy in DMConsentPolicy.allCases {
            let encoded = try JSONEncoder().encode(DMPrivacyUpdatePayload(dmPolicy: policy))
            let payload = try XCTUnwrap(
                JSONSerialization.jsonObject(with: encoded) as? [String: Any]
            )
            XCTAssertEqual(payload.count, 1)
            XCTAssertEqual(payload["dm_policy"] as? String, policy.rawValue)
            XCTAssertNil(payload["profile_visibility"])
            XCTAssertNil(payload["account_uid"])
            XCTAssertNil(payload["persona_uid"])
        }
    }

    func testUnrecognizedDMConsentNeverFallsBackToEveryone() throws {
        let json = """
        {"status":"ok","account":{"uid":"account-a"},
         "persona":{"uid":"persona-a","handle":"main","display_name":"Main","is_primary":true},
         "privacy":{"dm_policy":"unknown_or_broken"}}
        """
        XCTAssertThrowsError(
            try JSONDecoder().decode(IdentityEnvelope.self, from: Data(json.utf8))
        )
    }

    func testSecondaryPersonaPolicyRemainsDistinctFromAccountPolicy() throws {
        let json = """
        {"status":"ok","account":{"uid":"account-a"},
         "persona":{"uid":"persona-b","handle":"secondary","display_name":"Secondary","is_primary":false},
         "privacy":{"dm_policy":"nobody"}}
        """
        let identity = try JSONDecoder().decode(IdentityEnvelope.self, from: Data(json.utf8))
        XCTAssertEqual(identity.persona?.isPrimary, false)
        XCTAssertEqual(identity.privacy?.dmPolicy, .nobody)
        let forbidden = APIProblem(status: 409, reason: "secondary_privacy_not_supported")
        XCTAssertTrue((forbidden.errorDescription ?? "").contains("secondary_privacy_not_supported"))
    }

    func testServerAccessRestrictionDoesNotBecomeAFalseBadPasswordMessage() {
        let problem = APIProblem(status: 403, reason: "account_access_restricted")
        XCTAssertTrue((problem.errorDescription ?? "").contains("account_access_restricted"))
    }

    func testRegistrationPolicyByteLengthAndModeActivation() throws {
        let compat = try JSONDecoder().decode(RegistrationPolicy.self, from: Data(#"{"max_characters":128,"max_utf8_bytes":72}"#.utf8))
        let active = try JSONDecoder().decode(RegistrationPolicy.self, from: Data(#"{"max_characters":128,"max_utf8_bytes":null}"#.utf8))
        XCTAssertThrowsError(try JSONDecoder().decode(RegistrationPolicy.self, from: Data(#"{"max_characters":128}"#.utf8)))
        XCTAssertTrue(compat.violates(String(repeating:"я",count:37)))
        XCTAssertTrue(compat.violates(String(repeating:"😀",count:19)))
        XCTAssertFalse(active.violates(String(repeating:"😀",count:128)))
        XCTAssertEqual(String(repeating:"😀",count:128).unicodeScalars.count,128)
        XCTAssertEqual(String(repeating:"😀",count:128).utf8.count,512)
    }

    func testRetryAfterAndLocalizedCompatibilityFailure() {
        let now=Date(timeIntervalSince1970:0)
        XCTAssertEqual(APIErrorDecoder.retryAfter("2",now:now),2)
        XCTAssertEqual(APIErrorDecoder.retryAfter("Thu, 01 Jan 1970 00:00:05 GMT",now:now),5)
        XCTAssertEqual(APIErrorDecoder.retryAfter(nil,now:now),2)
        XCTAssertTrue(APIProblem(status:422,reason:"password_policy_temporarily_unavailable").localizedDescription.contains("72 байт UTF-8"))
        XCTAssertTrue(APIProblem(status:503,reason:"identity_busy",retryAfter:2).localizedDescription.contains("Повторите вручную"))
    }

    func testRealAdapterUnknownPolicyRetryAfterAndStalePolicy422() async throws {
        let config=URLSessionConfiguration.ephemeral
        config.protocolClasses=[AuthPolicyFixtureProtocol.self]
        let session=URLSession(configuration:config)
        defer { session.invalidateAndCancel() }
        // Unsigned CI simulator cannot access the app Keychain; isolate HTTP transport.
        let deviceID = { "00000000-0000-4000-8000-000000000001" }
        let older=PubChatAPI(baseURL:URL(string:"https://older.test")!,session:session,deviceID:deviceID)
        let current=PubChatAPI(baseURL:URL(string:"https://current.test")!,session:session,deviceID:deviceID)
        let oldPolicy=try await older.registrationPolicy()
        XCTAssertNil(oldPolicy)
        let policy=try await current.registrationPolicy()
        XCTAssertEqual(policy?.maxUtf8Bytes,72)
        do {
            _ = try await current.login(identifier:"synthetic",password:"synthetic-password")
            XCTFail("Expected temporary rejection")
        } catch let problem as APIProblem {
            XCTAssertEqual(problem.status,503)
            XCTAssertEqual(problem.retryAfter,2)
        }
        let long=String(repeating:"😀",count:128)
        do {
            _ = try await current.register(RegisterPayload(handle:"synthetic",displayName:"Synthetic",password:long,email:nil,socialIntent:"open"))
            XCTFail("Expected authoritative staged-policy rejection")
        } catch let problem as APIProblem {
            XCTAssertEqual(problem.status,422)
            XCTAssertEqual(problem.reason,"password_policy_temporarily_unavailable")
            XCTAssertTrue(problem.localizedDescription.contains("72 байт UTF-8"))
        }
    }

    func testR25StrictRetryAfterAndUnicodeForm() {
        let now=Date(timeIntervalSince1970:0)
        let values:[(String?,TimeInterval)]=[
            ("0",0),("5",5),(" 0003 ",3),("Thu, 01 Jan 1970 00:00:05 GMT",5),
            ("Wed, 31 Dec 1969 23:59:59 GMT",0),("Fri, 30 Feb 2024 00:00:00 GMT",2),
            ("Fri, 01 Jan 1970 00:00:05 GMT",2),("Thu, 01 Jan 1970 00:00:05 GMT junk",2),
            ("-1",2),("+3",2),("1.5",2),("1e3",2),("999999999999999999999",2),
            ("2147484",2),("2147483",2147483),(nil,2),("12junk",2),
        ]
        for (raw,expected) in values { XCTAssertEqual(APIErrorDecoder.retryAfter(raw,now:now),expected) }
        let compat=RegistrationPolicy(maxUtf8Bytes:72)
        for n in [71,72,73,127,128,129] {
            let value=String(repeating:"a",count:n)
            XCTAssertEqual(value.unicodeScalars.count,n)
            XCTAssertEqual(value.utf8.count,n)
            XCTAssertEqual(compat.violates(value),n>72)
        }
        XCTAssertEqual(String(repeating:"е\u{0301}",count:64).unicodeScalars.count,128)
        XCTAssertEqual(String(repeating:"😀",count:128).unicodeScalars.count,128)
        XCTAssertEqual(String(repeating:"😀",count:18).utf8.count,72)
        XCTAssertFalse(compat.violates(String(repeating:"я",count:36)))
        XCTAssertTrue(compat.violates("abcdefgh\u{0}"))
        XCTAssertFalse(RegistrationPolicy(maxUtf8Bytes:nil).violates("abcdefgh\u{0}"))
        var form=AuthFormDraft()
        form.selectMode(true)
        form.handle="synthetic"
        form.password="é1234567"
        form.passwordConfirmation="e\u{0301}1234567"
        XCTAssertFalse(form.passwordsMatch) // Swift String equality alone is canonically equivalent.
        form.password=String(repeating:"😀",count:128)
        form.passwordConfirmation=form.password
        XCTAssertTrue(form.canSubmit(policy:nil,handleAvailable:true,checkingHandle:false))
        form.password += "😀"
        form.passwordConfirmation=form.password
        XCTAssertFalse(form.canSubmit(policy:nil,handleAvailable:true,checkingHandle:false))
    }

    @MainActor
    func testR25SessionViewModelRealAdapterPolicyAndManualRetry() async throws {
        let fixture=R25AuthFixtureState.shared
        fixture.reset()
        let config=URLSessionConfiguration.ephemeral
        config.protocolClasses=[R25AuthFixtureProtocol.self]
        let transport=URLSession(configuration:config)
        defer { fixture.releaseHeld();transport.invalidateAndCancel() }
        let api=PubChatAPI(baseURL:URL(string:"https://r25.test")!,session:transport,
                           deviceID:{"00000000-0000-4000-8000-000000000001"})
        var monotonic:TimeInterval=100
        // No real Keychain access in unsigned simulator; production default
        // still restores and stores through SecureStore.
        let vm=SessionViewModel(api:api,restoreSession:false,monotonicNow:{monotonic})
        vm.selectAuthMode(true)
        vm.authForm.handle="synthetic"
        vm.authForm.displayName="Synthetic"
        let secret=String(repeating:"😀",count:128)
        vm.authForm.password=secret
        vm.authForm.passwordConfirmation=secret
        fixture.enqueuePolicy(#"{"status":"ok"}"#)
        await vm.loadRegistrationPolicy()
        XCTAssertNil(vm.registrationPolicy)
        XCTAssertTrue(vm.authFormCanSubmit(handleAvailable:true,checkingHandle:false))
        let active = #"{"registration_policy":{"max_characters":128,"max_utf8_bytes":null}}"#
        let compat = #"{"registration_policy":{"max_characters":128,"max_utf8_bytes":72}}"#
        func waitHeld() async throws {
            for _ in 0..<200 {
                if fixture.hasHeld { return }
                try await Task.sleep(for:.milliseconds(10))
            }
            XCTFail("controlled policy response did not arrive")
            throw CancellationError()
        }
        // Real URLSession/URLProtocol responses B then A; stale A is ignored.
        fixture.enqueuePolicy(active,hold:true)
        let a=Task { await vm.loadRegistrationPolicy() }
        try await waitHeld()
        fixture.enqueuePolicy(compat)
        await vm.loadRegistrationPolicy()
        fixture.releaseHeld()
        await a.value
        XCTAssertEqual(vm.registrationPolicy?.maxUtf8Bytes,72)

        fixture.enqueuePolicy(active)
        await vm.loadRegistrationPolicy()
        XCTAssertTrue(vm.authFormCanSubmit(handleAvailable:true,checkingHandle:false))
        fixture.enqueuePolicy(active,hold:true)
        let late=Task { await vm.loadRegistrationPolicy() }
        try await waitHeld()
        await vm.submitAuthForm(handleAvailable:true,checkingHandle:false)
        XCTAssertEqual(fixture.registrationCount,1)
        XCTAssertEqual(vm.registrationPolicy?.maxUtf8Bytes,72)
        fixture.releaseHeld()
        await late.value
        XCTAssertEqual(vm.registrationPolicy?.maxUtf8Bytes,72)
        XCTAssertEqual(Data(vm.authForm.password.utf8),Data(secret.utf8))
        XCTAssertFalse(vm.authFormCanSubmit(handleAvailable:true,checkingHandle:false))

        fixture.enqueuePolicy(active)
        await vm.loadRegistrationPolicy()
        // 429/503 cause a shared, monotonic cooldown; no auto request.
        let click1=Task { await vm.submitAuthForm(handleAvailable:true,checkingHandle:false) }
        let click2=Task { await vm.submitAuthForm(handleAvailable:true,checkingHandle:false) }
        await click1.value
        await click2.value
        XCTAssertEqual(fixture.registrationCount,2)
        XCTAssertEqual(vm.authRetrySeconds,2)
        XCTAssertEqual(vm.authForm.password,secret)
        await vm.submitAuthForm(handleAvailable:true,checkingHandle:false)
        XCTAssertEqual(fixture.registrationCount,2)
        monotonic+=1.99
        vm.refreshAuthCooldown()
        XCTAssertFalse(vm.authFormCanSubmit(handleAvailable:true,checkingHandle:false))
        monotonic+=0.02
        vm.refreshAuthCooldown() // simulated resume / new View reads same model
        XCTAssertTrue(vm.authFormCanSubmit(handleAvailable:true,checkingHandle:false))
        XCTAssertEqual(fixture.registrationCount,2)
        await vm.submitAuthForm(handleAvailable:true,checkingHandle:false)
        XCTAssertEqual(fixture.registrationCount,3)
        XCTAssertEqual(vm.authRetrySeconds,2)
        monotonic+=2
        vm.refreshAuthCooldown()
        XCTAssertEqual(fixture.registrationCount,3)
        await vm.submitAuthForm(handleAvailable:true,checkingHandle:false)
        XCTAssertEqual(fixture.registrationCount,4)
        XCTAssertEqual(fixture.registrationPasswords.map{Data($0.utf8)},Array(repeating:Data(secret.utf8),count:4))
        XCTAssertEqual(vm.authForm.password,secret)

        // Old task that completed after leaving the mode cannot mutate current form.
        fixture.enqueuePolicy(compat,hold:true)
        let cancelled=Task { await vm.loadRegistrationPolicy() }
        try await waitHeld()
        vm.selectAuthMode(false)
        XCTAssertEqual(vm.authForm.password,"")
        vm.selectAuthMode(true)
        fixture.enqueuePolicy(active)
        await vm.loadRegistrationPolicy()
        fixture.releaseHeld()
        await cancelled.value
        XCTAssertEqual(vm.registrationPolicy,RegistrationPolicy(maxUtf8Bytes:nil))
        fixture.enqueuePolicy(compat,hold:true)
        let leaving=Task { await vm.loadRegistrationPolicy() }
        try await waitHeld()
        leaving.cancel()
        fixture.releaseHeld()
        await leaving.value
        XCTAssertEqual(vm.registrationPolicy,RegistrationPolicy(maxUtf8Bytes:nil))

        // Actual login adapter and shared cooldown across modes.
        vm.selectAuthMode(false)
        vm.authForm.identifier="legacy"
        vm.authForm.password="  "
        await vm.submitAuthForm(handleAvailable:nil,checkingHandle:false)
        XCTAssertEqual(fixture.loginCount,1)
        XCTAssertEqual(vm.authRetrySeconds,3)
        XCTAssertEqual(vm.authForm.password,"  ")
        await vm.submitAuthForm(handleAvailable:nil,checkingHandle:false)
        XCTAssertEqual(fixture.loginCount,1)
        vm.selectAuthMode(true)
        XCTAssertEqual(vm.authRetrySeconds,3)
        XCTAssertEqual(vm.authForm.password,"")
        monotonic+=3.01
        vm.refreshAuthCooldown()
        XCTAssertEqual(vm.authRetrySeconds,0)
        XCTAssertEqual(fixture.loginCount,1)
    }

}


private final class AuthPolicyFixtureProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool {
        request.url?.host?.hasSuffix(".test") == true
    }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
        guard let url=request.url else { return }
        let status: Int
        var headers=["Content-Type":"application/json"]
        let json: String
        switch url.path {
        case "/service/version":
            status=200
            json=url.host=="older.test" ? #"{"status":"ok"}"# : #"{"status":"ok","registration_policy":{"max_characters":128,"max_utf8_bytes":72}}"#
        case "/csrf/get":
            status=200
            headers["Set-Cookie"]="XSRF-TOKEN=synthetic-proof; Path=/"
            json = #"{"csrf_token":"synthetic-proof"}"#
        case "/identity/v2/login":
            status=503
            headers["Retry-After"]="2"
            json = #"{"detail":{"error_type":"identity_busy"}}"#
        case "/identity/v2/register":
            status=422
            json = #"{"detail":{"error_type":"password_policy_temporarily_unavailable"}}"#
        default:
            status=404
            json = "{}"
        }
        let response=HTTPURLResponse(url:url,statusCode:status,httpVersion:"HTTP/1.1",headerFields:headers)!
        client?.urlProtocol(self,didReceive:response,cacheStoragePolicy:.notAllowed)
        client?.urlProtocol(self,didLoad:Data(json.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}


private final class R25AuthFixtureState: @unchecked Sendable {
    static let shared=R25AuthFixtureState()
    private let lock=NSLock()
    private var plans:[(String,Bool)]=[]
    private var held:(()->Void)?
    private var registerPasswords:[String]=[]
    private var logins=0
    var registrationCount:Int { lock.lock();defer{lock.unlock()};return registerPasswords.count }
    var registrationPasswords:[String] { lock.lock();defer{lock.unlock()};return registerPasswords }
    var loginCount:Int { lock.lock();defer{lock.unlock()};return logins }
    var hasHeld:Bool { lock.lock();defer{lock.unlock()};return held != nil }
    func reset(){ lock.lock();defer{lock.unlock()};plans=[];held=nil;registerPasswords=[];logins=0 }
    func enqueuePolicy(_ json:String,hold:Bool=false){lock.lock();defer{lock.unlock()};plans.append((json,hold))}
    func nextPolicy()->(String,Bool) {lock.lock();defer{lock.unlock()};return plans.isEmpty ? ("{}",false) : plans.removeFirst()}
    func hold(_ action:@escaping ()->Void){lock.lock();defer{lock.unlock()};held=action}
    func releaseHeld(){lock.lock();let action=held;held=nil;lock.unlock();action?()}
    func register(_ password:String)->Int {lock.lock();defer{lock.unlock()};registerPasswords.append(password);return registerPasswords.count}
    func login(){lock.lock();defer{lock.unlock()};logins+=1}
}

private final class R25AuthFixtureProtocol: URLProtocol, @unchecked Sendable {
    private let stopLock=NSLock()
    private var stopped=false
    override class func canInit(with request:URLRequest)->Bool {request.url?.host=="r25.test"}
    override class func canonicalRequest(for request:URLRequest)->URLRequest {request}
    override func stopLoading(){stopLock.lock();stopped=true;stopLock.unlock()}
    private func bodyPassword()->String {
        var data=request.httpBody ?? Data()
        if data.isEmpty,let stream=request.httpBodyStream {
            stream.open();defer{stream.close()}
            var buffer=[UInt8](repeating:0,count:1024)
            while true {
                let read=stream.read(&buffer,maxLength:1024)
                if read<=0 {break}
                data.append(contentsOf:buffer.prefix(read))
            }
        }
        guard let json=(try? JSONSerialization.jsonObject(with:data)) as? [String:Any] else{return ""}
        return json["password"] as? String ?? ""
    }
    private func deliver(_ status:Int,_ headers:[String:String],_ json:String){
        stopLock.lock();let cancelled=stopped;stopLock.unlock()
        guard !cancelled,let url=request.url else{return}
        let response=HTTPURLResponse(url:url,statusCode:status,httpVersion:"HTTP/1.1",headerFields:headers)!
        client?.urlProtocol(self,didReceive:response,cacheStoragePolicy:.notAllowed)
        client?.urlProtocol(self,didLoad:Data(json.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
    override func startLoading(){
        let fixture=R25AuthFixtureState.shared
        var headers=["Content-Type":"application/json","Cache-Control":"no-store"]
        switch request.url?.path {
        case "/service/version":
            let (json,hold)=fixture.nextPolicy()
            if hold {let responseHeaders=headers;fixture.hold{[weak self] in self?.deliver(200,responseHeaders,json)}}
            else {deliver(200,headers,json)}
        case "/csrf/get":
            headers["Set-Cookie"]="XSRF-TOKEN=synthetic-proof; Path=/"
            deliver(200,headers,#"{"csrf_token":"synthetic-proof"}"#)
        case "/identity/v2/register":
            let count=fixture.register(bodyPassword())
            if count==1 {deliver(422,headers,#"{"detail":{"error_type":"password_policy_temporarily_unavailable"}}"#)}
            else if count==2 {headers["Retry-After"]="2";deliver(429,headers,#"{"detail":{"error_type":"rate_limited"}}"#)}
            else if count==3 {headers["Retry-After"]="invalid";deliver(503,headers,#"{"detail":{"error_type":"identity_busy"}}"#)}
            else {deliver(409,headers,#"{"detail":{"error_type":"registration_conflict"}}"#)}
        case "/identity/v2/login":
            fixture.login();headers["Retry-After"]="3";deliver(503,headers,#"{"detail":{"error_type":"identity_busy"}}"#)
        default:deliver(404,headers,"{}")
        }
    }
}
