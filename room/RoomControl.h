#pragma once

#include "HueFinder.h"
#include "HueLight.h"
#include "PhilipsAccount.h"
#include "PurifierLink.h"

#include <QVariantMap>

// Lights and air purifier, for components/RoomPanel.qml. Main.qml finds it as "roomControl":
//
//   RoomControl roomControl;
//   engine.rootContext()->setContextProperty("roomControl", &roomControl);
//
// Everything is asynchronous. A method returns at once, and the properties change as things happen.
class RoomControl : public QObject
{
    Q_OBJECT
    // [{ address, name, known, on, percent, busy, error }]
    Q_PROPERTY(QVariantList lights READ lights NOTIFY lightsChanged)
    // { searching, pairing (address or ""), error, found: [{ address, name }] }
    Q_PROPERTY(QVariantMap finder READ finder NOTIFY finderChanged)
    // { available, added, name, mode ("" | "off" | "sleep" | "medium" | "turbo" | "other"), busy, error,
    //   signIn ("" | "sending" | "code" | "checking"), signInError, idsFile }
    Q_PROPERTY(QVariantMap purifier READ purifier NOTIFY purifierChanged)

public:
    // The arguments are for the tests: other folders and servers than the real ones
    explicit RoomControl(QObject *parent = nullptr);
    RoomControl(const QString &folder, const QDBusConnection &bus, const PhilipsAccount::Servers &servers,
                QObject *parent = nullptr);

    QVariantList lights() const;
    QVariantMap finder() const;
    QVariantMap purifier() const;

    // The panel is showing: connect and read the state. close() lets go again, so the phone can
    // reach the light, but finishes what was asked for first.
    Q_INVOKABLE void open();
    Q_INVOKABLE void close();

    Q_INVOKABLE void setLight(const QString &address, bool on, int percent);    // percent 1..100
    Q_INVOKABLE void findLights();
    Q_INVOKABLE void stopFinding();
    Q_INVOKABLE void addLight(const QString &address);                          // one of finder.found
    Q_INVOKABLE void removeLight(const QString &address);

    Q_INVOKABLE void setPurifier(const QString &mode);                          // "off", "sleep", "medium", "turbo"
    Q_INVOKABLE void sendCode(const QString &email);
    Q_INVOKABLE void signIn(const QString &code);
    Q_INVOKABLE void cancelSignIn();
    Q_INVOKABLE void removePurifier();

signals:
    void lightsChanged();
    void finderChanged();
    void purifierChanged();

private:
    QString idsFile() const { return m_folder + "/philips-ids"; }
    QString settingsFile() const { return m_folder + "/room.json"; }
    void load();
    void save();
    HueLight *light(const QString &address) const;
    HueLight *makeLight(const QString &address, const QString &name);
    void makePurifier();

    const QString m_folder;
    QDBusConnection m_bus;
    const PhilipsAccount::Servers m_servers;
    HueFinder m_finder;
    QList<HueLight *> m_lights;
    PhilipsAccount *m_account = nullptr;            // null without the IDs
    PurifierLink *m_purifier = nullptr;             // null until one is added
    QString m_purifierId;
    QString m_purifierName;
    QString m_signIn;
    QString m_signInError;
    int m_signInRound = 0;                          // answers from a cancelled sign-in are ignored
    bool m_open = false;
};
