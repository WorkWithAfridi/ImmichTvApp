# Mobile Remote Device QA

Run with physical Android TV / Google TV, Android phone, and iPhone hardware.
Keep the app foregrounded on both devices; background remote sessions are not
implemented.

## Install and open

1. Install a current build on the TV and phone.
2. On Android/iOS phone, choose **Remote** from the TV / Remote switch. It
   should be available before Immich sign-in.
3. On the TV, open **Phone remote** in Settings and choose the connection mode.

## TV Server (Wi-Fi)

1. Choose **TV Server** on the TV and keep its QR visible.
2. Scan it from Remote mode in the phone app. Allow camera/local-network access
   if requested.
3. Confirm connection, then test Up/Down/Left/Right, **OK**, Back, and
   playback controls.
4. Focus a text field on TV. Confirm phone text controls appear; move focus away
   and confirm they disappear.
5. Disconnect and reconnect by scanning the TV QR again.
6. Repeat with a guest/client-isolated Wi-Fi network and verify the user gets a
   useful failure/fallback rather than a false connected state.

TV and phone need a network path to each other; a shared Wi-Fi name does not
prove that client isolation is disabled.

## Bluetooth (BLE GATT)

1. Choose **Bluetooth** on the TV and keep its QR visible.
2. Scan from the phone Remote mode and allow camera/Bluetooth permissions.
3. Confirm discovery, pairing, D-pad, OK, Back, and text commands. Disable Wi-Fi
   during this check if the lab setup permits it.
4. Focus/unfocus a TV text field and confirm phone text controls follow it.
5. Turn Bluetooth off, deny permission, or use a TV without BLE advertising;
   confirm the error is actionable and the TV Server option remains available.
6. Stop the TV session and confirm phone disconnect state. Start a fresh session
   and reconnect using the new QR.

BLE peripheral advertising is optional hardware support. If the TV does not
support hosting, use **TV Server**. Neither app-level transport encryption nor
background operation is implemented in this preview.

## Results

| Phone / OS | TV / Android version | Transport | Scan and permissions | D-pad / OK | Text focus | Disconnect / reconnect | Notes |
|---|---|---|---|---|---|---|---|
|  |  |  |  |  |  |  |  |
