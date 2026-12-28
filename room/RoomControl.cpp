#include "RoomControl.h"

#include <QDebug>
#include <QDir>
#include <QJsonArray>
#include <QJsonDocument>
#include <QSaveFile>
#include <QStandardPaths>

RoomControl::RoomControl(QObject *parent)
    : RoomControl(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + "/frandsentv-room",
                  QDBusConnection::systemBus(), {}, parent)
{
}

RoomControl::RoomControl(const QString &folder, const QDBusConnection &bus, const PhilipsAccount::Servers &servers,
                         QObject *parent)
    : QObject(parent), m_folder(folder), m_bus(bus), m_servers(servers), m_finder(bus)
{
    connect(&m_finder, &HueFinder::changed, this, &RoomControl::finderChanged);
    connect(&m_finder, &HueFinder::paired, this, [this](const QString &address, const QString &name) {
        if (!light(address)) {
            m_lights.append(makeLight(address, name));
            save();
        }
        if (m_open)
            light(address)->open();
        emit lightsChanged();
    });
    load();
}

// ---- lights -------------------------------------------------------------------------

QVariantList RoomControl::lights() const
{
    QVariantList list;
    for (const HueLight *light : m_lights)
        list.append(QVariantMap{{"address", light->address()}, {"name", light->name()}, {"known", light->known()},
                                {"on", light->on()}, {"percent", light->percent()}, {"busy", light->busy()},
                                {"error", light->error()}});
    return list;
}

QVariantMap RoomControl::finder() const
{
    QVariantList found;                             // without the ones that are already added
    for (const QVariant &item : m_finder.found())
        if (!light(item.toMap().value("address").toString()))
            found.append(item);
    return {{"searching", m_finder.searching()}, {"pairing", m_finder.pairing()}, {"error", m_finder.error()},
            {"found", found}};
}

HueLight *RoomControl::light(const QString &address) const
{
    for (HueLight *light : m_lights)
        if (light->address() == address)
            return light;
    return nullptr;
}

HueLight *RoomControl::makeLight(const QString &address, const QString &name)
{
    auto *light = new HueLight(m_bus, address, name, this);
    connect(light, &HueLight::changed, this, &RoomControl::lightsChanged);
    return light;
}

void RoomControl::open()
{
    m_open = true;
    for (HueLight *light : std::as_const(m_lights))
        light->open();
    if (m_purifier)
        m_purifier->open();
}

void RoomControl::close()
{
    m_open = false;
    m_finder.stop();
    for (HueLight *light : std::as_const(m_lights))
        light->release();
    if (m_purifier)
        m_purifier->release();
}

void RoomControl::setLight(const QString &address, bool on, int percent)
{
    if (HueLight *found = light(address)) {
        found->set(on, percent);
        if (!m_open)
            found->release();
    }
}

void RoomControl::findLights() { m_finder.start(); }
void RoomControl::stopFinding() { m_finder.stop(); }
void RoomControl::addLight(const QString &address) { m_finder.pair(address); }

void RoomControl::removeLight(const QString &address)
{
    HueLight *found = light(address);
    if (!found)
        return;
    found->release();
    m_lights.removeOne(found);
    found->deleteLater();
    save();
    emit lightsChanged();
    emit finderChanged();
}

// ---- purifier -----------------------------------------------------------------------

QVariantMap RoomControl::purifier() const
{
    static const QStringList names{"", "off", "sleep", "medium", "turbo", "other"};
    return {{"available", m_account != nullptr}, {"added", m_purifier != nullptr}, {"name", m_purifierName},
            {"mode", m_purifier ? names.at(m_purifier->mode()) : QString()},
            {"busy", m_purifier && m_purifier->busy()}, {"error", m_purifier ? m_purifier->error() : QString()},
            {"signIn", m_signIn}, {"signInError", m_signInError}, {"idsFile", idsFile()}};
}

void RoomControl::makePurifier()
{
    m_purifier = new PurifierLink(m_account, m_purifierId, QUrl(m_servers.messages), this);
    connect(m_purifier, &PurifierLink::changed, this, &RoomControl::purifierChanged);
}

void RoomControl::setPurifier(const QString &mode)
{
    if (!m_purifier)
        return;
    m_purifier->set(mode == "off" ? PurifierLink::Off : mode == "medium" ? PurifierLink::Medium
                  : mode == "turbo" ? PurifierLink::Turbo : PurifierLink::Sleep);
    if (!m_open)
        m_purifier->release();
}

void RoomControl::sendCode(const QString &email)
{
    if (!m_account)
        return;
    const int round = ++m_signInRound;
    m_signIn = "sending";
    m_signInError.clear();
    emit purifierChanged();
    m_account->sendCode(email, [this, round](const QString &error) {
        if (round != m_signInRound)
            return;
        m_signIn = error.isEmpty() ? "code" : "";
        m_signInError = error;
        emit purifierChanged();
    });
}

void RoomControl::signIn(const QString &code)
{
    if (!m_account || m_signIn != "code")
        return;
    const int round = ++m_signInRound;
    m_signIn = "checking";
    m_signInError.clear();
    emit purifierChanged();
    m_account->signIn(code, [this, round](const QString &error, const QList<PhilipsAccount::Purifier> &found) {
        if (round != m_signInRound)
            return;
        m_signIn = error.isEmpty() ? "" : "code";   // a mistyped code can be tried again
        m_signInError = error;
        if (error.isEmpty()) {
            delete m_purifier;
            m_purifierId = found.first().id;
            m_purifierName = found.first().name;
            makePurifier();
            save();
            if (m_open)
                m_purifier->open();
        }
        emit purifierChanged();
    });
}

void RoomControl::cancelSignIn()
{
    ++m_signInRound;
    m_signIn.clear();
    m_signInError.clear();
    emit purifierChanged();
}

void RoomControl::removePurifier()
{
    delete m_purifier;
    m_purifier = nullptr;
    m_purifierId.clear();
    m_purifierName.clear();
    if (m_account)
        m_account->setSession({});
    save();
    emit purifierChanged();
}

// ---- saved between runs -------------------------------------------------------------

void RoomControl::load()
{
    QFile file(settingsFile());
    const QJsonObject saved = file.open(QIODevice::ReadOnly) ? QJsonDocument::fromJson(file.readAll()).object()
                                                             : QJsonObject();
    for (const QJsonValue &value : saved["lights"].toArray())
        m_lights.append(makeLight(value["address"].toString(), value["name"].toString()));

    QFile idsText(idsFile());
    const auto ids = idsText.open(QIODevice::ReadOnly) ? PhilipsAccount::Ids::parse(QString::fromUtf8(idsText.readAll()))
                                                       : std::nullopt;
    if (!ids)
        return;
    m_account = new PhilipsAccount(*ids, m_servers, this);
    m_account->setSession(PhilipsAccount::Session::fromJson(saved["session"].toObject()));
    connect(m_account, &PhilipsAccount::sessionChanged, this, &RoomControl::save);
    m_purifierId = saved["purifier"].toObject()["id"].toString();
    m_purifierName = saved["purifier"].toObject()["name"].toString();
    if (!m_purifierId.isEmpty())
        makePurifier();
}

void RoomControl::save()
{
    QJsonArray lights;
    for (const HueLight *light : std::as_const(m_lights))
        lights.append(QJsonObject{{"address", light->address()}, {"name", light->name()}});
    QJsonObject saved{{"lights", lights}};
    if (m_purifier)
        saved["purifier"] = QJsonObject{{"id", m_purifierId}, {"name", m_purifierName}};
    if (m_account && m_account->session().isValid())
        saved["session"] = m_account->session().toJson();

    QDir().mkpath(m_folder);
    QSaveFile file(settingsFile());
    // It holds the Philips sign-in, so only this user may read it
    if (!file.open(QIODevice::WriteOnly) || !file.setPermissions(QFile::ReadOwner | QFile::WriteOwner)
        || file.write(QJsonDocument(saved).toJson()) < 0 || !file.commit())
        qWarning() << "Can't save" << settingsFile() << file.errorString();
}
