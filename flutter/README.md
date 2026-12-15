# teamons_chat (Flutter)

```yaml
dependencies:
  teamons_chat:
    git:
      url: https://github.com/teamonshq/chat-sdk.git
      path: flutter
```

```dart
await TeamOnsChat.configure(projectKey: 'pk_...');
TeamOnsChat.setUser(userId: id, userHash: hashFromYourServer, name: n, email: e);
TeamOnsChat.open(context);                       // or put TeamOnsChatView() in your page
TeamOnsChat.unreadCount;                         // ValueNotifier<int>
await TeamOnsChat.registerPushToken(fcmToken);   // after the chat was opened once
await TeamOnsChat.reset();                       // on logout
```
