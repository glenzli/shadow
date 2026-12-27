#pragma once

#include <QJsonArray>
#include <QJsonObject>
#include <QString>

class QQuickItem;
class QQuickWindow;

namespace DesktopSmoke {

/// Opt-in workload for visible pixels and keyboard decisions during import.
class CullingNavigation final {
  public:
    [[nodiscard]] bool active() const noexcept;
    [[nodiscard]] bool passed() const noexcept;
    [[nodiscard]] bool scrolledDuringImport() const noexcept;
    [[nodiscard]] QJsonObject metrics() const;

    void observe(QQuickWindow& window, QQuickItem* grid, int rows, bool scanning, qint64 now);
    void decisionCommitted(const QString& photo);

  private:
    enum class Stage { FirstViewport, NextViewport, OpeningPhoto, Flipping, Done, Failed };

    Stage stage_ = Stage::FirstViewport;
    qint64 first_viewport_ms_ = -1;
    qint64 wheel_requested_ms_ = -1;
    qint64 position_requested_ms_ = -1;
    qint64 next_viewport_ms_ = -1;
    qint64 photo_requested_ms_ = -1;
    qint64 selection_ms_ = -1;
    qint64 source_ms_ = -1;
    qreal start_y_ = 0;
    qreal target_y_ = 0;
    qreal wheel_distance_ = 0;
    QString previous_photo_;
    QString pending_pick_;
    QJsonArray flip_times_;
    QJsonArray selection_times_;
    QJsonArray source_times_;
    int compact_first_ = 0;
    int picks_ = 0;
    int pick_button_requests_ = 0;
    int flips_during_import_ = 0;
    bool scrolled_during_import_ = false;
};

} // namespace DesktopSmoke
