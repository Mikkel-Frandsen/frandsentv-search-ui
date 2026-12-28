#pragma once

#include <QDBusConnection>
#include <QHash>
#include <QObject>
#include <optional>

class QDBusMessage;

// The parts of the Hue Bluetooth protocol that are used. Philips doesn't document it. Same source as
// the night app (NightApp/HueBluetooth.swift): https://github.com/flip-dots/HueBLE
namespace Hue {
inline const QString configService = QStringLiteral("0000fe0f-0000-1000-8000-00805f9b34fb");
inline const QString lightService = QStringLiteral("932c32bd-0000-47a2-835a-a8d455b859dd");
inline const QString power = QStringLiteral("932c32bd-0002-47a2-835a-a8d455b859dd");        // 1 on, 0 off
inline const QString brightness = QStringLiteral("932c32bd-0003-47a2-835a-a8d455b859dd");   // 1..254
inline const QString combined = QStringLiteral("932c32bd-0007-47a2-835a-a8d455b859dd");     // several in one

// On and brightness in one write, so a light that was off doesn't flash at its old brightness
QByteArray onPacket(int percent);
char brightnessByte(int percent);
int percent(uchar brightness);
}

// One paired Hue light. Connects when first needed and stays connected until release(), because
// connecting takes seconds and the phone can't get in while this computer is connected.
class HueLight : public QObject
{
    Q_OBJECT

public:
    HueLight(const QDBusConnection &bus, const QString &address, const QString &name, QObject *parent = nullptr);

    QString address() const { return m_address; }
    QString name() const { return m_name; }
    QString error() const { return m_error; }
    bool busy() const { return m_step != Step::Idle; }
    bool known() const { return m_known; }          // on() and percent() came from the light
    // What the light is, or will be once the last change has reached it
    bool on() const { return m_wanted ? m_wanted->on : m_on; }
    int percent() const { return m_wanted ? m_wanted->percent : m_percent; }

    void open();                                    // connect and read the light's state
    void set(bool on, int percent);                 // the newest call wins
    void release();                                 // disconnect, after what's under way

signals:
    void changed();

private:
    enum class Step { Idle, Connecting, Writing };
    struct Target { bool on; int percent; bool operator==(const Target &) const = default; };

    void proceed();
    void connectDevice();
    void waitForServices(int triesLeft);
    void readState();
    void write();
    void writeOneByOne(Target target);
    void written(Target target);
    void writeFailed(const QDBusMessage &reply);
    void fail(const QString &error);
    void read(const QString &uuid, std::function<void(const QDBusMessage &)> done);
    void write(const QString &uuid, const QByteArray &bytes, std::function<void(const QDBusMessage &)> done);
    void disconnectDevice();

    QDBusConnection m_bus;
    const QString m_address;
    const QString m_name;
    QString m_error;
    QString m_path;                                 // the light's D-Bus object
    QHash<QString, QString> m_controls;             // UUID -> D-Bus object
    Step m_step = Step::Idle;
    bool m_open = false;                            // connected, with its controls looked up
    bool m_released = false;
    bool m_retried = false;
    bool m_known = false;
    bool m_on = false;
    int m_percent = 100;
    std::optional<Target> m_wanted;
};
