#include "codex_photo_session.hpp"

#include <QCoreApplication>
#include <QDir>
#include <QElapsedTimer>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QSignalSpy>
#include <QTest>
#include <QThread>
#include <array>
#include <chrono>
#include <cstdio>
#include <future>
#include <memory>

namespace {

constexpr auto fixture_path_key = "SHADOW_TEST_PHOTO_SESSION_TRACE";

void record(const QString& probe, const QByteArray& event) {
    QFile trace(QDir(qEnvironmentVariable(fixture_path_key)).filePath(probe));
    if (trace.open(QIODevice::WriteOnly | QIODevice::Append))
        trace.write(event + '\n');
}

QByteArray traceFor(const QTemporaryDir& directory, const QString& probe) {
    QFile trace(directory.filePath(probe));
    return trace.open(QIODevice::ReadOnly) ? trace.readAll() : QByteArray{};
}

QJsonObject configuration(const QStringList& arguments) {
    QJsonObject features{{"skip_host_skill_discovery", true}};
    QString profile;
    for (const auto& argument : arguments) {
        if (argument.startsWith("features.") && argument.endsWith("=false"))
            features.insert(argument.sliced(9).chopped(6), false);
        if (argument.startsWith("permissions={"))
            profile = argument.sliced(13).section('=', 0, 0);
    }
    const QJsonObject permission{
        {"network", QJsonObject{{"enabled", false}}},
        {"filesystem", QJsonObject{{":minimal", "read"}}},
    };
    return {
        {"approval_policy", "never"},
        {"sandbox_mode", "read-only"},
        {"web_search", "disabled"},
        {"project_doc_max_bytes", 0},
        {"plugins", QJsonObject{{"_default", QJsonObject{{"enabled", false}}}}},
        {"features", features},
        {"mcp_servers", QJsonObject{}},
        {"permissions", QJsonObject{{profile, permission}}}
    };
}

void send(QFile& output, const QJsonObject& message) {
    output.write(QJsonDocument(message).toJson(QJsonDocument::Compact) + '\n');
    output.flush();
}

void sendDelta(QFile& output, const QString& delta) {
    send(
        output,
        {{"method", "item/agentMessage/delta"},
         {"params",
          QJsonObject{{"threadId", "test-thread"}, {"turnId", "test-turn"}, {"delta", delta}}}}
    );
}

int finishInterruptedFixture(QFile& output, const QString& probe, const QJsonValue& request_id) {
    record(probe, "interrupted");
    send(output, {{"id", request_id}, {"result", QJsonObject{}}});
    sendDelta(output, "late reply");

    auto eof = std::async(std::launch::async, [] { return std::getchar() == EOF; });
    if (eof.wait_for(std::chrono::milliseconds(35)) != std::future_status::timeout) {
        record(probe, "eof before terminal");
        return 1;
    }

    record(probe, "terminal");
    send(output, {{"method", "turn/completed"},
                  {"params",
                   QJsonObject{
                       {"threadId", "test-thread"},
                       {"turn", QJsonObject{{"id", "test-turn"}, {"status", "interrupted"}}},
                   }}});
    if (!eof.get())
        return 1;
    record(probe, "eof");
    if (probe == "linger")
        QThread::msleep(4'000);
    record(probe, "exited");
    return 0;
}

// Runs as the real QProcess child of the session. The fixture only speaks the normal
// stdio protocol and records its own lifecycle, with zero photos or network calls.
int runFixture(const QStringList& arguments) {
    QFile output;
    if (qEnvironmentVariableIsEmpty(fixture_path_key) || !output.open(stdout, QIODevice::WriteOnly))
        return 1;
    QString probe = "startup";
    record(probe, "started");
    std::array<char, 16'384> line{};
    while (std::fgets(line.data(), static_cast<int>(line.size()), stdin)) {
        const auto request = QJsonDocument::fromJson(QByteArray(line.data())).object();
        const auto method = request["method"].toString();
        record("startup", method.toUtf8());
        const auto params = request["params"].toObject();
        QJsonObject result;
        if (method == "config/read") {
            result.insert("config", configuration(arguments));
        } else if (method == "account/read") {
            result.insert("account", QJsonObject{{"type", "chatgpt"}});
        } else if (method == "model/list") {
            result.insert(
                "data",
                QJsonArray{QJsonObject{
                    {"model", "fixture-model"},
                    {"hidden", false},
                    {"isDefault", true},
                    {"inputModalities", QJsonArray{"image"}}
                }}
            );
        } else if (method == "thread/start") {
            result = {
                {"isolatedDynamicTools", true},
                {"approvalPolicy", "never"},
                {"model", "fixture-model"},
                {"modelProvider", "openai"},
                {"sandbox", QJsonObject{{"type", "readOnly"}, {"networkAccess", false}}},
                {"activePermissionProfile", QJsonObject{{"id", params["permissions"]}}},
                {"instructionSources", QJsonArray{}},
                {"runtimeWorkspaceRoots", QJsonArray{}},
                {"thread", QJsonObject{{"id", "test-thread"}, {"ephemeral", true}}},
                {"cwd", params["cwd"]}
            };
        } else if (method == "turn/start") {
            probe = params["input"].toArray().first().toObject()["text"].toString();
            if (probe != "graceful" && probe != "linger" && probe != "replacement")
                return 1;
            result.insert("turn", QJsonObject{{"id", "test-turn"}});
        } else if (method == "turn/interrupt") {
            return finishInterruptedFixture(output, probe, request["id"]);
        }
        if (request.contains("id"))
            send(output, {{"id", request["id"]}, {"result", result}});
        if (method == "turn/start")
            sendDelta(output, probe);
    }
    record(probe, "eof");
    record(probe, "exited");
    return 0;
}

class CodexPhotoSessionLifecycleTest final : public QObject {
    Q_OBJECT
  private slots:
    void closeImmediatelyAfterWithdrawal() {
        QTemporaryDir traces;
        QVERIFY(traces.isValid());
        qputenv(fixture_path_key, QFile::encodeName(traces.path()));
        QTest::failOnWarning(QRegularExpression("QProcess: Destroyed while process"));
        auto session =
            std::make_unique<CodexPhotoSession>(nullptr, QCoreApplication::applicationFilePath());
        QSignalSpy replies(session.get(), &CodexPhotoSession::messageDelta);
        int failure = -1;
        connect(session.get(), &CodexPhotoSession::failed, this, [&failure](auto reason) {
            failure = static_cast<int>(reason);
        });
        session->run({}, {}, "graceful");
        QVERIFY(QTest::qWaitFor([&] { return !replies.isEmpty() || failure >= 0; }, 5'000));
        QVERIFY2(
            !replies.isEmpty(),
            qPrintable(QString("Failure %1. Fixture requests: %2")
                           .arg(failure)
                           .arg(QString::fromUtf8(traceFor(traces, "startup"))))
        );
        QCOMPARE(replies.first().first().toString(), QString("graceful"));

        // Mirror the assistant's shutdown: invalidate first, then destroy without spinning Qt.
        session->stop();
        session.reset();
        QCOMPARE(traceFor(traces, "graceful"), QByteArray("interrupted\nterminal\neof\nexited\n"));
        QCOMPARE(replies.size(), 1);
        QCOMPARE(failure, -1);
    }

    void replacementCanStartBeforeAnOlderChildExits() {
        QTemporaryDir traces;
        QVERIFY(traces.isValid());
        qputenv(fixture_path_key, QFile::encodeName(traces.path()));
        QTest::failOnWarning(QRegularExpression("QProcess: Destroyed while process"));
        auto session =
            std::make_unique<CodexPhotoSession>(nullptr, QCoreApplication::applicationFilePath());
        QSignalSpy replies(session.get(), &CodexPhotoSession::messageDelta);
        int failure = -1;
        connect(session.get(), &CodexPhotoSession::failed, this, [&failure](auto reason) {
            failure = static_cast<int>(reason);
        });
        session->run({}, {}, "linger");
        QTRY_COMPARE(replies.size(), 1);
        QCOMPARE(replies.first().first().toString(), QString("linger"));

        session->stop();
        session->run({}, {}, "replacement");
        QTRY_COMPARE(replies.size(), 2);
        QCOMPARE(replies.last().first().toString(), QString("replacement"));
        QTRY_VERIFY(traceFor(traces, "linger").startsWith("interrupted\nterminal\neof\n"));

        QElapsedTimer close;
        close.start();
        session.reset();
        QVERIFY(close.elapsed() < 2'000);
        QCOMPARE(traceFor(traces, "replacement"), QByteArray("interrupted\nterminal\neof\nexited\n"));
        QVERIFY(!traceFor(traces, "linger").contains("exited"));
        QCOMPARE(replies.size(), 2);
        QCOMPARE(failure, -1);
    }
};

} // namespace

int main(int argc, char** argv) {
    QCoreApplication app(argc, argv);
    if (app.arguments().value(1) == "app-server")
        return runFixture(app.arguments());
    CodexPhotoSessionLifecycleTest test;
    return QTest::qExec(&test, argc, argv);
}

#include "codex_photo_session_lifecycle_test.moc"
