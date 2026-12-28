#pragma once

#include <QJsonArray>
#include <QJsonObject>
#include <QPointer>
#include <QSet>
#include <QString>

class QQuickItem;
class QQuickWindow;

namespace DesktopSmoke {

class CullingBurst final {
  public:
    explicit CullingBurst(bool require_active_import);
    [[nodiscard]] bool active() const noexcept;
    [[nodiscard]] bool passed() const noexcept;
    [[nodiscard]] bool scrolledDuringImport() const noexcept;
    [[nodiscard]] QJsonObject metrics() const;

    void observe(QQuickWindow& window, QQuickItem* grid, int rows, bool scanning, qint64 now);
    void decisionCommitted(const QString& photo);

  private:
    enum class Stage { FirstViewport, Wheel, ViewportSteps, OpeningPhoto, Keys, Settled, Done, Failed };

    bool require_active_import_;
    Stage stage_ = Stage::FirstViewport;
    qint64 first_viewport_ms_ = -1;
    qint64 opening_preview_ms_ = -1;
    qint64 next_first_viewport_sample_ms_ = 0;
    qint64 due_ms_ = 0;
    qint64 last_input_ms_ = 0;
    qint64 last_key_ready_ms_ = -1;
    qreal first_y_ = 0;
    qreal last_y_ = 0;
    int wheel_step_ = 0;
    int viewport_step_ = 0;
    int arrow_step_ = 0;
    int arrows_advanced_ = 0;
    int deferred_moves_ = 0;
    int opposing_move_pairs_ = 0;
    int arrows_during_import_ = 0;
    int keyboard_marks_ = 0;
    int stationary_card_samples_ = 0;
    int stationary_card_replacements_ = 0;
    bool mark_waiting_ = false;
    bool scrolled_ = false;
    bool scrolled_during_import_ = false;
    QString last_selection_;
    QPointer<QQuickItem> observed_card_;
    QString observed_card_photo_;
    QString observed_card_representation_;
    qreal observed_card_scroll_y_ = 0;
    QSet<QString> requested_marks_;
    QSet<QString> committed_marks_;
    QJsonArray first_viewport_samples_;
    QJsonArray wheel_samples_;
    QJsonArray viewport_samples_;
    QJsonArray handlers_ms_;
    QJsonArray arrow_gaps_ms_;
    QJsonArray projections_ms_;
    QJsonArray selections_ms_;
    QJsonArray visible_ms_;
};

} // namespace DesktopSmoke
