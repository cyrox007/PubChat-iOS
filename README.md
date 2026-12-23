# PubChat iOS

Нативный клиент PubChat на **Swift + SwiftUI**. Основной сервер и Web/PWA:
[cyrox007/PubChat](https://github.com/cyrox007/PubChat);
Android-клиент: [cyrox007/PubChat-Android](https://github.com/cyrox007/PubChat-Android).

## Стадия

**Foundation / 0.1 (в разработке)**. Клиент пока не достиг функционального
паритета с Web и Android и не готов к публичному выпуску.

Реализованный начальный срез:
- SwiftUI приложение для iOS 17+ с нативными экранами входа и регистрации;
- Identity v2: login, register, session refresh, me, logout;
- Device UUID и CSRF cookie/header proof для HTTP API;
- Access/refresh session material хранится в iOS Keychain;
- просмотр основных сведений Persona, каталог Spaces и People;
- Multi-Persona (приватный первый этап): список/создание до трёх образов и выбор
  активного для текущей серверной сессии; вторичные образы **не публикуются** в
  discovery/realtime/DM, не отменяют Account-санкции и не заменяют основной профиль;
- Social Core 0.7 (первый срез): профиль другого человека, подписка/отписка,
  запрос/принятие/отклонение/отмена дружбы, блокировка/разблокировка;
  права и ограничения вычисляет backend `/social/v1`, а не SwiftUI;
- личная доступность и поиск по намерениям с серверным TTL;
- управление тем, кто может начать личный диалог (`everyone`, `shared_spaces`, `mutual`, `nobody`):
  настройки читаются из Identity v2 и подтверждаются сервером после PATCH;
  редактирование возможно только с основной Persona, санкции и блокировки не обходятся;
- CI на GitHub-hosted `macos-26`: XcodeGen, simulator build, XCTest без подписи;
- базовые тесты контракта авторизации и парсинга refresh cookie.

**Теперь реализована база APNs:** явное разрешение iOS, регистрация APNs-токена в общей серверной очереди, фоновые системные уведомления о DM и ответах Space, отличающиеся короткие локальные звуки, отзыв установки при выходе. **Это код/контракт, не подтверждённая реальная доставка**: требуются Apple Developer Push capability, подписанный iPhone build, серверные APNS_* ключи, включённый worker timer и испытания на физическом iPhone. Отдельно остаётся навигация до конкретного сообщения Space, сейчас Push открывает вкладку Spaces.

**Пока отсутствуют:** полноценное участие в Spaces/realtime,
Messenger/E2EE, Activities/игры, Reputation/achievements, Safety,
другие настройки приватности, физическая проверка APNs и точные deeplink Space-сообщений, WebRTC calls, редактирование Persona,
монетизация и восстановление сессий при сетевых сбоях на уровне production.
Все эти пользовательские сценарии должны получить паритет перед 1.0.

## Разработка без Mac

Исходный код можно редактировать на Windows/Linux. Коммиты/PR автоматически
собираются на macOS раннере в GitHub Actions. Нативную установку на iPhone
позднее обеспечит TestFlight после подключения Apple Developer и CI-подписи.

См. [инструкцию без Mac](docs/NO_MAC_SETUP.md).
Для генерации Xcode-проекта на Mac при необходимости: `brew install xcodegen && xcodegen generate`.

## API

Backend: `https://pubchat.ru/api`. Не храните API credentials или signing
keys в репозитории. Приложение использует серверные контракты, не создаёт
собственные правила модерации, приватности и доверия.

[Матрица паритета](docs/PARITY_MATRIX.md) содержит список всех этапов
трёхклиентной разработки.


## R25 — управление формой регистрации и входа

SessionViewModel хранит временную AuthFormDraft только в памяти (не сериализуется), сохраняет её при обычной SwiftUI recreation и ошибке, очищает пароль при смене режима/успешной сессии. Generation/cancellation + authoritative 422 исключают stale registration policy; старый сервер остаётся unknown. Deadline systemUptime и сам guard submit защищены от wall clock/задержки UI; целые seconds или canonical IMF-fixdate GMT, malformed/overflow >2^31−1 ms fallback2, прошедшая дата0; только ручное действие. Unicode scalars 8–128, byte compatibility72/NUL, confirmation — точные UTF8 bytes. Реальный REST adapter/URLProtocol + SessionViewModel tests, production SecureStore default неизменен; simulator не равен физическому устройству. Слияние после backend/Web #188 и Android #102, только по решению владельца.
