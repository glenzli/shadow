#include "review_focus_detail_coordinator.hpp"

#include <QCoreApplication>
#include <QElapsedTimer>
#include <QSemaphore>
#include <QThread>

#include <atomic>
#include <cstdlib>
#include <functional>
#include <iostream>
#include <string>
#include <utility>

namespace {

void require(const bool condition, const std::string& message) {
    if (!condition) {
        std::cerr << "review focus detail coordinator contract failed: " << message << '\n';
        std::exit(EXIT_FAILURE);
    }
}

template <typename Predicate> void wait_until(Predicate predicate, const std::string& message) {
    QElapsedTimer timer;
    timer.start();
    while (!predicate() && timer.elapsed() < 3'000) {
        QCoreApplication::processEvents();
        QThread::msleep(1);
    }
    require(predicate(), message);
}

void current_request_publishes_one_bounded_image() {
    auto store = std::make_shared<ReviewFocusDetailStore>();
    std::atomic_uint64_t token{0};
    ReviewFocusDetailCoordinator coordinator(
        [](const ReviewFocusDetailRequest& request) {
            require(request.center_x == 0.25, "focus x was not retained");
            require(request.center_y == 0.75, "focus y was not retained");
            QImage image(384, 384, QImage::Format_RGB888);
            image.fill(Qt::red);
            return ReviewFocusDetailFrame{std::move(image), {100, 200}, {3'000, 2'000}};
        },
        [&token]() { return ++token; },
        store
    );

    coordinator.request(QStringLiteral("photo-a"), QStringLiteral("/photo-a.nef"), 0.25, 0.75);
    wait_until([&coordinator]() { return !coordinator.busy(); }, "request did not finish");
    require(coordinator.ready(), "current result was not ready");
    require(!coordinator.failed(), "current result failed");
    require(
        store->snapshot(1).pixelColor(0, 0) == QColor(Qt::red),
        "published image did not retain the current generation"
    );
}

void rapid_navigation_coalesces_to_newest_identity() {
    auto store = std::make_shared<ReviewFocusDetailStore>();
    std::atomic_uint64_t token{0};
    QSemaphore first_started;
    QSemaphore release_first;
    ReviewFocusDetailCoordinator coordinator(
        [&first_started, &release_first](const ReviewFocusDetailRequest& request) {
            if (request.photo_id == QStringLiteral("photo-a")) {
                first_started.release();
                release_first.acquire();
            }
            QImage image(32, 32, QImage::Format_RGB888);
            image.fill(request.photo_id == QStringLiteral("photo-b") ? Qt::green : Qt::red);
            return ReviewFocusDetailFrame{std::move(image), {100, 200}, {3'000, 2'000}};
        },
        [&token]() { return ++token; },
        store
    );

    coordinator.request(QStringLiteral("photo-a"), QStringLiteral("/photo-a.nef"), 0.5, 0.5);
    wait_until(
        [&first_started]() { return first_started.available() > 0; },
        "first request did not start"
    );
    first_started.acquire();
    coordinator.request(QStringLiteral("photo-b"), QStringLiteral("/photo-b.nef"), 0.4, 0.6);
    release_first.release();
    wait_until([&coordinator]() { return !coordinator.busy(); }, "newest request did not finish");

    require(coordinator.ready(), "newest result was not ready");
    require(store->snapshot(1).isNull(), "stale generation remained visible");
    require(
        store->snapshot(2).pixelColor(0, 0) == QColor(Qt::green),
        "newest selection was not published"
    );
    require(token.load() == 2, "navigation did not invalidate the prior render token");
}

void viewport_keeps_its_geometry_and_owns_the_detail_lane() {
    auto store = std::make_shared<ReviewFocusDetailStore>();
    std::uint64_t token = 0;
    ReviewFocusDetailCoordinator coordinator(
        [](const ReviewFocusDetailRequest& request) {
            require(request.viewport == QSize(800, 640), "viewport bounds were lost");
            QImage image(request.viewport, QImage::Format_RGB888);
            image.fill(Qt::blue);
            return ReviewFocusDetailFrame{std::move(image), {500, 250}, {6'000, 4'000}};
        },
        [&token] { return ++token; },
        store
    );
    coordinator.request(QStringLiteral("photo-a"), QStringLiteral("/photo-a.nef"), 0.25, 0.25,
                        {800, 640}, QStringLiteral("photo-a/rep-a"));
    coordinator.request(QStringLiteral("photo-a"), QStringLiteral("/photo-a.nef"), 0.7, 0.7);
    wait_until([&coordinator]() { return !coordinator.busy(); }, "viewport did not finish");
    const auto viewport = coordinator.viewportDetail();
    require(token == 1 && viewport.value(QStringLiteral("fullWidth")) == 6'000
        && viewport.value(QStringLiteral("x")) == 500
        && viewport.value(QStringLiteral("key")) == QStringLiteral("photo-a/rep-a"),
        "a focus crop replaced the explicit viewport or its native geometry");
    coordinator.clear();
    require(coordinator.viewportDetail().isEmpty() && store->snapshot(1).isNull(),
        "Fit kept an obsolete viewport alive");
}

} // namespace

int main(int argc, char* argv[]) {
    QCoreApplication application(argc, argv);
    current_request_publishes_one_bounded_image();
    rapid_navigation_coalesces_to_newest_identity();
    viewport_keeps_its_geometry_and_owns_the_detail_lane();
    return EXIT_SUCCESS;
}
