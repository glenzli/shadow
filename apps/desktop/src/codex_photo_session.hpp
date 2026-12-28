#pragma once

#include <QJsonArray>
#include <QJsonObject>
#include <QObject>
#include <QSet>
#include <QTemporaryDir>
#include <QTimer>
#include <cstdint>
#include <memory>

class QProcess;

// The app-server owns model transport. All photo authority stays with its caller.
class CodexPhotoSession final : public QObject {
    Q_OBJECT
  public:
    enum class Failure { Unavailable, LoginRequired, IsolationUnavailable, RequestFailed };
    struct Call final {
        int id;
        std::uint64_t generation;
        QString tool;
        QJsonObject arguments;
        bool valid_arguments;
    };

    explicit CodexPhotoSession(QObject* parent = nullptr, QString executable = {});
    ~CodexPhotoSession() override;
    void run(const QJsonArray& tools, const QString& instructions, const QString& prompt);
    void stop();
    bool awaiting(const Call& call) const noexcept;
    void respond(const Call& call, const QJsonObject& result, const QByteArray& jpeg = {});

  signals:
    void modelReady(const QString& model);
    void messageDelta(const QString& text);
    void toolRequested(const CodexPhotoSession::Call& call);
    void finished();
    void failed(CodexPhotoSession::Failure failure);

  private:
    enum class Phase { Initialize, Configuration, Account, Models, Thread, Turn, Ready };
    void spawn(const QStringList& disabled_servers);
    void detach(bool interrupt);
    void fail(Failure failure);
    void consume();
    void receive(const QJsonObject& message);
    void acceptReply(const QJsonObject& result);
    void request(const QString& method, const QJsonObject& arguments, Phase phase);
    void startTurn();
    void send(const QJsonObject& message);

    QString executable_;
    std::unique_ptr<QTemporaryDir> workspace_;
    QProcess* process_ = nullptr;
    QTimer deadline_;
    QByteArray received_;
    QJsonArray tools_;
    QString instructions_, prompt_, profile_, model_, thread_, turn_;
    QStringList disabled_servers_;
    QSet<QString> seen_calls_;
    QSet<int> pending_calls_;
    Phase phase_ = Phase::Initialize;
    int request_id_ = 0;
    std::uint64_t generation_ = 0;
    bool awaiting_reply_ = false;
};
