#pragma once

#include <QString>

class QApplication;
class QQmlApplicationEngine;
class ReviewController;
class EditController;

namespace DesktopSmoke {
void startReferenceDelivery(
    QApplication&,
    QQmlApplicationEngine&,
    ReviewController&,
    EditController&,
    const QString& folder
);
} // namespace DesktopSmoke
