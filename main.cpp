#include <QtCore>
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>

static QString pathOf(const QUrl &u) { return u.isLocalFile() ? u.toLocalFile() : u.toString(); }

static QString normalize(QString t) {
    t.remove(QRegularExpression("[\\x{064B}-\\x{065F}\\x{0640}]"));
    for (QChar c : QString("أإآ")) t.replace(c, QString("ا")[0]);
    t.replace(QString("ة")[0], QString("ه")[0]);
    t.replace(QString("ى")[0], QString("ي")[0]);
    return t.toLower();
}

class Store : public QObject {
    Q_OBJECT
    Q_PROPERTY(int revision MEMBER rev NOTIFY changed)
public:
    Store() {
        QString dir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
        QDir().mkpath(dir);
        path = dir + "/amanati.json";
        if (QFile::exists(path)) usable = read(path, docs);
    }
    Q_INVOKABLE QVariantList search(const QString &q) const {
        QVariantList out;
        const auto words = normalize(q).split(' ', Qt::SkipEmptyParts);
        for (int i = 0; i < docs.size(); ++i) {
            QVariantMap d = docs[i].toObject().toVariantMap();
            QStringList text;
            for (auto it = d.cbegin(); it != d.cend(); ++it)
                if (it.key() != "fileData") text << it.value().toString();
            const QString all = normalize(text.join(' '));
            bool match = true;
            for (const auto &w : words) match = match && all.contains(w);
            if (!match) continue;
            d.remove("fileData");
            d["index"] = i;
            out << d;
        }
        return out;
    }
    Q_INVOKABLE int count(const QString &type) const {
        int n = 0;
        for (const auto &v : docs) n += v.toObject()["type"].toString() == type;
        return n;
    }
    // يرجع نصا فارغا عند النجاح، وإلا رسالة الخطأ
    Q_INVOKABLE QString save(const QVariantMap &rec, int index, const QUrl &file) {
        QJsonObject d = index >= 0 ? docs[index].toObject() : QJsonObject();
        for (auto it = rec.cbegin(); it != rec.cend(); ++it) d[it.key()] = it.value().toString().trimmed();
        if (d["serial"].toString().isEmpty() || d["subject"].toString().isEmpty()) return "املأ الرقم والموضوع";
        if (!file.isEmpty()) {
            QFile f(pathOf(file));
            if (!f.open(QIODevice::ReadOnly)) return "تعذر قراءة الملف";
            QByteArray bytes = f.read(2 * 1024 * 1024 + 1);
            if (bytes.size() > 2 * 1024 * 1024) return "الملف أكبر من 2 ميغابايت";
            d["fileName"] = QFileInfo(f.fileName()).fileName();
            d["fileData"] = QString::fromLatin1(bytes.toBase64());
        }
        QJsonArray next = docs;
        if (index >= 0) next[index] = d; else next.prepend(d);
        return commit(next) ? "" : "تعذر الحفظ";
    }
    Q_INVOKABLE void remove(int index) {
        QJsonArray next = docs;
        next.removeAt(index);
        commit(next);
    }
    Q_INVOKABLE QString backup(const QUrl &to) const {
        QFile f(pathOf(to));
        QByteArray bytes = QJsonDocument(docs).toJson();
        bool ok = f.open(QIODevice::WriteOnly | QIODevice::Truncate) && f.write(bytes) == bytes.size() && f.flush();
        return ok ? "تم حفظ النسخة" : "تعذر حفظ النسخة";
    }
    Q_INVOKABLE QString restore(const QUrl &from) {
        QJsonArray list;
        if (!read(pathOf(from), list)) return "ملف النسخة غير صحيح";
        usable = true;
        return commit(list) ? "تمت الاستعادة" : "تعذر الحفظ";
    }
signals:
    void changed();
private:
    static bool read(const QString &p, QJsonArray &out) {
        QFile f(p);
        if (!f.open(QIODevice::ReadOnly)) return false;
        QJsonDocument j = QJsonDocument::fromJson(f.readAll());
        if (!j.isArray()) return false;
        for (const auto &v : j.array())
            if (v.toObject()["serial"].toString().isEmpty()) return false;
        out = j.array();
        return true;
    }
    bool commit(const QJsonArray &next) {
        QSaveFile f(path);
        QByteArray bytes = QJsonDocument(next).toJson();
        if (!usable || !f.open(QIODevice::WriteOnly) || f.write(bytes) != bytes.size() || !f.commit()) return false;
        docs = next;
        ++rev;
        emit changed();
        return true;
    }
    QString path;
    QJsonArray docs;
    bool usable = true;
    int rev = 0;
};

int main(int argc, char **argv) {
    QGuiApplication app(argc, argv);
    app.setApplicationName("Amanati");
    QQuickStyle::setStyle("Material");
    Store store;
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("store", &store);
    engine.load(QUrl("qrc:/app/Main.qml"));
    return engine.rootObjects().isEmpty() ? 1 : app.exec();
}
#include "main.moc"
