#include "HueFinder.h"

#include "Bluez.h"
#include "HueLight.h"

namespace {
const QString agentPath = QStringLiteral("/frandsentv/pairing");
}

HueFinder::HueFinder(const QDBusConnection &bus, QObject *parent) : QObject(parent), m_bus(bus)
{
    Bluez::registerTypes();
    new PairingAgent(this);
    m_poll.setInterval(1000);
    connect(&m_poll, &QTimer::timeout, this, &HueFinder::look);
}

void HueFinder::start()
{
    if (m_searching || !m_pairing.isEmpty())
        return;
    m_searching = true;
    m_error.clear();
    m_found.clear();
    emit changed();
    Bluez::objects(m_bus, this, [this](const BluezObjects &objects) {
        if (!m_searching)
            return;
        const QString problem = Bluez::adapterProblem(objects, &m_adapter);
        if (!problem.isEmpty())
            return finish(problem);
        const QVariantMap filter{{"Transport", "le"}, {"UUIDs", QStringList{Hue::configService}}};
        Bluez::call(m_bus, this, m_adapter, Bluez::adapterInterface, "SetDiscoveryFilter", {filter}, 5000,
                    [this](const QDBusMessage &) {
            if (!m_searching)
                return;
            Bluez::call(m_bus, this, m_adapter, Bluez::adapterInterface, "StartDiscovery", {}, 5000,
                        [this](const QDBusMessage &reply) {
                if (Bluez::failed(reply) && reply.errorName() != "org.bluez.Error.InProgress")
                    return finish(tr("Can't search for lights. (%1)").arg(Bluez::reason(reply)));
                if (!m_searching)           // stopped while it was starting
                    return Bluez::call(m_bus, this, m_adapter, Bluez::adapterInterface, "StopDiscovery", {}, 5000,
                                       [](const QDBusMessage &) {});
                m_poll.start();
                look();
            });
        });
    });
}

void HueFinder::stop()
{
    if (!m_searching)
        return;
    const bool discovering = m_poll.isActive();
    m_searching = false;
    m_poll.stop();
    if (discovering)
        Bluez::call(m_bus, this, m_adapter, Bluez::adapterInterface, "StopDiscovery", {}, 5000, [](const QDBusMessage &) {});
    emit changed();
}

void HueFinder::look()
{
    Bluez::objects(m_bus, this, [this](const BluezObjects &objects) {
        if (!m_searching)
            return;
        QVariantList found;
        for (auto it = objects.begin(); it != objects.end(); ++it) {
            const QVariantMap device = it->value(Bluez::deviceInterface);
            const QStringList uuids = device.value("UUIDs").toStringList();
            if (!uuids.contains(Hue::configService) && !uuids.contains(Hue::lightService))
                continue;
            // RSSI is only there while the light is in reach. A paired light may not announce itself.
            if (!device.contains("RSSI") && !device.value("Paired").toBool())
                continue;
            const QString address = device.value("Address").toString();
            m_paths.insert(address, it.key().path());
            found.append(QVariantMap{{"address", address}, {"name", device.value("Alias", address)}});
        }
        if (found == m_found)
            return;
        m_found = found;
        emit changed();
    });
}

void HueFinder::pair(const QString &address)
{
    const QString path = m_paths.value(address);
    if (path.isEmpty() || !m_pairing.isEmpty())
        return;
    stop();
    m_pairing = address;
    m_error.clear();
    emit changed();

    Bluez::call(m_bus, this, path, Bluez::deviceInterface, "Connect", {}, 25000, [this, path](const QDBusMessage &reply) {
        if (Bluez::failed(reply))
            return finish(tr("Can't connect to the light. Stand closer and try again. (%1)").arg(Bluez::reason(reply)));
        m_bus.registerObject(agentPath, this, QDBusConnection::ExportAdaptors);
        Bluez::call(m_bus, this, "/org/bluez", "org.bluez.AgentManager1", "RegisterAgent",
                    {QVariant::fromValue(QDBusObjectPath(agentPath)), "KeyboardDisplay"}, 5000, [this, path](const QDBusMessage &) {
            Bluez::call(m_bus, this, path, Bluez::deviceInterface, "Pair", {}, 45000, [this, path](const QDBusMessage &reply) {
                Bluez::call(m_bus, this, "/org/bluez", "org.bluez.AgentManager1", "UnregisterAgent",
                            {QVariant::fromValue(QDBusObjectPath(agentPath))}, 5000, [](const QDBusMessage &) {});
                m_bus.unregisterObject(agentPath);
                if (Bluez::failed(reply) && reply.errorName() != "org.bluez.Error.AlreadyExists") {
                    Bluez::call(m_bus, this, path, Bluez::deviceInterface, "Disconnect", {}, 5000, [](const QDBusMessage &) {});
                    return finish(tr("The light refused to pair. Tap Make Discoverable in the Hue app, then try "
                                     "again right away. (%1)").arg(Bluez::reason(reply)));
                }
                setTrusted(path);
                finish({});
            });
        });
    });
}

void HueFinder::setTrusted(const QString &path)
{
    Bluez::call(m_bus, this, path, "org.freedesktop.DBus.Properties", "Set",
                {Bluez::deviceInterface, "Trusted", QVariant::fromValue(QDBusVariant(true))}, 5000,
                [](const QDBusMessage &) {});
}

// Ends the search or the pairing
void HueFinder::finish(const QString &error)
{
    const QString address = m_pairing;
    stop();
    m_searching = false;
    m_pairing.clear();
    m_error = error;
    emit changed();
    if (!error.isEmpty() || address.isEmpty())
        return;
    for (const QVariant &light : std::as_const(m_found))
        if (light.toMap().value("address") == address)
            emit paired(address, light.toMap().value("name").toString());
}
