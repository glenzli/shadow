#pragma once

#include "desktop_backend.hpp"
#include <QFutureWatcher>
#include <QObject>
#include <QRectF>
#include <QStringList>
#include <QVariantList>

class EditController;

struct SubjectEmphasisTaskResult final {
    BackendSubjectMaskResult result;
    QString error;
};
struct SubjectEmphasisApplyResult final {
    BackendPhotoEditState state;
    QString error;
};
struct SubjectEmphasisPreview final {
    BackendEditedPreview frame;
    QString error;
    std::uint64_t proposal = 0, revision = 0;
};

// Owns the disposable analysis/selection draft. Only apply creates a Grade
// Node; cancellation leaves both the Recipe and undo history untouched.
class EditSubjectEmphasisController final : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool active READ active NOTIFY changed)
    Q_PROPERTY(bool busy READ busy NOTIFY changed)
    Q_PROPERTY(bool selectionBusy READ selectionBusy NOTIFY changed)
    Q_PROPERTY(bool applying READ applying NOTIFY changed)
    Q_PROPERTY(bool analyzed READ analyzed NOTIFY changed)
    Q_PROPERTY(bool describing READ describing NOTIFY changed)
    Q_PROPERTY(bool automaticAvailable READ automaticAvailable CONSTANT)
    Q_PROPERTY(bool canDescribe READ canDescribe NOTIFY changed)
    Q_PROPERTY(bool hasMask READ hasMask NOTIFY changed)
    Q_PROPERTY(bool hasAdjustment READ hasAdjustment NOTIFY changed)
    Q_PROPERTY(bool canApply READ canApply NOTIFY changed)
    Q_PROPERTY(bool applied READ applied NOTIFY changed)
    Q_PROPERTY(QString status READ status NOTIFY changed)
    Q_PROPERTY(QString description READ description NOTIFY changed)
    Q_PROPERTY(QStringList queries READ queries NOTIFY changed)
    Q_PROPERTY(QString maskSource READ maskSource NOTIFY changed)
    Q_PROPERTY(QString previewSource READ previewSource NOTIFY changed)
    Q_PROPERTY(QString previewError READ previewError NOTIFY changed)
    Q_PROPERTY(bool showMask READ showMask WRITE setShowMask NOTIFY changed)
    Q_PROPERTY(bool previewEnabled READ previewEnabled WRITE setPreviewEnabled NOTIFY changed)
    Q_PROPERTY(int promptMode READ promptMode WRITE setPromptMode NOTIFY changed)
    Q_PROPERTY(QRectF promptBox READ promptBox NOTIFY changed)
    Q_PROPERTY(QVariantList promptPoints READ promptPoints NOTIFY changed)
    Q_PROPERTY(bool canRefine READ canRefine NOTIFY changed)
    Q_PROPERTY(bool hasPrompts READ hasPrompts NOTIFY changed)
    Q_PROPERTY(double strength READ strength WRITE setStrength NOTIFY changed)
  public:
    EditSubjectEmphasisController(EditController& owner, std::shared_ptr<DesktopBackend> backend);
    ~EditSubjectEmphasisController() override;
    bool active() const noexcept {
        return active_;
    }
    bool busy() const noexcept {
        return pending_ || job_ != 0 || applying_;
    }
    bool selectionBusy() const noexcept;
    bool describing() const noexcept;
    bool applying() const noexcept {
        return applying_;
    }
    bool analyzed() const noexcept {
        return described_;
    }
    bool automaticAvailable() const noexcept;
    bool canDescribe() const noexcept;
    bool hasMask() const noexcept {
        return candidate_.proposal_token != 0;
    }
    std::uint64_t maskGeneration() const noexcept {
        return candidate_.generation;
    }
    bool hasAdjustment() const noexcept;
    bool canApply() const noexcept;
    bool applied() const noexcept;
    QString status() const {
        return !active_ && !applied_id_.isEmpty() && !applied() ? QString{} : status_;
    }
    QString description() const {
        return description_;
    }
    QStringList queries() const {
        return queries_;
    }
    QString maskSource() const {
        return mask_source_;
    }
    QString previewSource() const {
        return strength_ > 0.0 ? preview_source_ : QString{};
    }
    QString previewError() const {
        return preview_error_;
    }
    bool showMask() const noexcept {
        return show_mask_;
    }
    void setShowMask(bool value);
    bool previewEnabled() const noexcept {
        return preview_enabled_;
    }
    void setPreviewEnabled(bool value);
    int promptMode() const noexcept {
        return prompt_mode_;
    }
    void setPromptMode(int value);
    QRectF promptBox() const {
        return bounds_;
    }
    QVariantList promptPoints() const;
    bool canRefine() const noexcept;
    bool hasPrompts() const noexcept {
        return bounds_.isValid() || !points_.isEmpty();
    }
    double strength() const noexcept;
    void setStrength(double value);
    Q_INVOKABLE void analyze();
    Q_INVOKABLE void startGuided();
    Q_INVOKABLE void describe();
    Q_INVOKABLE void stopDescription();
    Q_INVOKABLE void selectSubject(const QString& query);
    Q_INVOKABLE void setBox(double start_x, double start_y, double end_x, double end_y);
    Q_INVOKABLE void addPoint(double x, double y);
    Q_INVOKABLE void clearPrompts();
    Q_INVOKABLE void refine();
    Q_INVOKABLE void retryPreview();
    Q_INVOKABLE void apply();
    Q_INVOKABLE void cancel();
    Q_INVOKABLE void dismiss();
  signals:
    void changed();

  private:
    bool current() const noexcept;
    bool selectionRequestActive() const noexcept;
    bool interruptDescription();
    void beginDraft(bool automatic);
    void requestSelection(BackendSubjectMaskKind kind);
    void notify();
    void startPending();
    void finish();
    void finishApply();
    BackendGradeStack candidateStack() const;
    void requestPreview();
    void startPreview();
    void finishPreview();
    void cancelPreview();
    void retireProposal();
    void retireInput();
    EditController& owner_;
    std::shared_ptr<DesktopBackend> backend_;
    QFutureWatcher<SubjectEmphasisTaskResult> worker_;
    QFutureWatcher<SubjectEmphasisPreview> preview_worker_;
    QFutureWatcher<SubjectEmphasisApplyResult> apply_worker_;
    BackendGradeStack before_;
    BackendGradeStack draft_;
    BackendSubjectMaskResult candidate_;
    QString photo_id_, source_path_, variant_id_, target_id_, applied_id_, query_;
    QString status_, description_, mask_source_, candidate_query_, preview_source_, preview_error_;
    QStringList queries_;
    QRectF bounds_;
    QVector<BackendSubjectMaskPoint> points_;
    std::uint64_t photo_generation_ = 0, generation_ = 0, running_generation_ = 0;
    std::uint64_t job_ = 0, input_ = 0;
    std::uint64_t render_token_ = 0, preview_revision_ = 0, presented_revision_ = 0;
    BackendSubjectMaskKind kind_ = BackendSubjectMaskKind::SubjectEmphasisAuto;
    double strength_ = 1.0;
    int prompt_mode_ = 0; // 0 reset, 1 box, 2 include point, 3 exclude point
    bool active_ = false, pending_ = false, applying_ = false, described_ = false;
    bool show_mask_ = false, preview_enabled_ = true, prompts_dirty_ = false;
};
