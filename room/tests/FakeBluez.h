#pragma once

#include "Bluez.h"
#include "HueLight.h"

#include <QDBusConnection>
#include <QDBusPendingCallWatcher>
#include <QDBusVirtualObject>
#include <QTimer>

// BlueZ with one adapter and one Hue light, on whichever bus it is given
class FakeBluez : public QDBusVirtualObject
{
    Q_OBJECT

public:
    const QString adapter = "/org/bluez/hci0";
    const QString device = adapter + "/dev_AA";
    const QString address = "AA:BB:CC:DD:EE:FF";

    bool powered = true, paired = true, connected = false, resolved = false, inReach = true;
    bool discoverable = true, hasCombined = true, agentAsked = false, dropNextWrite = false;
    int writeDelay = 0, connects = 0;
    char power = 0, brightness = char(254);
    QStringList log;                                // "power 0", "combined 010101020119"

    explicit FakeBluez(QDBusConnection bus) : m_bus(bus)
    {
        Bluez::registerTypes();
        m_bus.registerVirtualObject("/", this, QDBusConnection::SubPath);
        m_bus.registerService("org.bluez");
    }
    QString introspect(const QString &) const override { return {}; }

    bool handleMessage(const QDBusMessage &m, const QDBusConnection &bus) override
    {
        auto reply = [&](const QVariantList &values = {}) { bus.send(m.createReply(values)); return true; };
        auto refuse = [&](const QString &name) { bus.send(m.createErrorReply("org.bluez.Error." + name, name)); return true; };
        const QString member = m.member();

        if (member == "GetManagedObjects")
            return reply({QVariant::fromValue(objects())});
        if (member == "StartDiscovery") { discovering = true; return reply(); }
        if (member == "StopDiscovery") { discovering = false; return reply(); }
        if (member == "RegisterAgent") {
            agentPath = m.arguments().at(0).value<QDBusObjectPath>().path();
            return reply();
        }
        if (member == "Connect") {
            ++connects;
            if (!inReach) return refuse("Failed");
            connected = true;
            QTimer::singleShot(100, this, [this] { resolved = connected; });
            return reply();
        }
        if (member == "Disconnect") { connected = resolved = false; return reply(); }
        if (member == "Pair") {
            if (!discoverable) return refuse("AuthenticationFailed");
            // Pairs only when the agent says yes, as the real one does
            QDBusMessage ask = QDBusMessage::createMethodCall(m.service(), agentPath, "org.bluez.Agent1", "RequestConfirmation");
            ask.setArguments({QVariant::fromValue(QDBusObjectPath(device)), 123456u});
            m.setDelayedReply(true);
            auto *answer = new QDBusPendingCallWatcher(bus.asyncCall(ask), this);
            connect(answer, &QDBusPendingCallWatcher::finished, this, [=, this] {
                agentAsked = !answer->isError();
                paired = agentAsked;
                bus.send(agentAsked ? m.createReply() : m.createErrorReply("org.bluez.Error.AuthenticationFailed", "no agent"));
            });
            return true;
        }
        if (member == "ReadValue") {
            if (!connected || !paired) return refuse("NotPermitted");
            return reply({QByteArray(1, m.path().endsWith("power") ? power : brightness)});
        }
        if (member == "WriteValue") {
            if (dropNextWrite) { dropNextWrite = connected = resolved = false; return refuse("NotConnected"); }
            if (!connected || !paired) return refuse("NotPermitted");
            const QByteArray bytes = m.arguments().at(0).toByteArray();
            log << m.path().section('/', -1) + ' ' + bytes.toHex();
            if (m.path().endsWith("power")) power = bytes[0];
            else if (m.path().endsWith("brightness")) brightness = bytes[0];
            else { power = bytes[2]; brightness = bytes[5]; }
            m.setDelayedReply(true);
            QTimer::singleShot(writeDelay, this, [=] { bus.send(m.createReply()); });
            return true;
        }
        return reply();                             // SetDiscoveryFilter, Set, UnregisterAgent
    }

private:
    BluezObjects objects() const
    {
        BluezObjects all;
        all[QDBusObjectPath(adapter)][Bluez::adapterInterface] = {{"Powered", powered}};
        if (!paired && !discovering && !connected)
            return all;
        QVariantMap &light = all[QDBusObjectPath(device)][Bluez::deviceInterface];
        light = {{"Address", address}, {"Alias", "Hue strip"}, {"Paired", paired}, {"Connected", connected},
                 {"ServicesResolved", resolved}, {"UUIDs", QStringList{Hue::configService}}, {"RSSI", -50}};
        if (resolved) {
            QMap<QString, QString> controls{{"power", Hue::power}, {"brightness", Hue::brightness}};
            if (hasCombined) controls["combined"] = Hue::combined;
            for (auto it = controls.begin(); it != controls.end(); ++it)
                all[QDBusObjectPath(device + "/service1/" + it.key())][Bluez::characteristicInterface] = {{"UUID", it.value()}};
        }
        return all;
    }

    QDBusConnection m_bus;
    QString agentPath;
    bool discovering = false;
};
