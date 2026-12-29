#pragma once

class QApplication;
class QQmlApplicationEngine;
class ReviewController;

namespace DesktopSmoke {

void startGroupCulling(
    QApplication& application,
    QQmlApplicationEngine& engine,
    ReviewController& controller
);

} // namespace DesktopSmoke
