#pragma once

class QApplication;
class QQmlApplicationEngine;
class ReviewController;
class EditController;

namespace DesktopSmoke {
void startReferenceLook(QApplication&, QQmlApplicationEngine&, ReviewController&, EditController&);
}
