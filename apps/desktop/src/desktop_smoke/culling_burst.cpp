#include "culling_burst.hpp"

#include <QCoreApplication>
#include <QDebug>
#include <QElapsedTimer>
#include <QJSValue>
#include <QKeyEvent>
#include <QMouseEvent>
#include <QQuickItem>
#include <QQuickWindow>
#include <QUrl>
#include <QVector>
#include <QWheelEvent>

#include <algorithm>
#include <array>
#include <cmath>

namespace DesktopSmoke {
namespace {

constexpr std::array wheel_directions{1, 1, -1, -1, 1, -1};
constexpr std::array viewport_offsets{1, 2, 3, 2, 1, 0, 2};
constexpr std::array existing_library_offsets{1, 3, 2, 1, 0, 2, 3};
constexpr std::array key_steps{1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -1, -1,
                               -1, -1, -1, -1, -1, 1, 1, 1, 1, 1, 1, 1, 1, 1};
constexpr std::array mark_steps{3, 4, 5, 8, 9};
constexpr qint64 wheel_interval_ms = 140;
constexpr qint64 viewport_interval_ms = 120;
constexpr qint64 key_interval_ms = 65;
constexpr qint64 timeout_ms = 12'000;

struct GridSample {
    int cards = 0;
    int with_source = 0;
    int loading = 0;
    int failed = 0;
    int ready = 0;
    int embedded_ready = 0;
    int generated_ready = 0;
    QQuickItem* first_card = nullptr;
    QPointF first_position;

    [[nodiscard]] bool filled() const { return cards >= 8 && ready * 5 >= cards * 4; }
};

GridSample sample_grid(QQuickItem& grid) {
    GridSample sample;
    QVector<QQuickItem*> items{&grid};
    while (!items.isEmpty()) {
        auto* item = items.takeLast();
        if (!item->isVisible())
            continue;
        if (item->objectName() != QStringLiteral("reviewPhotoThumbnail")) {
            items.append(item->childItems());
            continue;
        }
        const auto position = item->mapToItem(&grid, item->boundingRect().center());
        if (!grid.boundingRect().contains(position))
            continue;
        ++sample.cards;
        const auto status = item->property("status").toInt();
        sample.with_source += !item->property("source").toUrl().isEmpty();
        sample.loading += status == 2;
        sample.failed += status == 3;
        if (status != 1)
            continue;
        ++sample.ready;
        auto* card = item->parentItem();
        while (card && !card->property("visualRole").isValid())
            card = card->parentItem();
        if (card) {
            const auto role = card->property("visualRole").toString();
            sample.embedded_ready += role == QStringLiteral("embedded");
            sample.generated_ready += role == QStringLiteral("proxy");
        }
        if (sample.first_card != nullptr
            && (position.y() > sample.first_position.y()
                || (position.y() == sample.first_position.y() && position.x() >= sample.first_position.x())))
            continue;
        sample.first_card = card;
        sample.first_position = position;
    }
    return sample;
}

QQuickItem* find_visible(QQuickItem* item, const QString& name) {
    if (!item || !item->isVisible())
        return nullptr;
    if (item->objectName() == name)
        return item;
    for (auto* child : item->childItems())
        if (auto* match = find_visible(child, name))
            return match;
    return nullptr;
}

QString selection(const QObject& workspace) {
    const auto photo = workspace.property("selectedPhotoId").toString();
    return photo.isEmpty() ? QString{} :
        photo + QLatin1Char('/') + workspace.property("selectedRepresentationId").toString();
}

bool ready_for(const QQuickItem* preview, const QString& selected) {
    return preview && !selected.isEmpty() && preview->property("imageReady").toBool()
        && preview->property("selectionKey").toString() == selected;
}

void key(QQuickWindow& window, Qt::Key code, const QString& text = {}) {
    QKeyEvent pressed(QEvent::KeyPress, code, Qt::NoModifier, text);
    QKeyEvent released(QEvent::KeyRelease, code, Qt::NoModifier, text);
    QCoreApplication::sendEvent(&window, &pressed);
    QCoreApplication::sendEvent(&window, &released);
}

bool mark(QQuickWindow& window) {
    const auto* button = find_visible(window.contentItem(), QStringLiteral("reviewPickButton"));
    if (!button || !button->isEnabled())
        return false;
    const auto position = button->mapToScene(button->boundingRect().center());
    const auto global = window.mapToGlobal(position);
    QMouseEvent pressed(QEvent::MouseButtonPress, position, global,
                        Qt::LeftButton, Qt::LeftButton, Qt::NoModifier);
    QMouseEvent released(QEvent::MouseButtonRelease, position, global,
                         Qt::LeftButton, Qt::NoButton, Qt::NoModifier);
    QCoreApplication::sendEvent(&window, &pressed);
    QCoreApplication::sendEvent(&window, &released);
    return true;
}

QJsonObject viewport_sample(qreal y, const GridSample& sample, qint64 elapsed) {
    return {
        {QStringLiteral("y_px"), y},
        {QStringLiteral("cards"), sample.cards},
        {QStringLiteral("with_source"), sample.with_source},
        {QStringLiteral("loading"), sample.loading},
        {QStringLiteral("failed"), sample.failed},
        {QStringLiteral("ready"), sample.ready},
        {QStringLiteral("embedded_ready"), sample.embedded_ready},
        {QStringLiteral("generated_ready"), sample.generated_ready},
        {QStringLiteral("after_ms"), elapsed}
    };
}

} // namespace

CullingBurst::CullingBurst(const bool require_active_import)
    : require_active_import_(require_active_import) {}

bool CullingBurst::active() const noexcept {
    return stage_ != Stage::Done && stage_ != Stage::Failed;
}

bool CullingBurst::passed() const noexcept { return stage_ == Stage::Done; }
bool CullingBurst::scrolledDuringImport() const noexcept { return scrolled_during_import_; }

QJsonObject CullingBurst::metrics() const {
    return {{QStringLiteral("success"), passed()},
            {QStringLiteral("first_viewport_80_ms"), first_viewport_ms_},
            {QStringLiteral("opening_preview_ms"), opening_preview_ms_},
            {QStringLiteral("first_viewport_samples"), first_viewport_samples_},
            {QStringLiteral("wheel_samples"), wheel_samples_},
            {QStringLiteral("full_viewport_samples"), viewport_samples_},
            {QStringLiteral("stationary_card_samples"), stationary_card_samples_},
            {QStringLiteral("stationary_card_replacements"), stationary_card_replacements_},
            {QStringLiteral("arrow_interval_ms"), key_interval_ms},
            {QStringLiteral("arrows_sent"), arrow_step_},
            {QStringLiteral("arrows_advanced"), arrows_advanced_},
            {QStringLiteral("arrows_advanced_after_paging"), deferred_moves_},
            {QStringLiteral("opposing_intent_pairs"), opposing_move_pairs_},
            {QStringLiteral("arrows_during_import"), arrows_during_import_},
            {QStringLiteral("arrow_handler_ms"), handlers_ms_},
            {QStringLiteral("arrow_dispatch_gap_ms"), arrow_gaps_ms_},
            {QStringLiteral("arrow_projection_ms"), projections_ms_},
            {QStringLiteral("arrow_selection_ms"), selections_ms_},
            {QStringLiteral("arrow_visible_at_next_key_ms"), visible_ms_},
            {QStringLiteral("final_arrow_to_visible_ms"), last_key_ready_ms_},
            {QStringLiteral("marks_requested"), requested_marks_.size()},
            {QStringLiteral("keyboard_marks"), keyboard_marks_},
            {QStringLiteral("picks_committed"), committed_marks_.size()}};
}

void CullingBurst::decisionCommitted(const QString& photo) {
    if (requested_marks_.contains(photo))
        committed_marks_.insert(photo);
}

void CullingBurst::observe(
    QQuickWindow& window, QQuickItem* grid, int rows, bool scanning, qint64 now
) {
    if (!active())
        return;
    auto* workspace = window.findChild<QObject*>(QStringLiteral("reviewWorkspace"));
    if (!workspace)
        return;

    if (stage_ == Stage::FirstViewport || stage_ == Stage::Wheel || stage_ == Stage::ViewportSteps) {
        if (!grid)
            return;
        const auto sample = sample_grid(*grid);
        const auto y = grid->property("contentY").toReal();
        if (auto* card = sample.first_card) {
            const auto photo = card->property("photoId").toString();
            const auto representation = card->property("representationId").toString();
            if (y == observed_card_scroll_y_ && photo == observed_card_photo_
                && representation == observed_card_representation_) {
                ++stationary_card_samples_;
                stationary_card_replacements_ += observed_card_ != card;
            }
            observed_card_ = card;
            observed_card_photo_ = photo;
            observed_card_representation_ = representation;
            observed_card_scroll_y_ = y;
        }
        if (stage_ == Stage::FirstViewport) {
            const bool first_filled = first_viewport_ms_ < 0 && sample.filled();
            if (first_filled
                || (first_viewport_ms_ < 0 && now >= next_first_viewport_sample_ms_
                    && first_viewport_samples_.size() < 128)) {
                first_viewport_samples_.append(viewport_sample(y, sample, now));
                next_first_viewport_sample_ms_ = now + 250;
            }
            if (first_filled)
                first_viewport_ms_ = now;
            const auto available = grid->property("contentHeight").toReal() - y - grid->height();
            if (first_viewport_ms_ < 0 || rows < 45 || available < 3 * grid->height()) {
                if (now > timeout_ms && !scanning)
                    stage_ = Stage::Failed;
                return;
            }
            stage_ = require_active_import_ ? Stage::Wheel : Stage::ViewportSteps;
            first_y_ = y;
            last_y_ = y;
        }
        if (now < due_ms_)
            return;
        if (stage_ == Stage::Wheel) {
            if (wheel_step_ > 0) {
                wheel_samples_.append(viewport_sample(y, sample, now - last_input_ms_));
                const bool moved = std::abs(y - last_y_) > 1;
                scrolled_ |= moved;
                scrolled_during_import_ |= scanning && moved;
            }
            if (wheel_step_ < static_cast<int>(wheel_directions.size())) {
                last_y_ = y;
                const int sign = wheel_directions.at(static_cast<std::size_t>(wheel_step_++));
                const auto pos = grid->mapToScene(QPointF(grid->width() / 2, grid->height() / 2));
                QWheelEvent wheel(pos, window.mapToGlobal(pos), QPoint(0, -qRound(grid->height() * sign)),
                                  QPoint(0, -480 * sign), Qt::NoButton, Qt::NoModifier,
                                  Qt::NoScrollPhase, false);
                wheel.setTimestamp(static_cast<quint64>(now));
                QCoreApplication::sendEvent(&window, &wheel);
                last_input_ms_ = now;
                due_ms_ = now + wheel_interval_ms;
                return;
            }
            QMetaObject::invokeMethod(grid, "cancelFlick");
            stage_ = Stage::ViewportSteps;
        }
        const auto& offsets = require_active_import_ ? viewport_offsets : existing_library_offsets;
        if (viewport_step_ < static_cast<int>(offsets.size())) {
            if (viewport_step_ > 0) {
                if (!require_active_import_ && !sample.filled()) {
                    if (now - last_input_ms_ > timeout_ms) {
                        viewport_samples_.append(viewport_sample(y, sample, now - last_input_ms_));
                        stage_ = Stage::Failed;
                    }
                    return;
                }
                viewport_samples_.append(viewport_sample(y, sample, now - last_input_ms_));
                scrolled_ |= std::abs(y - last_y_) > 1;
            }
            last_y_ = y;
            const qreal target_y = first_y_ + offsets.at(static_cast<std::size_t>(viewport_step_++))
                * grid->height();
            grid->setProperty("contentY", target_y);
            last_input_ms_ = now;
            due_ms_ = require_active_import_ ? now + viewport_interval_ms : now;
            return;
        }
        if (sample.filled() && sample.first_card) {
            viewport_samples_.append(viewport_sample(y, sample, now - last_input_ms_));
            QMetaObject::invokeMethod(workspace, "selectPhoto",
                Q_ARG(QVariant, QVariant::fromValue(sample.first_card)), Q_ARG(QVariant, QVariant(0)));
            workspace->setProperty("galleryPresentation", 1);
            stage_ = Stage::OpeningPhoto;
            last_input_ms_ = now;
        } else if (now - last_input_ms_ > timeout_ms) {
            stage_ = Stage::Failed;
        }
        return;
    }

    auto* preview = find_visible(window.contentItem(), QStringLiteral("reviewPreviewViewport"));
    auto* single = find_visible(window.contentItem(), QStringLiteral("reviewSinglePreview"));
    const auto selected = selection(*workspace);
    if (stage_ == Stage::OpeningPhoto) {
        if (!ready_for(preview, selected)) {
            if (now - last_input_ms_ > timeout_ms)
                stage_ = Stage::Failed;
            return;
        }
        opening_preview_ms_ = now - last_input_ms_;
        if (single) {
            QMetaObject::invokeMethod(single, "forceGalleryFocus");
            single->setProperty("measureNavigation", true);
        }
        stage_ = Stage::Keys;
    }
    const auto pending_steps = [&] {
        return single ? single->property("pendingForwardSteps").toInt() : 0;
    };
    const auto read_deferred = [&] {
        if (!single)
            return;
        deferred_moves_ = single->property("deferredMovesCompleted").toInt();
        opposing_move_pairs_ = single->property("opposingMovePairs").toInt();
    };
    read_deferred();
    if (arrow_step_ > 0 && selected != last_selection_) {
        last_selection_ = selected;
        last_key_ready_ms_ = -1;
    }
    if (arrow_step_ > 0 && last_key_ready_ms_ < 0
        && pending_steps() == 0 && ready_for(preview, selected))
        last_key_ready_ms_ = now - last_input_ms_;

    if (mark_waiting_) {
        // The workload marks the photo the viewer can actually see, even when
        // one of the preceding arrows had to wait on a page or a preview.
        if (last_key_ready_ms_ < 0) {
            if (now - last_input_ms_ > timeout_ms)
                stage_ = Stage::Failed;
            return;
        }
        const auto marked_photo = workspace->property("selectedPhotoId").toString();
        if (window.isActive()) {
            ++keyboard_marks_;
            key(window, Qt::Key_P, QStringLiteral("p"));
        } else if (!mark(window)) {
            if (now - last_input_ms_ > timeout_ms)
                stage_ = Stage::Failed;
            return;
        }
        requested_marks_.insert(marked_photo);
        mark_waiting_ = false;
    }

    if (stage_ == Stage::Keys && now >= due_ms_) {
        if (arrow_step_ > 0) {
            visible_ms_.append(last_key_ready_ms_);
            arrow_gaps_ms_.append(now - last_input_ms_);
        }
        const int direction = key_steps.at(static_cast<std::size_t>(arrow_step_));
        const int before_deferred = deferred_moves_;
        if (single)
            single->setProperty("navigationTiming", QVariant::fromValue(QJSValue(QJSValue::NullValue)));
        QElapsedTimer handler;
        handler.start();
        key(window, direction > 0 ? Qt::Key_Right : Qt::Key_Left);
        handlers_ms_.append(handler.elapsed());
        if (single) {
            const auto timed = single->property("navigationTiming").value<QJSValue>().toVariant().toMap();
            if (!timed.isEmpty()) {
                projections_ms_.append(timed.value(QStringLiteral("projection")).toInt());
                selections_ms_.append(timed.value(QStringLiteral("selection")).toInt());
            }
            if (timed.isEmpty() && pending_steps() == 0 && selection(*workspace) == selected) {
                const auto* focus = window.activeFocusItem();
                qInfo() << "Culling input did not advance" << "step" << arrow_step_
                        << "focus" << (focus ? focus->metaObject()->className() : "none")
                        << "object" << (focus ? focus->objectName() : QString{})
                        << "active" << window.isActive();
            }
        }
        read_deferred();
        last_selection_ = selection(*workspace);
        arrows_advanced_ += static_cast<int>(
            !last_selection_.isEmpty() && last_selection_ != selected
            && deferred_moves_ == before_deferred
        );
        arrows_during_import_ += static_cast<int>(scanning);
        ++arrow_step_;
        mark_waiting_ = std::ranges::find(mark_steps, arrow_step_) != mark_steps.end();
        last_input_ms_ = now;
        last_key_ready_ms_ = -1;
        due_ms_ = now + key_interval_ms;
        if (arrow_step_ == static_cast<int>(key_steps.size()))
            stage_ = Stage::Settled;
    }
    if (stage_ != Stage::Settled)
        return;
    const bool complete = pending_steps() == 0 && last_key_ready_ms_ >= 0
                          && committed_marks_ == requested_marks_;
    if (!complete && now - last_input_ms_ < timeout_ms)
        return;
    const auto sent = static_cast<int>(key_steps.size());
    const int accounted = arrows_advanced_ + deferred_moves_ + 2 * opposing_move_pairs_;
    stage_ = complete && accounted == sent
                && requested_marks_.size() == static_cast<qsizetype>(mark_steps.size())
                && (require_active_import_ ? scrolled_during_import_ : scrolled_)
            ? Stage::Done : Stage::Failed;
    workspace->setProperty("galleryPresentation", 0);
    if (!passed()) {
        qWarning() << "Culling burst incomplete" << "arrows accounted" << accounted << "of" << sent
                   << "marks" << committed_marks_.size() << "of" << requested_marks_.size();
    }
}

} // namespace DesktopSmoke
