#include "smart_category_controller.hpp"

#include <QCoreApplication>
#include <QElapsedTimer>
#include <QSettings>
#include <QTemporaryDir>
#include <QThread>

#include <atomic>
#include <cmath>
#include <cstdlib>
#include <iostream>
#include <stdexcept>

namespace {
void require(const bool condition, const char* message) {
    if (!condition)
        throw std::runtime_error(message);
}

void waitUntilReady(SmartCategoryController& controller) {
    QElapsedTimer timer;
    timer.start();
    while (controller.busy() && timer.elapsed() < 3000) {
        QCoreApplication::processEvents();
        QThread::msleep(2);
    }
    require(!controller.busy(), "classification must finish");
}

BackendSmartClassificationSnapshot emptySnapshot() {
    BackendSmartClassificationSnapshot snapshot;
    snapshot.status = QStringLiteral("empty");
    return snapshot;
}

QString presentedFailure(const QString& diagnostic) {
    SmartCategoryController controller(
        [diagnostic](
            const QVector<BackendSmartCategoryDefinition>&,
            const QString&,
            const QString&,
            const bool,
            const bool,
            const std::uint64_t
        ) -> BackendSmartClassificationBatch {
            throw std::runtime_error(diagnostic.toStdString());
        },
        []() { return emptySnapshot(); },
        [](const QString&) { return QStringList{}; },
        []() { return QVector<BackendSmartCategoryReviewItem>{}; },
        [](const QString&, const QString&, const QString&, const std::int8_t) {},
        [](const QString&, const QString&, const QVector<BackendSmartCategoryFeedbackDecision>&) {},
        [](const QString&) {}
    );
    controller.ensureCurrent();
    waitUntilReady(controller);
    require(controller.failed(), "a runner failure must reach the failed presentation state");
    return controller.errorText();
}

void cancels_inflight_first_batch(const int action) {
    std::atomic_bool entered{false};
    std::atomic_bool cancelled{false};
    int pauses = 0;
    BackendSmartClassificationSnapshot snapshot = emptySnapshot();
    auto controller = std::make_unique<SmartCategoryController>(
        [&](const QVector<BackendSmartCategoryDefinition>&,
            const QString& revision,
            const QString&,
            bool,
            bool,
            std::uint64_t token) {
            require(token == 42, "the batch carries its independently allocated token");
            entered.store(true);
            QElapsedTimer timer;
            timer.start();
            while (!cancelled.load() && timer.elapsed() < 2000)
                QThread::msleep(2);
            snapshot.config_revision = revision;
            snapshot.generation = "first-batch-generation";
            snapshot.status = "paused";
            return BackendSmartClassificationBatch{
                .config_revision = revision,
                .generation = snapshot.generation,
                .status = "paused",
            };
        },
        [&]() { return snapshot; },
        [](const QString&) { return QStringList{}; },
        []() { return QVector<BackendSmartCategoryReviewItem>{}; },
        [](const QString&, const QString&, const QString&, std::int8_t) {},
        [](const QString&, const QString&, const QVector<BackendSmartCategoryFeedbackDecision>&) {},
        [&](const QString& generation) {
            require(
                generation == "first-batch-generation",
                "late first-batch identity is checkpointed"
            );
            ++pauses;
        },
        QString{},
        SmartCategoryController::Cancellation{
            []() { return std::uint64_t{42}; },
            [&](std::uint64_t token) {
                require(token == 42, "cancellation targets the exact batch");
                cancelled.store(true);
            },
        }
    );
    controller->refresh();
    QElapsedTimer entered_timer;
    entered_timer.start();
    while (!entered.load() && entered_timer.elapsed() < 1000) {
        QCoreApplication::processEvents();
        QThread::msleep(2);
    }
    require(entered.load(), "a first batch is actually in flight");
    QElapsedTimer timer;
    timer.start();
    if (action == 0)
        controller->pause();
    else if (action == 1)
        controller->setProfileSwitchPending(true);
    else
        controller.reset();
    if (controller) {
        waitUntilReady(*controller);
        require(
            controller->canResume() && !controller->failed(),
            "cancellation is resumable, not a failure"
        );
    }
    require(
        cancelled.load() && pauses == 1,
        "pause, profile switch and shutdown cancel before waiting"
    );
    require(timer.elapsed() < 500, "shutdown must not wait for a stalled provider response");
}
} // namespace

int main(int argc, char** argv) {
    QCoreApplication app(argc, argv);
    QCoreApplication::setOrganizationName(QStringLiteral("ShadowSmartCategoryTest"));
    QCoreApplication::setApplicationName(QStringLiteral("controller"));
    QSettings().clear();

    cancels_inflight_first_batch(0);
    cancels_inflight_first_batch(1);
    cancels_inflight_first_batch(2);

    BackendSmartClassificationSnapshot snapshot = emptySnapshot();
    QHash<QString, QStringList> members;
    QVector<BackendSmartCategoryReviewItem> review_queue;
    int calls = 0;
    int feedback_calls = 0;
    int review_completion_calls = 0;
    QString captured_revision;
    QVector<BackendSmartCategoryFeedbackDecision> captured_review;
    SmartCategoryController controller(
        [&](const QVector<BackendSmartCategoryDefinition>& definitions,
            const QString& config_revision,
            const QString& generation,
            const bool start_new,
            const bool clear_embeddings,
            const std::uint64_t) {
            require(!definitions.isEmpty(), "default category definitions cross the runner");
            require(!clear_embeddings, "ordinary update preserves embedding cache");
            ++calls;
            captured_revision = config_revision;
            BackendSmartClassificationBatch batch;
            batch.config_revision = config_revision;
            batch.generation = start_new ? QStringLiteral("generation-a") : generation;
            batch.embedding_space = QStringLiteral("siglip-test@build:space:v1");
            batch.model_build = QStringLiteral("test-build");
            batch.total_photos = 2;
            batch.processed_photos = static_cast<std::uint64_t>(calls);
            batch.status = calls == 1 ? QStringLiteral("running") : QStringLiteral("complete");
            if (calls >= 2) {
                snapshot = {
                    .config_revision = config_revision,
                    .generation = batch.generation,
                    .status = QStringLiteral("complete"),
                    .embedding_space = batch.embedding_space,
                    .model_build = batch.model_build,
                    .processed_photos = 2,
                    .total_photos = 2,
                    .has_published_results = true,
                    .published_config_revision = config_revision,
                    .category_counts =
                        {{QStringLiteral("portrait"), 2}, {QStringLiteral("travel"), 1}},
                };
                members.insert(
                    QStringLiteral("portrait"),
                    {QStringLiteral("photo-a\x1frepresentation-a"),
                     QStringLiteral("photo-b\x1frepresentation-b")}
                );
                members.insert(
                    QStringLiteral("travel"),
                    {QStringLiteral("photo-a\x1frepresentation-a")}
                );
                review_queue = {
                    {
                        .photo_id = QStringLiteral("photo-b"),
                        .representation_id = QStringLiteral("representation-b"),
                        .category_id = QStringLiteral("portrait"),
                        .adapted_similarity = 0.071F,
                        .decision_margin = 0.001F,
                    },
                    {
                        .photo_id = QStringLiteral("photo-b"),
                        .representation_id = QStringLiteral("representation-b"),
                        .category_id = QStringLiteral("travel"),
                        .adapted_similarity = 0.069F,
                        .decision_margin = -0.001F,
                    },
                };
            }
            return batch;
        },
        [&]() { return snapshot; },
        [&](const QString& category_id) { return members.value(category_id); },
        [&]() { return review_queue; },
        [&](const QString& photo_id,
            const QString& representation_id,
            const QString& category_id,
            const std::int8_t decision) {
            require(photo_id == QStringLiteral("photo-b"), "feedback preserves the photo identity");
            require(
                representation_id == QStringLiteral("representation-b"),
                "feedback preserves the representation identity"
            );
            ++feedback_calls;
            require(!category_id.isEmpty(), "single feedback preserves the category identity");
            require(decision >= -1 && decision <= 1, "single feedback preserves its decision");
        },
        [&](const QString& photo_id,
            const QString& representation_id,
            const QVector<BackendSmartCategoryFeedbackDecision>& decisions) {
            require(photo_id == QStringLiteral("photo-b"), "review preserves the photo identity");
            require(
                representation_id == QStringLiteral("representation-b"),
                "review preserves the representation identity"
            );
            ++review_completion_calls;
            captured_review = decisions;
            review_queue.clear();
            snapshot.adaptation_pending = true;
        },
        [&](const QString& generation) {
            snapshot.generation = generation;
            snapshot.status = QStringLiteral("paused");
        }
    );
    require(controller.needsUpdate(), "empty persisted state needs initial classification");
    const QVariantMap first_category = controller.categories().front().toMap();
    require(
        std::abs(first_category.value(QStringLiteral("minimumSimilarity")).toDouble() - 0.07)
            < 0.001,
        "portrait threshold is calibrated to the SigLIP prompt-family range"
    );
    controller.ensureCurrent();
    waitUntilReady(controller);
    require(calls == 2, "controller must continue the durable generation across batches");
    require(controller.progressPercent() == 100, "progress uses persisted cumulative counts");
    require(controller.hasPublishedResults(), "complete generation is published");
    controller.notifyLibraryChanged();
    QCoreApplication::processEvents();
    require(calls == 2 && controller.needsUpdate() && controller.hasPublishedResults(),
            "import marks the index for manual update and retains the published assignment");
    controller.selectCategory(QStringLiteral("portrait"));
    require(
        controller.selectedRepresentationKeys().size() == 2,
        "selected membership is loaded from the persistent index on demand"
    );
    controller.selectCategory(QStringLiteral("travel"));
    require(
        controller.selectedRepresentationKeys().size() == 1,
        "one photo may independently belong to another category"
    );
    require(controller.uncertainCount() == 1, "high-value uncertainty queue is projected");
    require(
        controller.isUncertain(QStringLiteral("photo-b"), QStringLiteral("representation-b")),
        "visible cards can query uncertainty without copying the vector index"
    );
    const QVariantList feedback_categories = controller.feedbackCategories(
        QStringLiteral("photo-b"),
        QStringLiteral("representation-b")
    );
    bool found_matched_portrait = false;
    bool found_unmatched_travel = false;
    for (const QVariant& value : feedback_categories) {
        const QVariantMap category = value.toMap();
        const QString category_id = category.value(QStringLiteral("id")).toString();
        if (category_id == QStringLiteral("portrait")) {
            found_matched_portrait = category.value(QStringLiteral("matched")).toBool()
                                     && category.value(QStringLiteral("uncertain")).toBool();
        } else if (category_id == QStringLiteral("travel")) {
            found_unmatched_travel = !category.value(QStringLiteral("matched")).toBool();
        }
    }
    require(
        found_matched_portrait,
        "correction choices expose the photo's current uncertain membership"
    );
    require(
        found_unmatched_travel,
        "correction choices expose categories that may be selected as replacements"
    );
    controller.selectUncertain();
    require(
        controller.selectedRepresentationKeys().size() == 1,
        "uncertainty queue is available through the existing gallery filter"
    );
    require(
        controller.completeReview(
            QStringLiteral("photo-b"),
            QStringLiteral("representation-b"),
            {
                QVariantMap{
                    {QStringLiteral("categoryId"), QStringLiteral("portrait")},
                    {QStringLiteral("decision"), 1}
                },
                QVariantMap{
                    {QStringLiteral("categoryId"), QStringLiteral("travel")},
                    {QStringLiteral("decision"), -1}
                },
            }
        ),
        "an unchanged whole-photo review completes"
    );
    require(feedback_calls == 0, "whole-photo review does not degrade into separate writes");
    require(review_completion_calls == 1, "one review crosses the durable boundary once");
    require(
        captured_review.size() == 2
            && captured_review.at(0).category_id == QStringLiteral("portrait")
            && captured_review.at(0).decision == 1
            && captured_review.at(1).category_id == QStringLiteral("travel")
            && captured_review.at(1).decision == -1,
        "the complete positive and negative decisions cross without reinterpretation"
    );
    require(
        controller.uncertainCount() == 0,
        "a resolved correction disappears from the review queue immediately"
    );
    require(controller.needsUpdate(), "durable feedback projects the pending adaptation state");

    BackendSmartClassificationSnapshot pending_snapshot = snapshot;
    pending_snapshot.status = QStringLiteral("complete");
    pending_snapshot.config_revision = captured_revision;
    pending_snapshot.generation = QStringLiteral("generation-before-restart");
    pending_snapshot.adaptation_pending = true;
    bool pending_adaptation_resumed = false;
    SmartCategoryController pending_controller(
        [&](const QVector<BackendSmartCategoryDefinition>&,
            const QString& config_revision,
            const QString&,
            const bool start_new,
            const bool clear_embeddings,
            const std::uint64_t) {
            require(start_new, "a complete published generation starts one adaptation catch-up");
            require(!clear_embeddings, "adaptation catch-up reuses the exact image vector cache");
            pending_adaptation_resumed = true;
            pending_snapshot.adaptation_pending = false;
            pending_snapshot.status = QStringLiteral("complete");
            pending_snapshot.config_revision = config_revision;
            pending_snapshot.generation = QStringLiteral("generation-after-restart");
            return BackendSmartClassificationBatch{
                .config_revision = config_revision,
                .generation = pending_snapshot.generation,
                .status = QStringLiteral("complete"),
                .embedding_space = QStringLiteral("siglip-test@build:space:v1"),
                .model_build = QStringLiteral("test-build"),
                .processed_photos = 2,
                .total_photos = 2,
            };
        },
        [&]() { return pending_snapshot; },
        [](const QString&) { return QStringList{}; },
        []() { return QVector<BackendSmartCategoryReviewItem>{}; },
        [](const QString&, const QString&, const QString&, const std::int8_t) {},
        [](const QString&, const QString&, const QVector<BackendSmartCategoryFeedbackDecision>&) {},
        [](const QString&) {}
    );
    QElapsedTimer pending_timer;
    pending_controller.setProfileSwitchPending(true);
    pending_controller.refresh();
    pending_timer.start();
    while (pending_timer.elapsed() < 100) {
        QCoreApplication::processEvents();
        QThread::msleep(2);
    }
    require(
        !pending_adaptation_resumed && !pending_controller.busy(),
        "profile switch freezes queued feedback adaptation"
    );
    pending_controller.setProfileSwitchPending(false);
    pending_timer.start();
    while ((!pending_adaptation_resumed || pending_controller.busy())
           && pending_timer.elapsed() < 3000) {
        QCoreApplication::processEvents();
        QThread::msleep(2);
    }
    require(pending_adaptation_resumed, "restart automatically resumes pending adaptation");
    require(
        !pending_controller.needsUpdate(),
        "successful catch-up clears the pending state projected after restart"
    );

    snapshot.adaptation_pending = false;
    snapshot.status = QStringLiteral("running");
    snapshot.config_revision = captured_revision;
    snapshot.generation = QStringLiteral("generation-interrupted");
    snapshot.processed_photos = 1;
    snapshot.total_photos = 2;
    bool resumed = false;
    SmartCategoryController resumed_controller(
        [&](const QVector<BackendSmartCategoryDefinition>&,
            const QString& config_revision,
            const QString& generation,
            const bool start_new,
            const bool,
            const std::uint64_t) {
            require(!start_new, "resume must keep the persisted generation");
            require(
                generation == QStringLiteral("generation-interrupted"),
                "resume uses the persisted generation identity"
            );
            resumed = true;
            snapshot.status = QStringLiteral("complete");
            snapshot.processed_photos = 2;
            return BackendSmartClassificationBatch{
                .config_revision = config_revision,
                .generation = generation,
                .status = QStringLiteral("complete"),
                .embedding_space = QStringLiteral("siglip-test@build:space:v1"),
                .model_build = QStringLiteral("test-build"),
                .processed_photos = 2,
                .total_photos = 2,
            };
        },
        [&]() { return snapshot; },
        [&](const QString& category_id) { return members.value(category_id); },
        []() { return QVector<BackendSmartCategoryReviewItem>{}; },
        [](const QString&, const QString&, const QString&, const std::int8_t) {},
        [](const QString&, const QString&, const QVector<BackendSmartCategoryFeedbackDecision>&) {},
        [](const QString&) {}
    );
    require(
        resumed_controller.canResume(),
        "a persisted running checkpoint becomes resumable after restart"
    );
    resumed_controller.resume();
    waitUntilReady(resumed_controller);
    require(resumed, "continue action resumes the interrupted job");

    QSettings().clear();
    {
        QSettings previous_settings;
        previous_settings.setValue(QStringLiteral("smartCategories/settingsVersion"), 2);
        previous_settings.beginWriteArray(QStringLiteral("smartCategories/items"), 1);
        previous_settings.setArrayIndex(0);
        previous_settings.setValue(QStringLiteral("id"), QStringLiteral("portrait"));
        previous_settings.setValue(QStringLiteral("name"), QStringLiteral("Portrait"));
        previous_settings.setValue(
            QStringLiteral("description"),
            QStringLiteral("a portrait photograph focused on one or more people")
        );
        previous_settings.setValue(QStringLiteral("minimumSimilarity"), 0.05);
        previous_settings.setValue(QStringLiteral("enabled"), true);
        previous_settings.endArray();
    }
    SmartCategoryController migrated_controller(
        [](const QVector<BackendSmartCategoryDefinition>&,
           const QString&,
           const QString&,
           const bool,
           const bool,
           const std::uint64_t) { return BackendSmartClassificationBatch{}; },
        []() { return emptySnapshot(); },
        [](const QString&) { return QStringList{}; },
        []() { return QVector<BackendSmartCategoryReviewItem>{}; },
        [](const QString&, const QString&, const QString&, const std::int8_t) {},
        [](const QString&, const QString&, const QVector<BackendSmartCategoryFeedbackDecision>&) {},
        [](const QString&) {}
    );
    require(
        std::abs(
            migrated_controller.categories()
                .front()
                .toMap()
                .value(QStringLiteral("minimumSimilarity"))
                .toDouble()
            - 0.07
        ) < 0.001,
        "untouched preview thresholds migrate to competitive prompt-family floors"
    );

    require(
        presentedFailure(QStringLiteral("unknown intent profile `vision.embed_image`"))
            == QStringLiteral(
                "The installed Infer Runtime does not support this smart-classification contract. "
                "Update Infer Runtime, then try again."
            ),
        "an unavailable intent is presented as a contract mismatch, not a transport failure"
    );
    require(
        presentedFailure(QStringLiteral("local index publication failed"))
            == QStringLiteral(
                "Smart classification could not finish. The previous results are still available; "
                "try again."
            ),
        "an unrelated failure does not incorrectly blame Infer Runtime availability"
    );

    QSettings().clear();
    QTemporaryDir profiles;
    const auto scoped_controller = [](const QString& file) {
        return std::make_unique<SmartCategoryController>(
            [](const QVector<BackendSmartCategoryDefinition>&,
               const QString&,
               const QString&,
               bool,
               bool,
               std::uint64_t) { return BackendSmartClassificationBatch{}; },
            []() { return emptySnapshot(); },
            [](const QString&) { return QStringList{}; },
            []() { return QVector<BackendSmartCategoryReviewItem>{}; },
            [](const QString&, const QString&, const QString&, std::int8_t) {},
            [](const QString&,
               const QString&,
               const QVector<BackendSmartCategoryFeedbackDecision>&) {},
            [](const QString&) {},
            file
        );
    };
    auto daily_categories = scoped_controller(profiles.path() + "/daily.ini");
    auto debug_categories = scoped_controller(profiles.path() + "/debug.ini");
    daily_categories->updateCategory("portrait", "Daily portraits", "daily definition", 0.07, true);
    debug_categories->updateCategory("portrait", "Debug portraits", "debug definition", 0.08, true);
    require(
        daily_categories->categories().front().toMap().value("name").toString()
            == "Daily portraits",
        "Debug category edits do not alter the Daily controller"
    );
    daily_categories.reset();
    debug_categories.reset();
    daily_categories = scoped_controller(profiles.path() + "/daily.ini");
    debug_categories = scoped_controller(profiles.path() + "/debug.ini");
    require(
        daily_categories->categories().front().toMap().value("name").toString()
            == "Daily portraits",
        "Daily category edits survive reopen"
    );
    require(
        debug_categories->categories().front().toMap().value("name").toString()
            == "Debug portraits",
        "Debug category edits survive independently"
    );
    require(
        !QSettings().contains("smartCategories/items/1/name"),
        "scoped controllers do not write to global settings"
    );
    std::cout << "smart category controller contract passed\n";
    return EXIT_SUCCESS;
}
