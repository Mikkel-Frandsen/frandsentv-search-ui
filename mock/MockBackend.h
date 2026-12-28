#pragma once

#include <QHash>
#include <QObject>
#include <QTemporaryDir>
#include <QVariantList>

// Stands in for the FrandsenTV core: same signal and method as the real one,
// a small made-up catalogue, and answers that come late and out of order.
class MockBackend : public QObject
{
    Q_OBJECT

public:
    // fixedDelayMs < 0: uneven delays, so answers overtake each other
    // generatedArt: draw every image locally instead of using TMDB
    explicit MockBackend(int fixedDelayMs = -1, bool generatedArt = false, QObject *parent = nullptr);

    Q_INVOKABLE void search(const QString &type, const QString &text, const QString &id);

signals:
    void searchResultsReceived(const int &requestId, const QVariantList &results);

private:
    QVariantList find(const QString &type, const QString &text) const;
    QString drawArt(const QString &name, bool person) const;

    int m_fixedDelayMs;
    QTemporaryDir m_artDir;
    QVariantList m_catalogue;
    QHash<QString, int> m_asked;    // how often a special word was searched
};
