#pragma once

#include "reference_look.hpp"

namespace ReferenceLook {

struct Style final {
    QString id;
    QString name;
    Parameters parameters;
    double strength = 1.0;
};

enum class LibraryResult { Saved, InvalidName, DuplicateName, Full, Unavailable };

class Library final {
public:
    explicit Library(QString profile_root);
    [[nodiscard]] const QVector<Style>& styles() const { return styles_; }
    [[nodiscard]] bool readable() const { return readable_; }
    [[nodiscard]] LibraryResult save(QString name, const Parameters&, double strength);
    [[nodiscard]] bool remove(const QString& id);

private:
    [[nodiscard]] bool load();
    [[nodiscard]] bool write(const QVector<Style>& styles) const;

    QString path_;
    QVector<Style> styles_;
    bool readable_ = false;
};

} // namespace ReferenceLook
