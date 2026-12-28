#include "backend/native_path_input.hpp"
#include "export_target_plan.hpp"
#include "export_task_runner.hpp"
#include "shadow-desktop-bridge/src/lib.rs.h"

#include <QColor>
#include <QCoreApplication>
#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QImage>
#include <QJsonDocument>
#include <QJsonObject>
#include <QTemporaryDir>

#include <cstdlib>
#include <iostream>
#include <stdexcept>

namespace {
void require(bool condition, const char* message) {
    if (!condition)
        throw std::runtime_error(message);
}
QString qstring(const rust::String& s) {
    return QString::fromUtf8(s.data(), static_cast<qsizetype>(s.size()));
}
QByteArray read(const QString& path) {
    QFile f(path);
    require(f.open(QIODevice::ReadOnly), "fixture read");
    return f.readAll();
}

void destination_plan_contract(const QDir& folder, const QString& source) {
    for (const auto* name : {"Shared.png", "Shared-4.png"}) {
        QFile existing(folder.filePath(QString::fromLatin1(name)));
        require(existing.open(QIODevice::WriteOnly | QIODevice::NewOnly), "seed occupied output");
    }
    QVariantList selection;
    for (const auto* title : {"Shared", "Shared-2", "Shared", "Shared"}) {
        selection.append(QVariantMap{
            {"photoId", QString::number(selection.size())},
            {"sourcePath", source},
            {"title", QString::fromLatin1(title)},
        });
    }
    const auto png = ExportSettingsCodec::fromVariantMap({{"format", "png"}});
    const auto plan = ExportTargetPlan::prepareOutputs(selection, folder, {png});
    QStringList names;
    for (const auto& target : plan.targets)
        names.append(QFileInfo(target.output_path).fileName());
    require(
        names == QStringList{"Shared-2.png", "Shared-2-2.png", "Shared-3.png", "Shared-5.png"},
        "repeated names retain the first free destination in selection order"
    );
    const auto stop = std::make_shared<std::atomic_bool>(true);
    require(
        ExportTargetPlan::prepareOutputs(selection, folder, {png}, stop.get()).targets.isEmpty(),
        "cancelled planning must return no partial targets"
    );
    const auto settings = ExportSettingsCodec::toDurableJson(png);
    const auto no_progress = [](int, int, int, int, const QString&) {};
    const auto cancelled = ExportTaskRunner::runNewExport(
        {}, selection, folder.absolutePath(), {png}, settings, stop, no_progress, {}
    );
    require(cancelled.cancelled && cancelled.job_id.isEmpty(), "cancel before queue admission");
    stop->store(false);
    const auto unavailable = ExportTaskRunner::runNewExport(
        {}, selection, folder.filePath("missing"), {png}, settings, stop, no_progress, {}
    );
    require(
        unavailable.plan_error == ExportTargetPlan::Error::FolderUnavailable
            && unavailable.job_id.isEmpty(),
        "unavailable destination fails in planning before a job is created"
    );
}

void version_contract(
    shadow::desktop::DesktopSession& session,
    const shadow::desktop::FfiPipelineInput& input,
    const std::shared_ptr<ExportBackend>& backend,
    const QDir& folder
) {
    const auto photo = qstring(input.photo_id);
    const auto source = qstring(input.source_path);
    const auto representation = qstring(input.representation_id);
    auto state = session.photo_edit_state(photo.toStdString(), source.toStdString());
    if (state.settings.grade_nodes.empty())
        state.settings.grade_nodes.push_back(shadow::desktop::new_basic_grade_node("Exposure"));
    state.settings.grade_nodes[0].basic.exposure_stops = -1.0;
    const auto prior = qstring(state.working_commit_id).toStdString();
    const auto variant = qstring(state.active_variant_id).toStdString();
    const auto saved = session.save_basic_edit_version(
        photo.toStdString(),
        source.toStdString(),
        prior,
        prior,
        variant,
        state.settings,
        "Dusk/Proof"
    );
    const auto commit = qstring(saved.working_commit_id);
    const QVariantMap review{
        {"photoId", photo},
        {"sourcePath", source},
        {"representationId", representation},
        {"title", "Frame"}
    };
    QVariantMap version = review;
    version.insert("recipeCommitId", commit);
    version.insert("versionName", "Dusk/Proof");
    const auto png = ExportSettingsCodec::fromVariantMap({{"format", "png"}});
    const auto dng = ExportSettingsCodec::fromVariantMap({{"format", "dng"}});
    for (const auto* key : {"photoId", "sourcePath", "representationId", "recipeCommitId"}) {
        auto incomplete = version;
        incomplete.remove(key);
        const auto rejected = ExportTargetPlan::prepareOutputs({incomplete}, folder, {png});
        require(
            rejected.targets.isEmpty() && rejected.error == ExportTargetPlan::Error::InvalidVersion,
            "incomplete version must not export the working state"
        );
    }
    require(
        ExportTargetPlan::prepareOutputs({version}, folder, {dng}).error
            == ExportTargetPlan::Error::VersionRequiresRaster,
        "RAW DNG would ignore the named Recipe"
    );
    const auto mixed = ExportTargetPlan::prepareOutputs({version}, folder, {png, dng});
    require(
        mixed.error == ExportTargetPlan::Error::VersionRequiresRaster && mixed.targets.isEmpty(),
        "one DNG in a selected set rejects the whole named-version export"
    );
    auto long_version = version;
    long_version.insert("versionName", QString(160, QChar(0x7248)));
    const auto shortened = ExportTargetPlan::prepareOutputs({long_version}, folder, {png});
    require(
        shortened.targets.size() == 1
            && QFileInfo(shortened.targets[0].output_path).fileName().toUtf8().size() <= 255
            && shortened.targets[0].recipe_commit_id == commit,
        "a long localized display name changes only the output filename"
    );
    const auto current = ExportTargetPlan::prepareOutputs({review, review}, folder, {png});
    require(
        current.targets.size() == 1 && current.targets[0].recipe_commit_id.isEmpty()
            && current.targets[0].representation_id.isEmpty(),
        "ordinary Review selections retain working-head resolution and deduplication"
    );
    const QString earlier = folder.filePath("Frame-Dusk_Proof.png");
    QFile existing(earlier);
    require(
        existing.open(QIODevice::WriteOnly | QIODevice::NewOnly) && existing.write("keep") == 4,
        "prepare existing destination"
    );
    existing.close();
    const auto plan = ExportTargetPlan::prepareOutputs({version}, folder, {png});
    require(
        plan.targets.size() == 1 && plan.targets[0].recipe_commit_id == commit
            && plan.targets[0].representation_id == representation
            && plan.targets[0].output_path == folder.filePath("Frame-Dusk_Proof-2.png"),
        "version is pinned with a safe distinct filename"
    );

    // Advance the working head after choosing the version but before enqueueing it.
    state.settings.grade_nodes[0].basic.exposure_stops = 1.0;
    const auto newer = session.autosave_basic_edit_working(
        photo.toStdString(),
        source.toStdString(),
        commit.toStdString(),
        commit.toStdString(),
        variant,
        state.settings
    );
    const auto run = [&](const QVector<BackendDurableExportTarget>& targets) {
        return ExportTaskRunner::runDurableExport(
            backend,
            targets,
            ExportSettingsCodec::toDurableJson(png),
            false,
            std::make_shared<std::atomic_bool>(false),
            [](int, int, int, int, const QString&) {}
        );
    };
    auto stale = plan.targets;
    stale[0].representation_id = "changed-source";
    const auto rejected = run(stale);
    require(
        rejected.failed == 1 && rejected.completed == 0
            && !QFileInfo::exists(plan.targets[0].output_path),
        "a stale source fails before publishing any version"
    );
    const auto exported = run(plan.targets);
    require(
        exported.completed == 1 && exported.receipts.size() == 1,
        "the real queue exports the historical version"
    );
    const auto receipt =
        QJsonDocument::fromJson(exported.receipts[0].receipt_json.toUtf8()).object();
    require(
        receipt.value("recipeCommitId").toString() == commit
            && receipt.value("representationId").toString() == representation
            && !receipt.value("recipeSnapshotDigest").toString().isEmpty()
            && read(earlier) == "keep",
        "the receipt preserves the chosen snapshot and the earlier output is untouched"
    );
    const auto published_bytes = read(plan.targets[0].output_path);
    require(
        receipt.value("sha256").toString()
            == QString::fromLatin1(QCryptographicHash::hash(published_bytes, QCryptographicHash::Sha256).toHex()),
        "the receipt records the digest of the published bytes"
    );
    const auto conflict = run(plan.targets);
    require(
        conflict.completed == 0 && conflict.paused_conflicts == 1
            && read(plan.targets[0].output_path) == published_bytes,
        "a destination occupied after planning pauses the item and preserves its contents"
    );
    require(conflict.retryable_outputs && conflict.retryable_outputs->size() == 1, "one paused output");
    const auto pending = conflict.retryable_outputs->front().toMap();
    const QString retry_id = pending.value("itemId").toString();
    require(pending.value("path") == plan.targets[0].output_path, "frozen retry destination");
    const auto retry = [&] {
        return ExportTaskRunner::retryExports(
            backend,
            {retry_id},
            true,
            std::make_shared<std::atomic_bool>(false),
            [](int, int, int, int, const QString&) {},
            std::make_shared<std::atomic_bool>(false)
        );
    };
    require(retry().retry_destination_occupied, "resuming a conflict never replaces a file");
    const auto parked_path = folder.filePath("parked-output.png");
    require(QFile::rename(plan.targets[0].output_path, parked_path), "move the blocking file");
    const auto retried = retry();
    require(
        retried.completed == 1 && retried.retryable_outputs && retried.retryable_outputs->isEmpty()
            && read(plan.targets[0].output_path) == published_bytes
            && read(parked_path) == published_bytes,
        "retry publishes only the original version at its original destination"
    );
    const auto after = session.photo_edit_state(photo.toStdString(), source.toStdString());
    require(
        qstring(after.working_commit_id) == qstring(newer.working_commit_id)
            && qstring(after.working_commit_id) != commit,
        "version export leaves the newer working head untouched"
    );
    require(run(current.targets).completed == 1, "export current working state for comparison");
    const QImage old_image(plan.targets[0].output_path);
    const QImage new_image(current.targets[0].output_path);
    require(
        !old_image.isNull() && !new_image.isNull()
            && old_image.pixelColor(10, 10).green() < new_image.pixelColor(10, 10).green(),
        "the older exposure is visible in the actual exported pixels"
    );
    const QVector<BackendExportOptions> two_png{png, png};
    const auto both = ExportTargetPlan::prepareOutputs({version}, folder, two_png);
    const auto pinned = ExportTaskRunner::runDurableExport(
        backend,
        both.targets,
        ExportSettingsCodec::toJobJson(two_png),
        false,
        std::make_shared<std::atomic_bool>(false),
        [](int, int, int, int, const QString&) {}
    );
    require(
        pinned.completed == 2 && pinned.receipts.size() == 2
            && pinned.destination_paths[0] != pinned.destination_paths[1],
        "identically named presets still reserve independent destinations"
    );
    for (const auto& file : pinned.receipts) {
        const auto saved_recipe = QJsonDocument::fromJson(file.receipt_json.toUtf8()).object();
        require(
            saved_recipe["recipeCommitId"] == commit
                && saved_recipe["recipeSnapshotDigest"] == receipt["recipeSnapshotDigest"]
                && read(file.destination_path) == published_bytes,
            "all outputs retain the requested named version, including after newer edits"
        );
    }
}

void multi_output_contract(const QDir& folder, const QString& source) {
    const auto open = [&] {
        return shadow::desktop::open_desktop_session(
            native_path_input::path(folder.filePath("set.sqlite")),
            native_path_input::path(folder.filePath("set-cache"))
        );
    };
    std::optional session{open()};
    const auto first = (*session)->admit_pipeline_input(native_path_input::path(source));
    const auto second_path = folder.filePath("another.png");
    QImage image(40, 30, QImage::Format_RGB32);
    image.fill(QColor(140, 95, 85));
    require(image.save(second_path), "second synthetic photo");
    const auto second = (*session)->admit_pipeline_input(native_path_input::path(second_path));
    const auto selected = [](const auto& input) {
        return QVariantMap{
            {"photoId", qstring(input.photo_id)},
            {"sourcePath", qstring(input.source_path)},
            {"title", "Same"}
        };
    };
    const auto photos = QVariantList{selected(first), selected(first), selected(second)};
    const auto presets = QVariantList{
        QVariantMap{{"name", "Web/Proof"}, {"format", "jpeg"}, {"quality", 83}, {"maxEdge", 16}},
        QVariantMap{{"name", "Original"}, {"format", "png"}, {"filenameSuffix", "_full"}},
        QVariantMap{
            {"name", "Print"},
            {"format", "tiff"},
            {"bitDepth", 16},
            {"resolutionDpi", 420}
        },
    };
    const auto outputs = ExportSettingsCodec::selectedOutputs({{"outputs", presets}});
    const auto request = ExportSettingsCodec::toJobJson(outputs);
    const auto plan = ExportTargetPlan::prepareOutputs(photos, folder, outputs);
    require(
        plan.targets.size() == 6
            && plan.targets[0].output_path == folder.filePath("Same-Web_Proof.jpg")
            && plan.targets[1].output_path == folder.filePath("Same_full.png")
            && plan.targets[2].output_path == folder.filePath("Same-Print.tif")
            && plan.targets[3].output_path == folder.filePath("Same-Web_Proof-2.jpg"),
        "deduplicate photos before expansion and reserve every suffix and extension together"
    );
    auto backend = std::make_shared<ExportBackend>(**session);
    auto pause = std::make_shared<std::atomic_bool>(false);
    const auto cancellation = std::make_shared<std::atomic_bool>(false);
    const auto partial = ExportTaskRunner::runDurableExport(
        backend,
        plan.targets,
        request,
        false,
        cancellation,
        [&](int completed, int, int, int total, const QString& title) {
            require(total == 6 && title == "Same-Web_Proof.jpg", "progress identifies files");
            if (completed == 1)
                pause->store(true);
        },
        pause
    );
    require(
        partial.paused && partial.completed == 1 && partial.failed == 0
            && partial.receipts.size() == 1 && partial.receipts[0].width == 16
            && backend->durableExportProgress(partial.job_id).queued == 5,
        "one publication, one job, five files pending"
    );
    const auto snapshot =
        QJsonDocument::fromJson(partial.receipts[0].receipt_json.toUtf8()).object();
    require(snapshot["jpeg_quality"].toInt() == 83, "JPEG preset quality was applied");
    const auto first_bytes = read(plan.targets[0].output_path);

    auto changed =
        (*session)->photo_edit_state(qstring(first.photo_id).toStdString(), source.toStdString());
    if (changed.settings.grade_nodes.empty())
        changed.settings.grade_nodes.push_back(shadow::desktop::new_basic_grade_node("Later edit"));
    changed.settings.grade_nodes[0].basic.exposure_stops = 1.25;
    const auto frozen = snapshot["recipeCommitId"].toString();
    const auto edited = (*session)->autosave_basic_edit_working(
        qstring(first.photo_id).toStdString(),
        source.toStdString(),
        frozen.toStdString(),
        frozen.toStdString(),
        qstring(changed.active_variant_id).toStdString(),
        changed.settings
    );
    require(qstring(edited.working_commit_id) != frozen, "change the head during the pause");
    backend.reset();
    session.reset();
    session.emplace(open());
    backend = std::make_shared<ExportBackend>(**session);
    const auto resumed = ExportTaskRunner::runDurableExport(
        backend,
        {},
        {},
        true,
        cancellation,
        [](int, int, int, int, const QString&) {}
    );
    require(
        resumed.completed == 5 && resumed.failed == 0 && resumed.receipts.size() == 5
            && backend->durableExportProgress(partial.job_id).completed == 6
            && read(plan.targets[0].output_path) == first_bytes,
        "restart preserves prior bytes and drains only remaining file positions"
    );
    for (qsizetype i = 0; i < resumed.receipts.size(); ++i) {
        const auto& file = resumed.receipts[i];
        const auto receipt = QJsonDocument::fromJson(file.receipt_json.toUtf8()).object();
        const auto& preset = outputs[(i + 1) % outputs.size()];
        require(
            file.destination_path == plan.targets[i + 1].output_path
                && file.output_format == preset.format
                && receipt["bit_depth"].toInt() == preset.tiff_bit_depth
                && receipt["resolution_dpi"].toInt() == preset.resolution_dpi
                && receipt["photoId"] == plan.targets[i + 1].photo_id,
            "recovery retains format, bit depth, resolution and photo at every position"
        );
        if (i < 2)
            require(
                receipt["recipeCommitId"] == frozen
                    && receipt["recipeSnapshotDigest"] == snapshot["recipeSnapshotDigest"]
                    && receipt["representationId"] == snapshot["representationId"],
                "siblings still reference the original Recipe and source after reopen"
            );
    }
    const auto retry = ExportTargetPlan::prepareOutputs({selected(first)}, folder, outputs);
    const auto cancelled = ExportTaskRunner::runDurableExport(
        backend,
        retry.targets,
        request,
        false,
        cancellation,
        [&](int count, int, int, int, const QString&) {
            if (count == 1)
                cancellation->store(true);
        }
    );
    require(
        cancelled.completed == 1 && cancelled.cancelled && cancelled.cancelled_items == 2
            && backend->durableExportProgress(cancelled.job_id).cancelled == 2
            && !QFileInfo::exists(retry.targets[1].output_path)
            && !QFileInfo::exists(retry.targets[2].output_path),
        "cancel preserves the published file and cancels both remaining specifications"
    );

    auto retry_plan = ExportTargetPlan::prepareOutputs({selected(first)}, folder, outputs);
    const auto offline = folder.filePath("offline-destination");
    for (qsizetype i = 1; i < retry_plan.targets.size(); ++i) {
        auto& target = retry_plan.targets[i];
        target.output_path = QDir(offline).filePath(QFileInfo(target.output_path).fileName());
    }
    cancellation->store(false);
    const auto failed = ExportTaskRunner::runDurableExport(
        backend,
        retry_plan.targets,
        request,
        false,
        cancellation,
        [](int, int, int, int, const QString&) {}
    );
    require(
        failed.completed == 1 && failed.failed == 2 && failed.retryable_outputs,
        "an unavailable destination preserves the successful specification"
    );
    const auto untouched_bytes = read(retry_plan.targets[0].output_path);
    const auto original_receipt =
        QJsonDocument::fromJson(failed.receipts[0].receipt_json.toUtf8()).object();
    backend.reset();
    session.reset();
    session.emplace(open());
    backend = std::make_shared<ExportBackend>(**session);
    const auto pending = backend->retryableExportOutputs();
    require(pending.size() == 2, "both failed output identities survive reopening the catalog");
    QStringList to_retry;
    for (const auto& value : pending) {
        const auto item = value.toMap();
        require(
            !item.value("destinationConflict").toBool(),
            "I/O failures are distinct from conflicts"
        );
        to_retry.push_back(item.value("itemId").toString());
    }
    require(QDir().mkpath(offline), "restore the failed output destination");
    const auto retried = ExportTaskRunner::retryExports(
        backend,
        to_retry,
        false,
        cancellation,
        [](int, int, int, int, const QString&) {},
        {}
    );
    require(
        retried.requested == 2 && retried.completed == 2 && retried.failed == 0
            && retried.retryable_outputs && retried.retryable_outputs->isEmpty()
            && backend->durableExportProgress(failed.job_id).completed == 3
            && read(retry_plan.targets[0].output_path) == untouched_bytes,
        "retry executes only the failed specifications and preserves the published file"
    );
    for (const auto& file : retried.receipts) {
        const auto delivered = QJsonDocument::fromJson(file.receipt_json.toUtf8()).object();
        require(
            QFileInfo(file.destination_path).absolutePath() == offline
                && delivered["recipeCommitId"] == original_receipt["recipeCommitId"],
            "every retried file uses the original destination and frozen Recipe"
        );
    }
}

void contracts() {
    QTemporaryDir fixture;
    require(fixture.isValid(), "temporary real queue fixture");
    const QString source = fixture.filePath("immutable-source.png");
    QImage image(32, 24, QImage::Format_RGB32);
    image.fill(QColor(50, 110, 150));
    require(image.save(source), "write bounded synthetic original");
    destination_plan_contract(QDir(fixture.path()), source);
    const auto original_bytes = read(source);
    const auto open = [&](const QString& name) {
        const QString root = fixture.filePath(name);
        QDir().mkpath(root);
        return shadow::desktop::open_desktop_session(
            native_path_input::path(root + "/catalog.sqlite"),
            native_path_input::path(root + "/cache")
        );
    };
    std::optional daily{open("daily")};
    auto admitted = (*daily)->admit_pipeline_input(native_path_input::path(source));
    auto backend = std::make_shared<ExportBackend>(**daily);
    QVector<BackendDurableExportTarget> targets;
    for (int i = 0; i < 3; ++i)
        targets.push_back(
            {qstring(admitted.photo_id),
             source,
             fixture.filePath(QString("output-%1.png").arg(i)),
             {},
             {}}
        );
    const auto settings = ExportSettingsCodec::toDurableJson(
        ExportSettingsCodec::fromVariantMap({{"format", "png"}})
    );
    auto cancellation = std::make_shared<std::atomic_bool>(false);
    auto pause = std::make_shared<std::atomic_bool>(false);
    const auto paused = ExportTaskRunner::runDurableExport(
        backend,
        targets,
        settings,
        false,
        cancellation,
        [&](int completed, int, int, int, const QString&) {
            if (completed == 1)
                pause->store(true, std::memory_order_release);
        },
        pause
    );
    if (!paused.paused || paused.completed != 1 || paused.failed != 0)
        std::cerr << "pause result: completed=" << paused.completed << ", failed=" << paused.failed
                  << ", paused=" << paused.paused
                  << ", errors=" << paused.errors.join("; ").toStdString() << '\n';
    require(
        paused.paused && !paused.cancelled && paused.completed == 1 && paused.failed == 0,
        "switch finishes one actual publication and pauses"
    );
    const auto progress = backend->durableExportProgress(paused.job_id);
    require(
        progress.completed == 1 && progress.queued == 2 && progress.cancelled == 0
            && progress.active == 0,
        "remaining immutable work is durable and non-terminal"
    );
    auto debug = open("debug");
    ExportBackend separate(*debug);
    require(!separate.claimNextDurableExportItem(), "other profile cannot claim paused queue");
    backend.reset();
    daily.reset();
    daily.emplace(open("daily"));
    backend = std::make_shared<ExportBackend>(**daily);
    pause->store(false);
    const auto resumed = ExportTaskRunner::runDurableExport(
        backend,
        {},
        {},
        true,
        cancellation,
        [](int, int, int, int, const QString&) {},
        pause
    );
    require(
        !resumed.paused && !resumed.cancelled && resumed.completed == 2 && resumed.failed == 0,
        "same profile reopens and completes only remaining items"
    );
    const auto finished = backend->durableExportProgress(paused.job_id);
    require(
        finished.completed == 3 && finished.cancelled == 0 && finished.queued == 0,
        "resumption preserves full job identity"
    );
    require(read(source) == original_bytes, "pause and resume preserve original bytes");
    for (int i = 0; i < 3; ++i)
        require(
            QFileInfo::exists(fixture.filePath(QString("output-%1.png").arg(i))),
            "real outputs published"
        );
    for (int i = 0; i < 3; ++i)
        targets[i].output_path = fixture.filePath(QString("cancelled-%1.png").arg(i));
    const auto cancelled = ExportTaskRunner::runDurableExport(
        backend,
        targets,
        settings,
        false,
        cancellation,
        [&](int completed, int, int, int, const QString&) {
            if (completed == 1) {
                cancellation->store(true);
                pause->store(true);
            }
        },
        pause
    );
    require(
        cancelled.cancelled && !cancelled.paused && cancelled.cancelled_items == 2,
        "explicit Cancel keeps terminal semantics and priority over switch pause"
    );
    version_contract(**daily, admitted, backend, QDir(fixture.path()));
    multi_output_contract(QDir(fixture.path()), source);
    require(read(source) == original_bytes, "version export preserves original bytes");
}
} // namespace
int main(int argc, char** argv) {
    QCoreApplication app(argc, argv);
    try {
        contracts();
        std::cout << "real export pause, recovery and version contracts passed\n";
        return EXIT_SUCCESS;
    } catch (const std::exception& error) {
        std::cerr << error.what() << '\n';
        return EXIT_FAILURE;
    }
}
