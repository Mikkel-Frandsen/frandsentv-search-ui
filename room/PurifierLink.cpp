#include "PurifierLink.h"

#include "Mqtt.h"

#include <QRandomGenerator>
#include <QUuid>
#include <QWebSocketHandshakeOptions>

namespace {
const QString modeKey = QStringLiteral("D0310C");
const QString powerKey = QStringLiteral("D0310D");      // the fan's speed: 0 is off

// The AC0650 has no Auto. 1 is Medium: https://github.com/atdr/homebridge-philipsair-platform
int numberOf(PurifierLink::Mode mode)
{
    return mode == PurifierLink::Medium ? 1 : mode == PurifierLink::Turbo ? 18 : 17;
}
PurifierLink::Mode modeOf(int number)
{
    for (PurifierLink::Mode mode : {PurifierLink::Sleep, PurifierLink::Medium, PurifierLink::Turbo})
        if (numberOf(mode) == number)
            return mode;
    return PurifierLink::Other;
}
constexpr int maxTicks = 9;                             // times 2 seconds
}

PurifierLink::PurifierLink(PhilipsAccount *account, const QString &purifierId, const QUrl &server, QObject *parent)
    : QObject(parent), m_account(account),
      m_id(purifierId.startsWith("da-") ? purifierId.mid(3) : purifierId), m_server(server)
{
    m_tick.setInterval(2000);
    m_ping.setInterval(45000);
    m_openLimit.setInterval(15000);
    m_openLimit.setSingleShot(true);
    connect(&m_tick, &QTimer::timeout, this, &PurifierLink::tick);
    connect(&m_ping, &QTimer::timeout, this, [this] { m_socket.sendBinaryMessage(Mqtt::ping()); });
    connect(&m_openLimit, &QTimer::timeout, this, [this] { fail(tr("Philips' cloud didn't answer.")); });
    connect(&m_socket, &QWebSocket::connected, this, [this] {
        m_socket.sendBinaryMessage(Mqtt::connect(clientId(m_account->session().userId, m_id).toUtf8()));
    });
    connect(&m_socket, &QWebSocket::binaryMessageReceived, this, &PurifierLink::received);
    connect(&m_socket, &QWebSocket::disconnected, this, [this] {
        if (m_ready || m_opening)
            fail(tr("Lost the connection to Philips' cloud. (%1)").arg(m_socket.errorString()));
    });
    connect(&m_socket, &QWebSocket::errorOccurred, this, [this] {
        if (m_ready || m_opening)
            fail(tr("Can't connect to Philips' cloud. (%1)").arg(m_socket.errorString()));
    });
}

// The message service allows one connection per client ID, so the TV must not share the phone's
QString PurifierLink::clientId(const QString &userId, const QString &purifierId)
{
    QString user = userId;
    if (user.size() == 32)
        for (int at : {20, 16, 12, 8})
            user.insert(at, '-');
    const QUuid uuid(user);
    return (uuid.isNull() ? "client" : uuid.toString(QUuid::WithoutBraces))
        + (uuid.isNull() ? "-" : "_") + purifierId + "_frandsentv";
}

void PurifierLink::open()
{
    m_released = false;
    if (m_opening || m_ready)
        return;
    m_opening = true;
    m_error.clear();
    emit changed();
    m_account->access([this](const QString &error, const QString &signature) {
        if (!m_opening)
            return;
        if (!error.isEmpty())
            return fail(error);
        connectSocket(signature);
    });
}

void PurifierLink::set(Mode mode)
{
    m_wanted = mode;
    m_ticks = 0;
    m_error.clear();
    m_released = false;
    if (m_ready) {
        sendWanted();
        m_tick.start();
    } else {
        open();
    }
    emit changed();
}

void PurifierLink::release()
{
    m_released = true;
    if (m_wanted == Unknown)
        closeSocket();
}

void PurifierLink::connectSocket(const QString &signature)
{
    QNetworkRequest request(m_server);
    request.setRawHeader("x-amz-customauthorizer-name", "CustomAuthorizer");
    request.setRawHeader("x-amz-customauthorizer-signature", signature.toUtf8());
    request.setRawHeader("token-header", "Bearer " + m_account->session().accessToken.toUtf8());
    request.setRawHeader("tenant", "da");
    request.setRawHeader("content-type", "application/json");
    QWebSocketHandshakeOptions options;
    options.setSubprotocols({"mqtt"});
    m_buffer.clear();
    m_openLimit.start();
    m_socket.open(request, options);
}

void PurifierLink::received(const QByteArray &data)
{
    m_buffer += data;
    while (const auto packet = Mqtt::take(m_buffer)) {
        switch (packet->type) {
        case Mqtt::Connected:
            if (packet->code != 0)
                return fail(tr("Philips' cloud refused the connection. (code %1)").arg(packet->code));
            m_socket.sendBinaryMessage(Mqtt::subscribe("da_ctrl/da-" + m_id.toUtf8() + "/from_ncp"));
            break;
        case Mqtt::Subscribed:
            if (packet->code >= 0x80)
                return fail(tr("Philips' cloud doesn't give this account access to the purifier."));
            m_openLimit.stop();
            m_opening = false;
            m_ready = true;
            m_ticks = 0;
            m_ping.start();
            m_tick.start();
            requestStatus();
            emit changed();
            break;
        case Mqtt::Message:
            for (const QJsonObject &message : Mqtt::objects(packet->payload))
                readStatus(message);
            break;
        }
    }
}

void PurifierLink::readStatus(const QJsonObject &message)
{
    const QJsonObject properties = message["data"].toObject()["properties"].toObject();
    if (properties[powerKey].isDouble())
        m_isOn = properties[powerKey].toInt() != 0;
    if (properties[modeKey].isDouble())
        m_modeNumber = properties[modeKey].toInt();
    if (!m_isOn)
        return;
    if (!*m_isOn)
        m_mode = Off;
    else if (m_modeNumber)
        m_mode = modeOf(*m_modeNumber);
    if (m_wanted != Unknown && m_mode == m_wanted)
        return finishWanted();
    emit changed();
}

// Every 2 seconds until the state is known and, after set(), until the purifier confirms it
void PurifierLink::tick()
{
    if (m_wanted == Unknown && m_mode != Unknown) {
        m_tick.stop();
        return;
    }
    if (++m_ticks > maxTicks)
        return fail(m_wanted == Unknown ? tr("The purifier doesn't answer. Check that it has power and Wi-Fi.")
                                        : tr("The purifier didn't confirm the change."));
    if (m_wanted != Unknown)
        sendWanted();
    else
        requestStatus();
}

void PurifierLink::sendWanted()
{
    // Forget the old state, so only an answer sent from now on can confirm the change
    const bool wasOn = m_isOn.value_or(false);
    m_isOn.reset();
    m_modeNumber.reset();
    if (m_wanted == Off || !wasOn)
        publish("$aws/things/da-" + m_id + "/shadow/update",
                {{"state", QJsonObject{{"desired", QJsonObject{{"powerOn", m_wanted != Off}}}}}});
    if (m_wanted != Off)
        command("setPort", "Control", {{modeKey, numberOf(m_wanted)}});
    requestStatus();
}

void PurifierLink::requestStatus() { command("getPort", "Status", {}); }

void PurifierLink::command(const QString &name, const QString &port, const QJsonObject &properties)
{
    publish("da_ctrl/da-" + m_id + "/to_ncp", {
        {"cid", QString("%1").arg(QRandomGenerator::global()->generate(), 8, 16, QLatin1Char('0'))},
        {"time", QDateTime::currentDateTimeUtc().toString("yyyy-MM-ddTHH:mm:ssZ")},
        {"type", "command"},
        {"cn", name},
        {"ct", "mobile"},
        {"data", QJsonObject{{"portName", port}, {"properties", properties}}},
    });
}

void PurifierLink::publish(const QString &topic, const QJsonObject &message)
{
    m_socket.sendBinaryMessage(Mqtt::publish(topic.toUtf8(), QJsonDocument(message).toJson(QJsonDocument::Compact)));
}

void PurifierLink::finishWanted()
{
    m_wanted = Unknown;
    m_tick.stop();
    if (m_released)
        closeSocket();
    emit changed();
}

void PurifierLink::fail(const QString &error)
{
    m_error = error;
    m_wanted = Unknown;
    m_mode = Unknown;
    closeSocket();
    emit changed();
}

void PurifierLink::closeSocket()
{
    m_opening = false;              // first, so closing isn't taken for a lost connection
    m_ready = false;
    m_isOn.reset();
    m_modeNumber.reset();
    m_tick.stop();
    m_ping.stop();
    m_openLimit.stop();
    if (m_socket.state() == QAbstractSocket::ConnectedState)
        m_socket.sendBinaryMessage(Mqtt::disconnect());
    m_socket.close();
}
