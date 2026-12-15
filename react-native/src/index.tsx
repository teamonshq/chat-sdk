import React, { useEffect, useMemo, useState } from 'react';
import { ActivityIndicator, StyleProp, View, ViewStyle, Platform } from 'react-native';
import { WebView } from 'react-native-webview';
import AsyncStorage from '@react-native-async-storage/async-storage';

const HOST = 'https://chat.teamons.com';
const VID_KEY = 'teamons_visitor_id';

export type User = { userId?: string; userHash?: string; name?: string; email?: string; phone?: string };

let projectKey = '';
let user: User = {};
let visitorId = '';
const unreadListeners = new Set<(n: number) => void>();
let unread = 0;

const newId = () => Array.from({ length: 28 }, () => Math.floor(Math.random() * 36).toString(36)).join('');

async function ensureVisitor() {
  if (visitorId) return visitorId;
  let v = await AsyncStorage.getItem(VID_KEY);
  if (!v) { v = newId(); await AsyncStorage.setItem(VID_KEY, v); }
  visitorId = v;
  return v;
}

/** Same calls as other chat SDKs: configure once, identify the user, show the chat, register the push token. */
export const TeamOnsChat = {
  configure(opts: { projectKey: string }) { projectKey = opts.projectKey; ensureVisitor(); },
  /** userHash must come from YOUR server: HMAC-SHA256(project secret, userId), hex. */
  setUser(u: User) { user = { ...u }; },
  async registerPushToken(token: string) { return pushToken(token, 'register'); },
  async unregisterPushToken(token: string) { return pushToken(token, 'unregister'); },
  /** Call on logout: forgets the user and starts a new anonymous visitor. */
  async reset() { user = {}; visitorId = ''; await AsyncStorage.removeItem(VID_KEY); await ensureVisitor(); setUnread(0); },
  onUnreadChange(cb: (n: number) => void) { unreadListeners.add(cb); cb(unread); return () => { unreadListeners.delete(cb); }; },
  get unreadCount() { return unread; },
  ChatView,
};

function setUnread(n: number) { unread = n; unreadListeners.forEach((f) => f(n)); }

async function pushToken(token: string, action: 'register' | 'unregister') {
  if (!projectKey) throw new Error('Call TeamOnsChat.configure first');
  const r = await fetch(`${HOST}/api/widget/device`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ projectKey, visitorId: await ensureVisitor(), userId: user.userId, userHash: user.userHash, pushToken: token, platform: Platform.OS, action }),
  });
  // 404 no_chat_yet: the customer has not opened the chat. Register again after the chat screen was shown once.
  return r.ok;
}

/** The chat screen. Put it in a screen of its own, or in a modal. */
export function ChatView({ style }: { style?: StyleProp<ViewStyle> }) {
  const [vid, setVid] = useState('');
  useEffect(() => { ensureVisitor().then(setVid); }, []);
  const uri = useMemo(() => {
    if (!vid || !projectKey) return '';
    const q = new URLSearchParams({ project: projectKey, platform: Platform.OS, visitor_id: vid });
    (['userId', 'userHash', 'name', 'email', 'phone'] as const).forEach((k) => { const v = user[k]; if (v) q.set(k === 'userId' ? 'user_id' : k === 'userHash' ? 'user_hash' : k, v); });
    return `${HOST}/embed.html?${q.toString()}`;
  }, [vid]);
  if (!uri) return <View style={[{ flex: 1, alignItems: 'center', justifyContent: 'center' }, style]}><ActivityIndicator /></View>;
  return (
    <WebView
      style={[{ flex: 1, backgroundColor: 'transparent' }, style]}
      source={{ uri }}
      originWhitelist={[HOST]}
      javaScriptEnabled
      domStorageEnabled
      allowsInlineMediaPlayback
      mediaPlaybackRequiresUserAction={false}
      mediaCapturePermissionGrantType="grant"
      onMessage={(e) => { try { const m = JSON.parse(e.nativeEvent.data); if (m.type === 'unread') setUnread(m.count | 0); } catch { /* ignore */ } }}
      startInLoadingState
    />
  );
}
