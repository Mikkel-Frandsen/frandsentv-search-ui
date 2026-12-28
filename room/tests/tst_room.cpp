#include "FakeBluez.h"
#include "FakePhilips.h"
#include "RoomControl.h"

#include <QTemporaryDir>
#include <QTest>

// RoomControl against a fake BlueZ and fake Philips servers. Needs its own message bus:
// dbus-run-session -- tst_room
class TestRoom : public QObject
{
    Q_OBJECT

    std::unique_ptr<QTemporaryDir> dir;
    std::unique_ptr<FakeBluez> bluez;
    std::unique_ptr<FakePhilips> philips;
    std::unique_ptr<RoomControl> room;

    QVariantMap light() const { return room->lights().value(0).toMap(); }
    QVariantMap purifier() const { return room->purifier(); }
    void restart() { room.reset(new RoomControl(dir->path(), QDBusConnection::sessionBus(), philips->servers())); }
    void write(const QString &name, const QByteArray &text)
    {
        QFile file(dir->filePath(name));
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.write(text);
    }
    void withLight()
    {
        write("room.json", R"({"lights":[{"address":"AA:BB:CC:DD:EE:FF","name":"Hue strip"}]})");
        restart();
    }
    void withPurifier()
    {
        room->sendCode("me+tv@example.com");
        QTRY_COMPARE(purifier()["signIn"].toString(), "code");
        room->signIn("123456");
        QTRY_VERIFY(purifier()["added"].toBool());
    }

private slots:
    void init()
    {
        dir.reset(new QTemporaryDir);
        bluez.reset(new FakeBluez(QDBusConnection::connectToBus(QDBusConnection::SessionBus, "fake")));
        philips.reset(new FakePhilips);
        write("philips-ids", "tenant,air,home\n");
        restart();
    }
    void cleanup()
    {
        room.reset();
        bluez.reset();
        QDBusConnection::disconnectFromBus("fake");
        philips.reset();
    }

    // ---- lights ----
    void readsTheLight()
    {
        withLight();
        bluez->power = 1;
        bluez->brightness = 102;
        room->open();
        QVERIFY(light()["busy"].toBool());
        QTRY_VERIFY(light()["known"].toBool());
        QCOMPARE(light()["on"].toBool(), true);
        QCOMPARE(light()["percent"].toInt(), 40);
        QVERIFY(bluez->log.isEmpty());              // opening the panel changes nothing
    }
    void dimsAndTurnsOff()
    {
        withLight();
        room->open();
        QTRY_VERIFY(light()["known"].toBool());
        room->setLight(bluez->address, true, 10);
        QCOMPARE(light()["percent"].toInt(), 10);   // shown at once
        QTRY_VERIFY(!light()["busy"].toBool());
        room->setLight(bluez->address, false, 10);
        QTRY_VERIFY(!light()["busy"].toBool());
        QCOMPARE(bluez->log, QStringList({"combined 010101020119", "power 00"}));
        QCOMPARE(light()["percent"].toInt(), 10);   // kept for turning on again
    }
    void holdingRightSendsOnlyTheNewest()
    {
        withLight();
        room->open();
        QTRY_VERIFY(light()["known"].toBool());
        bluez->writeDelay = 100;
        for (int percent : {10, 20, 30, 40, 50})
            room->setLight(bluez->address, true, percent);
        QTRY_VERIFY(!light()["busy"].toBool());
        QCOMPARE(bluez->log.size(), 2);
        QCOMPARE(Hue::percent(uchar(bluez->brightness)), 50);
    }
    void lightWithoutTheCombinedControl()
    {
        withLight();
        bluez->hasCombined = false;
        room->setLight(bluez->address, true, 100);
        QTRY_COMPARE(bluez->log, QStringList({"power 01", "brightness fe"}));
    }
    void closingFinishesTheChangeAndDisconnects()
    {
        withLight();
        room->open();
        room->setLight(bluez->address, true, 20);
        room->close();
        QTRY_COMPARE(bluez->log.size(), 1);
        QTRY_VERIFY(!bluez->connected);
    }
    void connectsAgainWhenTheConnectionWasLost()
    {
        withLight();
        bluez->hasCombined = false;
        room->open();
        QTRY_VERIFY(light()["known"].toBool());
        bluez->dropNextWrite = true;
        room->setLight(bluez->address, true, 50);
        QTRY_COMPARE(bluez->log.size(), 2);
        QCOMPARE(bluez->connects, 2);
        QTRY_VERIFY(!light()["busy"].toBool());
        QCOMPARE(light()["error"].toString(), "");
    }
    void saysWhyALightFails()
    {
        withLight();
        bluez->inReach = false;
        room->open();
        QTRY_VERIFY(light()["error"].toString().startsWith("Can't reach the light"));
        bluez->inReach = true;
        room->open();                               // trying again works
        QTRY_VERIFY(light()["known"].toBool());
        QCOMPARE(light()["error"].toString(), "");
    }
    void saysWhenBluetoothIsOffOrMissing()
    {
        withLight();
        bluez->powered = false;
        room->open();
        QTRY_COMPARE(light()["error"].toString(), "Bluetooth is off on this computer.");
        QDBusConnection("fake").unregisterService("org.bluez");
        room->open();
        QTRY_VERIFY(light()["error"].toString().startsWith("This computer has no Bluetooth"));
    }
    void findsAndPairsALight()
    {
        bluez->paired = false;
        room->open();
        room->findLights();
        QTRY_COMPARE(room->finder()["found"].toList().size(), 1);
        room->addLight(bluez->address);
        QCOMPARE(room->finder()["pairing"].toString(), bluez->address);
        QTRY_COMPARE(room->lights().size(), 1);
        QVERIFY(bluez->agentAsked);
        QCOMPARE(light()["name"].toString(), "Hue strip");
        QTRY_VERIFY(light()["known"].toBool());
        restart();                                  // it is remembered
        QCOMPARE(room->lights().size(), 1);
        room->removeLight(bluez->address);
        restart();
        QCOMPARE(room->lights().size(), 0);
    }
    void pairingRefused()
    {
        bluez->paired = false;
        bluez->discoverable = false;
        room->findLights();
        QTRY_COMPARE(room->finder()["found"].toList().size(), 1);
        room->addLight(bluez->address);
        QTRY_VERIFY(room->finder()["error"].toString().contains("Make Discoverable"));
        QVERIFY(room->lights().isEmpty());
        bluez->discoverable = true;                 // and trying again works
        room->findLights();
        QTRY_COMPARE(room->finder()["found"].toList().size(), 1);
        room->addLight(bluez->address);
        QTRY_COMPARE(room->lights().size(), 1);
    }

    // ---- purifier ----
    void withoutTheIds()
    {
        QFile::remove(dir->filePath("philips-ids"));
        restart();
        QCOMPARE(purifier()["available"].toBool(), false);
        QCOMPARE(purifier()["idsFile"].toString(), dir->filePath("philips-ids"));
        room->sendCode("me+tv@example.com");
        room->setPurifier("off");
        room->open();
    }
    void signsIn()
    {
        room->sendCode("wrong");
        QTRY_VERIFY(purifier()["signInError"].toString().contains("Invalid email"));
        room->sendCode("me+tv@example.com");
        QTRY_COMPARE(purifier()["signIn"].toString(), "code");
        room->signIn("000000");
        QTRY_VERIFY(purifier()["signInError"].toString().contains("Invalid code"));
        QCOMPARE(purifier()["signIn"].toString(), "code");      // can be typed again
        room->signIn("123456");
        QTRY_VERIFY(purifier()["added"].toBool());
        QCOMPARE(purifier()["name"].toString(), "Bedroom air");
        QCOMPARE(purifier()["signInError"].toString(), "");
        const QFile::Permissions others = QFile::ReadGroup | QFile::WriteGroup | QFile::ReadOther | QFile::WriteOther;
        QVERIFY(!(QFile::permissions(dir->filePath("room.json")) & others));
        restart();
        QVERIFY(purifier()["added"].toBool());
    }
    void fallsBackToTheOtherPhilipsApp()
    {
        philips->airPlusHasDevices = false;
        withPurifier();
        QCOMPARE(philips->requests.count("/self/device"), 2);
    }
    void setsThePurifier()
    {
        withPurifier();
        room->open();
        QTRY_COMPARE(purifier()["mode"].toString(), "off");
        QCOMPARE(philips->clientId, "01234567-89ab-cdef-0123-456789abcdef_p1_frandsentv");
        QVERIFY(philips->commands.isEmpty());
        room->setPurifier("sleep");
        QCOMPARE(purifier()["mode"].toString(), "sleep");
        QVERIFY(purifier()["busy"].toBool());
        QTRY_VERIFY(!purifier()["busy"].toBool());
        QCOMPARE(philips->commands, QStringList({"power 1", "mode 17"}));
        QVERIFY(philips->on && philips->mode == 17);
        room->setPurifier("medium");
        QTRY_VERIFY(!purifier()["busy"].toBool());
        QCOMPARE(purifier()["mode"].toString(), "medium");
        room->setPurifier("turbo");
        QTRY_VERIFY(!purifier()["busy"].toBool());
        room->setPurifier("off");
        QTRY_VERIFY(!purifier()["busy"].toBool());
        QCOMPARE(philips->commands.mid(2), QStringList({"mode 1", "mode 18", "power 0"}));
        QCOMPARE(purifier()["error"].toString(), "");
    }
    void sendsAgainUntilConfirmed()
    {
        withPurifier();
        philips->applyAfter = 2;
        room->setPurifier("sleep");
        QTRY_VERIFY(philips->on && philips->mode == 17);
        QTRY_VERIFY(!purifier()["busy"].toBool());
        QCOMPARE(purifier()["error"].toString(), "");
    }
    void closingFinishesThePurifierToo()
    {
        philips->on = true;
        withPurifier();
        room->open();
        room->setPurifier("off");
        room->close();
        QTRY_VERIFY(!philips->on);
        QTRY_COMPARE(philips->client->state(), QAbstractSocket::UnconnectedState);
        QCOMPARE(purifier()["error"].toString(), "");
    }
    void lostConnection()
    {
        withPurifier();
        room->open();
        QTRY_COMPARE(purifier()["mode"].toString(), "off");
        philips->client->abort();
        QTRY_VERIFY(!purifier()["error"].toString().isEmpty());
        room->open();
        QTRY_COMPARE(purifier()["mode"].toString(), "off");
        QCOMPARE(purifier()["error"].toString(), "");
    }
    void renewsTheSignIn()
    {
        withPurifier();
        auto expire = [this] {
            QFile file(dir->filePath("room.json"));
            QVERIFY(file.open(QIODevice::ReadOnly));
            QJsonObject saved = QJsonDocument::fromJson(file.readAll()).object();
            QJsonObject session = saved["session"].toObject();
            session["expires"] = "2020-01-01T00:00:00Z";
            saved["session"] = session;
            file.close();
            write("room.json", QJsonDocument(saved).toJson());
            restart();
        };
        for (int i = 1; i <= 2; ++i) {              // twice: the new refresh token was saved
            expire();
            room->open();
            QTRY_COMPARE(purifier()["mode"].toString(), "off");
            QCOMPARE(philips->refreshes, i);
        }
        expire();
        philips->refreshes = 9;                     // Philips no longer accepts it
        room->open();
        QTRY_VERIFY(purifier()["error"].toString().startsWith("Sign in to Philips again"));
    }
    void silentPurifier()
    {
        withPurifier();
        philips->answers = false;
        room->setPurifier("sleep");
        QTRY_VERIFY_WITH_TIMEOUT(!purifier()["error"].toString().isEmpty(), 25000);
        QCOMPARE(purifier()["error"].toString(), "The purifier didn't confirm the change.");
        QVERIFY(!purifier()["busy"].toBool());
    }
};

QTEST_GUILESS_MAIN(TestRoom)
#include "tst_room.moc"
