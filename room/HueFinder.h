#pragma once

#include <QDBusAbstractAdaptor>
#include <QDBusConnection>
#include <QDBusObjectPath>
#include <QObject>
#include <QTimer>
#include <QVariantList>

// Finds Hue lights nearby and pairs with one. After that, HueLight can control it.
class HueFinder : public QObject
{
    Q_OBJECT

public:
    explicit HueFinder(const QDBusConnection &bus, QObject *parent = nullptr);

    bool searching() const { return m_searching; }
    QString pairing() const { return m_pairing; }   // address of the light being paired, or empty
    QString error() const { return m_error; }
    QVariantList found() const { return m_found; }  // [{ address, name }]

    void start();
    void stop();
    void pair(const QString &address);

signals:
    void changed();
    void paired(const QString &address, const QString &name);

private:
    void look();
    void setTrusted(const QString &path);
    void finish(const QString &error);

    QDBusConnection m_bus;
    QTimer m_poll;
    QString m_adapter;
    QHash<QString, QString> m_paths;                // address -> D-Bus object
    QVariantList m_found;
    QString m_pairing;
    QString m_error;
    bool m_searching = false;
};

// Answers BlueZ's "do you really want to pair?". HueBLE found that Hue lights don't pair on Linux
// without it: https://github.com/flip-dots/HueBLE/pull/8
class PairingAgent : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.bluez.Agent1")

public:
    explicit PairingAgent(HueFinder *finder) : QDBusAbstractAdaptor(finder) {}

public slots:
    void RequestConfirmation(const QDBusObjectPath &, uint) {}
    void RequestAuthorization(const QDBusObjectPath &) {}
    void AuthorizeService(const QDBusObjectPath &, const QString &) {}
    void Cancel() {}
    void Release() {}
};
