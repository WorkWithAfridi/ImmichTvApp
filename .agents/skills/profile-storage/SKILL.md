---
name: profile-storage
description: Use when changing saved profiles, profile PINs, authentication persistence, session restore, or storage migrations.
---

# Profile and Secret Storage

1. Keep non-secret profile metadata in `SharedPreferences` and secrets behind
   `PlatformProfileStorage` / platform secure storage.
2. Never add raw passwords, API keys, Immich tokens, pairing tokens, or BLE
   session values to preferences, logs, analytics, or navigation URLs.
3. Preserve profile ordering and `lastUsedAt` semantics.
4. Treat secure-storage failures explicitly; do not silently downgrade a secret
   to plain storage.
5. If serialized profile fields change, provide a compatible default or an
   explicit migration and cover both old and new data with tests.
