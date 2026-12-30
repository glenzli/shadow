#include "shortcut_preferences.hpp"

#include <QCoreApplication>
#include <QKeySequence>
#include <QSettings>
#include <QStringList>

#include <algorithm>
#include <array>
#include <utility>

namespace {

enum Scope : unsigned {
    review = 1U,
    comparison = 2U,
    precision = 4U,
};

struct Command {
    const char* id;
    const char* label;
    unsigned scopes;
    const char* key = "";
    QKeySequence::StandardKey standard = QKeySequence::UnknownKey;
};

constexpr auto setting = "ui/shortcuts/v1";
constexpr unsigned photo_decisions = review | comparison;
constexpr auto commands = std::array{
    Command{"pick", QT_TRANSLATE_NOOP("ShortcutPreferences", "Pick photo"), photo_decisions, "P"},
    Command{"reject", QT_TRANSLATE_NOOP("ShortcutPreferences", "Reject photo"), photo_decisions, "X"},
    Command{"unflag", QT_TRANSLATE_NOOP("ShortcutPreferences", "Clear flag"), photo_decisions, "U"},
    Command{"like", QT_TRANSLATE_NOOP("ShortcutPreferences", "Toggle Like"), photo_decisions, "L"},
    Command{"rating0", QT_TRANSLATE_NOOP("ShortcutPreferences", "Clear rating"), photo_decisions, "0"},
    Command{"rating1", QT_TRANSLATE_NOOP("ShortcutPreferences", "Rate 1 star"), photo_decisions, "1"},
    Command{"rating2", QT_TRANSLATE_NOOP("ShortcutPreferences", "Rate 2 stars"), photo_decisions, "2"},
    Command{"rating3", QT_TRANSLATE_NOOP("ShortcutPreferences", "Rate 3 stars"), photo_decisions, "3"},
    Command{"rating4", QT_TRANSLATE_NOOP("ShortcutPreferences", "Rate 4 stars"), photo_decisions, "4"},
    Command{"rating5", QT_TRANSLATE_NOOP("ShortcutPreferences", "Rate 5 stars"), photo_decisions, "5"},
    Command{"compare", QT_TRANSLATE_NOOP("ShortcutPreferences", "Compare selected photos"), review, "C"},
    Command{"reviewUndo", QT_TRANSLATE_NOOP("ShortcutPreferences", "Undo selection decision"),
            photo_decisions, "", QKeySequence::Undo},
    Command{"editUndo", QT_TRANSLATE_NOOP("ShortcutPreferences", "Undo edit"),
            precision, "", QKeySequence::Undo},
    Command{"editRedo", QT_TRANSLATE_NOOP("ShortcutPreferences", "Redo edit"),
            precision, "", QKeySequence::Redo},
    Command{"beforeAfter", QT_TRANSLATE_NOOP("ShortcutPreferences", "Toggle before and after"),
            precision, "Y"},
    Command{"maskOverlay", QT_TRANSLATE_NOOP("ShortcutPreferences", "Toggle mask overlay"),
            precision, "O"},
    Command{"previousEdit", QT_TRANSLATE_NOOP("ShortcutPreferences", "Previous photo"),
            precision, "Ctrl+Alt+Left"},
    Command{"nextEdit", QT_TRANSLATE_NOOP("ShortcutPreferences", "Next photo"),
            precision, "Ctrl+Alt+Right"},
};

QString name(const Command& command) {
    return QCoreApplication::translate("ShortcutPreferences", command.label);
}

QString id(const Command& command) {
    return QString::fromLatin1(command.id);
}

QList<QKeySequence> sequences(const Command& command, const QVariantMap& overrides) {
    if (const auto stored = overrides.constFind(id(command)); stored != overrides.cend()) {
        return {QKeySequence::fromString(stored->toString(), QKeySequence::PortableText)};
    }
    if (command.standard != QKeySequence::UnknownKey) {
        return QKeySequence::keyBindings(command.standard);
    }
    return {QKeySequence::fromString(QString::fromLatin1(command.key), QKeySequence::PortableText)};
}

bool availableKey(const QKeySequence& sequence, const unsigned scopes) {
    if (sequence.count() != 1) {
        return false;
    }
    const auto combination = sequence[0];
    switch (combination.key()) {
    case Qt::Key_unknown:
    case Qt::Key_Control:
    case Qt::Key_Shift:
    case Qt::Key_Alt:
    case Qt::Key_AltGr:
    case Qt::Key_Meta:
    case Qt::Key_CapsLock:
    case Qt::Key_NumLock:
    case Qt::Key_ScrollLock:
    case Qt::Key_Escape:
    case Qt::Key_Tab:
    case Qt::Key_Backtab:
    case Qt::Key_Return:
    case Qt::Key_Enter:
        return false;
    default:
        break;
    }

    switch (combination.key()) {
    case Qt::Key_Left:
    case Qt::Key_Right:
    case Qt::Key_Up:
    case Qt::Key_Down:
        return scopes == precision
            && combination.keyboardModifiers() == (Qt::ControlModifier | Qt::AltModifier);
    case Qt::Key_Plus:
    case Qt::Key_Equal:
    case Qt::Key_Minus:
        return false;
    case Qt::Key_X:
    case Qt::Key_BracketLeft:
    case Qt::Key_BracketRight:
        if ((scopes & precision) != 0U) {
            return false;
        }
        break;
    default:
        break;
    }

    if (combination.keyboardModifiers() == Qt::NoModifier) {
        switch (combination.key()) {
        case Qt::Key_PageUp:
        case Qt::Key_PageDown:
        case Qt::Key_Home:
        case Qt::Key_End:
        case Qt::Key_Space:
        case Qt::Key_Delete:
        case Qt::Key_Backspace:
            return false;
        default:
            break;
        }
    }

    constexpr std::array reserved{
        QKeySequence::Quit, QKeySequence::Close, QKeySequence::Open, QKeySequence::Save,
        QKeySequence::SaveAs, QKeySequence::Cut, QKeySequence::Copy, QKeySequence::Paste,
        QKeySequence::SelectAll, QKeySequence::Find,
    };
    return std::ranges::none_of(reserved, [&sequence](const auto key) {
        return QKeySequence::keyBindings(key).contains(sequence);
    });
}

const Command* conflict(
    const Command& action, const QKeySequence& requested, const QVariantMap& overrides
) {
    const auto other = std::ranges::find_if(commands, [&](const Command& command) {
        return &command != &action && (command.scopes & action.scopes) != 0U
            && sequences(command, overrides).contains(requested);
    });
    return other == commands.end() ? nullptr : &*other;
}

} // namespace

ShortcutPreferences::ShortcutPreferences(QSettings& settings, QObject* parent)
    : QObject(parent), settings_(settings) {
    const auto saved = settings_.value(QString::fromLatin1(setting)).toMap();
    for (const auto& command : commands) {
        if (!saved.contains(id(command))) {
            continue;
        }
        const auto key = sequences(command, saved).front();
        if (availableKey(key, command.scopes)) {
            overrides_.insert(id(command), key.toString(QKeySequence::PortableText));
        }
    }
    // Validate the whole saved map so swapped assignments survive a restart.
    for (const auto& command : commands) {
        if (overrides_.contains(id(command))
            && conflict(command, sequences(command, overrides_).front(), overrides_)) {
            overrides_.clear();
            break;
        }
    }
}

QVariantMap ShortcutPreferences::bindings() const {
    QVariantMap result;
    for (const auto& command : commands) {
        QStringList keys;
        for (const auto& key : sequences(command, overrides_)) {
            keys.append(key.toString(QKeySequence::PortableText));
        }
        result.insert(id(command), keys);
    }
    return result;
}

QVariantList ShortcutPreferences::rows() const {
    QVariantList result;
    for (const auto& command : commands) {
        QStringList keys;
        for (const auto& key : sequences(command, overrides_)) {
            keys.append(key.toString(QKeySequence::NativeText));
        }
        result.append(QVariantMap{
            {QStringLiteral("id"), id(command)},
            {QStringLiteral("title"), name(command)},
            {QStringLiteral("keys"), keys.join(QStringLiteral(" / "))},
            {QStringLiteral("section"), (command.scopes & precision) != 0U
                    ? tr("Precision") : tr("Review and comparison")},
        });
    }
    return result;
}

QString ShortcutPreferences::assign(const QString& action, const int key, const int modifiers) {
    const auto command = std::ranges::find_if(commands, [&](const Command& value) {
        return id(value) == action;
    });
    if (command == commands.end()) {
        return tr("This shortcut is unavailable.");
    }

    auto flags = Qt::KeyboardModifiers::fromInt(modifiers);
    flags.setFlag(Qt::KeypadModifier, false);
    const QKeySequence requested(QKeyCombination(flags, static_cast<Qt::Key>(key)));
    if (!availableKey(requested, command->scopes)) {
        return tr("This key is reserved. Press a different shortcut.");
    }
    if (const auto* other = conflict(*command, requested, overrides_)) {
        return tr("%1 is already used by %2 in this workspace.")
            .arg(requested.toString(QKeySequence::NativeText), name(*other));
    }

    auto next = overrides_;
    const auto defaults = sequences(*command, {});
    if (defaults.size() == 1 && defaults.front() == requested) {
        next.remove(action);
    } else {
        next.insert(action, requested.toString(QKeySequence::PortableText));
    }
    return save(next);
}

QString ShortcutPreferences::restoreDefaults() {
    return save({});
}

QString ShortcutPreferences::save(const QVariantMap& next) {
    if (next == overrides_) {
        return {};
    }
    settings_.setValue(QString::fromLatin1(setting), next);
    settings_.sync();
    if (settings_.status() != QSettings::NoError) {
        return tr("Could not save the shortcuts.");
    }
    overrides_ = next;
    emit bindingsChanged();
    return {};
}
