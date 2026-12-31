# Паритет PubChat — Web / Android / iOS (историческая сверка 19.10.2026; E2EE уточнено 31.12.2026)

**Условие 1.0 — одинаковые полезные пользовательские сценарии и правила отказа во всех трёх клиентах**, а не одинаковые макеты. Источник общей очереди и фактических PR: [живой реестр в PubChat](https://github.com/cyrox007/PubChat/blob/main/docs/cross-client-delivery-status.md).

**Важно:** «код» и «CI green» не равны физической проверке или production readiness. Приводим слитые срезы, не откатывая их в «нет». Сверка 31.12.2026 касается только E2EE DM и пункта 2 ниже; остальные строки и планы оставлены историческими. Для текущих статусов используйте живой реестр и код основных веток.

| Сценарий | Web / Backend | Android | iOS | Что осталось |
| --- | --- | --- | --- | --- |
| Identity v2 / login/refresh/logout | Код | Код | Код | Реальные устройства, revoke и offline |
| **Private Multi-Persona: создать/выбрать** | [PubChat #108](https://github.com/cyrox007/PubChat/pull/108) | [Android #35](https://github.com/cyrox007/PubChat-Android/pull/35) | [iOS #3](https://github.com/cyrox007/PubChat-iOS/pull/3) слит | Публичный Persona UID/address, author attribution, cross-privacy |
| Friends / follows / blocks, friendship hub | Web [#109](https://github.com/cyrox007/PubChat/pull/109) | Android [#36](https://github.com/cyrox007/PubChat-Android/pull/36) | iOS [#4](https://github.com/cyrox007/PubChat-iOS/pull/4) | 401/403/409 + physical device QA |
| People discovery, intent и TTL availability | Код | Код | Код | Устойчивость search/pagination/network и device QA |
| **DM consent** `everyone/shared_spaces/mutual/nobody` | Identity v2 `/privacy` | Слито [#53](https://github.com/cyrox007/PubChat-Android/pull/53), `7160c5d` | Слито [#16](https://github.com/cyrox007/PubChat-iOS/pull/16), `23cce07`; simulator XCTest green | Device QA, блокировка/revocation/new conversation, не позволять обходить сервер |
| Spaces каталог | Код | Код | Код (каталог) | iOS membership и room |
| **Создать Space с параметрами** | `POST /spaces/v1` | Слито [#51](https://github.com/cyrox007/PubChat-Android/pull/51), `05653df` | **Нет native flow** | iOS реализация; Android physical QA |
| Space invitations: inbox, accept/reject/open | Web + API | **Слито [Android #56](https://github.com/cyrox007/PubChat-Android/pull/56), `07cae34`**, обе CI-конфигурации green | Нет native inbox/accept/decline | Android real-device и Web↔Android privacy/expired/revoked QA; iOS реализация |
| Spaces realtime/history/management | Код | Код (не полная Web parity) | **Нет** | iOS полноценное участие |
| Activities/игры/повторы | Код | Частично | Нет | Cross-client recurring/timezone |
| Messenger DM basics | Код | Код (частично) | Начальный Messenger, неполный parity | Медиаполитика, offline/reconnect, consent |
| **E2EE DM** | Web policy + HTTP no-downgrade [#131](https://github.com/cyrox007/PubChat/pull/131), `8e5219e` | **Код в `master@4bcb6839`:** добровольные ключи устройства [#60](https://github.com/cyrox007/PubChat-Android/pull/60), сессии, защищённая отправка/расшифровка текста и история [#69](https://github.com/cyrox007/PubChat-Android/pull/69)–[#84](https://github.com/cyrox007/PubChat-Android/pull/84), E2EE-вложения [#96](https://github.com/cyrox007/PubChat-Android/pull/96) / [#97](https://github.com/cyrox007/PubChat-Android/pull/97), локальное сравнение кодов устройств [#113](https://github.com/cyrox007/PubChat-Android/pull/113). [CI 4/4](https://github.com/cyrox007/PubChat-Android/actions/runs/52587249199), не физическая приёмка. | Начальный policy/fail-closed UI; нативная E2EE-криптография **отсутствует**, полный паритет не подтверждён | Проверка доверия устройств, отказов и межклиентской совместимости, нескольких устройств, отзыва, истории/повторов, вложений и независимая криптографическая/физическая приёмка. Не заявлять глобальное E2EE или verified trust. |
| Calls WebRTC | Код | Частично | Нет | Физический network/media QA |
| Notifications | Web Push/preferences | FCM foundation | Activity UI, APNs отсутствует | Provider и real-device delivery |
| **Safety Center/appeals** | Web + Trust & Safety | Нет полного flow | Нет полного flow | P0 user safety |
| Device/session management | Web | Нет полного editor | Нет device-revoke UI | Revocation/device tests |
| Real devices | Browser tests | Не подтверждена вся матрица | Simulator CI != физический iPhone | Общий 1.0 release gate |

## Уже выполнено — не начинать заново

Private Multi-Persona selection, friendship hub и TTL availability уже имеют нативные реализации. **Четыре DM consent policy уже доступны в коде обеих мобильных платформ**, однако это не доказывает, что revoke/blocks одинаково работают с реальным Messenger. **Создание Space реализовано в Android**, перенос нужен на iOS, а не повтор на Android.

## Запланированный Social Content / Media (не реализовано)

[PubChat Epic #134](https://github.com/cyrox007/PubChat/issues/134), [ТЗ Social Content & Media v1](https://github.com/cyrox007/PubChat/blob/main/docs/social-content-media-platform-v1.md): личная стена/лента (текст, фото, альбомы, смешанные посты), граффити-рисовалка, видео/музыка/аудио, 24-часовые Stories/Highlights и вертикальные Reels. Shared backend + S3-compatible MediaService и **персональная Account квота** (не на каждую Persona), upload reservation/concurrency, media processing/rights/privacy.

Работы: [#135 S3/quota](https://github.com/cyrox007/PubChat/issues/135), [#136 posts](https://github.com/cyrox007/PubChat/issues/136), [#137 feed](https://github.com/cyrox007/PubChat/issues/137), [#138 graffiti](https://github.com/cyrox007/PubChat/issues/138), [#139 video/music](https://github.com/cyrox007/PubChat/issues/139), [#140 stories](https://github.com/cyrox007/PubChat/issues/140), [#141 reels](https://github.com/cyrox007/PubChat/issues/141), [#142 cross-client acceptance](https://github.com/cyrox007/PubChat/issues/142).

**iOS status: PLANNED.** SwiftUI использует тот же backend API; native touch/Apple Pencil canvas, upload progress, swipe reels, Stories и CDN/media permissions реализуются по будущим PR. Никаких утверждений о готовности без кода/CI/physical iPhone; P0 Safety/E2EE остаются незавершёнными.

## Ожидаемая Unified Moderation v2 (новый план, не реализовано)

[PubChat #144](https://github.com/cyrox007/PubChat/issues/144), [ТЗ](https://github.com/cyrox007/PubChat/blob/main/docs/unified-content-moderation-v2.md): общий backend rule engine запрещённых фраз/вариаций/словоформ, mask/reject/hold для доступного серверу plaintext до delivery; AI copilot уже есть, **новый all-surface automatic scan не существует**. SwiftUI report action на самом Space/DM сообщении, личных публикациях, фото, граффити, комментариях, Story, Reel; причины/подтверждение/ошибки/состояние, общий Trust & Safety API.

[Case context #147](https://github.com/cyrox007/PubChat/issues/147) — bounded разрешённые соседние сообщения, privacy claim/permission; для E2EE только reporter-approved decrypted fragment [#148](https://github.com/cyrox007/PubChat/issues/148), без server decryption/backdoor. Нет обязательного server plaintext censorship для E2EE ciphertext — лишь необязательные локальные client hints и безопасный report UX. Native iOS E2EE и Safety Center остаются отдельными P0; не считать их реализованными этой матрицей.

Будущие user wall/posts, multimedia, граффити, Stories/Reels требуют media OCR/ASR/AI/quarantine [#149](https://github.com/cyrox007/PubChat/issues/149), rule admin [#145](https://github.com/cyrox007/PubChat/issues/145), engine [#146](https://github.com/cyrox007/PubChat/issues/146), AI policy [#150](https://github.com/cyrox007/PubChat/issues/150), moderator UX [#151](https://github.com/cyrox007/PubChat/issues/151), реальную Web↔Android↔iOS приёмку [#152](https://github.com/cyrox007/PubChat/issues/152).

## Очередь незавершённых сквозных сценариев

1. Android **Space invitation inbox → accept/decline → войти** уже реализован и слит ([#56](https://github.com/cyrox007/PubChat-Android/pull/56)); необходимы Android physical QA и Web↔Android cross-client denial/revocation. **Следующее недостающее приложение — iOS**, где нужно реализовать этот сценарий. Не переписывать Android inbox.
2. **E2EE Messenger для нативных клиентов:** серверный HTTP/WS downgrade закрыт [#131](https://github.com/cyrox007/PubChat/pull/131), Android legacy plaintext gate слит [#58](https://github.com/cyrox007/PubChat-Android/pull/58), добровольная регистрация ключей — [#60](https://github.com/cyrox007/PubChat-Android/pull/60). На [точном Android master `4bcb6839`](https://github.com/cyrox007/PubChat-Android/commit/4bcb683936735eb9867e228026bfcfe8741bca50) есть сессии/защищённая отправка и расшифровка текста, входящая история и восстановление незавершённых операций ([#78](https://github.com/cyrox007/PubChat-Android/pull/78), [#82](https://github.com/cyrox007/PubChat-Android/pull/82)–[#84](https://github.com/cyrox007/PubChat-Android/pull/84)), отправка и приём зашифрованных вложений ([#96](https://github.com/cyrox007/PubChat-Android/pull/96)/[#97](https://github.com/cyrox007/PubChat-Android/pull/97)). [#113](https://github.com/cyrox007/PubChat-Android/pull/113) добавил сравнение локальных кодов устройств **без записи доверия или активации E2EE**. Это только поддерживаемые личные диалоги с действующим E2EE-режимом, при наличии ключей и подтверждённой серверной политики; не глобальное шифрование, не E2EE Space или звонков, не заявление о полном Double Ratchet. [Android #59](https://github.com/cyrox007/PubChat-Android/issues/59) и [#61](https://github.com/cyrox007/PubChat-Android/issues/61) остаются открыты до проверки совместимости и физической/независимой криптографической приёмки. Не повторять уже слитые Android срезы. На нативном iOS (проверенный `main@f4fb095f`) полноценной криптографической реализации и приёмки нет; статус Safari/PWA относится к Web-клиенту, не к SwiftUI. [CI Android](https://github.com/cyrox007/PubChat-Android/actions/runs/52587249199) подтверждает сборки и тесты, но не реальное устройство.
3. **Safety Center**: жалобы, история, ограничения и апелляции с server-only правами и privacy projection.
4. iOS **Spaces participation/realtime и create flow**, затем Activities/notifications/calls.
5. Social Core 0.7: публичные Multi-Persona identities, block/revoke tests и device-to-device parity.

## Как поддерживать правду в репозитории

Перед следующим PR проверить HEAD всех трёх репозиториев, связанные open/merged PR и [PubChat #107](https://github.com/cyrox007/PubChat/issues/107), [#110](https://github.com/cyrox007/PubChat/issues/110), [Android #52](https://github.com/cyrox007/PubChat-Android/issues/52). В PR обновлять **этот файл и центральный реестр**, ссылаться на merge SHA и отдельно фиксировать code/CI/device QA. Не закрывать эпик до прохождения одинаковых success, 401/403/409, блокировки и отзыва разрешения на Web, Android и iOS. Локальный UI не подменяет server permissions.

**Следующий этап не выбирается по старому чекбоксу или по количеству экранов.** Приоритет — законченный безопасный пользовательский сценарий.
