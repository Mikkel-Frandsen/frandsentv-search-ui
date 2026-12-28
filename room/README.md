# Lights and air purifier

The C++ behind the bulb in the top bar (`components/RoomPanel.qml`). QML can't use Bluetooth or
Philips' cloud, so this small library does. It is the [night app](https://github.com/Mikkel-Frandsen/night-app)'s
light and purifier control, rewritten for Linux.

- **Hue lights** over Bluetooth, through BlueZ. No Hue Bridge.
- **Philips AC0650 air purifier** through Philips' cloud, because it doesn't answer on the local network.

## What the TV computer needs

Bluetooth within reach of the light, and Qt 6.7 or newer (Debian 13 has 6.8, Debian 12 is too old).

```sh
# Debian
sudo apt install bluez qt6-base-dev qt6-websockets-dev
# Arch
sudo pacman -Syu bluez bluez-utils qt6-websockets

sudo systemctl enable --now bluetooth
bluetoothctl list        # should print a controller
```

## Try it without the app

On Debian, the demo also needs:

```sh
sudo apt install build-essential cmake ninja-build qt6-declarative-dev qml6-module-qtquick \
    qml6-module-qtquick-controls qml6-module-qtquick-layouts qml6-module-qtquick-templates \
    qml6-module-qtquick-window qml6-module-qtquick-effects qml6-module-qtcore \
    qml6-module-qtqml-workerscript
```

From the repository's folder, with the demo from [mock/README.md](../mock/README.md):

```sh
cmake -S mock -B build -G Ninja
cmake --build build
./build/search-demo --app --room
```

Go to the bulb at the right end of the top bar. Lights and the sign-in are saved in
`~/.config/frandsentv-room/`, which the real app uses too, so you only add them once.

## Add it to the app

In `CMakeLists.txt`, with your own target's name:

```cmake
add_subdirectory(room)
target_link_libraries(YourApp PRIVATE frandsentv-room)
```

In `main.cpp`, before the QML is loaded:

```cpp
#include "RoomControl.h"

RoomControl roomControl;       // above the engine, so it outlives it
engine.rootContext()->setContextProperty("roomControl", &roomControl);
```

Without these lines the app works as before and shows no bulb. If your build lists its QML files,
add `components/RoomPanel.qml` and `icons/BulbIcon.qml`.

## Add a light

1. Turn the light on.
2. In the Hue app, open **Settings > Voice Assistants > Amazon Alexa** and tap **Make Discoverable**. Then close the Hue app.
3. On the TV, open the bulb, pick **Add a light** and choose it.

## Add the purifier

It needs the IDs that Philips' own app signs in with. They are not in this repository on purpose.
Save the same line as the night app's `PHILIPS_IDS` secret (tenant, Air+ client and HomeID client,
with commas between) in `~/.config/frandsentv-room/philips-ids`, and restart the app. Then pick
**Add the air purifier**, type your Philips account's email, and the code they send.

If the account has several devices, the first one is used.

`room.json` in the same folder then holds your Philips sign-in. Only your user can read it, but it
isn't encrypted.

## Known risks

Philips documents neither the lights' Bluetooth protocol nor the cloud. An update could break either.

## Tests

Against a fake light and fake Philips servers. They need `dbus-run-session`, which comes with D-Bus.

```sh
cmake -S room -B build-room -G Ninja
cmake --build build-room
ctest --test-dir build-room --output-on-failure
```
