#include "reference_look_library.hpp"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>
#include <QSet>
#include <QUuid>
#include <algorithm>
#include <cmath>
#include <limits>
#include <utility>

namespace ReferenceLook {
namespace {

constexpr qsizetype maximum_styles = 128;
constexpr qsizetype maximum_name_length = 80;
constexpr qint64 maximum_library_bytes = 2 * 1024 * 1024;

bool validName(const QString& name) {
    return !name.isEmpty() && name.size() <= maximum_name_length
        && std::ranges::none_of(name, [](QChar c) { return c.category() == QChar::Other_Control; });
}

double strictNumber(const QJsonValue& number) {
    return number.toDouble(std::numeric_limits<double>::quiet_NaN());
}

Parameters unpack(const QJsonObject& object) {
    Parameters result;
    result.contrast = strictNumber(object.value(QStringLiteral("contrast")));
    result.saturation = strictNumber(object.value(QStringLiteral("saturation")));
    result.blending = strictNumber(object.value(QStringLiteral("blending")));
    result.balance = strictNumber(object.value(QStringLiteral("balance")));
    const auto wheels = object.value(QStringLiteral("wheels")).toArray();
    if (wheels.size() != static_cast<qsizetype>(result.wheels.size())) {
        result.contrast = std::numeric_limits<double>::quiet_NaN();
        return result;
    }
    for (qsizetype i = 0; i < wheels.size(); ++i) {
        const auto values = wheels.at(i).toArray();
        if (values.size() != 3) {
            result.contrast = std::numeric_limits<double>::quiet_NaN();
            return result;
        }
        result.wheels[static_cast<std::size_t>(i)] = {
            strictNumber(values.at(0)), strictNumber(values.at(1)), strictNumber(values.at(2))};
    }
    const auto curve = object.value(QStringLiteral("lightness")).toArray();
    for (const auto point : curve)
        result.lightness_curve.push_back(strictNumber(point));
    return result;
}

QJsonObject pack(const Parameters& look) {
    QJsonArray wheels;
    for (const auto& wheel : look.wheels)
        wheels.push_back(QJsonArray{wheel.hue, wheel.saturation, wheel.luminance});
    QJsonArray curve;
    for (const auto point : look.lightness_curve)
        curve.push_back(point);
    return {
        {QStringLiteral("contrast"), look.contrast},
        {QStringLiteral("saturation"), look.saturation},
        {QStringLiteral("blending"), look.blending},
        {QStringLiteral("balance"), look.balance},
        {QStringLiteral("wheels"), wheels},
        {QStringLiteral("lightness"), curve},
    };
}

bool validStrength(double strength) {
    return std::isfinite(strength) && strength > 0.0 && strength <= 1.0;
}

} // namespace

Library::Library(QString profile_root) {
    if (!profile_root.isEmpty()) {
        path_ = QDir(profile_root).filePath(QStringLiteral("reference-looks.json"));
        readable_ = load();
    }
}

bool Library::load() {
    const QFileInfo info(path_);
    if (info.isSymLink())
        return false;
    if (!info.exists())
        return true;
    if (!info.isFile() || info.size() > maximum_library_bytes)
        return false;

    QFile input(path_);
    if (!input.open(QIODevice::ReadOnly))
        return false;
    const auto object = QJsonDocument::fromJson(input.read(maximum_library_bytes + 1)).object();
    const auto values = object.value(QStringLiteral("styles"));
    if (object.value(QStringLiteral("version")).toInt() != 1 || !values.isArray()
        || values.toArray().size() > maximum_styles)
        return false;
    QVector<Style> loaded;
    QSet<QString> ids, names;
    for (const auto value : values.toArray()) {
        const auto entry = value.toObject();
        Style style{
            entry.value(QStringLiteral("id")).toString(),
            entry.value(QStringLiteral("name")).toString(),
            unpack(entry.value(QStringLiteral("parameters")).toObject()),
            strictNumber(entry.value(QStringLiteral("strength"))),
        };
        const auto folded = style.name.toCaseFolded();
        if (QUuid(style.id).isNull() || ids.contains(style.id) || names.contains(folded)
            || !validName(style.name) || style.name != style.name.trimmed()
            || !valid(style.parameters) || !hasEffect(style.parameters)
            || !validStrength(style.strength))
            return false;
        ids.insert(style.id);
        names.insert(folded);
        loaded.push_back(std::move(style));
    }
    styles_ = std::move(loaded);
    return true;
}

bool Library::write(const QVector<Style>& styles) const {
    QJsonArray array;
    for (const auto& style : styles) {
        array.push_back(QJsonObject{
            {QStringLiteral("id"), style.id},
            {QStringLiteral("name"), style.name},
            {QStringLiteral("strength"), style.strength},
            {QStringLiteral("parameters"), pack(style.parameters)},
        });
    }
    const auto bytes =
        QJsonDocument(QJsonObject{{QStringLiteral("version"), 1},
                                  {QStringLiteral("styles"), array}})
            .toJson(QJsonDocument::Compact);
    if (bytes.size() > maximum_library_bytes)
        return false;
    QSaveFile output(path_);
    return output.open(QIODevice::WriteOnly) && output.write(bytes) == bytes.size()
        && output.commit();
}

LibraryResult Library::save(QString name, const Parameters& parameters, double strength) {
    if (!readable_ || !valid(parameters) || !hasEffect(parameters) || !validStrength(strength))
        return LibraryResult::Unavailable;
    name = name.trimmed();
    if (!validName(name))
        return LibraryResult::InvalidName;
    if (std::ranges::any_of(styles_, [&](const Style& style) {
            return style.name.compare(name, Qt::CaseInsensitive) == 0;
        }))
        return LibraryResult::DuplicateName;
    if (styles_.size() >= maximum_styles)
        return LibraryResult::Full;
    auto next = styles_;
    next.push_back({QUuid::createUuid().toString(QUuid::WithoutBraces),
                    std::move(name), parameters, strength});
    if (!write(next))
        return LibraryResult::Unavailable;
    styles_ = std::move(next);
    return LibraryResult::Saved;
}

bool Library::remove(const QString& id) {
    if (!readable_)
        return false;
    auto next = styles_;
    const auto it = std::ranges::find(next, id, &Style::id);
    if (it == next.end())
        return false;
    next.erase(it);
    if (!write(next))
        return false;
    styles_ = std::move(next);
    return true;
}

} // namespace ReferenceLook
