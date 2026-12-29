#include "edit_subject_emphasis_controller.hpp"
#include "ai_preferences.hpp"
#include "edit_controller.hpp"
#include <QBuffer>
#include <QImage>
#include <QTimer>
#include <QtConcurrent>
#include <algorithm>
#include <cmath>

namespace {
QString maskSource(const BackendSubjectMaskResult& result) {
    if (result.preview_width != 256 || result.preview_height != 256
        || result.preview_samples.size() != 256 * 256)
        return {};
    QImage image(256, 256, QImage::Format_RGBA8888);
    for (int y = 0; y < 256; ++y) {
        auto* row = image.scanLine(y);
        for (int x = 0; x < 256; ++x) {
            row[4 * x] = 80;
            row[4 * x + 1] = 180;
            row[4 * x + 2] = 255;
            row[4 * x + 3] = static_cast<unsigned char>(result.preview_samples.at(y * 256 + x)) / 2;
        }
    }
    QByteArray bytes;
    QBuffer buffer(&bytes);
    if (!buffer.open(QIODevice::WriteOnly) || !image.save(&buffer, "PNG"))
        return {};
    return QStringLiteral("data:image/png;base64,%1").arg(QString::fromLatin1(bytes.toBase64()));
}
} // namespace

EditSubjectEmphasisController::EditSubjectEmphasisController(
    EditController& owner,
    std::shared_ptr<DesktopBackend> backend
) : QObject(&owner), owner_(owner), backend_(std::move(backend)) {
    connect(
        &worker_,
        &QFutureWatcher<SubjectEmphasisTaskResult>::finished,
        this,
        &EditSubjectEmphasisController::finish
    );
    connect(
        &preview_worker_,
        &QFutureWatcher<SubjectEmphasisPreview>::finished,
        this,
        &EditSubjectEmphasisController::finishPreview
    );
    connect(
        &apply_worker_,
        &QFutureWatcher<SubjectEmphasisApplyResult>::finished,
        this,
        &EditSubjectEmphasisController::finishApply
    );
    connect(&owner_, &EditController::sourceIdentityChanged, this, [this] {
        if (active_)
            cancel();
        applied_id_.clear();
        status_.clear();
        emit changed();
    });
    connect(&owner_, &EditController::parametersChanged, this, [this] {
        if (active_ && !applying_ && !current())
            cancel();
        emit changed();
    });
    connect(
        &owner_,
        &EditController::selectedGradeNodeChanged,
        this,
        &EditSubjectEmphasisController::changed
    );
    const auto resume = [this] {
        if (pending_)
            QTimer::singleShot(0, this, &EditSubjectEmphasisController::startPending);
    };
    connect(&owner_, &EditController::autosavePendingChanged, this, resume);
    connect(&owner_, &EditController::stateBusyChanged, this, resume);
    if (owner_.ai_preferences_) {
        connect(
            owner_.ai_preferences_,
            &AiPreferences::subjectMaskExecutionAllowedChanged,
            this,
            [this] {
                if (!owner_.subjectMaskExecutionAllowed())
                    cancel();
                emit changed();
            }
        );
        connect(
            owner_.ai_preferences_,
            &AiPreferences::imageUnderstandingExecutionAllowedChanged,
            this,
            [this] {
                if (!owner_.ai_preferences_->imageUnderstandingExecutionAllowed()) {
                    description_.clear();
                    queries_.clear();
                    described_ = false;
                    if (interruptDescription())
                        status_ = tr("Image description was cancelled.");
                }
                notify();
            }
        );
    }
}

EditSubjectEmphasisController::~EditSubjectEmphasisController() {
    cancel();
    worker_.waitForFinished();
    if (job_ && worker_.result().result.proposal_token) {
        try {
            backend_->discardSubjectMaskProposal(worker_.result().result.proposal_token);
        } catch (...) {}
    }
    preview_worker_.waitForFinished();
    apply_worker_.waitForFinished();
    retireProposal();
    retireInput();
}

bool EditSubjectEmphasisController::current() const noexcept {
    return active_ && photo_id_ == owner_.photo_id_ && source_path_ == owner_.source_path_
           && variant_id_ == owner_.active_variant_id_
           && photo_generation_ == owner_.photo_generation_ && before_ == owner_.grade_stack_;
}
bool EditSubjectEmphasisController::selectionRequestActive() const noexcept {
    return active_ && (pending_ || (job_ && running_generation_ == generation_));
}
bool EditSubjectEmphasisController::selectionBusy() const noexcept {
    return applying_
           || (kind_ != BackendSubjectMaskKind::SubjectAnalysis && selectionRequestActive());
}
bool EditSubjectEmphasisController::describing() const noexcept {
    return kind_ == BackendSubjectMaskKind::SubjectAnalysis && selectionRequestActive();
}
bool EditSubjectEmphasisController::canDescribe() const noexcept {
    return active_ && !busy() && owner_.ai_preferences_
           && owner_.ai_preferences_->imageUnderstandingExecutionAllowed();
}
bool EditSubjectEmphasisController::automaticAvailable() const noexcept {
#ifdef Q_OS_MACOS
    return true;
#else
    return false;
#endif
}
bool EditSubjectEmphasisController::hasAdjustment() const noexcept {
    return hasMask() && (candidate_.emphasis_reason == 1 || candidate_.emphasis_reason == 2);
}
bool EditSubjectEmphasisController::canRefine() const noexcept {
    return current() && !selectionBusy()
           && (bounds_.isValid()
               || std::any_of(points_.cbegin(), points_.cend(), [](const auto& p) {
                      return p.foreground;
                  }));
}
bool EditSubjectEmphasisController::canApply() const noexcept {
    return current() && !selectionBusy() && hasMask() && !prompts_dirty_
           && (!hasAdjustment() || strength_ == 0.0 || presented_revision_ == preview_revision_);
}
bool EditSubjectEmphasisController::applied() const noexcept {
    return !active_ && !applied_id_.isEmpty()
           && owner_.selectedRecipeNodeKind() == QStringLiteral("grade")
           && owner_.selectedGradeNodeId() == applied_id_;
}
double EditSubjectEmphasisController::strength() const noexcept {
    return applied() ? owner_.gradeNodeStrength() : strength_;
}
void EditSubjectEmphasisController::setStrength(double value) {
    if (!std::isfinite(value) || applying_)
        return;
    value = std::clamp(value, 0.0, 1.0);
    if (applied()) {
        owner_.setGradeNodeStrength(value);
    } else if (strength_ != value) {
        strength_ = value;
        preview_enabled_ = true;
        show_mask_ = false;
        requestPreview();
    }
    emit changed();
}

void EditSubjectEmphasisController::setShowMask(bool value) {
    if (show_mask_ == value)
        return;
    show_mask_ = value;
    emit changed();
}

void EditSubjectEmphasisController::setPreviewEnabled(bool value) {
    if (preview_enabled_ == value)
        return;
    preview_enabled_ = value;
    show_mask_ = false;
    emit changed();
}

void EditSubjectEmphasisController::setPromptMode(int value) {
    if (!active_ || selectionBusy() || value < 0 || value > 3 || value == prompt_mode_)
        return;
    prompt_mode_ = value;
    if (value != 0)
        show_mask_ = true;
    emit changed();
}

QVariantList EditSubjectEmphasisController::promptPoints() const {
    QVariantList points;
    points.reserve(points_.size());
    for (const auto& point : points_) {
        points.push_back(
            QVariantMap{
                {QStringLiteral("x"), point.x},
                {QStringLiteral("y"), point.y},
                {QStringLiteral("foreground"), point.foreground},
            }
        );
    }
    return points;
}

void EditSubjectEmphasisController::setBox(double x1, double y1, double x2, double y2) {
    if (!current() || selectionBusy() || !std::isfinite(x1) || !std::isfinite(y1)
        || !std::isfinite(x2) || !std::isfinite(y2))
        return;
    const auto unit = [](double value) { return std::clamp(value, 0.0, 1.0); };
    const QRectF box(QPointF(unit(x1), unit(y1)), QPointF(unit(x2), unit(y2)));
    const auto normalized = box.normalized();
    if (normalized.width() < 0.005 || normalized.height() < 0.005)
        return;
    bounds_ = normalized;
    points_.clear();
    prompts_dirty_ = true;
    refine();
}

void EditSubjectEmphasisController::addPoint(double x, double y) {
    if (!current() || selectionBusy() || (prompt_mode_ != 2 && prompt_mode_ != 3)
        || !std::isfinite(x) || !std::isfinite(y) || x < 0.0 || x > 1.0 || y < 0.0 || y > 1.0)
        return;
    if (points_.size() >= 16) {
        status_ = tr("Use up to 16 points, or clear the guides to start again.");
        emit changed();
        return;
    }
    points_.push_back({x, y, prompt_mode_ == 2});
    prompts_dirty_ = true;
    if (!canRefine())
        status_ = tr("Add an include point or draw a box before updating the mask.");
    emit changed();
}

void EditSubjectEmphasisController::clearPrompts() {
    if (!current() || selectionBusy())
        return;
    points_.clear();
    bounds_ = {};
    prompts_dirty_ = false;
    emit changed();
}

void EditSubjectEmphasisController::refine() {
    if (canRefine())
        requestSelection(BackendSubjectMaskKind::SubjectEmphasisGuided);
}

void EditSubjectEmphasisController::notify() {
    emit changed();
    emit owner_.stateBusyChanged();
    emit owner_.busyChanged();
    emit owner_.gradeNodeActionsChanged();
}

void EditSubjectEmphasisController::analyze() {
    beginDraft(automaticAvailable());
}

void EditSubjectEmphasisController::startGuided() {
    beginDraft(false);
}

void EditSubjectEmphasisController::beginDraft(bool automatic) {
    if (active_ || busy() || !owner_.active_ || owner_.interactionLocked())
        return;
    if (!owner_.subjectMaskExecutionAllowed()) {
        status_ = tr("Enable local subject selection in Settings first.");
        emit changed();
        return;
    }
    if (!owner_.canAddGradeNode()) {
        status_ = tr("Subject emphasis needs room for one adjustment node.");
        emit changed();
        return;
    }
    owner_.finishActiveGesture();
    owner_.setRetouchPickerActive(false);
    owner_.setPointColorPickerActive(false);
    owner_.setWhiteBalancePickerActive(false);
    owner_.setCropToolActive(false);
    try {
        auto node = backend_->newBasicGradeNode(tr("Subject emphasis"));
        input_ = backend_->beginSubjectMaskInputSession();
        before_ = owner_.grade_stack_;
        draft_ = before_;
        target_id_ = node.grade_node_id;
        draft_.grade_nodes.push_back(std::move(node));
    } catch (const std::exception& error) {
        status_ = tr("Could not start local analysis · %1").arg(QString::fromUtf8(error.what()));
        emit changed();
        return;
    }
    photo_id_ = owner_.photo_id_;
    source_path_ = owner_.source_path_;
    variant_id_ = owner_.active_variant_id_;
    photo_generation_ = owner_.photo_generation_;
    ++generation_;
    active_ = true;
    strength_ = 1.0;
    applied_id_.clear();
    queries_.clear();
    description_.clear();
    described_ = false;
    query_.clear();
    candidate_query_.clear();
    preview_error_.clear();
    preview_enabled_ = true;
    show_mask_ = false;
    prompt_mode_ = 0;
    bounds_ = {};
    points_.clear();
    prompts_dirty_ = false;
    if (automatic) {
        requestSelection(BackendSubjectMaskKind::SubjectEmphasisAuto);
        return;
    }
    prompt_mode_ = 1;
    status_ = tr("Draw a box around the subject, or mark it with points.");
    notify();
}

void EditSubjectEmphasisController::describe() {
    if (current() && canDescribe())
        requestSelection(BackendSubjectMaskKind::SubjectAnalysis);
}

bool EditSubjectEmphasisController::interruptDescription() {
    if (!describing())
        return false;
    pending_ = false;
    ++generation_;
    if (job_) {
        try {
            backend_->cancelSubjectMaskJob(job_);
        } catch (...) {}
    }
    return true;
}

void EditSubjectEmphasisController::stopDescription() {
    if (!interruptDescription())
        return;
    status_ = tr("Image description was cancelled.");
    notify();
}

void EditSubjectEmphasisController::selectSubject(const QString& query) {
    const QString cleaned = query.simplified();
    if (!current() || selectionBusy() || cleaned.isEmpty() || cleaned.toUtf8().size() > 128)
        return;
    query_ = cleaned;
    requestSelection(BackendSubjectMaskKind::SubjectEmphasis);
}

void EditSubjectEmphasisController::requestSelection(BackendSubjectMaskKind kind) {
    if (kind != BackendSubjectMaskKind::SubjectAnalysis)
        interruptDescription();
    ++generation_;
    kind_ = kind;
    pending_ = true;
    switch (kind_) {
    case BackendSubjectMaskKind::SubjectEmphasisAuto:
        status_ = tr("Finding the visible subject with Vision…");
        break;
    case BackendSubjectMaskKind::SubjectAnalysis:
        status_ = tr("QwenVL is describing the photo locally…");
        break;
    case BackendSubjectMaskKind::SubjectEmphasis:
        status_ = tr("Selecting “%1” locally…").arg(query_);
        break;
    default:
        status_ = tr("Refining the selection with SAM…");
        break;
    }
    notify();
    startPending();
}

void EditSubjectEmphasisController::startPending() {
    if (!pending_ || job_ || applying_)
        return;
    if (!current()) {
        cancel();
        return;
    }
    if (owner_.autosaveFailed()) {
        pending_ = false;
        status_ = tr("Save the current adjustments before analyzing.");
        notify();
        return;
    }
    if (owner_.dirty_ || owner_.stateTaskRunning()) {
        if (owner_.dirty_ && !owner_.stateTaskRunning()) {
            owner_.persistence_state_.requestAutosave();
            owner_.startAutosave();
        }
        return;
    }
    try {
        job_ = backend_->beginSubjectMaskJob();
    } catch (const std::exception& error) {
        pending_ = false;
        status_ = tr("Local analysis failed · %1").arg(QString::fromUtf8(error.what()));
        notify();
        return;
    }
    running_generation_ = generation_;
    BackendSubjectMaskRequest request{
        .input_session_token = input_,
        .job_token = job_,
        .generation = running_generation_,
        .base_commit_id = owner_.base_commit_id_,
        .grade_stack = draft_,
        .target_grade_node_index = static_cast<std::uint32_t>(draft_.grade_nodes.size() - 1),
        .target_grade_node_id = target_id_,
        .kind = kind_,
        .semantic_query = kind_ == BackendSubjectMaskKind::SubjectEmphasis ? query_ : QString{},
        .semantic_maximum_regions = 1,
        .semantic_score_threshold_percent = 30,
        .points = kind_ == BackendSubjectMaskKind::SubjectEmphasisGuided
                      ? points_
                      : QVector<BackendSubjectMaskPoint>{},
        .bounds = kind_ == BackendSubjectMaskKind::SubjectEmphasisGuided ? bounds_ : QRectF{},
    };
    pending_ = false;
    worker_.setFuture(
        QtConcurrent::run([backend = backend_,
                           photo = photo_id_,
                           source = source_path_,
                           request = std::move(request)] {
            SubjectEmphasisTaskResult task;
            task.result.job_token = request.job_token;
            task.result.generation = request.generation;
            try {
                task.result = backend->executeSubjectMaskJob(photo, source, request);
            } catch (const std::exception& error) {
                task.error = QString::fromUtf8(error.what());
            }
            return task;
        })
    );
    notify();
}

void EditSubjectEmphasisController::finish() {
    auto task = worker_.result();
    job_ = 0;
    if (!current() || task.result.generation != generation_) {
        if (task.result.proposal_token) {
            try {
                backend_->discardSubjectMaskProposal(task.result.proposal_token);
            } catch (...) {}
        }
        notify();
        // A new selection may be waiting for the cancelled caption to release the worker.
        startPending();
        return;
    }
    if (!task.error.isEmpty()) {
        status_ = tr("Local analysis failed · %1").arg(task.error);
        notify();
        return;
    }
    if (task.result.terminal == BackendSubjectMaskTerminal::AnalysisReady) {
        description_ = task.result.description;
        queries_ = task.result.subject_queries;
        described_ = true;
        status_ = tr("Local description ready. Choose a suggestion or type a subject.");
    } else if (task.result.terminal == BackendSubjectMaskTerminal::Staged) {
        const QString mask = ::maskSource(task.result);
        if (mask.isEmpty()) {
            try {
                backend_->discardSubjectMaskProposal(task.result.proposal_token);
            } catch (...) {}
            status_ = tr("The selection preview is invalid. Try another subject.");
            notify();
            return;
        }
        retireProposal();
        candidate_ = std::move(task.result);
        candidate_query_ = kind_ == BackendSubjectMaskKind::SubjectEmphasis ? query_ : QString{};
        mask_source_ = mask;
        preview_enabled_ = true;
        prompt_mode_ = 0;
        prompts_dirty_ = false;
        show_mask_ = !hasAdjustment();
        if (kind_ != BackendSubjectMaskKind::SubjectEmphasisGuided) {
            bounds_ = {};
            points_.clear();
        }
        if (candidate_.emphasis_reason == 1)
            status_ = tr("Suggested: gently lift the subject (+0.18 EV).");
        else if (candidate_.emphasis_reason == 2)
            status_ = tr("Suggested: gently restrain the background (−0.12 EV).");
        else
            status_ = tr("Mask ready. Save it as a layer or refine the selection.");
        requestPreview();
    } else {
        if (!hasMask() && kind_ != BackendSubjectMaskKind::SubjectAnalysis)
            prompt_mode_ = 1;
        status_ = task.result.detail.isEmpty()
                      ? tr("No clear subject found. Draw a box or add points.")
                      : tr("Local selection is unavailable · %1").arg(task.result.detail);
    }
    notify();
}

BackendGradeStack EditSubjectEmphasisController::candidateStack() const {
    auto stack = draft_;
    auto& node = stack.grade_nodes.last();
    node.label = candidate_.emphasis_background ? tr("Subject emphasis · background")
                                                : tr("Subject emphasis · subject");
    node.basic.exposure_stops = candidate_.emphasis_exposure;
    node.basic.saturation_factor = candidate_.emphasis_saturation;
    node.opacity = strength_;
    return stack;
}

void EditSubjectEmphasisController::requestPreview() {
    ++preview_revision_;
    preview_error_.clear();
    startPreview();
}

void EditSubjectEmphasisController::retryPreview() {
    requestPreview();
    emit changed();
}

void EditSubjectEmphasisController::startPreview() {
    if (!current() || !hasAdjustment() || strength_ == 0.0 || applying_ || render_token_)
        return;
    render_token_ = backend_->beginEditPreviewRequest();
    if (!render_token_) {
        preview_error_ = tr("The preview is busy. Retry in a moment.");
        return;
    }
    const QVector<BackendAutoStartMask> masks{
        {candidate_.proposal_token,
         candidate_.generation,
         target_id_,
         candidate_.emphasis_background},
    };
    preview_worker_.setFuture(
        QtConcurrent::run([backend = backend_,
                           photo = photo_id_,
                           source = source_path_,
                           base = owner_.base_commit_id_,
                           stack = candidateStack(),
                           masks,
                           token = render_token_,
                           revision = preview_revision_] {
            SubjectEmphasisPreview result;
            result.revision = revision;
            result.proposal = masks.front().proposal_token;
            try {
                result.frame =
                    backend->renderAutoStartPreview(photo, source, base, stack, token, masks);
            } catch (const std::exception& error) {
                result.error = QString::fromUtf8(error.what());
            }
            return result;
        })
    );
}

void EditSubjectEmphasisController::finishPreview() {
    const auto result = preview_worker_.result();
    render_token_ = 0;
    if (!current() || !hasAdjustment() || strength_ == 0.0)
        return;
    if (result.proposal == candidate_.proposal_token && result.revision > presented_revision_) {
        if (result.error.isEmpty() && result.frame.terminal == EditPreviewTerminal::Completed
            && !result.frame.bytes.isEmpty()) {
            // Present in-order frames while dragging; the sole worker then
            // consumes only the newest pending value, never the whole queue.
            preview_source_ = QStringLiteral("data:image/jpeg;base64,%1")
                                  .arg(QString::fromLatin1(result.frame.bytes.toBase64()));
            presented_revision_ = result.revision;
        } else if (result.revision == preview_revision_) {
            preview_error_ = tr("Could not render the adjustment preview. Retry.");
        }
    }
    if (result.revision != preview_revision_ || result.proposal != candidate_.proposal_token)
        startPreview();
    emit changed();
}

void EditSubjectEmphasisController::cancelPreview() {
    if (render_token_)
        (void)backend_->cancelEditPreviewRequest(render_token_);
    ++preview_revision_;
    preview_source_.clear();
    preview_error_.clear();
}

void EditSubjectEmphasisController::apply() {
    if (!canApply())
        return;
    interruptDescription();
    BackendSubjectMaskApplyRequest request{
        .proposal_token = candidate_.proposal_token,
        .generation = candidate_.generation,
        .base_commit_id = owner_.base_commit_id_,
        .expected_working_commit_id = owner_.durable_working_commit_id_,
        .expected_variant_id = variant_id_,
        .grade_stack = candidateStack(),
        .target_grade_node_index = static_cast<std::uint32_t>(draft_.grade_nodes.size() - 1),
        .target_grade_node_id = target_id_,
        .target_mask_operation = 0,
        .invert = candidate_.emphasis_background,
        .semantic_query = candidate_query_,
        .semantic_maximum_regions = 1,
        .semantic_score_threshold_percent = 30,
    };
    candidate_.proposal_token = 0;
    applying_ = true;
    status_ = tr("Applying subject emphasis…");
    apply_worker_.setFuture(
        QtConcurrent::run([backend = backend_,
                           photo = photo_id_,
                           source = source_path_,
                           request = std::move(request)] {
            SubjectEmphasisApplyResult task;
            try {
                task.state = backend->applySubjectMaskProposal(photo, source, request);
            } catch (const std::exception& error) {
                task.error = QString::fromUtf8(error.what());
                // Apply owns this token; a preflight rejection may leave it staged.
                try {
                    backend->discardSubjectMaskProposal(request.proposal_token);
                } catch (...) {}
            }
            return task;
        })
    );
    notify();
}

void EditSubjectEmphasisController::finishApply() {
    auto task = apply_worker_.result();
    applying_ = false;
    if (!task.error.isEmpty()) {
        retireProposal();
        status_ = tr("Could not apply subject emphasis · %1").arg(task.error);
        notify();
        return;
    }
    const bool valid = current();
    active_ = false;
    retireInput();
    retireProposal();
    if (valid) {
        const QString id = target_id_;
        owner_.selected_recipe_node_kind_ = QStringLiteral("grade");
        owner_.applySubjectMaskState(std::move(task.state), before_, id);
        applied_id_ = id;
        status_ =
            tr("Applied as an editable node. Adjust strength, compare before/after, or undo once.");
    }
    notify();
}
void EditSubjectEmphasisController::cancel() {
    if (applying_)
        return;
    if (!active_ && !pending_)
        return;
    active_ = false;
    pending_ = false;
    ++generation_;
    if (job_) {
        try {
            backend_->cancelSubjectMaskJob(job_);
        } catch (...) {}
    }
    retireProposal();
    retireInput();
    queries_.clear();
    description_.clear();
    described_ = false;
    bounds_ = {};
    points_.clear();
    prompts_dirty_ = false;
    prompt_mode_ = 0;
    status_ = tr("Cancelled. The photo and edit history are unchanged.");
    notify();
}
void EditSubjectEmphasisController::dismiss() {
    if (applying_)
        return;
    cancel();
    // Dismissing the assistant never removes the committed node or history.
    applied_id_.clear();
    status_.clear();
    notify();
}
void EditSubjectEmphasisController::retireProposal() {
    cancelPreview();
    if (candidate_.proposal_token) {
        try {
            backend_->discardSubjectMaskProposal(candidate_.proposal_token);
        } catch (...) {}
    }
    candidate_ = {};
    mask_source_.clear();
}
void EditSubjectEmphasisController::retireInput() {
    if (input_) {
        try {
            backend_->finishSubjectMaskInputSession(input_);
        } catch (...) {}
        input_ = 0;
    }
}
