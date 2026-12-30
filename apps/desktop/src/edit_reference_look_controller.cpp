#include "edit_reference_look_controller.hpp"

#include "edit_controller.hpp"
#include "edit_stack.hpp"

#include <QBuffer>
#include <QColorSpace>
#include <QFileInfo>
#include <QImageIOHandler>
#include <QImageReader>
#include <QtConcurrent>
#include <algorithm>
#include <cmath>
#include <exception>
#include <utility>

namespace {

QString jpegSource(const QByteArray& bytes) {
    return bytes.isEmpty() ? QString{} : QStringLiteral("data:image/jpeg;base64,%1")
                                         .arg(QString::fromLatin1(bytes.toBase64()));
}

QImage readReference(const QString& path) {
    constexpr int preview_edge = 256;
    constexpr qint64 maximum_file_bytes = 96 * 1024 * 1024;
    constexpr qint64 maximum_unscaled_pixels = 16 * 1024 * 1024;
    constexpr int maximum_side = 50'000;
    const QFileInfo info(path);
    if (!info.isFile() || info.size() <= 0 || info.size() > maximum_file_bytes)
        return {};
    QImageReader reader(path);
    reader.setAutoTransform(true);
    const QSize size = reader.size();
    if (!size.isValid() || size.width() > maximum_side || size.height() > maximum_side
        || size.width() < 24 || size.height() < 24)
        return {};
    if (reader.supportsOption(QImageIOHandler::ScaledSize))
        reader.setScaledSize(size.scaled(preview_edge, preview_edge, Qt::KeepAspectRatio));
    else if (qint64(size.width()) * size.height() > maximum_unscaled_pixels)
        return {};
    auto image = reader.read();
    if (image.isNull())
        return {};
    const QColorSpace srgb(QColorSpace::SRgb);
    if (image.colorSpace().isValid() && image.colorSpace() != srgb)
        image = image.convertedToColorSpace(srgb);
    if (!image.isNull() && !image.colorSpace().isValid())
        image.setColorSpace(srgb);
    if (image.width() > preview_edge || image.height() > preview_edge)
        image = image.scaled(preview_edge, preview_edge, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    return image;
}

QString thumbnail(const QImage& image) {
    QByteArray jpeg;
    QBuffer buffer(&jpeg);
    if (!buffer.open(QIODevice::WriteOnly) || !image.save(&buffer, "JPEG", 88))
        return {};
    return jpegSource(jpeg);
}

} // namespace

EditReferenceLookController::EditReferenceLookController(
    EditController& editor, std::shared_ptr<DesktopBackend> backend, const QString& profile_root
) : editor_(editor), backend_(std::move(backend)), library_(profile_root) {
    timer_.setSingleShot(true);
    timer_.setInterval(30);
    connect(&timer_, &QTimer::timeout, this, &EditReferenceLookController::start);
    connect(&watcher_, &QFutureWatcher<WorkResult>::finished, this,
            &EditReferenceLookController::finish);
    const auto recheck = [this] {
        if (active_ && !applying_ && !current())
            close();
        else if (active_ && !applying_)
            emit changed();
    };
    connect(&editor_, &EditController::sourceIdentityChanged, this, recheck);
    connect(&editor_, &EditController::photoVariantsChanged, this, recheck);
    connect(&editor_, &EditController::parametersChanged, this, recheck);
    connect(&editor_, &EditController::gradeNodesChanged, this, recheck);
    connect(&editor_, &EditController::foundationChanged, this, recheck);
    connect(&editor_, &EditController::previewGeometryChanged, this, recheck);
    connect(&editor_, &EditController::stateBusyChanged, this, recheck);
}

EditReferenceLookController::~EditReferenceLookController() {
    disconnect(&watcher_, nullptr, this, nullptr);
    if (token_)
        (void)backend_->cancelEditPreviewRequest(token_);
    watcher_.waitForFinished();
}

bool EditReferenceLookController::current() const {
    return active_ && editor_.active_ && target_.photo_generation == editor_.photo_generation_
        && target_.photo == editor_.photoId() && target_.source == editor_.sourcePath()
        && target_.representation == editor_.representationId()
        && target_.variant == editor_.active_variant_id_ && target_.stack == editor_.grade_stack_;
}

bool EditReferenceLookController::canApply() const {
    return current() && node_.has_value() && strength_ > 0.0 && presented_ == revision_
        && !preview_source_.isEmpty() && !editor_.stateTaskRunning()
        && editor_.canAddGradeNode();
}

bool EditReferenceLookController::canSaveSelected() const {
    const auto* node = editor_.selectedGradeNode();
    if (!active_ || editor_.selected_recipe_node_kind_ != QStringLiteral("grade")
        || !node || !node->enabled || node->opacity <= 0.0
        || !node->local_mask_components.isEmpty() || node->local_mask_invert)
        return false;
    const auto parameters = ReferenceLook::fromNode(*node);
    return ReferenceLook::hasEffect(parameters) && ReferenceLook::valid(parameters);
}

QVector<ReferenceLook::Style> EditReferenceLookController::builtins() const {
    ReferenceLook::Parameters soft;
    soft.contrast = 0.97;
    soft.saturation = 0.92;
    soft.lightness_curve = {0.0, 0.025, 0.22, 0.245, 0.5, 0.5, 0.78, 0.765, 1.0, 0.98};

    ReferenceLook::Parameters warm;
    warm.wheels[0] = {258.0, 0.12, 0.0};
    warm.wheels[2] = {77.0, 0.22, 0.0};

    ReferenceLook::Parameters crisp;
    crisp.contrast = 1.04;
    crisp.saturation = 1.03;
    crisp.lightness_curve = {0.0, 0.0, 0.25, 0.22, 0.5, 0.5, 0.75, 0.78, 1.0, 1.0};

    return {
        {QStringLiteral("soft"), tr("Soft film"), soft, 0.8},
        {QStringLiteral("warm"), tr("Warm highlights"), warm, 0.8},
        {QStringLiteral("crisp"), tr("Clean contrast"), crisp, 0.8},
    };
}

QVariantList EditReferenceLookController::styles() const {
    QVariantList result;
    const auto append = [&result](const auto& values, bool custom) {
        for (const auto& entry : values) {
            result.push_back(QVariantMap{{QStringLiteral("id"), entry.id},
                                         {QStringLiteral("name"), entry.name},
                                         {QStringLiteral("custom"), custom}});
        }
    };
    append(builtins(), false);
    append(library_.styles(), true);
    return result;
}

bool EditReferenceLookController::open() {
    if (active_)
        return current();
    if (!editor_.active_ || editor_.interactionLocked() || editor_.stateTaskRunning())
        return false;
    editor_.finishActiveGesture();
    target_ = {editor_.photoId(), editor_.representationId(), editor_.sourcePath(),
               editor_.active_variant_id_, editor_.base_commit_id_, editor_.grade_stack_,
               editor_.photo_generation_};
    active_ = true;
    strength_ = 1.0;
    status_.clear();
    library_status_ = library_.readable() ? QString{} : tr("Could not read saved styles.");
    emit stylesChanged();
    emit changed();
    return true;
}

void EditReferenceLookController::invalidateProposal() {
    ++proposal_;
    ++revision_;
    presented_ = 0;
    timer_.stop();
    pending_ = false;
    if (token_)
        (void)backend_->cancelEditPreviewRequest(token_);
    node_.reset();
    reference_path_.clear();
    preview_source_.clear();
    reference_source_.clear();
    status_.clear();
}

void EditReferenceLookController::close() {
    if (!active_)
        return;
    active_ = false;
    invalidateProposal();
    original_.clear();
    original_source_.clear();
    target_ = {};
    emit changed();
}

void EditReferenceLookController::useReference(const QUrl& reference) {
    if (!current())
        return;
    invalidateProposal();
    if (!reference.isLocalFile() || reference.toLocalFile().isEmpty()) {
        status_ = tr("Choose a local reference photo.");
        emit changed();
        return;
    }
    reference_path_ = reference.toLocalFile();
    status_ = tr("Analyzing the reference photo…");
    schedule();
}

void EditReferenceLookController::selectStyle(const QString& id) {
    if (!current())
        return;
    auto all = builtins();
    all.append(library_.styles());
    const auto selected = std::ranges::find(all, id, &ReferenceLook::Style::id);
    if (selected == all.end())
        return;
    invalidateProposal();
    prepareNode(selected->name, selected->parameters, selected->strength);
}

void EditReferenceLookController::prepareNode(
    const QString& name, const ReferenceLook::Parameters& parameters, double strength
) {
    if (!editor_.canAddGradeNode()) {
        status_ = tr("Make room for a new adjustment node to preview this style.");
        emit changed();
        return;
    }
    try {
        auto node = backend_->newBasicGradeNode(name);
        ReferenceLook::setNodeParameters(node, parameters);
        node_ = std::move(node);
        strength_ = strength;
        status_.clear();
        schedule();
    } catch (const std::exception&) {
        status_ = tr("Could not prepare an adjustment node.");
        emit changed();
    }
}

BackendGradeStack EditReferenceLookController::candidate() const {
    auto stack = target_.stack;
    auto node = *node_;
    node.opacity = strength_;
    stack.grade_nodes.push_back(std::move(node));
    return stack;
}

void EditReferenceLookController::setStrength(double strength) {
    if (!current() || !node_ || !std::isfinite(strength))
        return;
    strength = std::clamp(strength, 0.0, 1.0);
    if (strength_ == strength)
        return;
    strength_ = strength;
    ++revision_;
    if (strength_ == 0.0 && !original_source_.isEmpty()) {
        preview_source_ = original_source_;
        presented_ = revision_;
        pending_ = false;
        emit changed();
        return;
    }
    schedule();
}

void EditReferenceLookController::schedule() {
    pending_ = true;
    if (!timer_.isActive() && !worker_active_)
        timer_.start();
    emit changed();
}

void EditReferenceLookController::start() {
    if (!pending_ || !current() || worker_active_)
        return;
    pending_ = false;
    const bool fitting = !reference_path_.isEmpty();
    const bool needs_baseline = original_.isEmpty();
    const bool renders = needs_baseline || !fitting;
    if (renders) {
        token_ = backend_->beginEditPreviewRequest();
        if (!token_) {
            status_ = tr("The preview is busy. Choose a style to retry.");
            emit changed();
            return;
        }
    }
    const auto stack = needs_baseline || fitting ? target_.stack : candidate();
    worker_active_ = true;
    watcher_.setFuture(QtConcurrent::run(
        [backend = backend_, target = target_, original = original_, stack,
         path = reference_path_, fitting, needs_baseline, token = token_, proposal = proposal_,
         revision = revision_] {
            WorkResult result;
            result.proposal = proposal;
            result.revision = revision;
            result.fitting = fitting;
            result.baseline_only = needs_baseline && !fitting;
            try {
                QByteArray before = original;
                if (token) {
                    const auto preview = backend->renderAutoStartPreview(
                        target.photo, target.source, target.base, stack, token, {});
                    if (preview.terminal != EditPreviewTerminal::Completed || preview.bytes.isEmpty()) {
                        result.failed = true;
                        return result;
                    }
                    if (needs_baseline) {
                        before = preview.bytes;
                        result.original = before;
                        result.original_source = jpegSource(before);
                    } else {
                        result.preview_source = jpegSource(preview.bytes);
                    }
                }
                if (fitting) {
                    const auto reference = readReference(path);
                    if (reference.isNull()) {
                        result.read_error = true;
                    } else {
                        result.reference_source = thumbnail(reference);
                        result.fit = ReferenceLook::fit(reference, QImage::fromData(before));
                    }
                }
            } catch (const std::exception&) {
                result.failed = true;
            }
            return result;
        }));
    emit changed();
}

void EditReferenceLookController::finish() {
    token_ = 0;
    worker_active_ = false;
    const auto result = watcher_.result();
    if (!current()) {
        close();
        return;
    }
    if (result.proposal != proposal_) {
        if (pending_)
            schedule();
        else
            emit changed();
        return;
    }
    if (!result.original.isEmpty()) {
        original_ = result.original;
        original_source_ = result.original_source;
    }
    if (result.read_error) {
        reference_path_.clear();
        status_ = tr("Could not read the reference. Try a JPEG, PNG, TIFF or WebP.");
    } else if (result.failed) {
        reference_path_.clear();
        if (result.revision == revision_)
            status_ = tr("Could not render the style preview. Choose a style to retry.");
    } else {
        if (result.baseline_only) {
            pending_ = node_.has_value() && strength_ > 0.0;
        } else if (result.fitting) {
            reference_path_.clear();
            reference_source_ = result.reference_source;
            switch (result.fit.state) {
            case ReferenceLook::FitState::Matched:
                prepareNode(tr("Reference look"), result.fit.parameters, 0.8);
                break;
            case ReferenceLook::FitState::AlreadyClose:
                status_ = tr("The supported tones already have a similar color balance.");
                break;
            case ReferenceLook::FitState::InsufficientEvidence:
                status_ = tr("Too few reliable neutral tones to infer a look. Try another reference or a saved style.");
                break;
            }
        } else if (result.revision > presented_ && strength_ > 0.0) {
            preview_source_ = result.preview_source;
            presented_ = result.revision;
            status_.clear();
        }
    }
    if (strength_ == 0.0 && !original_source_.isEmpty()) {
        preview_source_ = original_source_;
        presented_ = revision_;
        pending_ = false;
    }
    if (pending_)
        schedule();
    emit changed();
}

bool EditReferenceLookController::saveStyle(const QString& name, bool from_selected_node) {
    if (!current())
        return false;
    const auto* node = from_selected_node
        ? (canSaveSelected() ? editor_.selectedGradeNode() : nullptr)
        : (node_ ? &*node_ : nullptr);
    if (!node)
        return false;
    const bool duplicate_builtin = std::ranges::any_of(builtins(), [&](const auto& style) {
        return style.name.compare(name.trimmed(), Qt::CaseInsensitive) == 0;
    });
    status_.clear();
    const auto result = duplicate_builtin ? ReferenceLook::LibraryResult::DuplicateName
        : library_.save(name, ReferenceLook::fromNode(*node),
                        from_selected_node ? node->opacity : strength_);
    switch (result) {
    case ReferenceLook::LibraryResult::Saved:
        library_status_ = tr("Style saved.");
        emit stylesChanged();
        break;
    case ReferenceLook::LibraryResult::InvalidName:
        library_status_ = tr("Enter a style name of up to 80 characters.");
        break;
    case ReferenceLook::LibraryResult::DuplicateName:
        library_status_ = tr("A style already uses that name.");
        break;
    case ReferenceLook::LibraryResult::Full:
        library_status_ = tr("Remove a saved style before adding another.");
        break;
    case ReferenceLook::LibraryResult::Unavailable:
        library_status_ = tr("Could not save the style.");
        break;
    }
    emit changed();
    return result == ReferenceLook::LibraryResult::Saved;
}

void EditReferenceLookController::removeStyle(const QString& id) {
    status_.clear();
    const bool removed = library_.remove(id);
    library_status_ = removed ? tr("Style removed.") : tr("Could not remove the style.");
    if (removed)
        emit stylesChanged();
    emit changed();
}

bool EditReferenceLookController::apply() {
    if (!canApply() || !GradeNodeStack::canInsert(target_.stack, *node_))
        return false;
    applying_ = true;
    editor_.finishActiveGesture();
    const auto before = target_.stack;
    const auto next = candidate();
    editor_.setGradeStack(next, node_->grade_node_id);
    if (editor_.grade_stack_ != next) {
        editor_.setGradeStack(before);
        applying_ = false;
        status_ = tr("Could not apply the style to this photo.");
        emit changed();
        return false;
    }
    editor_.selectGradeNode(static_cast<int>(next.grade_nodes.size() - 1));
    editor_.recordWorkingTransition(QStringLiteral("reference/look/%1").arg(node_->grade_node_id), before);
    editor_.schedulePreview(0);
    applying_ = false;
    close();
    return true;
}
