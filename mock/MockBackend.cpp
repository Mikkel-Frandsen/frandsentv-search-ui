#include "MockBackend.h"

#include <QCryptographicHash>
#include <QDebug>
#include <QFont>
#include <QLinearGradient>
#include <QPainter>
#include <QTimer>

#include <algorithm>
#include <utility>

namespace {

struct Media { const char *type; int id; const char *title; int year; const char *poster; };
struct Person { int id; const char *name; };

// poster: a TMDB path, "" = drawn by drawArt(), nullptr = the field is missing
const Media kMedia[] = {
    {"movie", 155, "The Dark Knight", 2008, "/qJ2tW6WMUDux911r6m7haRef0WH.jpg"},
    {"movie", 272, "Batman Begins", 2005, ""},
    {"movie", 414906, "The Batman", 2022, ""},
    {"movie", 268, "Batman", 1989, ""},
    {"movie", 364, "Batman Returns", 1992, ""},
    {"movie", 414, "Batman Forever", 1995, nullptr},
    {"tv", 2098, "Batman: The Animated Series", 1992, ""},
    {"movie", 49026, "The Dark Knight Rises", 2012, ""},
    {"movie", 603, "The Matrix", 1999, ""},
    {"movie", 604, "The Matrix Reloaded", 2003, ""},
    {"movie", 605, "The Matrix Revolutions", 2003, nullptr},
    {"movie", 624860, "The Matrix Resurrections", 2021, ""},
    {"movie", 238, "The Godfather", 1972, "/3bhkrj58Vtu7enYsRolD1fZdja1.jpg"},
    {"movie", 240, "The Godfather Part II", 1974, "/bMadFzhjy9T7R8J48QGq1ngWNAK.jpg"},
    {"movie", 278, "The Shawshank Redemption", 1994, "/lyQBXzOQSuE59IsHyhrp0qIiPAz.jpg"},
    {"movie", 424, "Schindler's List", 1993, "/sF1U4EUQS8YHUYjNl3pMGNIQyr0.jpg"},
    {"movie", 129, "Spirited Away", 2001, "/39wmItIWsg5sZMyRUHLkWBcuVCM.jpg"},
    {"movie", 389, "12 Angry Men", 1957, "/ow3wq89wM8qd5X7hWKxiRfsFf9C.jpg"},
    {"movie", 372058, "Your Name.", 2016, "/q719jXXEzOoYaps6babgKnONONX.jpg"},
    {"movie", 496243, "Parasite", 2019, "/7IiTTgloJzvGI1TAYymCfbfl3vT.jpg"},
    {"movie", 497, "The Green Mile", 1999, "/o0lO84GI7qrG6XFvtsPOSV7CTNa.jpg"},
    {"movie", 680, "Pulp Fiction", 1994, "/d5iIlFn5s0ImszYzBPb8JPIfbXD.jpg"},
    {"movie", 13, "Forrest Gump", 1994, "/arw2vcBveWOVZr6pxd9XTd1TdQa.jpg"},
    {"movie", 429, "The Good, the Bad and the Ugly", 1966, "/bX2xnavhMYjWDoZp1VM6VnU1xwe.jpg"},
    {"movie", 122, "The Lord of the Rings: The Return of the King", 2003, "/rCzpDGLbOoPwLjy3OAm5NUPOTrC.jpg"},
    {"movie", 769, "GoodFellas", 1990, "/aKuFiU82s5ISJpGZp7YkIr3kCUd.jpg"},
    {"movie", 569094, "Spider-Man: Across the Spider-Verse", 2023, "/8Vt6mWEReuy4Of61Lnj5Xj704m8.jpg"},
    {"movie", 550, "Fight Club", 1999, ""},
    {"movie", 157336, "Interstellar", 2014, ""},
    {"movie", 27205, "Inception", 2010, ""},
    {"movie", 438631, "Dune", 2021, ""},
    {"movie", 872585, "Oppenheimer", 2023, ""},
    {"tv", 1396, "Breaking Bad", 2008, ""},
    {"tv", 60059, "Better Call Saul", 2015, ""},
    {"tv", 1399, "Game of Thrones", 2011, ""},
    {"tv", 100088, "The Last of Us", 2023, ""},
    {"tv", 2316, "The Office", 2005, ""},
    {"tv", 1398, "The Sopranos", 1999, ""},
    {"tv", 1438, "The Wire", 2002, nullptr},
    {"tv", 66732, "Stranger Things", 2016, ""},
    {"tv", 95396, "Severance", 2022, ""},
    {"tv", 87108, "Chernobyl", 2019, ""},
    {"tv", 70523, "Dark", 2017, ""},
    {"tv", 1668, "Friends", 1994, ""},
};

const Person kPeople[] = {
    {3894, "Christian Bale"}, {2232, "Michael Keaton"}, {11288, "Robert Pattinson"},
    {6384, "Keanu Reeves"}, {530, "Carrie-Anne Moss"}, {2975, "Laurence Fishburne"},
    {525, "Christopher Nolan"}, {2037, "Cillian Murphy"}, {1892, "Matt Damon"},
    {31, "Tom Hanks"}, {2524, "Tom Hardy"}, {287, "Brad Pitt"}, {819, "Edward Norton"},
    {17419, "Bryan Cranston"}, {1253360, "Pedro Pascal"}, {1019, "Mads Mikkelsen"},
    {505710, "Zendaya"}, {234352, "Margot Robbie"},
};

} // namespace

MockBackend::MockBackend(int fixedDelayMs, bool generatedArt, QObject *parent)
    : QObject(parent), m_fixedDelayMs(fixedDelayMs)
{
    int n = 0;
    for (const Media &m : kMedia) {
        const QString title = QString::fromUtf8(m.title);
        QVariantMap r{{"kind", "media"}, {"type", m.type}, {"title", title}, {"year", m.year}};
        // Ids as numbers and as text, like a backend that isn't consistent about it
        r["tmdbId"] = ++n % 2 ? QVariant(m.id) : QVariant(QString::number(m.id));
        if (m.poster)
            r["poster"] = *m.poster && !generatedArt ? QString::fromLatin1(m.poster) : drawArt(title, false);
        m_catalogue << r;
    }
    for (const Person &p : kPeople) {
        const QString name = QString::fromUtf8(p.name);
        QVariantMap r{{"kind", "person"}, {"id", p.id}, {"name", name}};
        if (++n % 4)                    // every fourth has no photo
            r["imgPath"] = drawArt(name, true);
        m_catalogue << r;
    }
}

// Special words, for trying the slow and broken cases:
//   timeout   never answered
//   flaky     not answered the first time, answered on "Try again"
//   slow      answered after 12 s, when the page has already given up waiting
void MockBackend::search(const QString &type, const QString &text, const QString &id)
{
    const int requestId = id.toInt();
    const QString word = text.trimmed().toLower();
    const bool special = word == "timeout" || word == "flaky" || word == "slow";

    if (word == "timeout" || (word == "flaky" && ++m_asked[word] % 2 == 1)) {
        qInfo().noquote() << "request" << id << type << '"' + text + '"' << "-> no answer";
        return;
    }
    const int delay = word == "slow" ? 12000
        : m_fixedDelayMs >= 0 ? m_fixedDelayMs
        : requestId % 2 ? 1800 : 250;   // every other answer overtakes the one before it
    const QVariantList results = find(type, special ? QStringLiteral("the") : word);

    qInfo().noquote() << "request" << id << type << '"' + text + '"' << "-> answer in" << delay << "ms";
    QTimer::singleShot(delay, this, [this, requestId, results] {
        qInfo() << "answer " << requestId << "with" << results.size() << "results";
        emit searchResultsReceived(requestId, results);
    });
}

QVariantList MockBackend::find(const QString &type, const QString &text) const
{
    QVariantList out;
    for (const QVariant &v : m_catalogue) {
        const QVariantMap r = v.toMap();
        const QString kind = r["kind"].toString();
        if (type != "multi" && type != kind && type != r["type"].toString())
            continue;
        if (r[kind == "person" ? "name" : "title"].toString().contains(text, Qt::CaseInsensitive))
            out << r;
    }
    // Best match first, people and titles together: names that start with the
    // text, then other words that do, then the rest. Shorter names win a tie.
    const auto rank = [&text](const QVariant &v) {
        const QVariantMap r = v.toMap();
        const QString name = r[r["kind"] == "person" ? "name" : "title"].toString();
        const int group = name.startsWith(text, Qt::CaseInsensitive) ? 0
            : name.contains(' ' + text, Qt::CaseInsensitive) ? 1 : 2;
        return std::pair(group, name.size());
    };
    std::stable_sort(out.begin(), out.end(), [&](const QVariant &a, const QVariant &b) { return rank(a) < rank(b); });
    if (type == "multi")
        out = out.mid(0, 20);           // All gives the best 20, a filter gives everything it has
    return out;
}

// A simple coloured picture, saved as a temporary file
QString MockBackend::drawArt(const QString &name, bool person) const
{
    const QByteArray hash = QCryptographicHash::hash(name.toUtf8(), QCryptographicHash::Md5);
    const int hue = static_cast<uchar>(hash[0]) * 359 / 255;
    QImage image(person ? QSize(185, 278) : QSize(342, 513), QImage::Format_RGB32);
    QPainter p(&image);
    p.setRenderHint(QPainter::Antialiasing);
    QLinearGradient sky(0, 0, 0, image.height());
    sky.setColorAt(0, QColor::fromHsv(hue, 130, person ? 170 : 150));
    sky.setColorAt(1, QColor::fromHsv((hue + 40) % 360, 170, 60));
    p.fillRect(image.rect(), sky);
    p.setPen(Qt::NoPen);
    if (person) {
        p.setBrush(QColor::fromHsv(hue, 60, 230));
        p.drawEllipse(QPointF(92, 115), 42, 50);
        p.drawEllipse(QPointF(92, 270), 88, 92);
    } else {
        p.setBrush(QColor::fromHsv((hue + 180) % 360, 90, 220, 130));
        const int r = 60 + static_cast<uchar>(hash[1]) / 4;
        p.drawEllipse(QPointF(60 + static_cast<uchar>(hash[2]) * 220 / 255, 190), r, r);
        QFont font;
        font.setPixelSize(44);
        font.setBold(true);
        p.setFont(font);
        p.setPen(Qt::white);
        p.drawText(image.rect().adjusted(24, 24, -24, -28), Qt::AlignBottom | Qt::AlignLeft | Qt::TextWordWrap, name);
    }
    p.end();
    const QString path = m_artDir.filePath(QString::fromLatin1(hash.toHex()) + ".png");
    image.save(path);
    return "file://" + path;
}
