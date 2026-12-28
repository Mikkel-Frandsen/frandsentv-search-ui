#pragma once

#include <QDBusConnection>
#include <QDBusMetaType>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusVariant>
#include <QMap>
#include <QVariantMap>
#include <functional>

// The little of BlueZ (Linux's Bluetooth service) that the lights need. BlueZ is reached over
// D-Bus: https://github.com/bluez/bluez/tree/master/doc
using BluezInterfaces = QMap<QString, QVariantMap>;                 // interface -> properties
using BluezObjects = QMap<QDBusObjectPath, BluezInterfaces>;        // everything BlueZ knows
Q_DECLARE_METATYPE(BluezInterfaces)
Q_DECLARE_METATYPE(BluezObjects)

namespace Bluez {

inline const QString service = QStringLiteral("org.bluez");
inline const QString adapterInterface = QStringLiteral("org.bluez.Adapter1");
inline const QString deviceInterface = QStringLiteral("org.bluez.Device1");
inline const QString characteristicInterface = QStringLiteral("org.bluez.GattCharacteristic1");

inline void registerTypes()
{
    qDBusRegisterMetaType<BluezInterfaces>();
    qDBusRegisterMetaType<BluezObjects>();
}

// Calls a method without blocking. `done` isn't called if `owner` is gone by then.
inline void call(const QDBusConnection &bus, QObject *owner, const QString &path, const QString &interface,
                 const QString &method, const QVariantList &arguments, int timeoutMs,
                 std::function<void(const QDBusMessage &)> done)
{
    QDBusMessage message = QDBusMessage::createMethodCall(service, path, interface, method);
    message.setArguments(arguments);
    auto *watcher = new QDBusPendingCallWatcher(bus.asyncCall(message, timeoutMs), owner);
    QObject::connect(watcher, &QDBusPendingCallWatcher::finished, owner, [watcher, done] {
        watcher->deleteLater();
        done(watcher->reply());
    });
}

inline void objects(const QDBusConnection &bus, QObject *owner, std::function<void(const BluezObjects &)> done)
{
    call(bus, owner, QStringLiteral("/"), QStringLiteral("org.freedesktop.DBus.ObjectManager"),
         QStringLiteral("GetManagedObjects"), {}, 5000, [done](const QDBusMessage &reply) {
        const QDBusPendingReply<BluezObjects> objects = reply;
        done(objects.isError() ? BluezObjects() : objects.value());
    });
}

inline bool failed(const QDBusMessage &reply) { return reply.type() == QDBusMessage::ErrorMessage; }

inline QString reason(const QDBusMessage &reply)
{
    return reply.errorMessage().isEmpty() ? reply.errorName() : reply.errorMessage();
}

// Empty if there is a Bluetooth adapter and it is on. `path` gets its object path.
inline QString adapterProblem(const BluezObjects &objects, QString *path = nullptr)
{
    bool any = false;
    for (auto it = objects.begin(); it != objects.end(); ++it) {
        const auto adapter = it->constFind(adapterInterface);
        if (adapter == it->constEnd())
            continue;
        any = true;
        if (!adapter->value(QStringLiteral("Powered")).toBool())
            continue;
        if (path)
            *path = it.key().path();
        return {};
    }
    return any ? QStringLiteral("Bluetooth is off on this computer.")
               : QStringLiteral("This computer has no Bluetooth, or its Bluetooth service isn't running.");
}

} // namespace Bluez
