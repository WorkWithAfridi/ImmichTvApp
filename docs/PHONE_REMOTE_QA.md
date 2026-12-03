# Phone Remote Device QA

Use this checklist with a physical Android phone or iPhone and a BLE-capable
Android TV. The app should be foregrounded on both devices during this preview.

## Install and open

1. Install a current debug or release build of Immich TV on the phone and TV.
2. On the phone, choose **Remote** from the TV / Remote switch. This should be
   available at onboarding and profile selection, before signing in.
3. On the TV, open **Phone remote** from Settings.

## TV Server (Wi-Fi)

1. Choose **TV Server** on the TV and keep the QR visible.
2. On the phone, allow camera access, scan the QR, and allow local-network
   access if the operating system asks.
3. Confirm the remote connects, then try all four directions, **OK**, Back,
   text entry, and playback controls.
4. Focus a text field on the TV. Confirm the phone shows its text controls only
   while the field remains focused. Move focus away and confirm they disappear.
5. Disconnect from the phone, then reconnect by scanning the TV QR again.

Both devices need a network path to each other. Guest Wi-Fi isolation can block
this even when both devices show the same Wi-Fi name.

## Bluetooth (BLE GATT)

1. Choose **Bluetooth** on the TV and keep the QR visible.
2. On the phone, scan the QR and allow Bluetooth / nearby-device access.
3. Confirm it finds the TV, connects, and sends direction, OK, Back, and text
   commands. Wi-Fi may be disabled for this check.
4. Focus and unfocus a TV text field and confirm the phone text controls follow
   the focus state.
5. Turn Bluetooth off or deny permission, then confirm the phone shows a clear
   recovery message. Turn Bluetooth back on or grant permission and retry.
6. Stop the TV pairing screen and confirm the phone reports the connection has
   ended. Start it again and verify that a fresh QR reconnects.

BLE advertising is optional hardware support on Android TV. If the TV reports
Bluetooth unavailable, use **TV Server**. BLE and Wi-Fi remote sessions are
foreground-only and should be disconnected when finished.

## Record

| Phone | TV | Transport | QR / permission | D-pad + OK | Text focus | Reconnect / fallback |
|---|---|---|---|---|---|---|
|  |  |  |  |  |  |  |

