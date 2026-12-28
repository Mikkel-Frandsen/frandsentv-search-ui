#include "HueLight.h"

#include "Bluez.h"

#include <QTimer>

QByteArray Hue::onPacket(int percent)
{
    return QByteArray("\x01\x01\x01\x02\x01", 5) + brightnessByte(percent);
}

char Hue::brightnessByte(int percent) { return char(qBound(1, qRound(percent * 2.54), 254)); }

int Hue::percent(uchar brightness) { return qBound(1, qRound(brightness / 2.54), 100); }

HueLight::HueLight(const QDBusConnection &bus, const QString &address, const QString &name, QObject *parent)
    : QObject(parent), m_bus(bus), m_address(address), m_name(name)
{
    Bluez::registerTypes();
}

void HueLight::open()
{
    m_released = false;
    if (busy())
        return;
    m_error.clear();
    if (!m_open)
        connectDevice();
    emit changed();
}

void HueLight::set(bool on, int percent)
{
    m_released = false;
    m_wanted = Target{on, qBound(1, percent, 100)};
    if (!busy()) {
        m_error.clear();
        m_retried = false;
        proceed();
    }
    emit changed();
}

void HueLight::release()
{
    m_released = true;
    if (!busy())
        disconnectDevice();
}

// Takes the next step once nothing is under way
void HueLight::proceed()
{
    m_step = Step::Idle;
    if (m_wanted) {
        if (m_open)
            write();
        else
            connectDevice();
    } else if (m_released) {
        disconnectDevice();
    }
    emit changed();
}

void HueLight::connectDevice()
{
    m_step = Step::Connecting;
    Bluez::objects(m_bus, this, [this](const BluezObjects &objects) {
        const QString problem = Bluez::adapterProblem(objects);
        if (!problem.isEmpty())
            return fail(problem);
        m_path.clear();
        bool paired = false;
        for (auto it = objects.begin(); it != objects.end(); ++it) {
            const QVariantMap device = it->value(Bluez::deviceInterface);
            if (device.value("Address").toString() != m_address)
                continue;
            m_path = it.key().path();
            paired = device.value("Paired").toBool();
        }
        if (!paired)
            return fail(tr("This computer is no longer paired with the light. Remove it and add it again."));

        Bluez::call(m_bus, this, m_path, Bluez::deviceInterface, "Connect", {}, 25000, [this](const QDBusMessage &reply) {
            if (Bluez::failed(reply))
                return fail(tr("Can't reach the light. Check that it has power and is nearby, and that no other "
                               "app is connected to it. (%1)").arg(Bluez::reason(reply)));
            waitForServices(40);
        });
    });
}

// BlueZ lists a light's controls a moment after connecting
void HueLight::waitForServices(int triesLeft)
{
    Bluez::objects(m_bus, this, [this, triesLeft](const BluezObjects &objects) {
        const QVariantMap device = objects.value(QDBusObjectPath(m_path)).value(Bluez::deviceInterface);
        if (device.value("ServicesResolved").toBool()) {
            m_controls.clear();
            for (auto it = objects.begin(); it != objects.end(); ++it) {
                const QString uuid = it->value(Bluez::characteristicInterface).value("UUID").toString().toLower();
                if (!uuid.isEmpty() && it.key().path().startsWith(m_path + '/'))
                    m_controls.insert(uuid, it.key().path());
            }
            if (!m_controls.contains(Hue::power))
                return fail(tr("The light is connected, but it has no Hue controls."));
            return readState();
        }
        if (triesLeft == 0)
            return fail(tr("The light connected but didn't answer. Try again."));
        QTimer::singleShot(250, this, [this, triesLeft] { waitForServices(triesLeft - 1); });
    });
}

void HueLight::readState()
{
    read(Hue::power, [this](const QDBusMessage &power) {
        if (Bluez::failed(power))
            return fail(tr("The light refused. Remove it and add it again. (%1)").arg(Bluez::reason(power)));
        m_on = power.arguments().value(0).toByteArray().startsWith('\x01');
        read(Hue::brightness, [this](const QDBusMessage &brightness) {
            const QByteArray bytes = brightness.arguments().value(0).toByteArray();
            if (!bytes.isEmpty())           // plugs have no brightness
                m_percent = Hue::percent(uchar(bytes[0]));
            m_known = true;
            m_open = true;
            proceed();
        });
    });
}

void HueLight::write()
{
    m_step = Step::Writing;
    const Target target = *m_wanted;
    if (target.on && m_controls.contains(Hue::combined)) {
        write(Hue::combined, Hue::onPacket(target.percent), [this, target](const QDBusMessage &reply) {
            if (Bluez::failed(reply))
                return writeOneByOne(target);
            written(target);
        });
    } else {
        writeOneByOne(target);
    }
}

void HueLight::writeOneByOne(Target target)
{
    write(Hue::power, QByteArray(1, target.on ? '\x01' : '\x00'), [this, target](const QDBusMessage &reply) {
        if (Bluez::failed(reply))
            return writeFailed(reply);
        if (!target.on || !m_controls.contains(Hue::brightness))
            return written(target);
        write(Hue::brightness, QByteArray(1, Hue::brightnessByte(target.percent)), [this, target](const QDBusMessage &reply) {
            if (Bluez::failed(reply))
                return writeFailed(reply);
            written(target);
        });
    });
}

void HueLight::written(Target target)
{
    m_on = target.on;
    if (target.on)
        m_percent = target.percent;
    m_known = true;
    m_retried = false;
    if (m_wanted == target)
        m_wanted.reset();
    proceed();                              // writes again if it was changed meanwhile
}

// The connection may have been lost since the last change, so connect again once
void HueLight::writeFailed(const QDBusMessage &reply)
{
    m_open = false;
    if (m_retried)
        return fail(tr("The light stopped responding. (%1)").arg(Bluez::reason(reply)));
    m_retried = true;
    connectDevice();
}

void HueLight::fail(const QString &error)
{
    m_step = Step::Idle;
    m_open = false;
    m_known = false;
    m_wanted.reset();
    m_error = error;
    disconnectDevice();
    emit changed();
}

void HueLight::read(const QString &uuid, std::function<void(const QDBusMessage &)> done)
{
    Bluez::call(m_bus, this, m_controls.value(uuid), Bluez::characteristicInterface, "ReadValue",
                {QVariantMap()}, 10000, done);
}

void HueLight::write(const QString &uuid, const QByteArray &bytes, std::function<void(const QDBusMessage &)> done)
{
    Bluez::call(m_bus, this, m_controls.value(uuid), Bluez::characteristicInterface, "WriteValue",
                {bytes, QVariantMap{{"type", "request"}}}, 10000, done);
}

void HueLight::disconnectDevice()
{
    m_open = false;
    if (!m_path.isEmpty())
        Bluez::call(m_bus, this, m_path, Bluez::deviceInterface, "Disconnect", {}, 5000, [](const QDBusMessage &) {});
}
