# @teamons/chat-react-native

```sh
git clone https://github.com/teamonshq/chat-sdk.git
npm install ./chat-sdk/react-native react-native-webview @react-native-async-storage/async-storage
```

```tsx
import { TeamOnsChat } from '@teamons/chat-react-native';

TeamOnsChat.configure({ projectKey: 'pk_...' });                       // once, at startup
TeamOnsChat.setUser({ userId, userHash, name, email });                // after login (userHash from your server)
<TeamOnsChat.ChatView style={{ flex: 1 }} />                           // the chat screen
TeamOnsChat.onUnreadChange((n) => setBadge(n));                        // unread badge
TeamOnsChat.registerPushToken(fcmOrApnsToken);                         // after the chat was opened once
TeamOnsChat.reset();                                                   // on logout
```
