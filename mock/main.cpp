#include "MockBackend.h"

#include <QCommandLineParser>
#include <QGuiApplication>
#include <QQmlApplicationEngine>

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);

    QCommandLineParser args;
    args.setApplicationDescription("FrandsenTV search page with a mock backend");
    args.addHelpOption();
    args.addOption({"delay", "Answer every request after <ms> instead of out of order.", "ms", "-1"});
    args.addOption({"generated-art", "Draw all images locally instead of loading them from TMDB."});
    args.addOption({"app", "Run the whole app (Main.qml) with stand-ins, not only the search page."});
    args.addOption({"fullscreen", "Start in full screen (F11 toggles it)."});
    args.process(app);

    MockBackend backend(args.value("delay").toInt(), args.isSet("generated-art"));

    QQmlApplicationEngine engine;
    engine.addImportPath(QStringLiteral(DEMO_DIR "/stubs"));    // the app's C++ types
    engine.setInitialProperties({
        {"backend", QVariant::fromValue(&backend)},
        {"startFullscreen", args.isSet("fullscreen")},
    });
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app,
                     [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.load(QUrl::fromLocalFile(args.isSet("app") ? DEMO_DIR "/App.qml" : DEMO_DIR "/Demo.qml"));
    return app.exec();
}
