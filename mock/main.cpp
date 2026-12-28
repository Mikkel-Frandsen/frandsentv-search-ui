#include "MockBackend.h"
#include "RoomControl.h"

#include <QCommandLineParser>
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlComponent>
#include <QQmlContext>
#include <memory>

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);

    QCommandLineParser args;
    args.setApplicationDescription("FrandsenTV search page with a mock backend");
    args.addHelpOption();
    args.addOption({"delay", "Answer every request after <ms> instead of out of order.", "ms", "-1"});
    args.addOption({"generated-art", "Draw all images locally instead of loading them from TMDB."});
    args.addOption({"app", "Run the whole app (Main.qml) with stand-ins, not only the search page."});
    args.addOption({"room", "With --app: control the real lights and purifier, not stand-ins."});
    args.addOption({"fullscreen", "Start in full screen (F11 toggles it)."});
    args.process(app);

    MockBackend backend(args.value("delay").toInt(), args.isSet("generated-art"));

    QQmlApplicationEngine engine;
    engine.addImportPath(QStringLiteral(DEMO_DIR "/stubs"));    // the app's C++ types
    QQmlComponent stub(&engine, QUrl::fromLocalFile(DEMO_DIR "/RoomStub.qml"));
    std::unique_ptr<QObject> room(args.isSet("room") ? new RoomControl : stub.create());
    engine.rootContext()->setContextProperty("roomControl", room.get());
    engine.setInitialProperties({
        {"backend", QVariant::fromValue(&backend)},
        {"startFullscreen", args.isSet("fullscreen")},
    });
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app,
                     [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.load(QUrl::fromLocalFile(args.isSet("app") ? DEMO_DIR "/App.qml" : DEMO_DIR "/Demo.qml"));
    const int result = app.exec();
    engine.rootContext()->setContextProperty("roomControl", nullptr);
    return result;
}
