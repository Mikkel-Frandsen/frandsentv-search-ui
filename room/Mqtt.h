#pragma once

#include <QByteArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QList>
#include <optional>

// The few MQTT 3.1.1 packets that the purifier needs, all at quality of service 0. Qt's own MQTT
// module isn't in Arch's repositories, and this is less than building it.
namespace Mqtt {

enum Type { Connected = 2, Message = 3, Subscribed = 9 };
struct Packet {
    int type = 0;
    int code = 0;           // Connected: 0 is accepted. Subscribed: 0x80 is refused.
    QByteArray payload;     // Message
};

inline QByteArray text(const QByteArray &bytes)
{
    return QByteArray(1, char(bytes.size() >> 8)) + char(bytes.size() & 0xFF) + bytes;
}

inline QByteArray packet(char type, const QByteArray &body)
{
    QByteArray header(1, type);
    qsizetype left = body.size();
    do {
        const char byte = char(left & 0x7F);
        left >>= 7;
        header += left > 0 ? char(byte | 0x80) : byte;
    } while (left > 0);
    return header + body;
}

// Protocol level 4, clean session, 60 seconds keep-alive
inline QByteArray connect(const QByteArray &clientId)
{
    return packet(0x10, text("MQTT") + QByteArray("\x04\x02\x00\x3C", 4) + text(clientId));
}
inline QByteArray subscribe(const QByteArray &topic) { return packet(char(0x82), QByteArray("\0\1", 2) + text(topic) + '\0'); }
inline QByteArray publish(const QByteArray &topic, const QByteArray &payload) { return packet(0x30, text(topic) + payload); }
inline QByteArray ping() { return packet(char(0xC0), {}); }
inline QByteArray disconnect() { return packet(char(0xE0), {}); }

// Takes the first whole packet out of the buffer, or nothing if it hasn't all arrived
inline std::optional<Packet> take(QByteArray &buffer)
{
    qsizetype length = 0, start = 1;
    for (int shift = 0;; shift += 7) {
        if (start >= buffer.size() || shift > 21)
            return {};
        const uchar byte = uchar(buffer[start++]);
        length |= qsizetype(byte & 0x7F) << shift;
        if (!(byte & 0x80))
            break;
    }
    if (buffer.size() < start + length)
        return {};
    const uchar head = uchar(buffer[0]);
    const QByteArray body = buffer.mid(start, length);
    buffer.remove(0, start + length);

    Packet packet;
    packet.type = head >> 4;
    if (packet.type == Connected && body.size() >= 2) {
        packet.code = uchar(body[1]);
    } else if (packet.type == Subscribed && body.size() >= 3) {
        packet.code = uchar(body[2]);
    } else if (packet.type == Message && body.size() >= 2) {
        const bool hasId = head & 0x06;
        packet.payload = body.mid(2 + (uchar(body[0]) << 8) + uchar(body[1]) + (hasId ? 2 : 0));
    }
    return packet;
}

// Philips sometimes sends several JSON objects in one message, with nothing between them
inline QList<QJsonObject> objects(const QByteArray &payload)
{
    QList<QJsonObject> result;
    int depth = 0;
    qsizetype start = 0;
    bool inText = false, escaped = false;
    for (qsizetype i = 0; i < payload.size(); ++i) {
        const char c = payload[i];
        if (inText) {
            if (escaped) escaped = false;
            else if (c == '\\') escaped = true;
            else if (c == '"') inText = false;
        } else if (c == '"') {
            inText = true;
        } else if (c == '{') {
            if (depth++ == 0) start = i;
        } else if (c == '}' && depth > 0 && --depth == 0) {
            result.append(QJsonDocument::fromJson(payload.mid(start, i - start + 1)).object());
        }
    }
    return result;
}

} // namespace Mqtt
