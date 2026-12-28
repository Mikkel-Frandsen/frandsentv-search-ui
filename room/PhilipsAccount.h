#pragma once

#include <QDateTime>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QObject>
#include <functional>
#include <optional>

// Signs in to Philips' cloud and keeps the session fresh. Philips doesn't document any of this: it is
// the night app's PhilipsAccount.swift in C++, which follows
// https://github.com/ShorMeneses/philips-airplus-homeassistant and
// https://github.com/Micheledipaola/homebridge-philips-airplus
class PhilipsAccount : public QObject
{
    Q_OBJECT

public:
    // The IDs that Philips' own apps sign in with. Not in the code on purpose: they are read from a
    // file outside the repository, as "tenant,Air+ client,HomeID client".
    struct Ids {
        QString tenant, airPlus, homeId;
        static std::optional<Ids> parse(const QString &text);
    };
    struct Session {
        QString accessToken, refreshToken, clientId, userId;
        QDateTime expires;
        bool isValid() const { return !refreshToken.isEmpty(); }
        QJsonObject toJson() const;
        static Session fromJson(const QJsonObject &json);
    };
    struct Purifier { QString id, name; };
    struct Servers {                                // replaced in the tests
        QString login = QStringLiteral("https://cdc.accounts.home.id");
        QString api = QStringLiteral("https://prod.eu-da.iot.versuni.com/api/da/user/self");
        QString messages = QStringLiteral("wss://ats.prod.eu-da.iot.versuni.com/mqtt");
    };

    PhilipsAccount(const Ids &ids, const Servers &servers, QObject *parent = nullptr);

    const Session &session() const { return m_session; }
    void setSession(const Session &session) { m_session = session; }

    // In all of these, an empty error means it worked
    void sendCode(const QString &email, std::function<void(QString error)> done);
    void signIn(const QString &code, std::function<void(QString error, QList<Purifier>)> done);
    // Renews the session if needed, then gets the signature that the message service wants
    void access(std::function<void(QString error, QString signature)> done);

signals:
    void sessionChanged();                          // save it: the old refresh token may stop working

private:
    struct App { QString clientId, redirect, scopes; };
    using Fields = QList<QPair<QString, QString>>;
    using Answer = std::function<void(QString error, QJsonObject)>;
    using Redirect = std::function<void(QString error, QHash<QString, QString>)>;

    void tryApp(int index, const QString &login, const QString &lastError,
                std::function<void(QString, QList<Purifier>)> done);
    void authorize(const App &app, const QString &login, std::function<void(QString, Session)> done);
    void form(const QString &url, const Fields &fields, const QString &step, Answer done);
    void get(const QString &path, const QString &accessToken, const QString &step, Answer done);
    void redirect(const QString &url, const Fields &fields, const QString &step, Redirect done);
    QString issuer() const;
    QList<App> apps() const;

    const Ids m_ids;
    const Servers m_servers;
    std::unique_ptr<QNetworkAccessManager> m_web;   // new for each sign-in, so cookies start empty
    Session m_session;
    QString m_email;
    QString m_codeToken;
};
