#include "PhilipsAccount.h"

#include <QCryptographicHash>
#include <QJsonArray>
#include <QJsonDocument>
#include <QNetworkReply>
#include <QRandomGenerator>
#include <QUrlQuery>

namespace {

QString failure(const QString &step, const QString &reason)
{
    return PhilipsAccount::tr("Philips' cloud failed while %1. (%2)").arg(step, reason);
}

QString refusal(const QJsonObject &answer, const QString &step)
{
    QString reason = "unknown error";
    for (const char *key : {"errorDetails", "errorMessage", "error_description", "error"}) {
        if (!answer.value(QLatin1String(key)).toString().isEmpty()) {
            reason = answer.value(QLatin1String(key)).toString();
            break;
        }
    }
    if (answer.contains("errorCode"))
        reason += ' ' + QString::number(answer["errorCode"].toInt());
    return failure(step, reason);
}

QString base64Url(const QByteArray &bytes)
{
    return QString::fromLatin1(bytes.toBase64(QByteArray::Base64UrlEncoding | QByteArray::OmitTrailingEquals));
}

QString randomText(int count)
{
    QByteArray bytes(count, Qt::Uninitialized);
    for (char &byte : bytes)
        byte = char(QRandomGenerator::system()->bounded(256));
    return base64Url(bytes);
}

QByteArray encode(const QList<QPair<QString, QString>> &fields)
{
    QByteArrayList parts;
    for (const auto &[name, value] : fields)
        parts << QUrl::toPercentEncoding(name) + '=' + QUrl::toPercentEncoding(value);
    return parts.join('&');
}

PhilipsAccount::Session sessionFrom(const QJsonObject &answer, const PhilipsAccount::Session &old)
{
    PhilipsAccount::Session session = old;
    session.accessToken = answer["access_token"].toString();
    if (session.accessToken.isEmpty())
        return {};
    if (!answer["refresh_token"].toString().isEmpty())
        session.refreshToken = answer["refresh_token"].toString();
    const int seconds = answer["expires_in"].toVariant().toInt();
    session.expires = QDateTime::currentDateTimeUtc().addSecs(seconds > 0 ? seconds : 3600);
    return session;
}

} // namespace

std::optional<PhilipsAccount::Ids> PhilipsAccount::Ids::parse(const QString &text)
{
    const QStringList parts = text.trimmed().split(',');
    if (parts.size() != 3)
        return {};
    const Ids ids{parts[0].trimmed(), parts[1].trimmed(), parts[2].trimmed()};
    if (ids.tenant.isEmpty() || ids.airPlus.isEmpty() || ids.homeId.isEmpty())
        return {};
    return ids;
}

QJsonObject PhilipsAccount::Session::toJson() const
{
    return {{"accessToken", accessToken}, {"refreshToken", refreshToken}, {"clientId", clientId},
            {"userId", userId}, {"expires", expires.toString(Qt::ISODate)}};
}

PhilipsAccount::Session PhilipsAccount::Session::fromJson(const QJsonObject &json)
{
    return {json["accessToken"].toString(), json["refreshToken"].toString(), json["clientId"].toString(),
            json["userId"].toString(), QDateTime::fromString(json["expires"].toString(), Qt::ISODate)};
}

PhilipsAccount::PhilipsAccount(const Ids &ids, const Servers &servers, QObject *parent)
    : QObject(parent), m_ids(ids), m_servers(servers), m_web(new QNetworkAccessManager)
{
}

QString PhilipsAccount::issuer() const { return m_servers.login + "/oidc/op/v1.0/" + m_ids.tenant; }

QList<PhilipsAccount::App> PhilipsAccount::apps() const
{
    return {
        {m_ids.airPlus, "com.philips.air://loginredirect",
         "openid email profile address DI.Account.read DI.Account.write DI.AccountProfile.read "
         "DI.AccountProfile.write DI.AccountGeneralConsent.read DI.AccountGeneralConsent.write "
         "DI.GeneralConsent.read subscriptions profile_extended consents DI.AccountSubscription.read "
         "DI.AccountSubscription.write"},
        {m_ids.homeId, "com.philips.ka.oneka.app.prod://oauthredirect",
         "openid profile email offline_access DI.Account.read DI.AccountProfile.read "
         "DI.AccountProfile.write DI.AccountGeneralConsent.read DI.AccountGeneralConsent.write "
         "DI.GeneralConsent.read DI.GeneralConsent.write VoiceProvider.read VoiceProvider.write "
         "subscriptions consent profile_extended DI.AccountSubscription.write DI.AccountSubscription.read"},
    };
}

// ---- signing in ---------------------------------------------------------------------

void PhilipsAccount::sendCode(const QString &email, std::function<void(QString)> done)
{
    m_web.reset(new QNetworkAccessManager);
    m_email = email.trimmed();
    m_codeToken.clear();
    const QString step = tr("sending the code");
    form(m_servers.login + "/accounts.auth.otp.email.sendCode",
         {{"email", m_email}, {"apiKey", m_ids.tenant}, {"format", "json"}}, step,
         [this, done, step](QString error, QJsonObject answer) {
        m_codeToken = answer["vToken"].toString();
        if (error.isEmpty() && m_codeToken.isEmpty())
            error = refusal(answer, step);
        done(error);
    });
}

void PhilipsAccount::signIn(const QString &code, std::function<void(QString, QList<Purifier>)> done)
{
    const QString step = tr("checking the code");
    form(m_servers.login + "/accounts.auth.otp.email.login",
         {{"email", m_email}, {"code", code.trimmed()}, {"vToken", m_codeToken},
          {"apiKey", m_ids.tenant}, {"format", "json"}}, step,
         [this, done, step](QString error, QJsonObject answer) {
        const QString login = answer["sessionInfo"].toObject()["cookieValue"].toString();
        if (answer["errorCode"].toInt() == 206001)
            error = tr("This email has no finished Philips account. Sign in once in Philips' app, then try again.");
        else if (error.isEmpty() && login.isEmpty())
            error = refusal(answer, step);
        if (!error.isEmpty())
            return done(error, {});
        tryApp(0, login, tr("This account has no purifier. Use the email you use in Philips' app."), done);
    });
}

// Accounts made in the HomeID app only show their devices to that app's ID, so both are tried
void PhilipsAccount::tryApp(int index, const QString &login, const QString &lastError,
                            std::function<void(QString, QList<Purifier>)> done)
{
    if (index >= apps().size())
        return done(lastError, {});
    authorize(apps().at(index), login, [=, this](QString error, Session session) {
        if (!error.isEmpty())
            return tryApp(index + 1, login, error, done);
        get("/device", session.accessToken, tr("looking for the purifier"), [=, this](QString error, QJsonObject answer) {
            QList<Purifier> found;
            for (const QJsonValue &value : answer["devices"].toArray()) {
                const QJsonObject device = value.toObject();
                const QString id = device["uuid"].toString(device["id"].toString());
                if (!id.isEmpty())
                    found.append({id, device["name"].toString(device["deviceName"].toString(
                                      device["friendlyName"].toString(tr("Air purifier"))))});
            }
            if (found.isEmpty())
                return tryApp(index + 1, login, error.isEmpty() ? lastError : error, done);
            get("", session.accessToken, tr("reading the account"), [=, this](QString, QJsonObject account) {
                m_session = session;
                m_session.userId = account["id"].toString();
                emit sessionChanged();
                done({}, found);
            });
        });
    });
}

// OpenID Connect without a browser: the emailed code already proved who it is
void PhilipsAccount::authorize(const App &app, const QString &login, std::function<void(QString, Session)> done)
{
    const QString step = tr("signing in");
    const QString verifier = randomText(48);
    const QString challenge = base64Url(QCryptographicHash::hash(verifier.toLatin1(), QCryptographicHash::Sha256));

    redirect(issuer() + "/authorize",
             {{"client_id", app.clientId}, {"response_type", "code"}, {"redirect_uri", app.redirect},
              {"scope", app.scopes}, {"state", randomText(12)}, {"code_challenge", challenge},
              {"code_challenge_method", "S256"}, {"prompt", "none"}}, step,
             [=, this](QString error, QHash<QString, QString> first) {
        const QString context = first.value("context");
        if (error.isEmpty() && context.isEmpty())
            error = failure(step, first.value("error_description", "no context"));
        if (!error.isEmpty())
            return done(error, {});
        form(m_servers.login + "/socialize.getIDs",
             {{"APIKey", m_ids.tenant}, {"includeTicket", "true"}, {"format", "json"}}, step,
             [=, this](QString error, QJsonObject answer) {
            const QString ticket = answer["gmidTicket"].toString();
            if (error.isEmpty() && ticket.isEmpty())
                error = refusal(answer, step);
            if (!error.isEmpty())
                return done(error, {});
            redirect(issuer() + "/authorize/continue",
                     {{"context", context}, {"login_token", login}, {"gmidTicket", ticket}, {"client_id", app.clientId}},
                     step, [=, this](QString error, QHash<QString, QString> second) {
                const QString code = second.value("code");
                if (error.isEmpty() && code.isEmpty())
                    error = failure(step, second.value("errorMessage", "no sign-in code"));
                if (!error.isEmpty())
                    return done(error, {});
                form(issuer() + "/token",
                     {{"client_id", app.clientId}, {"grant_type", "authorization_code"}, {"code", code},
                      {"redirect_uri", app.redirect}, {"code_verifier", verifier}}, step,
                     [=](QString error, QJsonObject answer) {
                    Session session = sessionFrom(answer, {});
                    session.clientId = app.clientId;
                    if (error.isEmpty() && !session.isValid())
                        error = refusal(answer, step);
                    done(error, session);
                });
            });
        });
    });
}

// ---- using the account --------------------------------------------------------------

void PhilipsAccount::access(std::function<void(QString, QString)> done)
{
    if (!m_session.isValid())
        return done(tr("Sign in to Philips again: remove the purifier and add it back."), {});
    if (m_session.expires < QDateTime::currentDateTimeUtc().addSecs(300)) {
        const QString step = tr("renewing the sign-in");
        return form(issuer() + "/token",
                    {{"grant_type", "refresh_token"}, {"refresh_token", m_session.refreshToken},
                     {"client_id", m_session.clientId}}, step,
                    [=, this](QString error, QJsonObject answer) {
            const Session renewed = sessionFrom(answer, m_session);
            if (answer["error"].toString() == "invalid_grant") {
                m_session = {};
                emit sessionChanged();
                return access(done);                // reports that a new sign-in is needed
            }
            if (error.isEmpty() && !renewed.isValid())
                error = refusal(answer, step);
            if (!error.isEmpty())
                return done(error, {});
            m_session = renewed;
            emit sessionChanged();
            access(done);
        });
    }
    const QString step = tr("asking for access");
    get("/signature", m_session.accessToken, step, [done, step](QString error, QJsonObject answer) {
        const QString signature = answer["signature"].toString();
        if (error.isEmpty() && signature.isEmpty())
            error = failure(step, "no signature");
        done(error, signature);
    });
}

// ---- requests -----------------------------------------------------------------------

static QJsonObject readObject(const QByteArray &body, bool *ok)
{
    const QJsonDocument document = QJsonDocument::fromJson(body);
    *ok = document.isObject() || document.isArray();
    return document.isArray() ? QJsonObject{{"devices", document.array()}} : document.object();
}

static int statusOf(QNetworkReply *reply)
{
    return reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
}

void PhilipsAccount::form(const QString &url, const Fields &fields, const QString &step, Answer done)
{
    QNetworkRequest request{QUrl(url)};
    request.setHeader(QNetworkRequest::ContentTypeHeader, "application/x-www-form-urlencoded");
    request.setTransferTimeout(20000);
    QNetworkReply *reply = m_web->post(request, encode(fields));
    connect(reply, &QNetworkReply::finished, this, [reply, step, done] {
        reply->deleteLater();
        // Refusals come as JSON too, some with an HTTP error, so read the body first
        bool ok = false;
        const QJsonObject answer = readObject(reply->readAll(), &ok);
        done(ok ? QString() : failure(step, statusOf(reply) ? "HTTP " + QString::number(statusOf(reply))
                                                            : reply->errorString()), answer);
    });
}

void PhilipsAccount::get(const QString &path, const QString &accessToken, const QString &step, Answer done)
{
    QNetworkRequest request{QUrl(m_servers.api + path)};
    request.setRawHeader("Authorization", "Bearer " + accessToken.toUtf8());
    request.setRawHeader("Accept", "application/json");
    request.setRawHeader("User-Agent", "okhttp/4.12.0");    // this server refuses clients it doesn't know
    request.setTransferTimeout(20000);
    QNetworkReply *reply = m_web->get(request);
    connect(reply, &QNetworkReply::finished, this, [reply, step, done] {
        reply->deleteLater();
        bool ok = false;
        const QJsonObject answer = readObject(reply->readAll(), &ok);
        const int status = statusOf(reply);
        done(ok && status == 200 ? QString() : failure(step, status ? "HTTP " + QString::number(status)
                                                                    : reply->errorString()), answer);
    });
}

// Gives what the server put in the address it redirects to, without following it
void PhilipsAccount::redirect(const QString &url, const Fields &fields, const QString &step, Redirect done)
{
    QNetworkRequest request{QUrl::fromEncoded(url.toUtf8() + '?' + encode(fields))};
    request.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::ManualRedirectPolicy);
    request.setTransferTimeout(20000);
    QNetworkReply *reply = m_web->get(request);
    connect(reply, &QNetworkReply::finished, this, [reply, step, done] {
        reply->deleteLater();
        const QByteArray location = reply->rawHeader("Location");
        if (location.isEmpty())
            return done(failure(step, statusOf(reply) ? QString("HTTP %1, expected a redirect").arg(statusOf(reply))
                                                      : reply->errorString()), {});
        QHash<QString, QString> values;
        for (const auto &[name, value] : QUrlQuery(QUrl::fromEncoded(location)).queryItems(QUrl::FullyDecoded))
            if (!values.contains(name))
                values.insert(name, value);
        done({}, values);
    });
}
