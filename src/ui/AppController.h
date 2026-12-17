#pragma once

#include "core/EasyTierModels.h"
#include "core/LanDetector.h"
#include "ffi/EasyTierFfiBridge.h"
#include "ui/EventListModel.h"
#include "ui/NetworkListModel.h"
#include "ui/PeerListModel.h"
#include "ui/ThemeObject.h"

#include <QJsonArray>
#include <QJsonObject>
#include <QJsonValue>
#include <QList>
#include <QMap>
#include <QObject>
#include <QPointer>
#include <QString>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>

#include <atomic>
#include <condition_variable>
#include <deque>
#include <functional>
#include <memory>
#include <mutex>
#include <thread>

class QFileSystemWatcher;
class QQmlApplicationEngine;
class QQuickWindow;
class QTimer;

namespace et {

class Protocol;

class AppController : public QObject {
    Q_OBJECT
    Q_PROPERTY(et::ThemeObject* theme READ theme CONSTANT)
    Q_PROPERTY(et::NetworkListModel* networkModel READ networkModel CONSTANT)
    Q_PROPERTY(et::PeerListModel* peerModel READ peerModel CONSTANT)
    Q_PROPERTY(et::EventListModel* eventModel READ eventModel CONSTANT)
    Q_PROPERTY(bool isElevated READ isElevated CONSTANT)
    Q_PROPERTY(bool hardwareAccelerated READ hardwareAccelerated CONSTANT)
    Q_PROPERTY(int activeTab READ activeTab WRITE setActiveTab NOTIFY activeTabChanged)
    Q_PROPERTY(QString toolsSubpage READ toolsSubpage WRITE setToolsSubpage NOTIFY toolsSubpageChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(bool ffiLoaded READ ffiLoaded NOTIFY ffiStateChanged)
    Q_PROPERTY(QString ffiErrorText READ ffiErrorText NOTIFY ffiStateChanged)
    Q_PROPERTY(QString appVersion READ appVersion CONSTANT)
    Q_PROPERTY(QString coreVersionText READ coreVersionText NOTIFY runtimeChanged)
    Q_PROPERTY(QString selectedInstanceId READ selectedInstanceId NOTIFY selectionChanged)
    Q_PROPERTY(QVariantMap selectedProfile READ selectedProfile NOTIFY selectionChanged)
    Q_PROPERTY(QVariantMap selectedRuntime READ selectedRuntime NOTIFY runtimeChanged)
    Q_PROPERTY(QVariantList txHistory READ txHistory NOTIFY runtimeChanged)
    Q_PROPERTY(QVariantList rxHistory READ rxHistory NOTIFY runtimeChanged)
    Q_PROPERTY(QString txRateText READ txRateText NOTIFY runtimeChanged)
    Q_PROPERTY(QString rxRateText READ rxRateText NOTIFY runtimeChanged)
    Q_PROPERTY(int runningCount READ runningCount NOTIFY networkListChanged)
    Q_PROPERTY(int totalCount READ totalCount NOTIFY networkListChanged)
    Q_PROPERTY(bool remoteMode READ remoteMode NOTIFY remoteStateChanged)
    Q_PROPERTY(QVariantMap remoteConfig READ remoteConfig NOTIFY remoteStateChanged)
    Q_PROPERTY(bool remoteConnected READ remoteConnected NOTIFY remoteStateChanged)
    Q_PROPERTY(bool legacyGuiRunning READ legacyGuiRunning NOTIFY runtimeChanged)
    Q_PROPERTY(QString statusMessage READ statusMessage NOTIFY statusChanged)
    Q_PROPERTY(bool statusError READ statusError NOTIFY statusChanged)
    Q_PROPERTY(bool standaloneMode READ standaloneMode CONSTANT)
    Q_PROPERTY(bool shuttingDown READ shuttingDown NOTIFY shuttingDownChanged)
    Q_PROPERTY(bool dialogOpen READ dialogOpen WRITE setDialogOpen NOTIFY dialogOpenChanged)
    Q_PROPERTY(bool autoStartSaved READ autoStartSaved NOTIFY settingsChanged)
    Q_PROPERTY(QString dataDirPath READ dataDirPath NOTIFY settingsChanged)
    Q_PROPERTY(bool autoBypassMode READ autoBypassMode NOTIFY autoBypassChanged)
    Q_PROPERTY(QVariantMap autoBypassSettings READ autoBypassSettings NOTIFY autoBypassChanged)
    Q_PROPERTY(QString autoBypassOverride READ autoBypassOverride NOTIFY autoBypassChanged)
    Q_PROPERTY(QString autoBypassState READ autoBypassState NOTIFY autoBypassChanged)
    Q_PROPERTY(QString autoBypassReason READ autoBypassReason NOTIFY autoBypassChanged)
    Q_PROPERTY(bool autoBypassStandby READ autoBypassStandby NOTIFY autoBypassChanged)
    Q_PROPERTY(bool autoBypassProbing READ autoBypassProbing NOTIFY autoBypassChanged)
    Q_PROPERTY(QVariantMap detectedNetworkInfo READ detectedNetworkInfo NOTIFY autoBypassChanged)

public:
    explicit AppController(
        Protocol* protocol,
        QString dataDir,
        bool standaloneMode,
        QObject* parent = nullptr);
    ~AppController() override;

    ThemeObject* theme() const { return m_theme; }
    NetworkListModel* networkModel() const { return m_networkModel; }
    PeerListModel* peerModel() const { return m_peerModel; }
    EventListModel* eventModel() const { return m_eventModel; }

    bool isElevated() const { return m_isElevated; }
    bool hardwareAccelerated() const { return m_hardwareAccelerated; }
    int activeTab() const { return m_activeTab; }
    void setActiveTab(int tabIndex);
    QString toolsSubpage() const { return m_toolsSubpage; }
    void setToolsSubpage(const QString& subpage);
    bool busy() const { return m_pendingTasks > 0; }
    bool ffiLoaded() const { return m_ffi.isLoaded(); }
    QString ffiErrorText() const { return m_ffiErrorText; }
    QString appVersion() const { return QStringLiteral("0.4.0"); }
    QString coreVersionText() const;
    QString selectedInstanceId() const { return m_selectedInstanceId; }
    QVariantMap selectedProfile() const;
    QVariantMap selectedRuntime() const;
    QVariantList txHistory() const { return m_txHistory; }
    QVariantList rxHistory() const { return m_rxHistory; }
    QString txRateText() const;
    QString rxRateText() const;
    int runningCount() const { return m_runningCount; }
    int totalCount() const { return m_networkModel ? m_networkModel->count() : 0; }
    bool remoteMode() const { return m_remoteMode; }
    QVariantMap remoteConfig() const { return m_remoteConfig.toVariantMap(); }
    bool remoteConnected() const { return m_remoteConnected; }
    bool legacyGuiRunning() const { return m_legacyGuiRunning; }
    QString statusMessage() const { return m_statusMessage; }
    bool statusError() const { return m_statusError; }
    bool standaloneMode() const { return m_standaloneMode; }
    bool shuttingDown() const { return m_shuttingDown; }
    bool dialogOpen() const { return m_dialogOpen; }
    bool autoStartSaved() const { return m_autoStartSaved; }
    QString dataDirPath() const { return m_dataDir; }
    bool autoBypassMode() const { return m_autoBypassMode; }
    QVariantMap autoBypassSettings() const { return m_autoBypass.toVariantMap(); }
    QString autoBypassOverride() const { return m_autoBypassOverride; }
    QString autoBypassState() const { return m_autoBypassState; }
    QString autoBypassReason() const { return m_autoBypassReason; }
    bool autoBypassStandby() const { return m_autoBypassStandby; }
    bool autoBypassProbing() const { return m_autoBypassProbing; }
    QVariantMap detectedNetworkInfo() const { return m_lastNetEnv.toVariantMap(); }

    Q_INVOKABLE void selectNetwork(const QString& instanceId);
    Q_INVOKABLE void createNetwork();
    Q_INVOKABLE void duplicateNetwork(const QString& instanceId);
    Q_INVOKABLE void deleteNetwork(const QString& instanceId);
    Q_INVOKABLE bool saveNetworkProfile(const QVariantMap& map, bool restartIfRunning);
    Q_INVOKABLE void toggleNetwork(const QString& instanceId, bool start);
    Q_INVOKABLE void restartNetwork(const QString& instanceId);
    Q_INVOKABLE void startAllNetworks();
    Q_INVOKABLE void stopAllNetworks();
    Q_INVOKABLE QVariantMap validateToml(const QString& toml);
    Q_INVOKABLE QString generateTomlPreview(const QVariantMap& map);
    Q_INVOKABLE QVariantMap parseTomlToProfileMap(const QString& toml);
    Q_INVOKABLE void importTomlFile();
    Q_INVOKABLE void exportTomlFile(const QString& toml, const QString& suggestedName);
    Q_INVOKABLE bool importTomlText(const QString& toml, bool replaceSelected);
    Q_INVOKABLE void copyText(const QString& text);
    Q_INVOKABLE void fetchVpnPortalInfo(const QString& instanceId);
    Q_INVOKABLE void setRemoteMode(bool enabled);
    Q_INVOKABLE void saveAndStartRemoteServer(const QVariantMap& cfg);
    Q_INVOKABLE void stopRemoteServer();
    Q_INVOKABLE void setAutoStartSaved(bool enabled);
    Q_INVOKABLE void refreshNow();
    Q_INVOKABLE void checkLegacyGuiConflict();
    Q_INVOKABLE void openDataDir();
    Q_INVOKABLE void showWindow();
    Q_INVOKABLE void hideWindow();
    Q_INVOKABLE void setDialogOpen(bool open);
    Q_INVOKABLE void openPage(int tab, const QString& subpage = QString());
    Q_INVOKABLE void setAutoBypassMode(bool enabled);
    Q_INVOKABLE void saveAutoBypassSettings(const QVariantMap& cfg);
    Q_INVOKABLE void setAutoBypassOverride(const QString& mode);
    Q_INVOKABLE void triggerAutoBypassCheckNow(bool forceProbe = true);
    Q_INVOKABLE void addTrustedGatewayMac(const QString& mac);
    Q_INVOKABLE void addTrustedSsid(const QString& ssid);

signals:
    void activeTabChanged();
    void toolsSubpageChanged();
    void busyChanged();
    void ffiStateChanged();
    void selectionChanged();
    void runtimeChanged();
    void networkListChanged();
    void remoteStateChanged();
    void statusChanged();
    void shuttingDownChanged();
    void dialogOpenChanged();
    void settingsChanged();
    void autoBypassChanged();
    void vpnPortalReady(const QVariantMap& summary);
    void profileSaved(bool ok, const QString& message);
    void openConfigTabRequested();

private:
    void startWorker();
    void stopWorker();
    void enqueueTask(std::function<void()> task, bool trackBusy = true);
    void beginTask();
    void endTask();
    void beginShutdown();
    bool ensureWindow();
    void releaseWindowResources();
    void startShowTriggerWatch();
    void stopShowTriggerWatch();
    void consumeShowTrigger();

    bool tryLoadFfi();
    void loadSettings();
    void saveSettings() const;
    void pushSettingsUpdate();
    void loadNetworks();
    void saveNetworks() const;
    void loadRemoteConfig();
    void saveRemoteConfig() const;
    void ensureRemoteMachineId();
    void loadAutoBypassSettings();
    void saveAutoBypassSettingsToDisk() const;
    void syncNetworkWatcherState();
    void scheduleAutoBypassCheck(int delayMs);
    void evaluateAutoBypassAsync(bool notifyOnChange, bool forceProbe);
    void pauseForStandbyInternal(bool notifyUser);
    void resumeFromStandbyInternal(bool notifyUser);

    int findProfileIndexById(const QString& instanceId) const;
    int findProfileIndexByName(const QString& instanceName, const QString& excludeId = {}) const;
    QString makeUniqueInstanceName(const QString& baseName, const QString& excludeId = {}) const;
    const NetworkRuntimeInfo* runtimeForProfile(const NetworkProfile& profile) const;
    const NetworkRuntimeInfo* runtimeForSelected() const;
    bool isProfileRunning(const NetworkProfile& profile) const;

    void rebuildNetworkModel();
    void syncSelectedRuntimeModels();
    void applyRuntimeSnapshot(const QMap<QString, NetworkRuntimeInfo>& runtimes, bool remoteConnected, bool legacyRunning);
    void resetRateHistory();
    void checkLegacyGuiConflictAsync();
    void setStatus(const QString& message, bool isError);
    void pollRuntimeAsync(bool trackBusy);
    void autoStartEnabledNetworks();
    void startRemoteServerInternal();

    void handleMessage(const QJsonValue& id, const QString& method, const QJsonObject& params, bool hasId);
    void handleInitialize(const QJsonValue& id, const QJsonObject& params, bool hasId);
    void handleQuery(const QJsonValue& id, const QJsonObject& params, bool hasId);
    void handleAction(const QJsonValue& id, const QJsonObject& params, bool hasId);
    void handleTrayMenu(const QJsonValue& id, bool hasId);
    void handleMenu(const QJsonObject& params);
    void handleSettingsChanged(const QJsonObject& params);
    void handleAppearance(const QJsonObject& params);
    void handleShutdown(const QJsonValue& id, bool hasId);
    QJsonArray buildQueryItems(const QString& text, int limit) const;

    QPointer<Protocol> m_protocol;
    QString m_pluginDir;
    QString m_dataDir;
    bool m_standaloneMode = false;
    bool m_hardwareAccelerated = false;
    bool m_isElevated = false;
    int m_activeTab = 0;
    QString m_toolsSubpage;
    bool m_initialized = false;
    bool m_shuttingDown = false;
    bool m_shutdownDone = false;
    bool m_dialogOpen = false;
    bool m_autoStartSaved = true;
    bool m_remoteMode = false;
    bool m_remoteConnected = false;
    bool m_legacyGuiRunning = false;
    bool m_statusError = false;
    int m_pendingTasks = 0;
    int m_runningCount = 0;

    QString m_ffiErrorText;
    QString m_selectedInstanceId;
    QString m_statusMessage = QStringLiteral("就绪");

    QVariantList m_txHistory;
    QVariantList m_rxHistory;
    QString m_lastRateInstanceKey;
    qint64 m_lastRateSampleMs = 0;
    quint64 m_lastRateTxBytes = 0;
    quint64 m_lastRateRxBytes = 0;
    double m_lastTxBytesPerSec = 0.0;
    double m_lastRxBytesPerSec = 0.0;

    ThemeObject* m_theme = nullptr;
    NetworkListModel* m_networkModel = nullptr;
    PeerListModel* m_peerModel = nullptr;
    EventListModel* m_eventModel = nullptr;
    EasyTierFfiBridge m_ffi;
    std::unique_ptr<QQmlApplicationEngine> m_engine;
    QPointer<QQuickWindow> m_window;
    QTimer* m_pollTimer = nullptr;
    QTimer* m_uiReleaseTimer = nullptr;
    QFileSystemWatcher* m_triggerWatcher = nullptr;

    QList<NetworkProfile> m_profiles;
    QMap<QString, NetworkRuntimeInfo> m_runtimes;
    RemoteConfigServerSettings m_remoteConfig;
    AutoBypassSettings m_autoBypass;
    NetworkEnvironmentSnapshot m_lastNetEnv;
    bool m_autoBypassMode = false;
    bool m_autoBypassStandby = false;
    bool m_autoBypassProbing = false;
    QString m_autoBypassOverride = QStringLiteral("auto");
    QString m_autoBypassState = QStringLiteral("disabled");
    QString m_autoBypassReason = QStringLiteral("未启用智能内网避让");
    int m_noNetRetryCount = 0;
    qint64 m_lastSelfTransitionMs = 0;
    bool m_autoBypassProbeQueued = false;
    bool m_autoBypassQueuedNotify = false;
    bool m_autoBypassQueuedForce = false;
    std::unique_ptr<NetworkChangeWatcher> m_netWatcher;
    QTimer* m_netDebounceTimer = nullptr;
    QTimer* m_netRetryTimer = nullptr;
    QTimer* m_netPeriodicTimer = nullptr;

    std::atomic<bool> m_pollInFlight{false};
    std::mutex m_queueMutex;
    std::condition_variable m_queueCv;
    std::deque<std::function<void()>> m_taskQueue;
    std::atomic<bool> m_workerStopping{false};
    std::thread m_workerThread;
};

} // namespace et
