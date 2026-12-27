#include "culling_navigation.hpp"

#include <QCoreApplication>
#include <QDebug>
#include <QKeyEvent>
#include <QMouseEvent>
#include <QQuickItem>
#include <QQuickWindow>
#include <QVector>
#include <QWheelEvent>

namespace DesktopSmoke {
namespace {

constexpr int flip_count = 16;
constexpr int photos_per_pick = 4;
constexpr qint64 timeout_ms = 15'000;
constexpr qint64 wheel_settle_ms = 220;

struct ViewportSample final {
    int cards = 0;
    int ready = 0;
    QQuickItem* first_ready = nullptr;
    qreal first_y = 0;
    qreal first_x = 0;

    [[nodiscard]] bool filled() const noexcept {
        return cards >= 8 && ready * 5 >= cards * 4;
    }
};

[[nodiscard]] ViewportSample grid_sample(QQuickItem& grid) {
    ViewportSample sample;
    QVector<QQuickItem*> items{&grid};
    while (!items.isEmpty()) {
        auto* item = items.takeLast();
        if (!item->isVisible()) {
            continue;
        }
        if (item->objectName() != QStringLiteral("reviewPhotoThumbnail")) {
            items.append(item->childItems());
            continue;
        }
        const auto rect = item->mapRectToItem(&grid, item->boundingRect());
        if (!grid.boundingRect().contains(rect.center())) {
            continue;
        }
        ++sample.cards;
        if (item->property("status").toInt() != 1) {
            continue;
        }
        ++sample.ready;
        if (sample.first_ready == nullptr || rect.top() < sample.first_y
            || (rect.top() == sample.first_y && rect.left() < sample.first_x)) {
            auto* card = item->parentItem();
            while (card && !card->property("visualRole").isValid()) {
                card = card->parentItem();
            }
            sample.first_ready = card;
            sample.first_y = rect.top();
            sample.first_x = rect.left();
        }
    }
    return sample;
}

[[nodiscard]] QQuickItem* visible_item(QQuickItem* root, const QString& name) {
    if (root == nullptr || !root->isVisible()) {
        return nullptr;
    }
    if (root->objectName() == name) {
        return root;
    }
    for (auto* child : root->childItems()) {
        if (auto* found = visible_item(child, name)) {
            return found;
        }
    }
    return nullptr;
}

void post_key(QQuickWindow& window, const Qt::Key key, const QString& text = {}) {
    QCoreApplication::postEvent(&window, new QKeyEvent(QEvent::KeyPress, key, Qt::NoModifier, text));
    QCoreApplication::postEvent(&window, new QKeyEvent(QEvent::KeyRelease, key, Qt::NoModifier, text));
}

[[nodiscard]] bool click_pick_button(QQuickWindow& window) {
    const auto* target = visible_item(window.contentItem(), QStringLiteral("reviewPickButton"));
    if (!target || !target->isEnabled()) {
        return false;
    }
    const QPointF position = target->mapToScene(target->boundingRect().center());
    const QPointF global = window.mapToGlobal(position);
    QCoreApplication::postEvent(&window, new QMouseEvent(
        QEvent::MouseButtonPress, position, global, Qt::LeftButton, Qt::LeftButton, Qt::NoModifier
    ));
    QCoreApplication::postEvent(&window, new QMouseEvent(
        QEvent::MouseButtonRelease, position, global, Qt::LeftButton, Qt::NoButton, Qt::NoModifier
    ));
    return true;
}

void post_wheel(QQuickWindow& window, QQuickItem& grid) {
    const QPointF pos = grid.mapToScene(QPointF(grid.width() / 2, grid.height() / 2));
    QCoreApplication::postEvent(&window, new QWheelEvent(
        pos, pos, QPoint(0, -qRound(grid.height())), QPoint(0, -720),
        Qt::NoButton, Qt::NoModifier, Qt::NoScrollPhase, false
    ));
}

} // namespace

bool CullingNavigation::active() const noexcept {
    return stage_ != Stage::Done && stage_ != Stage::Failed;
}

bool CullingNavigation::passed() const noexcept {
    return stage_ == Stage::Done;
}

bool CullingNavigation::scrolledDuringImport() const noexcept {
    return scrolled_during_import_;
}

QJsonObject CullingNavigation::metrics() const {
    return {
        {QStringLiteral("success"), passed()},
        {QStringLiteral("first_viewport_80_ms"), first_viewport_ms_},
        {QStringLiteral("wheel_requested_ms"), wheel_requested_ms_},
        {QStringLiteral("wheel_distance_px"), wheel_distance_},
        {QStringLiteral("viewport_step_px"), target_y_ - start_y_},
        {QStringLiteral("viewport_position_requested_ms"), position_requested_ms_},
        {QStringLiteral("next_viewport_80_after_scroll_ms"), next_viewport_ms_},
        {QStringLiteral("next_viewport_80_after_wheel_ms"), position_requested_ms_ < 0 ? next_viewport_ms_ : -1},
        {QStringLiteral("flip_to_visible_ms"), flip_times_},
        {QStringLiteral("flip_to_selection_ms"), selection_times_},
        {QStringLiteral("flip_to_available_source_ms"), source_times_},
        {QStringLiteral("flips_showing_compact_first"), compact_first_},
        {QStringLiteral("picks_committed"), picks_},
        {QStringLiteral("pick_button_requests"), pick_button_requests_},
        {QStringLiteral("flips_during_import"), flips_during_import_},
    };
}

void CullingNavigation::decisionCommitted(const QString& photo) {
    if (!pending_pick_.isEmpty() && pending_pick_ == photo) {
        ++picks_;
        pending_pick_.clear();
    }
}

void CullingNavigation::observe(
    QQuickWindow& window, QQuickItem* grid, const int rows, const bool scanning, const qint64 now
) {
    if (!active()) {
        return;
    }
    auto* workspace = window.findChild<QObject*>(QStringLiteral("reviewWorkspace"));
    if (workspace == nullptr) {
        return;
    }
    if (stage_ == Stage::FirstViewport || stage_ == Stage::NextViewport) {
        if (grid == nullptr) {
            return;
        }
        const auto sample = grid_sample(*grid);
        const qreal y = grid->property("contentY").toReal();
        if (stage_ == Stage::FirstViewport) {
            if (first_viewport_ms_ < 0 && sample.filled()) {
                first_viewport_ms_ = now;
            }
            const qreal remaining = grid->property("contentHeight").toReal() - grid->height() - y;
            if (first_viewport_ms_ >= 0 && rows >= 32 && remaining >= grid->height()) {
                start_y_ = y;
                target_y_ = y + grid->height();
                wheel_requested_ms_ = now;
                stage_ = Stage::NextViewport;
                post_wheel(window, *grid);
            } else if (now > timeout_ms && !scanning) {
                stage_ = Stage::Failed;
            }
        } else if (y >= target_y_ - 2 && sample.filled() && sample.first_ready != nullptr) {
            const qint64 scroll_requested_ms = position_requested_ms_ >= 0
                ? position_requested_ms_ : wheel_requested_ms_;
            next_viewport_ms_ = now - scroll_requested_ms;
            if (position_requested_ms_ < 0) {
                wheel_distance_ = y - start_y_;
            }
            scrolled_during_import_ = scanning;
            QMetaObject::invokeMethod(workspace, "selectPhoto",
                Q_ARG(QVariant, QVariant::fromValue(sample.first_ready)), Q_ARG(QVariant, QVariant(0)));
            workspace->setProperty("galleryPresentation", 1);
            photo_requested_ms_ = now;
            stage_ = Stage::OpeningPhoto;
        } else if (now - wheel_requested_ms_ > timeout_ms) {
            qWarning() << "Culling next viewport timed out"
                       << "scroll distance" << y - start_y_ << "target" << target_y_ - start_y_
                       << "wheel distance" << wheel_distance_ << "visible cards" << sample.cards
                       << "ready cards" << sample.ready;
            stage_ = Stage::Failed;
        } else if (y < target_y_ - 2 && position_requested_ms_ < 0
                   && now - wheel_requested_ms_ >= wheel_settle_ms) {
            // The same wheel delta can travel different distances in Qt.
            // Measure the full viewport separately when it stops short.
            wheel_distance_ = y - start_y_;
            position_requested_ms_ = now;
            QMetaObject::invokeMethod(grid, "cancelFlick");
            grid->setProperty("contentY", target_y_);
        }
        return;
    }

    const QString photo = workspace->property("selectedPhotoId").toString();
    const QString representation = workspace->property("selectedRepresentationId").toString();
    auto* preview = visible_item(window.contentItem(), QStringLiteral("reviewPreviewViewport"));
    const bool selected = !photo.isEmpty() && photo != previous_photo_;
    const bool current_preview = selected && preview != nullptr
        && preview->property("selectionKey").toString() == photo + QLatin1Char('/') + representation;
    if (stage_ == Stage::Flipping && selected && selection_ms_ < 0) {
        selection_ms_ = now - photo_requested_ms_;
    }
    if (stage_ == Stage::Flipping && current_preview && source_ms_ < 0
        && !preview->property("source").toUrl().isEmpty()) {
        source_ms_ = now - photo_requested_ms_;
    }
    if (now - photo_requested_ms_ > timeout_ms) {
        qWarning() << "Culling navigation timed out"
                   << "selection advanced" << (photo != previous_photo_)
                   << "preview available" << (preview != nullptr && !preview->property("source").toUrl().isEmpty())
                   << "preview ready" << (preview != nullptr && preview->property("imageReady").toBool())
                   << "preview failed" << (preview != nullptr && preview->property("imageFailed").toBool())
                   << "pending decision" << !pending_pick_.isEmpty()
                   << "can mark" << workspace->property("canMutateDecision").toBool()
                   << "window active" << window.isActive()
                   << "active focus" << (window.activeFocusItem() ? window.activeFocusItem()->objectName() : QString{});
        stage_ = Stage::Failed;
        workspace->setProperty("galleryPresentation", 0);
        return;
    }
    if (!pending_pick_.isEmpty() || !current_preview || !preview->property("imageReady").toBool()) {
        return;
    }
    if (stage_ == Stage::OpeningPhoto) {
        preview->forceActiveFocus();
        stage_ = Stage::Flipping;
    } else {
        flip_times_.append(now - photo_requested_ms_);
        selection_times_.append(selection_ms_);
        source_times_.append(source_ms_);
        compact_first_ += static_cast<int>(preview->property("smallImageReady").toBool()
                                          && !preview->property("detailedImageReady").toBool());
        flips_during_import_ += static_cast<int>(scanning);
        if (flip_times_.size() % photos_per_pick == 0 && picks_ < flip_times_.size() / photos_per_pick) {
            pending_pick_ = photo;
            // Resume this frame after its flag commits, without counting it twice.
            stage_ = Stage::OpeningPhoto;
            if (window.isActive()) {
                post_key(window, Qt::Key_P, QStringLiteral("p"));
            } else {
                // Qt only dispatches window shortcuts to the active window.
                pick_button_requests_ += static_cast<int>(click_pick_button(window));
            }
            return;
        }
    }
    if (flip_times_.size() >= flip_count) {
        stage_ = Stage::Done;
        workspace->setProperty("galleryPresentation", 0);
        return;
    }
    previous_photo_ = photo;
    photo_requested_ms_ = now;
    selection_ms_ = -1;
    source_ms_ = -1;
    post_key(window, Qt::Key_Right);
}

} // namespace DesktopSmoke
