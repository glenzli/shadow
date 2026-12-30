#include "shortcut_preferences.hpp"

#include <QGuiApplication>
#include <QSettings>
#include <QTemporaryDir>

#include <cstdlib>
#include <iostream>

using namespace Qt::StringLiterals;

namespace {

bool expect(const bool condition, const char* message) {
    if (!condition) {
        std::cerr << message << '\n';
    }
    return condition;
}

QStringList binding(const ShortcutPreferences& preferences, const QString& action) {
    return preferences.bindings().value(action).toStringList();
}

} // namespace

int main(int argc, char** argv) {
    qputenv("QT_QPA_PLATFORM", QByteArrayLiteral("offscreen"));
    const QGuiApplication application(argc, argv);
    const QTemporaryDir temp;
    if (!temp.isValid()) {
        return EXIT_FAILURE;
    }

    const auto file = temp.filePath(u"shortcuts.ini"_s);
    {
        QSettings settings(file, QSettings::IniFormat);
        ShortcutPreferences prefs(settings);
        if (!expect(binding(prefs, u"like"_s) == QStringList{u"L"_s}, "Like default")
            || !expect(binding(prefs, u"rating5"_s) == QStringList{u"5"_s}, "rating default")
            || !expect(!prefs.assign(u"like"_s, Qt::Key_P, 0).isEmpty(), "reject Review collision")
            || !expect(!prefs.assign(u"like"_s, Qt::Key_Left, Qt::ShiftModifier).isEmpty(),
                       "reserve range selection")
            || !expect(!prefs.assign(u"nextEdit"_s, Qt::Key_X, 0).isEmpty(),
                       "reserve the paint shortcut")
            || !expect(prefs.assign(u"like"_s, Qt::Key_Y, 0).isEmpty(),
                       "allow the same key in disjoint workspaces")
            || !expect(prefs.assign(u"pick"_s, Qt::Key_K, 0).isEmpty(), "free the old binding")
            || !expect(prefs.assign(u"unflag"_s, Qt::Key_P, 0).isEmpty(), "move a previously used key")
            || !expect(prefs.assign(u"pick"_s, Qt::Key_U, 0).isEmpty(), "swap the original keys")) {
            return EXIT_FAILURE;
        }
    }

    {
        QSettings settings(file, QSettings::IniFormat);
        ShortcutPreferences prefs(settings);
        QSettings other(temp.filePath(u"another-profile.ini"_s), QSettings::IniFormat);
        const ShortcutPreferences untouched(other);

        if (!expect(binding(prefs, u"like"_s) == QStringList{u"Y"_s}, "reload Like override")
            || !expect(binding(prefs, u"pick"_s) == QStringList{u"U"_s}, "reload swapped pick key")
            || !expect(binding(prefs, u"unflag"_s) == QStringList{u"P"_s}, "reload swapped unflag key")
            || !expect(binding(untouched, u"like"_s) == QStringList{u"L"_s}, "profile isolation")
            || !expect(prefs.restoreDefaults().isEmpty(), "restore defaults")) {
            return EXIT_FAILURE;
        }
    }

    QSettings settings(file, QSettings::IniFormat);
    const ShortcutPreferences defaults(settings);
    return expect(!defaults.customized(), "persist restored settings")
        && expect(binding(defaults, u"pick"_s) == QStringList{u"P"_s}, "restored pick")
        && expect(binding(defaults, u"like"_s) == QStringList{u"L"_s}, "restored Like")
        ? EXIT_SUCCESS : EXIT_FAILURE;
}
