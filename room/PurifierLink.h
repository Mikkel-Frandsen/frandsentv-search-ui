#pragma once

#include "PhilipsAccount.h"

#include <QTimer>
#include <QWebSocket>

// Controls a Philips AC0650 through the message service that Philips' app uses, because the purifier
// doesn't answer on the local network. The night app's PhilipsPurifier.swift in C++.
class PurifierLink : public QObject
{
    Q_OBJECT

public:
    enum Mode { Unknown, Off, Sleep, Medium, Turbo, Other };    // Other: on, in a mode that isn't offered here

    PurifierLink(PhilipsAccount *account, const QString &purifierId, const QUrl &server, QObject *parent = nullptr);

    bool busy() const { return m_opening || m_wanted != Unknown; }
    QString error() const { return m_error; }
    Mode mode() const { return m_wanted != Unknown ? m_wanted : m_mode; }

    void open();
    void set(Mode mode);                                // the newest call wins
    void release();                                     // disconnect, after what's under way

    static QString clientId(const QString &userId, const QString &purifierId);

signals:
    void changed();

private:
    void connectSocket(const QString &signature);
    void received(const QByteArray &data);
    void readStatus(const QJsonObject &message);
    void tick();
    void requestStatus();
    void sendWanted();
    void command(const QString &name, const QString &port, const QJsonObject &properties);
    void publish(const QString &topic, const QJsonObject &message);
    void finishWanted();
    void fail(const QString &error);
    void closeSocket();

    PhilipsAccount *m_account;
    const QString m_id;                                 // without "da-"
    const QUrl m_server;
    QWebSocket m_socket;
    QByteArray m_buffer;
    QTimer m_tick;                                      // asks again, sends again, gives up
    QTimer m_ping;
    QTimer m_openLimit;
    bool m_opening = false;
    bool m_ready = false;
    bool m_released = false;
    int m_ticks = 0;
    std::optional<bool> m_isOn;
    std::optional<int> m_modeNumber;
    Mode m_mode = Unknown;
    Mode m_wanted = Unknown;
    QString m_error;
};
