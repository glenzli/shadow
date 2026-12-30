#pragma once

#include <QObject>
#include <QString>
#include <QVariantList>
#include <QVariantMap>

class QSettings;

// Profile-scoped overrides for independently enabled photo commands.
class ShortcutPreferences final : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap bindings READ bindings NOTIFY bindingsChanged)
    Q_PROPERTY(QVariantList rows READ rows NOTIFY bindingsChanged)
    Q_PROPERTY(bool customized READ customized NOTIFY bindingsChanged)

public:
    explicit ShortcutPreferences(QSettings& settings, QObject* parent = nullptr);

    [[nodiscard]] QVariantMap bindings() const;
    [[nodiscard]] QVariantList rows() const;
    [[nodiscard]] bool customized() const { return !overrides_.isEmpty(); }

    // An empty reply means the complete resulting key map was saved.
    Q_INVOKABLE QString assign(const QString& action, int key, int modifiers);
    Q_INVOKABLE QString restoreDefaults();
    void retranslate() { emit bindingsChanged(); }

signals:
    void bindingsChanged();

private:
    QString save(const QVariantMap& next);

    QSettings& settings_;
    QVariantMap overrides_;
};
