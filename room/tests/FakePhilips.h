#pragma once

#include "Mqtt.h"
#include "PhilipsAccount.h"

#include <QCryptographicHash>
#include <QTcpServer>
#include <QTcpSocket>
#include <QTimer>
#include <QUrlQuery>
#include <QWebSocket>
#include <QWebSocketServer>

// Philips' sign-in, account and message servers, as far as the reference projects describe them
class FakePhilips : public QObject
{
    Q_OBJECT

public:
    bool airPlusHasDevices = true, answers = true;
    int refreshes = 0, applyAfter = 0;              // ignores this many commands first
    bool on = false;
    int mode = 1;
    QStringList requests, commands;
    QString clientId;
    QWebSocket *client = nullptr;

    FakePhilips()
    {
        m_http.listen(QHostAddress::LocalHost);
        m_ws.setSupportedSubprotocols({"mqtt"});
        m_ws.listen(QHostAddress::LocalHost);
        connect(&m_http, &QTcpServer::newConnection, this, [this] {
            QTcpSocket *socket = m_http.nextPendingConnection();
            connect(socket, &QTcpSocket::readyRead, this, [this, socket] { read(socket); });
        });
        connect(&m_ws, &QWebSocketServer::newConnection, this, [this] {
            client = m_ws.nextPendingConnection();
            const QNetworkRequest request = client->request();
            if (request.rawHeader("x-amz-customauthorizer-signature") != "signed"
                || !request.rawHeader("token-header").startsWith("Bearer access"))
                return client->abort();
            connect(client, &QWebSocket::binaryMessageReceived, this, &FakePhilips::packets);
        });
    }

    PhilipsAccount::Servers servers() const
    {
        const QString web = "http://localhost:" + QString::number(m_http.serverPort());
        return {web, web + "/self", "ws://localhost:" + QString::number(m_ws.serverPort()) + "/mqtt"};
    }

private:
    void read(QTcpSocket *socket)
    {
        QByteArray &data = m_data[socket];
        data += socket->readAll();
        const qsizetype end = data.indexOf("\r\n\r\n");
        if (end < 0)
            return;
        qsizetype length = 0;
        QByteArray token;
        for (const QByteArray &line : data.left(end).split('\n')) {
            if (line.toLower().startsWith("content-length:")) length = line.mid(15).trimmed().toInt();
            if (line.toLower().startsWith("authorization:")) token = line.mid(14).trimmed();
        }
        if (data.size() < end + 4 + length)
            return;
        const QUrl url = QUrl::fromEncoded(data.split(' ').at(1));
        const QUrlQuery query(length ? QString::fromUtf8(data.mid(end + 4, length)) : url.query(QUrl::FullyEncoded));
        data.clear();
        answer(socket, url.path(), [query](const QString &key) { return query.queryItemValue(key, QUrl::FullyDecoded); }, token);
    }

    template<typename Query> void answer(QTcpSocket *socket, const QString &path, Query q, const QByteArray &token)
    {
        requests << path;
        auto json = [&](const QByteArray &body, const QByteArray &status = "200 OK") {
            socket->write("HTTP/1.1 " + status + "\r\nContent-Type: application/json\r\nContent-Length: "
                          + QByteArray::number(body.size()) + "\r\n\r\n" + body);
        };
        auto redirect = [&](const QByteArray &to) {
            socket->write("HTTP/1.1 302 Found\r\nLocation: " + to + "\r\nContent-Length: 0\r\n\r\n");
        };
        if (path == "/accounts.auth.otp.email.sendCode")
            return json(q("email") == "me+tv@example.com" ? R"({"errorCode":0,"vToken":"v1"})" : R"({"errorCode":400006,"errorMessage":"Invalid email"})");
        if (path == "/accounts.auth.otp.email.login")
            return json(q("code") == "123456" && q("vToken") == "v1" ? R"({"errorCode":0,"sessionInfo":{"cookieValue":"login"}})"
                                                                     : R"({"errorCode":400006,"errorMessage":"Invalid code"})");
        if (path == "/oidc/op/v1.0/tenant/authorize") {
            m_challenge = q("code_challenge");
            return redirect("https://example.com/proxy?mode=afterConsent&context=a%2Bb%3D");
        }
        if (path == "/socialize.getIDs")
            return json(R"({"gmidTicket":"ticket"})");
        if (path == "/oidc/op/v1.0/tenant/authorize/continue")
            return redirect(q("context") == "a+b=" && q("login_token") == "login" && q("gmidTicket") == "ticket"
                            ? "com.philips.air://loginredirect?code=code-" + q("client_id").toLatin1() : QByteArray("x://y?errorMessage=bad"));
        if (path == "/oidc/op/v1.0/tenant/token") {
            if (q("grant_type") == "refresh_token") {
                if (q("refresh_token") != "refresh-" + QByteArray::number(refreshes))
                    return json(R"({"error":"invalid_grant"})", "400 Bad Request");
                ++refreshes;
            } else {
                const QByteArray hash = QCryptographicHash::hash(q("code_verifier").toLatin1(), QCryptographicHash::Sha256)
                    .toBase64(QByteArray::Base64UrlEncoding | QByteArray::OmitTrailingEquals);
                if (hash != m_challenge.toLatin1() || q("code") != "code-" + q("client_id"))
                    return json(R"({"error":"invalid_request"})", "400 Bad Request");
            }
            return json(R"({"access_token":"access-)" + q("client_id").toLatin1() + R"(","refresh_token":"refresh-)"
                        + QByteArray::number(refreshes) + R"(","expires_in":3600})");
        }
        if (!token.startsWith("Bearer access"))
            return json("{}", "403 Forbidden");
        if (path == "/self/device")
            return json(token.endsWith("home") || airPlusHasDevices ? R"([{"uuid":"da-p1","name":"Bedroom air"}])" : "[]");
        if (path == "/self/signature")
            return json(R"({"signature":"signed"})");
        json(R"({"id":"0123456789abcdef0123456789abcdef"})");
    }

    void packets(const QByteArray &data)
    {
        m_mqtt += data;
        while (!m_mqtt.isEmpty()) {
            const QByteArray whole = m_mqtt;
            const auto packet = Mqtt::take(m_mqtt);
            if (!packet)
                return;
            if (packet->type == 1) {
                clientId = QString::fromUtf8(whole.mid(14, whole.size() - 14));
                client->sendBinaryMessage(QByteArray("\x20\x02\x00\x00", 4));
            } else if (packet->type == 8) {
                client->sendBinaryMessage(QByteArray("\x90\x03\x00\x01\x00", 5));
            } else if (packet->type == Mqtt::Message) {
                command(QJsonDocument::fromJson(packet->payload).object());
            }
        }
    }

    void command(const QJsonObject &message)
    {
        const QJsonObject data = message["data"].toObject();
        if (message["cn"] == "getPort") {
            if (!answers)
                return;
            const QByteArray state = R"({"cn":"x"}{"data":{"portName":"Status","properties":{"D0310D":)" + QByteArray::number(on ? mode : 0)
                + R"(,"D0310C":)" + QByteArray::number(mode) + "}}}";
            const QByteArray bytes = Mqtt::publish("da_ctrl/da-p1/from_ncp", state);
            client->sendBinaryMessage(bytes.left(7));       // split, as a web socket may do
            client->sendBinaryMessage(bytes.mid(7));
            return;
        }
        const bool isPower = message.contains("state");
        const bool power = message["state"].toObject()["desired"].toObject()["powerOn"].toBool();
        const int number = data["properties"].toObject()["D0310C"].toInt();
        commands << (isPower ? QString("power %1").arg(power) : QString("mode %1").arg(number));
        if (applyAfter > 0) { --applyAfter; return; }
        if (isPower) on = power; else mode = number;
    }

    QTcpServer m_http;
    QWebSocketServer m_ws{"fake", QWebSocketServer::NonSecureMode};
    QHash<QTcpSocket *, QByteArray> m_data;
    QByteArray m_mqtt;
    QString m_challenge;
};
