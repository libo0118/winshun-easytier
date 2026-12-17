#include "ui/AppController.h"

#include "protocol/Protocol.h"

#include <QClipboard>
#include <QCoreApplication>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QFileSystemWatcher>
#include <QGuiApplication>
#include <QIcon>
#include <QJsonDocument>
#include <QMetaObject>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickWindow>
#include <QRegularExpression>
#include <QSaveFile>
#include <QSet>
#include <QStandardPaths>
#include <QStyleHints>
#include <QSysInfo>
#include <QTimer>
#include <QUuid>

#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#include <commdlg.h>
#include <shellapi.h>
#include <tlhelp32.h>

#include <algorithm>
#include <utility>
#include <vector>

namespace et {

namespace {

bool isWindowsPlatform()
{
    return QGuiApplication::platformName().compare(QLatin1String("windows"), Qt::CaseInsensitive) == 0;
}

constexpr int kRateHistoryCapacity = 24;

bool detectHardwareAccelerated()
{
    const QString backend = qEnvironmentVariable("QT_QUICK_BACKEND").trimmed();
    if (backend.compare(QLatin1String("software"), Qt::CaseInsensitive) == 0) {
        return false;
    }
    const QString qpa = qEnvironmentVariable("QT_QPA_PLATFORM").trimmed();
    if (qpa.compare(QLatin1String("offscreen"), Qt::CaseInsensitive) == 0) {
        return false;
    }
    return QGuiApplication::platformName().compare(QLatin1String("offscreen"), Qt::CaseInsensitive) != 0;
}

QString formatHumanRate(double bytesPerSec)
{
    if (bytesPerSec <= 0.0) {
        return QStringLiteral("0 B/s");
    }
    if (bytesPerSec < 1024.0) {
        return QStringLiteral("%1 B/s").arg(qRound64(bytesPerSec));
    }
    if (bytesPerSec < 1024.0 * 1024.0) {
        return QStringLiteral("%1 KB/s").arg(bytesPerSec / 1024.0, 0, 'f', 1);
    }
    if (bytesPerSec < 1024.0 * 1024.0 * 1024.0) {
        return QStringLiteral("%1 MB/s").arg(bytesPerSec / (1024.0 * 1024.0), 0, 'f', 2);
    }
    return QStringLiteral("%1 GB/s").arg(bytesPerSec / (1024.0 * 1024.0 * 1024.0), 0, 'f', 2);
}

bool isCurrentProcessElevated()
{
    HANDLE token = nullptr;
    if (!::OpenProcessToken(::GetCurrentProcess(), TOKEN_QUERY, &token)) {
        return false;
    }
    TOKEN_ELEVATION elevation{};
    DWORD returned = 0;
    const BOOL ok = ::GetTokenInformation(token, TokenElevation, &elevation, sizeof(elevation), &returned);
    ::CloseHandle(token);
    return ok && elevation.TokenIsElevated != 0;
}

bool isLegacyEasyTierGuiRunning()
{
    const HANDLE snap = ::CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
    if (snap == INVALID_HANDLE_VALUE) {
        return false;
    }
    PROCESSENTRY32W pe{};
    pe.dwSize = sizeof(pe);
    bool found = false;
    if (::Process32FirstW(snap, &pe)) {
        do {
            if (::_wcsicmp(pe.szExeFile, L"easytier-gui.exe") == 0) {
                found = true;
                break;
            }
        } while (::Process32NextW(snap, &pe));
    }
    ::CloseHandle(snap);
    return found;
}

void applyWindowChrome(QWindow* window, const ThemeData& theme)
{
    if (!window || !isWindowsPlatform()) {
        return;
    }
    const HWND hwnd = reinterpret_cast<HWND>(window->winId());
    if (!hwnd) {
        return;
    }
    using DwmSetAttrFn = HRESULT(WINAPI*)(HWND, DWORD, LPCVOID, DWORD);
    static const DwmSetAttrFn dwmSetAttr = []() -> DwmSetAttrFn {
        HMODULE mod = ::GetModuleHandleW(L"dwmapi.dll");
        if (!mod) {
            mod = ::LoadLibraryW(L"dwmapi.dll");
        }
        return mod ? reinterpret_cast<DwmSetAttrFn>(::GetProcAddress(mod, "DwmSetWindowAttribute")) : nullptr;
    }();
    if (!dwmSetAttr) {
        return;
    }
    const BOOL dark = theme.dark ? TRUE : FALSE;
    dwmSetAttr(hwnd, 20 /* DWMWA_USE_IMMERSIVE_DARK_MODE */, &dark, sizeof(dark));
    const DWORD corner = theme.rounded ? 2 /* DWMWCP_ROUND */ : 1 /* DWMWCP_DONOTROUND */;
    dwmSetAttr(hwnd, 33 /* DWMWA_WINDOW_CORNER_PREFERENCE */, &corner, sizeof(corner));
}

void trimProcessWorkingSet()
{
    ::SetProcessWorkingSetSizeEx(::GetCurrentProcess(), static_cast<SIZE_T>(-1), static_cast<SIZE_T>(-1), 0);
}

bool matchesKeywords(const QString& haystack, const QString& filterText)
{
    const QString trimmed = filterText.trimmed();
    if (trimmed.isEmpty()) {
        return true;
    }
    static const QRegularExpression kWhitespace(QStringLiteral("\\s+"));
    const QStringList tokens = trimmed.split(kWhitespace, Qt::SkipEmptyParts);
    for (const QString& token : tokens) {
        if (!haystack.contains(token, Qt::CaseInsensitive)) {
            return false;
        }
    }
    return true;
}

ThemeData standaloneThemeFromSystem()
{
    const auto* hints = QGuiApplication::styleHints();
    const bool isDark = hints && hints->colorScheme() == Qt::ColorScheme::Dark;
    return isDark ? ThemeData{} : ThemeData::lightDefaults();
}

QString formatCoreVersion(const QString& raw)
{
    const QString trimmed = raw.trimmed();
    if (trimmed.isEmpty()) {
        return QStringLiteral("EasyTier v2.7.1");
    }
    if (trimmed.startsWith(QStringLiteral("EasyTier"), Qt::CaseInsensitive)) {
        return trimmed;
    }
    if (trimmed.startsWith(QLatin1Char('v'), Qt::CaseInsensitive)) {
        return QStringLiteral("EasyTier %1").arg(trimmed);
    }
    return QStringLiteral("EasyTier v%1").arg(trimmed);
}

QString sanitizeSuggestedFileName(const QString& suggestedName)
{
    QString clean = suggestedName.trimmed();
    static const QRegularExpression kInvalidChars(QStringLiteral("[\\\\/:*?\"<>|]"));
    clean.replace(kInvalidChars, QStringLiteral("_"));
    if (clean.isEmpty()) {
        clean = QStringLiteral("easytier");
    }
    if (!clean.endsWith(QStringLiteral(".toml"), Qt::CaseInsensitive)) {
        clean.append(QStringLiteral(".toml"));
    }
    return clean;
}

QMap<QString, NetworkRuntimeInfo> collectParsedRuntimes(EasyTierFfiBridge& ffi)
{
    QMap<QString, NetworkRuntimeInfo> result;
    if (!ffi.isLoaded()) {
        return result;
    }
    QString err;
    const QMap<QString, QString> rawInfos = ffi.collectNetworkInfosJson(&err);
    for (auto it = rawInfos.cbegin(); it != rawInfos.cend(); ++it) {
        result.insert(it.key(), parseRunningInfoJson(it.key(), it.value()));
    }
    return result;
}

} // namespace

AppController::AppController(
    Protocol* protocol,
    QString dataDir,
    bool standaloneMode,
    QObject* parent)
    : QObject(parent)
    , m_protocol(protocol)
    , m_dataDir(std::move(dataDir))
    , m_standaloneMode(standaloneMode)
    , m_hardwareAccelerated(detectHardwareAccelerated())
    , m_isElevated(isCurrentProcessElevated())
    , m_theme(new ThemeObject(this))
    , m_networkModel(new NetworkListModel(this))
    , m_peerModel(new PeerListModel(this))
    , m_eventModel(new EventListModel(this))
    , m_pollTimer(new QTimer(this))
    , m_uiReleaseTimer(new QTimer(this))
{
    m_txHistory.reserve(kRateHistoryCapacity);
    m_rxHistory.reserve(kRateHistoryCapacity);
    for (int i = 0; i < kRateHistoryCapacity; ++i) {
        m_txHistory.append(0.0);
        m_rxHistory.append(0.0);
    }

    m_uiReleaseTimer->setSingleShot(true);
    m_uiReleaseTimer->setInterval(1500);
    connect(m_uiReleaseTimer, &QTimer::timeout, this, &AppController::releaseWindowResources);

    m_netWatcher = std::make_unique<NetworkChangeWatcher>();
    m_netDebounceTimer = new QTimer(this);
    m_netDebounceTimer->setSingleShot(true);
    connect(m_netDebounceTimer, &QTimer::timeout, this, [this]() {
        if (!m_shuttingDown && m_autoBypass.enabled && m_autoBypassOverride == QLatin1String("auto")) {
            evaluateAutoBypassAsync(true, false);
        }
    });

    m_netRetryTimer = new QTimer(this);
    m_netRetryTimer->setSingleShot(true);
    connect(m_netRetryTimer, &QTimer::timeout, this, [this]() {
        if (!m_shuttingDown && m_autoBypass.enabled && m_autoBypassOverride == QLatin1String("auto")) {
            evaluateAutoBypassAsync(true, false);
        }
    });

    m_netPeriodicTimer = new QTimer(this);
    m_netPeriodicTimer->setInterval(60000);
    connect(m_netPeriodicTimer, &QTimer::timeout, this, [this]() {
        if (!m_shuttingDown && m_autoBypass.enabled && m_autoBypassOverride == QLatin1String("auto")) {
            evaluateAutoBypassAsync(true, false);
        }
    });

    m_pollTimer->setInterval(2000);
    connect(m_pollTimer, &QTimer::timeout, this, [this]() {
        if (m_shuttingDown || !m_window || !m_window->isVisible()) {
            if (m_pollTimer && m_pollTimer->isActive()) {
                m_pollTimer->stop();
            }
            return;
        }
        if (!m_ffi.isLoaded() || m_pollInFlight.load(std::memory_order_acquire)) {
            return;
        }
        const bool tabNeedsPoll = (m_activeTab == 0)
            || (m_activeTab == 1)
            || (m_activeTab == 3 && m_toolsSubpage == QLatin1String("events"));
        if (tabNeedsPoll) {
            pollRuntimeAsync(false);
        }
    });

    tryLoadFfi();
    startWorker();

    if (m_protocol) {
        connect(m_protocol, &Protocol::requested, this,
            [this](const QJsonValue& id, const QString& method, const QJsonObject& params) {
                handleMessage(id, method, params, true);
            });
        connect(m_protocol, &Protocol::notified, this,
            [this](const QString& method, const QJsonObject& params) {
                handleMessage(QJsonValue{}, method, params, false);
            });
        connect(m_protocol, &Protocol::closed, this, [this]() {
            beginShutdown();
            QCoreApplication::quit();
        });
    } else if (m_standaloneMode) {
        if (m_dataDir.trimmed().isEmpty()) {
            m_dataDir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
        }
        m_theme->update(standaloneThemeFromSystem());
        if (auto* hints = QGuiApplication::styleHints()) {
            connect(hints, &QStyleHints::colorSchemeChanged, this, [this]() {
                m_theme->update(standaloneThemeFromSystem());
                if (m_window) {
                    applyWindowChrome(m_window.data(), m_theme->data());
                }
            });
        }
        loadSettings();
        loadNetworks();
        loadRemoteConfig();
        loadAutoBypassSettings();
        emit settingsChanged();
        m_initialized = true;
        startShowTriggerWatch();
        syncNetworkWatcherState();
        if (m_autoBypass.enabled) {
            evaluateAutoBypassAsync(false, false);
        } else if (m_remoteConfig.enabled && !m_remoteConfig.serverUrl.trimmed().isEmpty()) {
            startRemoteServerInternal();
        } else if (m_autoStartSaved) {
            autoStartEnabledNetworks();
        }
        showWindow();
    }
}

AppController::~AppController()
{
    beginShutdown();
}

void AppController::startWorker()
{
    m_workerStopping.store(false, std::memory_order_release);
    m_workerThread = std::thread([this]() {
        for (;;) {
            std::function<void()> task;
            {
                std::unique_lock<std::mutex> lock(m_queueMutex);
                m_queueCv.wait(lock, [this]() {
                    return m_workerStopping.load(std::memory_order_acquire) || !m_taskQueue.empty();
                });
                if (m_workerStopping.load(std::memory_order_acquire)) {
                    break;
                }
                task = std::move(m_taskQueue.front());
                m_taskQueue.pop_front();
            }
            if (task) {
                task();
            }
        }
    });
}

void AppController::stopWorker()
{
    m_workerStopping.store(true, std::memory_order_release);
    {
        std::lock_guard<std::mutex> lock(m_queueMutex);
        m_taskQueue.clear();
    }
    m_queueCv.notify_all();
    if (m_workerThread.joinable()) {
        m_workerThread.join();
    }
}

void AppController::enqueueTask(std::function<void()> task, bool trackBusy)
{
    if (m_shuttingDown || m_workerStopping.load(std::memory_order_acquire)) {
        return;
    }
    if (trackBusy) {
        beginTask();
    }
    {
        std::lock_guard<std::mutex> lock(m_queueMutex);
        m_taskQueue.push_back(std::move(task));
    }
    m_queueCv.notify_one();
}

void AppController::beginTask()
{
    const bool wasBusy = busy();
    ++m_pendingTasks;
    if (!wasBusy && busy()) {
        emit busyChanged();
    }
}

void AppController::endTask()
{
    if (m_pendingTasks > 0) {
        const bool wasBusy = busy();
        --m_pendingTasks;
        if (wasBusy && !busy()) {
            emit busyChanged();
        }
    }
}

void AppController::beginShutdown()
{
    if (!m_shuttingDown) {
        m_shuttingDown = true;
        emit shuttingDownChanged();
    }
    if (m_shutdownDone) {
        return;
    }
    m_shutdownDone = true;
    if (m_uiReleaseTimer && m_uiReleaseTimer->isActive()) {
        m_uiReleaseTimer->stop();
    }
    if (m_netDebounceTimer && m_netDebounceTimer->isActive()) {
        m_netDebounceTimer->stop();
    }
    if (m_netRetryTimer && m_netRetryTimer->isActive()) {
        m_netRetryTimer->stop();
    }
    if (m_netPeriodicTimer && m_netPeriodicTimer->isActive()) {
        m_netPeriodicTimer->stop();
    }
    if (m_netWatcher) {
        m_netWatcher->stop();
    }
    if (m_pollTimer && m_pollTimer->isActive()) {
        m_pollTimer->stop();
    }
    stopShowTriggerWatch();
    stopWorker();
    m_ffi.shutdownAll();
    if (m_window) {
        m_window->hide();
    }
    m_engine.reset();
    m_window = nullptr;
}

bool AppController::ensureWindow()
{
    if (m_shuttingDown) {
        return false;
    }
    if (m_window) {
        return true;
    }
    QGuiApplication::setQuitOnLastWindowClosed(m_standaloneMode);
    m_engine = std::make_unique<QQmlApplicationEngine>(this);
    const QString hostQmlDir = qEnvironmentVariable("WS_QT_QML_DIR");
    if (!hostQmlDir.isEmpty()) {
        m_engine->addImportPath(hostQmlDir);
    }
    m_engine->rootContext()->setContextProperty(QStringLiteral("controller"), this);
    m_engine->rootContext()->setContextProperty(QStringLiteral("theme"), m_theme);
    m_engine->load(QUrl(QStringLiteral("qrc:/et/qml/MainWindow.qml")));
    if (m_engine->rootObjects().isEmpty()) {
        if (m_protocol) {
            m_protocol->log(QStringLiteral("error"), QStringLiteral("Failed to load EasyTier MainWindow.qml"));
        }
        m_engine.reset();
        return false;
    }
    m_window = qobject_cast<QQuickWindow*>(m_engine->rootObjects().first());
    if (!m_window) {
        m_engine.reset();
        return false;
    }
    m_window->setIcon(QIcon(QStringLiteral(":/et/icon.png")));
    applyWindowChrome(m_window.data(), m_theme->data());
    connect(m_window.data(), &QWindow::visibleChanged, this, [this](bool visible) {
        if (!visible && m_pollTimer && m_pollTimer->isActive()) {
            m_pollTimer->stop();
        }
    });
    return true;
}

void AppController::showWindow()
{
    if (m_uiReleaseTimer && m_uiReleaseTimer->isActive()) {
        m_uiReleaseTimer->stop();
    }
    const bool hadWindow = (m_window != nullptr);
    if (!ensureWindow()) {
        return;
    }
    if (!hadWindow) {
        syncSelectedRuntimeModels();
    }
    applyWindowChrome(m_window.data(), m_theme->data());
    m_window->showNormal();
    if (isWindowsPlatform()) {
        if (const HWND hwnd = reinterpret_cast<HWND>(m_window->winId())) {
            ::SetForegroundWindow(hwnd);
        }
        m_window->raise();
        m_window->requestActivate();
    }
    if (m_pollTimer) {
        m_pollTimer->setInterval(2000);
        if (!m_pollTimer->isActive()) {
            m_pollTimer->start();
        }
    }
    checkLegacyGuiConflictAsync();
    if (m_ffi.isLoaded()) {
        pollRuntimeAsync(false);
    }
}

void AppController::hideWindow()
{
    if (m_dialogOpen) {
        setDialogOpen(false);
    }
    if (m_window) {
        m_window->hide();
    }
    if (m_pollTimer && m_pollTimer->isActive()) {
        m_pollTimer->stop();
    }
    if (!m_standaloneMode && !m_shuttingDown && m_uiReleaseTimer) {
        m_uiReleaseTimer->start();
    }
}

void AppController::releaseWindowResources()
{
    if (m_shuttingDown || m_standaloneMode) {
        return;
    }
    if (m_window && m_window->isVisible()) {
        return;
    }
    if (m_dialogOpen) {
        setDialogOpen(false);
    }
    m_window = nullptr;
    if (m_engine) {
        m_engine->collectGarbage();
        m_engine->clearComponentCache();
        m_engine.reset();
    }
    QTimer::singleShot(250, this, []() { trimProcessWorkingSet(); });
}

void AppController::setDialogOpen(bool open)
{
    if (m_dialogOpen == open) {
        return;
    }
    m_dialogOpen = open;
    emit dialogOpenChanged();
}

void AppController::setActiveTab(int tabIndex)
{
    const int clamped = qBound(0, tabIndex, 3);
    if (m_activeTab == clamped) {
        return;
    }
    m_activeTab = clamped;
    emit activeTabChanged();

    const bool windowVisible = m_window && m_window->isVisible();
    if (windowVisible && m_ffi.isLoaded()
        && (clamped == 0 || clamped == 1 || (clamped == 3 && m_toolsSubpage == QLatin1String("events")))) {
        pollRuntimeAsync(false);
    }
}

void AppController::setToolsSubpage(const QString& subpage)
{
    const QString norm = subpage.trimmed().toLower();
    const QString clean = (norm == QLatin1String("bypass")
        || norm == QLatin1String("remote")
        || norm == QLatin1String("events"))
        ? norm
        : QString();
    if (m_toolsSubpage == clean) {
        return;
    }
    m_toolsSubpage = clean;
    emit toolsSubpageChanged();

    if (m_window && m_window->isVisible() && m_activeTab == 3
        && clean == QLatin1String("events") && m_ffi.isLoaded()) {
        pollRuntimeAsync(false);
    }
}

void AppController::openPage(int tab, const QString& subpage)
{
    const int clamped = qBound(0, tab, 3);
    if (clamped == 3) {
        setToolsSubpage(subpage);
    }
    setActiveTab(clamped);
}

QString AppController::txRateText() const
{
    return formatHumanRate(m_lastTxBytesPerSec);
}

QString AppController::rxRateText() const
{
    return formatHumanRate(m_lastRxBytesPerSec);
}

void AppController::resetRateHistory()
{
    m_lastRateInstanceKey.clear();
    m_lastRateSampleMs = 0;
    m_lastRateTxBytes = 0;
    m_lastRateRxBytes = 0;
    m_lastTxBytesPerSec = 0.0;
    m_lastRxBytesPerSec = 0.0;
    m_txHistory.clear();
    m_rxHistory.clear();
    m_txHistory.reserve(kRateHistoryCapacity);
    m_rxHistory.reserve(kRateHistoryCapacity);
    for (int i = 0; i < kRateHistoryCapacity; ++i) {
        m_txHistory.append(0.0);
        m_rxHistory.append(0.0);
    }
}

void AppController::checkLegacyGuiConflictAsync()
{
    if (m_shuttingDown) {
        return;
    }
    const QPointer<AppController> self(this);
    enqueueTask([this, self]() {
        if (m_workerStopping.load(std::memory_order_acquire)) {
            return;
        }
        const bool running = isLegacyEasyTierGuiRunning();
        if (m_workerStopping.load(std::memory_order_acquire)) {
            return;
        }
        QMetaObject::invokeMethod(this, [self, running]() {
            if (!self || self->m_shuttingDown) {
                return;
            }
            if (self->m_legacyGuiRunning != running) {
                self->m_legacyGuiRunning = running;
                emit self->runtimeChanged();
            }
        }, Qt::QueuedConnection);
    }, false);
}

void AppController::startShowTriggerWatch()
{
    if (m_shuttingDown || m_dataDir.trimmed().isEmpty()) {
        return;
    }
    QDir().mkpath(m_dataDir);
    QFile::remove(QDir(m_dataDir).filePath(QStringLiteral("open.trigger")));

    if (!m_triggerWatcher) {
        m_triggerWatcher = new QFileSystemWatcher(this);
        connect(m_triggerWatcher, &QFileSystemWatcher::directoryChanged, this, [this]() {
            consumeShowTrigger();
        });
    }
    if (!m_triggerWatcher->directories().contains(m_dataDir)) {
        m_triggerWatcher->addPath(m_dataDir);
    }
}

void AppController::stopShowTriggerWatch()
{
    if (!m_triggerWatcher) {
        return;
    }
    const QStringList dirs = m_triggerWatcher->directories();
    if (!dirs.isEmpty()) {
        m_triggerWatcher->removePaths(dirs);
    }
}

void AppController::consumeShowTrigger()
{
    if (m_shuttingDown || m_dataDir.trimmed().isEmpty()) {
        return;
    }
    const QString triggerPath = QDir(m_dataDir).filePath(QStringLiteral("open.trigger"));
    if (!QFile::exists(triggerPath)) {
        return;
    }
    if (QFile::remove(triggerPath)) {
        showWindow();
    } else {
        QTimer::singleShot(30, this, &AppController::consumeShowTrigger);
    }
}

bool AppController::tryLoadFfi()
{
    if (m_ffi.isLoaded()) {
        return true;
    }

    QStringList candidates;
    auto addCandidate = [&candidates](const QString& dir) {
        const QString clean = QDir::cleanPath(dir.trimmed());
        if (!clean.isEmpty() && !candidates.contains(clean, Qt::CaseInsensitive)) {
            candidates.append(clean);
        }
    };

    addCandidate(QCoreApplication::applicationDirPath());
    addCandidate(m_pluginDir);
    addCandidate(qEnvironmentVariable("EASYTIER_FFI_DLL_DIR"));
    addCandidate(qEnvironmentVariable("WS_PLUGIN_DIR"));

    QString lastErr;
    for (const QString& dir : candidates) {
        if (QFileInfo::exists(QDir(dir).filePath(QStringLiteral("easytier_ffi.dll")))) {
            if (m_ffi.load(dir, &lastErr)) {
                m_ffiErrorText.clear();
                emit ffiStateChanged();
                return true;
            }
        }
    }

    if (lastErr.isEmpty() && !candidates.isEmpty()) {
        m_ffi.load(candidates.first(), &lastErr);
    }
    m_ffiErrorText = lastErr.isEmpty() ? m_ffi.loadError() : lastErr;
    emit ffiStateChanged();
    return false;
}

void AppController::loadSettings()
{
    if (m_dataDir.trimmed().isEmpty()) {
        return;
    }
    QFile file(QDir(m_dataDir).filePath(QStringLiteral("settings.json")));
    if (!file.open(QIODevice::ReadOnly)) {
        return;
    }
    const QJsonDocument doc = QJsonDocument::fromJson(file.readAll());
    if (doc.isObject()) {
        m_autoStartSaved = doc.object().value(QStringLiteral("autoStartSaved")).toBool(true);
    }
}

void AppController::saveSettings() const
{
    if (m_dataDir.trimmed().isEmpty()) {
        return;
    }
    QDir().mkpath(m_dataDir);
    const QJsonObject root{{QStringLiteral("autoStartSaved"), m_autoStartSaved}};
    QSaveFile file(QDir(m_dataDir).filePath(QStringLiteral("settings.json")));
    if (file.open(QIODevice::WriteOnly)) {
        file.write(QJsonDocument(root).toJson(QJsonDocument::Indented));
        file.commit();
    }
}

void AppController::pushSettingsUpdate()
{
    saveSettings();
    if (m_protocol) {
        m_protocol->sendSettingsUpdate(QJsonObject{{QStringLiteral("autoStartSaved"), m_autoStartSaved}});
    }
}

void AppController::loadNetworks()
{
    m_profiles.clear();
    const QString path = m_dataDir.trimmed().isEmpty()
        ? QString()
        : QDir(m_dataDir).filePath(QStringLiteral("networks.json"));
    bool fileExists = false;

    if (!path.isEmpty()) {
        QFile file(path);
        fileExists = file.exists();
        if (fileExists && file.open(QIODevice::ReadOnly)) {
            const QJsonDocument doc = QJsonDocument::fromJson(file.readAll());
            if (doc.isObject()) {
                m_profiles = profilesFromJsonArray(doc.object().value(QStringLiteral("networks")).toArray());
            }
        }
    }

    QSet<QString> seenIds;
    QSet<QString> seenNamesLower;
    for (NetworkProfile& p : m_profiles) {
        p.instanceId = p.instanceId.trimmed();
        if (p.instanceId.isEmpty() || seenIds.contains(p.instanceId)) {
            p.instanceId = QUuid::createUuid().toString(QUuid::WithoutBraces);
        }
        seenIds.insert(p.instanceId);

        QString baseName = p.instanceName.trimmed();
        if (baseName.isEmpty()) {
            baseName = QStringLiteral("default");
        }
        QString candidate = baseName;
        int suffix = 2;
        while (seenNamesLower.contains(candidate.toLower())) {
            candidate = QStringLiteral("%1-%2").arg(baseName).arg(suffix++);
        }
        p.instanceName = candidate;
        seenNamesLower.insert(candidate.toLower());
    }

    if (m_profiles.isEmpty()) {
        NetworkProfile def = defaultProfile(QStringLiteral("default"));
        def.desiredEnabled = false;
        m_profiles.append(std::move(def));
        if (!fileExists) {
            saveNetworks();
        }
    }

    if (findProfileIndexById(m_selectedInstanceId) < 0 && !m_profiles.isEmpty()) {
        m_selectedInstanceId = m_profiles.first().instanceId;
    }
    rebuildNetworkModel();
    syncSelectedRuntimeModels();
    emit selectionChanged();
}

void AppController::saveNetworks() const
{
    if (m_dataDir.trimmed().isEmpty()) {
        return;
    }
    QDir().mkpath(m_dataDir);
    const QJsonObject root{
        {QStringLiteral("version"), 1},
        {QStringLiteral("networks"), profilesToJsonArray(m_profiles)},
    };
    QSaveFile file(QDir(m_dataDir).filePath(QStringLiteral("networks.json")));
    if (file.open(QIODevice::WriteOnly)) {
        file.write(QJsonDocument(root).toJson(QJsonDocument::Indented));
        file.commit();
    }
}

void AppController::loadRemoteConfig()
{
    m_remoteConfig = RemoteConfigServerSettings{};
    if (!m_dataDir.trimmed().isEmpty()) {
        QFile file(QDir(m_dataDir).filePath(QStringLiteral("remote-config.json")));
        if (file.open(QIODevice::ReadOnly)) {
            const QJsonDocument doc = QJsonDocument::fromJson(file.readAll());
            if (doc.isObject()) {
                m_remoteConfig = RemoteConfigServerSettings::fromJson(doc.object());
            }
        }
    }
    if (m_remoteConfig.hostname.trimmed().isEmpty()) {
        m_remoteConfig.hostname = QSysInfo::machineHostName().trimmed();
    }
    ensureRemoteMachineId();
    m_remoteMode = m_remoteConfig.enabled;
    emit remoteStateChanged();
}

void AppController::saveRemoteConfig() const
{
    if (m_dataDir.trimmed().isEmpty()) {
        return;
    }
    QDir().mkpath(m_dataDir);
    QSaveFile file(QDir(m_dataDir).filePath(QStringLiteral("remote-config.json")));
    if (file.open(QIODevice::WriteOnly)) {
        file.write(QJsonDocument(m_remoteConfig.toJson()).toJson(QJsonDocument::Indented));
        file.commit();
    }
}

void AppController::ensureRemoteMachineId()
{
    if (!m_remoteConfig.machineId.trimmed().isEmpty()) {
        return;
    }
    const QString legacyPath = QDir(QDir::homePath()).filePath(
        QStringLiteral("AppData/Roaming/com.kkrainbow.easytier/machine_id"));
    QFile legacyFile(legacyPath);
    if (legacyFile.open(QIODevice::ReadOnly)) {
        const QString id = QString::fromUtf8(legacyFile.readAll()).trimmed();
        if (!id.isEmpty()) {
            m_remoteConfig.machineId = id;
            saveRemoteConfig();
            return;
        }
    }
    m_remoteConfig.machineId = QUuid::createUuid().toString(QUuid::WithoutBraces);
    saveRemoteConfig();
}

int AppController::findProfileIndexById(const QString& instanceId) const
{
    if (instanceId.isEmpty()) {
        return -1;
    }
    for (int i = 0; i < m_profiles.size(); ++i) {
        if (m_profiles.at(i).instanceId == instanceId) {
            return i;
        }
    }
    return -1;
}

int AppController::findProfileIndexByName(const QString& instanceName, const QString& excludeId) const
{
    const QString target = instanceName.trimmed();
    if (target.isEmpty()) {
        return -1;
    }
    for (int i = 0; i < m_profiles.size(); ++i) {
        const NetworkProfile& p = m_profiles.at(i);
        if (!excludeId.isEmpty() && p.instanceId == excludeId) {
            continue;
        }
        if (p.instanceName.compare(target, Qt::CaseInsensitive) == 0) {
            return i;
        }
    }
    return -1;
}

QString AppController::makeUniqueInstanceName(const QString& baseName, const QString& excludeId) const
{
    QString base = baseName.trimmed();
    if (base.isEmpty()) {
        base = QStringLiteral("network");
    }
    if (findProfileIndexByName(base, excludeId) < 0) {
        return base;
    }
    for (int i = 2; i < 10000; ++i) {
        const QString candidate = QStringLiteral("%1-%2").arg(base).arg(i);
        if (findProfileIndexByName(candidate, excludeId) < 0) {
            return candidate;
        }
    }
    return base + QStringLiteral("-") + QUuid::createUuid().toString(QUuid::WithoutBraces).left(6);
}

const NetworkRuntimeInfo* AppController::runtimeForProfile(const NetworkProfile& profile) const
{
    auto it = m_runtimes.constFind(profile.instanceName);
    if (it != m_runtimes.constEnd()) {
        return &it.value();
    }
    it = m_runtimes.constFind(profile.instanceId);
    if (it != m_runtimes.constEnd()) {
        return &it.value();
    }
    return nullptr;
}

const NetworkRuntimeInfo* AppController::runtimeForSelected() const
{
    const int idx = findProfileIndexById(m_selectedInstanceId);
    if (idx >= 0) {
        return runtimeForProfile(m_profiles.at(idx));
    }
    auto it = m_runtimes.constFind(m_selectedInstanceId);
    if (it != m_runtimes.constEnd()) {
        return &it.value();
    }
    return nullptr;
}

bool AppController::isProfileRunning(const NetworkProfile& profile) const
{
    const NetworkRuntimeInfo* rt = runtimeForProfile(profile);
    return rt != nullptr && rt->running;
}

QString AppController::coreVersionText() const
{
    if (const NetworkRuntimeInfo* rt = runtimeForSelected()) {
        if (!rt->version.trimmed().isEmpty()) {
            return formatCoreVersion(rt->version);
        }
    }
    for (auto it = m_runtimes.cbegin(); it != m_runtimes.cend(); ++it) {
        if (!it.value().version.trimmed().isEmpty()) {
            return formatCoreVersion(it.value().version);
        }
    }
    return QStringLiteral("EasyTier v2.7.1");
}

QVariantMap AppController::selectedProfile() const
{
    const int idx = findProfileIndexById(m_selectedInstanceId);
    if (idx >= 0) {
        return m_profiles.at(idx).toVariantMap();
    }
    auto it = m_runtimes.constFind(m_selectedInstanceId);
    if (it != m_runtimes.constEnd()) {
        NetworkProfile remoteProfile;
        remoteProfile.instanceId = it.key();
        remoteProfile.instanceName = it.value().instanceName.isEmpty() ? it.key() : it.value().instanceName;
        remoteProfile.hostname = it.value().hostname;
        remoteProfile.ipv4 = it.value().virtualIpv4;
        remoteProfile.desiredEnabled = it.value().running;
        remoteProfile.devName = it.value().devName;
        return remoteProfile.toVariantMap();
    }
    return NetworkProfile{}.toVariantMap();
}

QVariantMap AppController::selectedRuntime() const
{
    if (const NetworkRuntimeInfo* rt = runtimeForSelected()) {
        return rt->toVariantMap();
    }
    NetworkRuntimeInfo empty;
    const int idx = findProfileIndexById(m_selectedInstanceId);
    if (idx >= 0) {
        empty.instanceName = m_profiles.at(idx).instanceName;
        empty.hostname = m_profiles.at(idx).hostname;
        empty.devName = m_profiles.at(idx).devName;
    } else {
        empty.instanceName = m_selectedInstanceId;
    }
    empty.natType = QStringLiteral("未知");
    return empty.toVariantMap();
}

void AppController::setStatus(const QString& message, bool isError)
{
    if (m_statusMessage == message && m_statusError == isError) {
        return;
    }
    m_statusMessage = message;
    m_statusError = isError;
    emit statusChanged();
}

void AppController::rebuildNetworkModel()
{
    QList<NetworkListItem> items;
    QSet<QString> matchedRuntimeKeys;
    int running = 0;

    items.reserve(m_profiles.size() + m_runtimes.size());
    for (const NetworkProfile& p : m_profiles) {
        NetworkListItem item;
        item.instanceId = p.instanceId;
        item.instanceName = p.instanceName;
        item.networkName = p.networkName;
        item.desiredEnabled = p.desiredEnabled;
        item.rawTomlMode = p.rawTomlMode;
        item.networkingMethod = p.networkingMethod;
        item.isSelected = (!m_selectedInstanceId.isEmpty() && m_selectedInstanceId == p.instanceId);
        item.isRemoteManaged = false;

        if (const NetworkRuntimeInfo* rt = runtimeForProfile(p)) {
            if (m_runtimes.contains(p.instanceName)) {
                matchedRuntimeKeys.insert(p.instanceName);
            } else if (m_runtimes.contains(p.instanceId)) {
                matchedRuntimeKeys.insert(p.instanceId);
            }
            item.running = rt->running;
            item.virtualIp = rt->virtualIpv4;
            item.hasError = !rt->errorMsg.trimmed().isEmpty();
            item.errorMsg = rt->errorMsg;
            item.peerCount = static_cast<int>(rt->peers.size());
            item.devName = rt->devName;
        } else if (!p.dhcp && !p.ipv4.trimmed().isEmpty()) {
            item.virtualIp = p.ipv4.trimmed();
        }
        if (item.running) {
            ++running;
        }
        items.append(std::move(item));
    }

    for (auto it = m_runtimes.cbegin(); it != m_runtimes.cend(); ++it) {
        if (matchedRuntimeKeys.contains(it.key())) {
            continue;
        }
        const NetworkRuntimeInfo& rt = it.value();
        NetworkListItem item;
        item.instanceId = it.key();
        item.instanceName = rt.instanceName.isEmpty() ? it.key() : rt.instanceName;
        item.networkName = rt.hostname;
        item.virtualIp = rt.virtualIpv4;
        item.running = rt.running;
        item.desiredEnabled = rt.running;
        item.hasError = !rt.errorMsg.trimmed().isEmpty();
        item.errorMsg = rt.errorMsg;
        item.peerCount = static_cast<int>(rt.peers.size());
        item.devName = rt.devName;
        item.isSelected = (!m_selectedInstanceId.isEmpty() && m_selectedInstanceId == it.key());
        item.networkingMethod = QStringLiteral("remote");
        item.isRemoteManaged = true;
        if (item.running) {
            ++running;
        }
        items.append(std::move(item));
    }

    m_runningCount = running;
    m_networkModel->setItems(std::move(items));
    emit networkListChanged();
}

void AppController::syncSelectedRuntimeModels()
{
    if (const NetworkRuntimeInfo* rt = runtimeForSelected()) {
        m_peerModel->setPeers(rt->peers);
        m_eventModel->setEvents(rt->events);
    } else {
        m_peerModel->setPeers({});
        m_eventModel->setEvents({});
    }
}

void AppController::applyRuntimeSnapshot(
    const QMap<QString, NetworkRuntimeInfo>& runtimes,
    bool remoteConnected,
    bool legacyRunning)
{
    m_runtimes = runtimes;

    const bool remoteChanged = (m_remoteConnected != remoteConnected);
    m_remoteConnected = remoteConnected;
    m_legacyGuiRunning = legacyRunning;

    if (m_selectedInstanceId.isEmpty() || (findProfileIndexById(m_selectedInstanceId) < 0 && !m_runtimes.contains(m_selectedInstanceId))) {
        if (!m_profiles.isEmpty()) {
            m_selectedInstanceId = m_profiles.first().instanceId;
            emit selectionChanged();
        } else if (!m_runtimes.isEmpty()) {
            m_selectedInstanceId = m_runtimes.firstKey();
            emit selectionChanged();
        }
    }

    rebuildNetworkModel();
    syncSelectedRuntimeModels();

    const NetworkRuntimeInfo* selRt = runtimeForSelected();
    const qint64 nowMs = QDateTime::currentMSecsSinceEpoch();
    if (selRt && selRt->running) {
        const QString key = m_selectedInstanceId;
        const qint64 dtMs = nowMs - m_lastRateSampleMs;
        if (!key.isEmpty() && m_lastRateInstanceKey == key && m_lastRateSampleMs > 0
            && dtMs >= 200
            && selRt->totalTxBytes >= m_lastRateTxBytes
            && selRt->totalRxBytes >= m_lastRateRxBytes) {
            const double dtSec = static_cast<double>(dtMs) / 1000.0;
            m_lastTxBytesPerSec = static_cast<double>(selRt->totalTxBytes - m_lastRateTxBytes) / dtSec;
            m_lastRxBytesPerSec = static_cast<double>(selRt->totalRxBytes - m_lastRateRxBytes) / dtSec;
        } else {
            m_lastTxBytesPerSec = 0.0;
            m_lastRxBytesPerSec = 0.0;
        }
        m_lastRateInstanceKey = key;
        m_lastRateSampleMs = nowMs;
        m_lastRateTxBytes = selRt->totalTxBytes;
        m_lastRateRxBytes = selRt->totalRxBytes;
    } else {
        m_lastTxBytesPerSec = 0.0;
        m_lastRxBytesPerSec = 0.0;
        m_lastRateInstanceKey.clear();
        m_lastRateSampleMs = 0;
        m_lastRateTxBytes = 0;
        m_lastRateRxBytes = 0;
    }

    if (m_txHistory.size() >= kRateHistoryCapacity) {
        m_txHistory.removeFirst();
    }
    m_txHistory.append(m_lastTxBytesPerSec / 1024.0);

    if (m_rxHistory.size() >= kRateHistoryCapacity) {
        m_rxHistory.removeFirst();
    }
    m_rxHistory.append(m_lastRxBytesPerSec / 1024.0);

    emit runtimeChanged();
    if (remoteChanged) {
        emit remoteStateChanged();
    }
}

void AppController::pollRuntimeAsync(bool trackBusy)
{
    if (m_shuttingDown || !m_ffi.isLoaded()) {
        return;
    }
    if (m_pollInFlight.exchange(true, std::memory_order_acq_rel)) {
        return;
    }

    const QPointer<AppController> self(this);
    enqueueTask([this, self, trackBusy]() {
        if (m_workerStopping.load(std::memory_order_acquire)) {
            m_pollInFlight.store(false, std::memory_order_release);
            return;
        }
        QMap<QString, NetworkRuntimeInfo> runtimes = collectParsedRuntimes(m_ffi);
        const bool remoteConn = m_ffi.isConfigServerConnected();
        m_pollInFlight.store(false, std::memory_order_release);

        if (m_workerStopping.load(std::memory_order_acquire)) {
            return;
        }
        QMetaObject::invokeMethod(this, [self, runtimes = std::move(runtimes), remoteConn, trackBusy]() {
            if (!self || self->m_shuttingDown) {
                return;
            }
            self->applyRuntimeSnapshot(runtimes, remoteConn, self->m_legacyGuiRunning);
            if (trackBusy) {
                self->endTask();
            }
        }, Qt::QueuedConnection);
    }, trackBusy);
}

void AppController::autoStartEnabledNetworks()
{
    if (m_shuttingDown || !m_ffi.isLoaded()) {
        return;
    }
    struct StartItem {
        QString name;
        QString toml;
    };
    QList<StartItem> toStart;
    for (const NetworkProfile& p : m_profiles) {
        if (p.desiredEnabled) {
            toStart.append({p.instanceName, generateTomlFromProfile(p)});
        }
    }
    if (toStart.isEmpty()) {
        return;
    }

    const QPointer<AppController> self(this);
    enqueueTask([this, self, toStart = std::move(toStart)]() {
        if (m_workerStopping.load(std::memory_order_acquire)) {
            return;
        }
        QString ignored;
        const QMap<QString, QString> existing = m_ffi.listInstances(&ignored);
        int started = 0;
        int failed = 0;
        QString firstError;
        for (const StartItem& item : toStart) {
            if (m_workerStopping.load(std::memory_order_acquire)) {
                return;
            }
            if (existing.contains(item.name)) {
                ++started;
                continue;
            }
            QString err;
            if (m_ffi.runNetworkInstance(item.toml, &err)) {
                ++started;
            } else {
                ++failed;
                if (firstError.isEmpty()) {
                    firstError = QStringLiteral("%1: %2").arg(item.name, err);
                }
            }
        }
        QMap<QString, NetworkRuntimeInfo> runtimes = collectParsedRuntimes(m_ffi);
        const bool remoteConn = m_ffi.isConfigServerConnected();
        const bool legacyRun = isLegacyEasyTierGuiRunning();
        if (m_workerStopping.load(std::memory_order_acquire)) {
            return;
        }
        QMetaObject::invokeMethod(this, [self, runtimes = std::move(runtimes), remoteConn, legacyRun, started, failed, firstError]() {
            if (!self || self->m_shuttingDown) {
                return;
            }
            self->applyRuntimeSnapshot(runtimes, remoteConn, legacyRun);
            if (failed > 0) {
                self->setStatus(QStringLiteral("自动恢复组网完成：成功 %1，失败 %2（%3）").arg(started).arg(failed).arg(firstError), true);
            } else if (started > 0) {
                self->setStatus(QStringLiteral("已自动恢复 %1 个组网实例").arg(started), false);
            }
            self->endTask();
        }, Qt::QueuedConnection);
    });
}

void AppController::startRemoteServerInternal()
{
    if (m_shuttingDown) {
        return;
    }
    if (!m_ffi.isLoaded()) {
        setStatus(QStringLiteral("EasyTier FFI 未加载，无法连接远程配置服务器"), true);
        return;
    }
    ensureRemoteMachineId();
    const RemoteConfigServerSettings cfg = m_remoteConfig;
    const QPointer<AppController> self(this);

    enqueueTask([this, self, cfg]() {
        if (m_workerStopping.load(std::memory_order_acquire)) {
            return;
        }
        QString ignored;
        m_ffi.stopConfigServerClient(&ignored);

        auto onEvent = [self](const QString& eventJson) {
            if (!self) {
                return;
            }
            // Strictly forbidden to invoke any FFI function inside ConfigServerEventCallback.
            QMetaObject::invokeMethod(self.data(), [self, eventJson]() {
                if (!self || self->m_shuttingDown) {
                    return;
                }
                Q_UNUSED(eventJson);
                if (!self->m_pollInFlight.load(std::memory_order_acquire)) {
                    self->pollRuntimeAsync(false);
                }
            }, Qt::QueuedConnection);
        };

        QString err;
        const bool ok = m_ffi.startConfigServerClient(
            cfg.serverUrl,
            cfg.hostname,
            cfg.machineId,
            cfg.secureMode,
            std::move(onEvent),
            &err);

        QMap<QString, NetworkRuntimeInfo> runtimes = collectParsedRuntimes(m_ffi);
        const bool remoteConn = m_ffi.isConfigServerConnected();
        const bool legacyRun = isLegacyEasyTierGuiRunning();
        if (m_workerStopping.load(std::memory_order_acquire)) {
            return;
        }
        QMetaObject::invokeMethod(this, [self, ok, err, runtimes = std::move(runtimes), remoteConn, legacyRun]() {
            if (!self || self->m_shuttingDown) {
                return;
            }
            self->applyRuntimeSnapshot(runtimes, remoteConn, legacyRun);
            if (!ok) {
                self->setStatus(QStringLiteral("连接远程配置服务器失败: %1").arg(err), true);
            } else {
                self->setStatus(QStringLiteral("已启动远程配置服务器连接"), false);
            }
            self->endTask();
        }, Qt::QueuedConnection);
    });
}

void AppController::selectNetwork(const QString& instanceId)
{
    const QString target = instanceId.trimmed();
    if (target.isEmpty()) {
        return;
    }
    if (m_remoteMode) {
        m_remoteMode = false;
        emit remoteStateChanged();
    }
    if (m_autoBypassMode) {
        m_autoBypassMode = false;
        emit autoBypassChanged();
    }
    if (m_selectedInstanceId == target) {
        return;
    }
    m_selectedInstanceId = target;
    m_networkModel->setSelectedInstanceId(m_selectedInstanceId);
    resetRateHistory();
    syncSelectedRuntimeModels();
    emit selectionChanged();
    emit runtimeChanged();
}

void AppController::createNetwork()
{
    const QString base = m_profiles.isEmpty() ? QStringLiteral("default") : QStringLiteral("network");
    NetworkProfile p = defaultProfile(makeUniqueInstanceName(base));
    p.desiredEnabled = false;
    m_profiles.append(p);
    saveNetworks();

    if (m_remoteMode) {
        m_remoteMode = false;
        emit remoteStateChanged();
    }
    if (m_autoBypassMode) {
        m_autoBypassMode = false;
        emit autoBypassChanged();
    }
    m_selectedInstanceId = p.instanceId;
    resetRateHistory();
    rebuildNetworkModel();
    syncSelectedRuntimeModels();
    emit selectionChanged();
    emit runtimeChanged();
    setActiveTab(2);
    emit openConfigTabRequested();
    setStatus(QStringLiteral("已新建组网配置: %1").arg(p.instanceName), false);
}

void AppController::duplicateNetwork(const QString& instanceId)
{
    const QString targetId = instanceId.trimmed().isEmpty() ? m_selectedInstanceId : instanceId.trimmed();
    const int idx = findProfileIndexById(targetId);
    if (idx < 0) {
        setStatus(QStringLiteral("未找到可复制的组网配置"), true);
        return;
    }

    NetworkProfile copy = m_profiles.at(idx);
    copy.instanceId = QUuid::createUuid().toString(QUuid::WithoutBraces);
    copy.instanceName = makeUniqueInstanceName(copy.instanceName + QStringLiteral("-copy"));
    copy.desiredEnabled = false;
    m_profiles.append(copy);
    saveNetworks();

    if (m_remoteMode) {
        m_remoteMode = false;
        emit remoteStateChanged();
    }
    m_selectedInstanceId = copy.instanceId;
    rebuildNetworkModel();
    syncSelectedRuntimeModels();
    emit selectionChanged();
    emit runtimeChanged();
    setStatus(QStringLiteral("已复制组网配置: %1").arg(copy.instanceName), false);
}

void AppController::deleteNetwork(const QString& instanceId)
{
    const QString targetId = instanceId.trimmed().isEmpty() ? m_selectedInstanceId : instanceId.trimmed();
    const int idx = findProfileIndexById(targetId);
    if (idx < 0) {
        setStatus(QStringLiteral("未找到可删除的组网配置"), true);
        return;
    }

    const NetworkProfile removed = m_profiles.at(idx);
    const bool wasRunning = isProfileRunning(removed);
    m_profiles.removeAt(idx);
    saveNetworks();

    m_runtimes.remove(removed.instanceName);
    m_runtimes.remove(removed.instanceId);

    if (m_selectedInstanceId == targetId) {
        m_selectedInstanceId = m_profiles.isEmpty() ? QString() : m_profiles.first().instanceId;
    }
    rebuildNetworkModel();
    syncSelectedRuntimeModels();
    emit selectionChanged();
    emit runtimeChanged();
    setStatus(QStringLiteral("已删除组网配置: %1").arg(removed.instanceName), false);

    if (wasRunning && m_ffi.isLoaded()) {
        const QString instName = removed.instanceName;
        const QPointer<AppController> self(this);
        enqueueTask([this, self, instName]() {
            if (m_workerStopping.load(std::memory_order_acquire)) {
                return;
            }
            QString ignored;
            m_ffi.deleteNetworkInstances({instName}, &ignored);
            QMap<QString, NetworkRuntimeInfo> runtimes = collectParsedRuntimes(m_ffi);
            const bool remoteConn = m_ffi.isConfigServerConnected();
            const bool legacyRun = isLegacyEasyTierGuiRunning();
            if (m_workerStopping.load(std::memory_order_acquire)) {
                return;
            }
            QMetaObject::invokeMethod(this, [self, runtimes = std::move(runtimes), remoteConn, legacyRun]() {
                if (!self || self->m_shuttingDown) {
                    return;
                }
                self->applyRuntimeSnapshot(runtimes, remoteConn, legacyRun);
                self->endTask();
            }, Qt::QueuedConnection);
        });
    }
}

bool AppController::saveNetworkProfile(const QVariantMap& map, bool restartIfRunning)
{
    NetworkProfile incoming = NetworkProfile::fromVariantMap(map);
    if (incoming.instanceId.trimmed().isEmpty()) {
        incoming.instanceId = m_selectedInstanceId.trimmed();
    }
    int idx = findProfileIndexById(incoming.instanceId);
    QString oldInstanceName;
    bool wasRunning = false;

    if (idx >= 0) {
        const NetworkProfile& existing = m_profiles.at(idx);
        oldInstanceName = existing.instanceName;
        wasRunning = isProfileRunning(existing);
        if (!map.contains(QStringLiteral("desiredEnabled"))) {
            incoming.desiredEnabled = existing.desiredEnabled;
        }
    } else if (incoming.instanceId.trimmed().isEmpty()) {
        incoming.instanceId = QUuid::createUuid().toString(QUuid::WithoutBraces);
    }

    incoming.instanceName = incoming.instanceName.trimmed();
    if (incoming.instanceName.isEmpty()) {
        const QString msg = QStringLiteral("保存失败：实例名称不能为空");
        setStatus(msg, true);
        emit profileSaved(false, msg);
        return false;
    }
    if (findProfileIndexByName(incoming.instanceName, incoming.instanceId) >= 0) {
        const QString msg = QStringLiteral("保存失败：实例名称 \"%1\" 已存在").arg(incoming.instanceName);
        setStatus(msg, true);
        emit profileSaved(false, msg);
        return false;
    }
    if (incoming.rawTomlMode && incoming.rawToml.trimmed().isEmpty()) {
        const QString msg = QStringLiteral("保存失败：原始 TOML 模式开启时内容不能为空");
        setStatus(msg, true);
        emit profileSaved(false, msg);
        return false;
    }

    const QString toml = generateTomlFromProfile(incoming);
    if (m_ffi.isLoaded()) {
        QString parseErr;
        if (!m_ffi.parseConfig(toml, &parseErr)) {
            const QString msg = QStringLiteral("配置校验失败: %1").arg(parseErr);
            setStatus(msg, true);
            emit profileSaved(false, msg);
            return false;
        }
    }

    if (idx >= 0) {
        m_profiles[idx] = incoming;
    } else {
        m_profiles.append(incoming);
    }
    saveNetworks();
    m_selectedInstanceId = incoming.instanceId;
    rebuildNetworkModel();
    syncSelectedRuntimeModels();
    emit selectionChanged();
    emit runtimeChanged();

    const QString okMsg = QStringLiteral("已保存组网配置: %1").arg(incoming.instanceName);
    setStatus(okMsg, false);
    emit profileSaved(true, okMsg);

    if (restartIfRunning && wasRunning && m_ffi.isLoaded()) {
        const QString stopName = oldInstanceName.isEmpty() ? incoming.instanceName : oldInstanceName;
        const QString newName = incoming.instanceName;
        const QPointer<AppController> self(this);
        enqueueTask([this, self, stopName, newName, toml]() {
            if (m_workerStopping.load(std::memory_order_acquire)) {
                return;
            }
            QString ignored;
            m_ffi.deleteNetworkInstances({stopName}, &ignored);
            if (stopName != newName) {
                m_ffi.deleteNetworkInstances({newName}, &ignored);
            }
            QString runErr;
            const bool started = m_ffi.runNetworkInstance(toml, &runErr);
            QMap<QString, NetworkRuntimeInfo> runtimes = collectParsedRuntimes(m_ffi);
            const bool remoteConn = m_ffi.isConfigServerConnected();
            const bool legacyRun = isLegacyEasyTierGuiRunning();
            if (m_workerStopping.load(std::memory_order_acquire)) {
                return;
            }
            QMetaObject::invokeMethod(this, [self, started, runErr, newName, runtimes = std::move(runtimes), remoteConn, legacyRun]() {
                if (!self || self->m_shuttingDown) {
                    return;
                }
                self->applyRuntimeSnapshot(runtimes, remoteConn, legacyRun);
                if (started) {
                    self->setStatus(QStringLiteral("已应用并重启组网: %1").arg(newName), false);
                } else {
                    self->setStatus(QStringLiteral("重启组网 %1 失败: %2").arg(newName, runErr), true);
                }
                self->endTask();
            }, Qt::QueuedConnection);
        });
    }
    return true;
}

void AppController::toggleNetwork(const QString& instanceId, bool start)
{
    const QString targetId = instanceId.trimmed().isEmpty() ? m_selectedInstanceId : instanceId.trimmed();
    const int idx = findProfileIndexById(targetId);
    if (idx < 0) {
        if (!start && m_runtimes.contains(targetId) && m_ffi.isLoaded()) {
            const QPointer<AppController> self(this);
            enqueueTask([this, self, targetId]() {
                if (m_workerStopping.load(std::memory_order_acquire)) {
                    return;
                }
                QString err;
                const bool ok = m_ffi.deleteNetworkInstances({targetId}, &err);
                QMap<QString, NetworkRuntimeInfo> runtimes = collectParsedRuntimes(m_ffi);
                const bool remoteConn = m_ffi.isConfigServerConnected();
                const bool legacyRun = isLegacyEasyTierGuiRunning();
                if (m_workerStopping.load(std::memory_order_acquire)) {
                    return;
                }
                QMetaObject::invokeMethod(this, [self, ok, err, targetId, runtimes = std::move(runtimes), remoteConn, legacyRun]() {
                    if (!self || self->m_shuttingDown) {
                        return;
                    }
                    self->applyRuntimeSnapshot(runtimes, remoteConn, legacyRun);
                    self->setStatus(ok ? QStringLiteral("已停止组网: %1").arg(targetId)
                                       : QStringLiteral("停止组网失败: %1").arg(err), !ok);
                    self->endTask();
                }, Qt::QueuedConnection);
            });
        }
        return;
    }

    if (!m_ffi.isLoaded()) {
        setStatus(QStringLiteral("EasyTier FFI 未加载: %1").arg(m_ffiErrorText), true);
        return;
    }

    NetworkProfile& profile = m_profiles[idx];
    profile.desiredEnabled = start;
    const QString instName = profile.instanceName;
    const QString toml = start ? generateTomlFromProfile(profile) : QString();
    saveNetworks();
    rebuildNetworkModel();
    if (m_selectedInstanceId == targetId) {
        emit selectionChanged();
    }

    const QPointer<AppController> self(this);
    enqueueTask([this, self, targetId, start, instName, toml]() {
        if (m_workerStopping.load(std::memory_order_acquire)) {
            return;
        }
        QString err;
        bool ok = false;
        if (start) {
            QString ignored;
            m_ffi.deleteNetworkInstances({instName}, &ignored);
            ok = m_ffi.runNetworkInstance(toml, &err);
        } else {
            ok = m_ffi.deleteNetworkInstances({instName}, &err);
        }
        QMap<QString, NetworkRuntimeInfo> runtimes = collectParsedRuntimes(m_ffi);
        const bool remoteConn = m_ffi.isConfigServerConnected();
        const bool legacyRun = isLegacyEasyTierGuiRunning();
        if (m_workerStopping.load(std::memory_order_acquire)) {
            return;
        }
        QMetaObject::invokeMethod(this, [self, targetId, ok, start, err, instName, runtimes = std::move(runtimes), remoteConn, legacyRun]() {
            if (!self || self->m_shuttingDown) {
                return;
            }
            if (start && !ok) {
                const int pIdx = self->findProfileIndexById(targetId);
                if (pIdx >= 0 && self->m_profiles.at(pIdx).desiredEnabled) {
                    self->m_profiles[pIdx].desiredEnabled = false;
                    self->saveNetworks();
                    if (self->m_selectedInstanceId == targetId) {
                        emit self->selectionChanged();
                    }
                }
            }
            self->applyRuntimeSnapshot(runtimes, remoteConn, legacyRun);
            if (ok) {
                self->setStatus(start ? QStringLiteral("已启动组网: %1").arg(instName)
                                      : QStringLiteral("已停止组网: %1").arg(instName), false);
            } else {
                self->setStatus(start ? QStringLiteral("启动组网 %1 失败: %2").arg(instName, err)
                                      : QStringLiteral("停止组网 %1 失败: %2").arg(instName, err), true);
            }
            self->endTask();
        }, Qt::QueuedConnection);
    });
}

void AppController::restartNetwork(const QString& instanceId)
{
    const QString targetId = instanceId.trimmed().isEmpty() ? m_selectedInstanceId : instanceId.trimmed();
    const int idx = findProfileIndexById(targetId);
    if (idx < 0) {
        setStatus(QStringLiteral("未找到要重启的组网配置"), true);
        return;
    }
    toggleNetwork(targetId, true);
}

void AppController::startAllNetworks()
{
    if (!m_ffi.isLoaded()) {
        setStatus(QStringLiteral("EasyTier FFI 未加载: %1").arg(m_ffiErrorText), true);
        return;
    }
    if (m_profiles.isEmpty()) {
        setStatus(QStringLiteral("暂无可启动的组网配置"), false);
        return;
    }

    struct StartItem {
        QString name;
        QString toml;
    };
    QList<StartItem> items;
    items.reserve(m_profiles.size());
    for (NetworkProfile& p : m_profiles) {
        p.desiredEnabled = true;
        items.append({p.instanceName, generateTomlFromProfile(p)});
    }
    saveNetworks();
    rebuildNetworkModel();
    emit selectionChanged();

    const QPointer<AppController> self(this);
    enqueueTask([this, self, items = std::move(items)]() {
        if (m_workerStopping.load(std::memory_order_acquire)) {
            return;
        }
        QString ignored;
        const QMap<QString, QString> existing = m_ffi.listInstances(&ignored);
        int okCount = 0;
        int failCount = 0;
        QString firstError;
        for (const StartItem& item : items) {
            if (m_workerStopping.load(std::memory_order_acquire)) {
                return;
            }
            if (existing.contains(item.name)) {
                ++okCount;
                continue;
            }
            QString err;
            if (m_ffi.runNetworkInstance(item.toml, &err)) {
                ++okCount;
            } else {
                ++failCount;
                if (firstError.isEmpty()) {
                    firstError = QStringLiteral("%1: %2").arg(item.name, err);
                }
            }
        }
        QMap<QString, NetworkRuntimeInfo> runtimes = collectParsedRuntimes(m_ffi);
        const bool remoteConn = m_ffi.isConfigServerConnected();
        const bool legacyRun = isLegacyEasyTierGuiRunning();
        if (m_workerStopping.load(std::memory_order_acquire)) {
            return;
        }
        QMetaObject::invokeMethod(this, [self, okCount, failCount, firstError, runtimes = std::move(runtimes), remoteConn, legacyRun]() {
            if (!self || self->m_shuttingDown) {
                return;
            }
            self->applyRuntimeSnapshot(runtimes, remoteConn, legacyRun);
            if (failCount > 0) {
                self->setStatus(QStringLiteral("全部启动完成：成功 %1，失败 %2（%3）").arg(okCount).arg(failCount).arg(firstError), true);
            } else {
                self->setStatus(QStringLiteral("已启动全部 %1 个组网实例").arg(okCount), false);
            }
            self->endTask();
        }, Qt::QueuedConnection);
    });
}

void AppController::stopAllNetworks()
{
    for (NetworkProfile& p : m_profiles) {
        p.desiredEnabled = false;
    }
    saveNetworks();
    rebuildNetworkModel();
    emit selectionChanged();

    if (!m_ffi.isLoaded()) {
        setStatus(QStringLiteral("已标记停止全部组网"), false);
        return;
    }

    const QPointer<AppController> self(this);
    enqueueTask([this, self]() {
        if (m_workerStopping.load(std::memory_order_acquire)) {
            return;
        }
        QString err;
        const bool ok = m_ffi.retainNetworkInstances(QStringList{}, &err);
        QMap<QString, NetworkRuntimeInfo> runtimes = collectParsedRuntimes(m_ffi);
        const bool remoteConn = m_ffi.isConfigServerConnected();
        const bool legacyRun = isLegacyEasyTierGuiRunning();
        if (m_workerStopping.load(std::memory_order_acquire)) {
            return;
        }
        QMetaObject::invokeMethod(this, [self, ok, err, runtimes = std::move(runtimes), remoteConn, legacyRun]() {
            if (!self || self->m_shuttingDown) {
                return;
            }
            self->applyRuntimeSnapshot(runtimes, remoteConn, legacyRun);
            self->setStatus(ok ? QStringLiteral("已停止全部组网实例")
                               : QStringLiteral("停止全部组网失败: %1").arg(err), !ok);
            self->endTask();
        }, Qt::QueuedConnection);
    });
}

QVariantMap AppController::validateToml(const QString& toml)
{
    if (toml.trimmed().isEmpty()) {
        return {
            {QStringLiteral("ok"), false},
            {QStringLiteral("error"), QStringLiteral("TOML 内容不能为空")},
        };
    }
    QString err;
    bool ok = false;
    if (m_ffi.isLoaded()) {
        ok = m_ffi.parseConfig(toml, &err);
    } else {
        NetworkProfile parsed;
        ok = parseProfileFromToml(toml, &parsed, &err);
    }
    return {
        {QStringLiteral("ok"), ok},
        {QStringLiteral("error"), err},
    };
}

QString AppController::generateTomlPreview(const QVariantMap& map)
{
    const NetworkProfile profile = NetworkProfile::fromVariantMap(map);
    return generateTomlFromProfile(profile, true);
}

QVariantMap AppController::parseTomlToProfileMap(const QString& toml)
{
    NetworkProfile parsed;
    QString err;
    const bool ok = parseProfileFromToml(toml, &parsed, &err);
    if (!ok) {
        return {
            {QStringLiteral("ok"), false},
            {QStringLiteral("error"), err},
            {QStringLiteral("profile"), QVariantMap{}},
        };
    }
    if (parsed.instanceId.trimmed().isEmpty()) {
        const int idx = findProfileIndexById(m_selectedInstanceId);
        if (idx >= 0) {
            parsed.instanceId = m_profiles.at(idx).instanceId;
        }
    }
    return {
        {QStringLiteral("ok"), true},
        {QStringLiteral("error"), QString()},
        {QStringLiteral("profile"), parsed.toVariantMap()},
    };
}

bool AppController::importTomlText(const QString& toml, bool replaceSelected)
{
    if (toml.trimmed().isEmpty()) {
        setStatus(QStringLiteral("导入失败：TOML 内容为空"), true);
        return false;
    }

    NetworkProfile parsed;
    QString parseErr;
    if (!parseProfileFromToml(toml, &parsed, &parseErr)) {
        setStatus(QStringLiteral("导入 TOML 解析失败: %1").arg(parseErr), true);
        return false;
    }
    if (m_ffi.isLoaded()) {
        QString ffiErr;
        if (!m_ffi.parseConfig(toml, &ffiErr)) {
            setStatus(QStringLiteral("导入 TOML 校验失败: %1").arg(ffiErr), true);
            return false;
        }
    }

    parsed.rawToml = toml;

    const int selIdx = replaceSelected ? findProfileIndexById(m_selectedInstanceId) : -1;
    if (selIdx >= 0) {
        const NetworkProfile& current = m_profiles.at(selIdx);
        parsed.instanceId = current.instanceId;
        parsed.desiredEnabled = current.desiredEnabled;
        parsed.instanceName = makeUniqueInstanceName(
            parsed.instanceName.trimmed().isEmpty() ? current.instanceName : parsed.instanceName,
            current.instanceId);
        m_profiles[selIdx] = parsed;
    } else {
        if (parsed.instanceId.trimmed().isEmpty() || findProfileIndexById(parsed.instanceId) >= 0) {
            parsed.instanceId = QUuid::createUuid().toString(QUuid::WithoutBraces);
        }
        parsed.instanceName = makeUniqueInstanceName(
            parsed.instanceName.trimmed().isEmpty() ? QStringLiteral("imported") : parsed.instanceName);
        parsed.desiredEnabled = false;
        m_profiles.append(parsed);
    }

    saveNetworks();
    if (m_remoteMode) {
        m_remoteMode = false;
        emit remoteStateChanged();
    }
    m_selectedInstanceId = parsed.instanceId;
    rebuildNetworkModel();
    syncSelectedRuntimeModels();
    emit selectionChanged();
    emit runtimeChanged();
    setStatus(QStringLiteral("已导入 TOML 配置: %1").arg(parsed.instanceName), false);
    return true;
}

void AppController::importTomlFile()
{
    if (!isWindowsPlatform()) {
        return;
    }
    std::vector<wchar_t> fileBuf(4096, L'\0');
    OPENFILENAMEW ofn{};
    ofn.lStructSize = sizeof(ofn);
    ofn.hwndOwner = m_window ? reinterpret_cast<HWND>(m_window->winId()) : nullptr;
    ofn.lpstrFilter = L"TOML 配置文件 (*.toml)\0*.toml\0所有文件 (*.*)\0*.*\0\0";
    ofn.lpstrFile = fileBuf.data();
    ofn.nMaxFile = static_cast<DWORD>(fileBuf.size());
    ofn.lpstrTitle = L"导入 EasyTier TOML 配置";
    ofn.Flags = OFN_FILEMUSTEXIST | OFN_PATHMUSTEXIST | OFN_NOCHANGEDIR;

    setDialogOpen(true);
    const BOOL picked = ::GetOpenFileNameW(&ofn);
    setDialogOpen(false);
    if (!picked) {
        return;
    }

    const QString filePath = QString::fromWCharArray(fileBuf.data());
    QFile file(filePath);
    if (!file.open(QIODevice::ReadOnly)) {
        setStatus(QStringLiteral("无法读取文件: %1").arg(QDir::toNativeSeparators(filePath)), true);
        return;
    }
    const QString content = QString::fromUtf8(file.readAll());
    if (importTomlText(content, false)) {
        setActiveTab(2);
        emit openConfigTabRequested();
    }
}

void AppController::exportTomlFile(const QString& toml, const QString& suggestedName)
{
    if (!isWindowsPlatform()) {
        return;
    }
    const QString cleanName = sanitizeSuggestedFileName(suggestedName);
    std::vector<wchar_t> fileBuf(4096, L'\0');
    const std::wstring wName = cleanName.toStdWString();
    const std::size_t copyLen = std::min<std::size_t>(wName.size(), fileBuf.size() - 1);
    std::copy_n(wName.c_str(), copyLen, fileBuf.data());

    OPENFILENAMEW ofn{};
    ofn.lStructSize = sizeof(ofn);
    ofn.hwndOwner = m_window ? reinterpret_cast<HWND>(m_window->winId()) : nullptr;
    ofn.lpstrFilter = L"TOML 配置文件 (*.toml)\0*.toml\0所有文件 (*.*)\0*.*\0\0";
    ofn.lpstrFile = fileBuf.data();
    ofn.nMaxFile = static_cast<DWORD>(fileBuf.size());
    ofn.lpstrDefExt = L"toml";
    ofn.lpstrTitle = L"导出 EasyTier TOML 配置";
    ofn.Flags = OFN_OVERWRITEPROMPT | OFN_PATHMUSTEXIST | OFN_NOCHANGEDIR;

    setDialogOpen(true);
    const BOOL picked = ::GetSaveFileNameW(&ofn);
    setDialogOpen(false);
    if (!picked) {
        return;
    }

    const QString filePath = QString::fromWCharArray(fileBuf.data());
    QSaveFile file(filePath);
    if (!file.open(QIODevice::WriteOnly)) {
        setStatus(QStringLiteral("导出失败，无法写入文件: %1").arg(QDir::toNativeSeparators(filePath)), true);
        return;
    }
    file.write(toml.toUtf8());
    if (!file.commit()) {
        setStatus(QStringLiteral("导出失败，保存文件出错: %1").arg(QDir::toNativeSeparators(filePath)), true);
        return;
    }
    setStatus(QStringLiteral("已导出 TOML 到: %1").arg(QDir::toNativeSeparators(filePath)), false);
}

void AppController::copyText(const QString& text)
{
    if (QClipboard* cb = QGuiApplication::clipboard()) {
        cb->setText(text);
        setStatus(QStringLiteral("已复制到剪贴板"), false);
    }
}

void AppController::fetchVpnPortalInfo(const QString& instanceId)
{
    const QString targetId = instanceId.trimmed().isEmpty() ? m_selectedInstanceId : instanceId.trimmed();
    QString instName = targetId;
    const int idx = findProfileIndexById(targetId);
    if (idx >= 0) {
        instName = m_profiles.at(idx).instanceName;
    }

    if (!m_ffi.isLoaded()) {
        VpnPortalSummary errSummary;
        errSummary.available = false;
        errSummary.errorMsg = QStringLiteral("EasyTier FFI 未加载");
        emit vpnPortalReady(errSummary.toVariantMap());
        return;
    }

    const QPointer<AppController> self(this);
    enqueueTask([this, self, instName]() {
        if (m_workerStopping.load(std::memory_order_acquire)) {
            return;
        }
        QString err;
        VpnPortalSummary summary = m_ffi.fetchVpnPortalInfo(instName, &err);
        if (m_workerStopping.load(std::memory_order_acquire)) {
            return;
        }
        QMetaObject::invokeMethod(this, [self, summary = std::move(summary)]() {
            if (!self || self->m_shuttingDown) {
                return;
            }
            emit self->vpnPortalReady(summary.toVariantMap());
            self->endTask();
        }, Qt::QueuedConnection);
    });
}

void AppController::setRemoteMode(bool enabled)
{
    if (enabled && m_autoBypassMode) {
        m_autoBypassMode = false;
        emit autoBypassChanged();
    }
    if (m_remoteMode == enabled) {
        return;
    }
    m_remoteMode = enabled;
    emit remoteStateChanged();
    if (enabled && m_ffi.isLoaded()) {
        pollRuntimeAsync(false);
    }
}

void AppController::setAutoBypassMode(bool enabled)
{
    if (enabled && m_remoteMode) {
        m_remoteMode = false;
        emit remoteStateChanged();
    }
    if (m_autoBypassMode == enabled) {
        return;
    }
    m_autoBypassMode = enabled;
    emit autoBypassChanged();
    if (enabled && m_lastNetEnv.checkedAt.isEmpty()) {
        triggerAutoBypassCheckNow(true);
    }
}

void AppController::loadAutoBypassSettings()
{
    m_autoBypass = AutoBypassSettings{};
    if (!m_dataDir.trimmed().isEmpty()) {
        QFile file(QDir(m_dataDir).filePath(QStringLiteral("auto-bypass.json")));
        if (file.open(QIODevice::ReadOnly)) {
            const QJsonDocument doc = QJsonDocument::fromJson(file.readAll());
            if (doc.isObject()) {
                m_autoBypass = AutoBypassSettings::fromJson(doc.object());
            }
        }
    }
    if (!m_autoBypass.enabled) {
        m_autoBypassState = QStringLiteral("disabled");
        m_autoBypassReason = QStringLiteral("未启用智能内网避让");
        m_autoBypassStandby = false;
    } else {
        m_autoBypassState = QStringLiteral("probing");
        m_autoBypassReason = QStringLiteral("正在检测当前网络环境…");
    }
    emit autoBypassChanged();
}

void AppController::saveAutoBypassSettingsToDisk() const
{
    if (m_dataDir.trimmed().isEmpty()) {
        return;
    }
    QDir().mkpath(m_dataDir);
    QSaveFile file(QDir(m_dataDir).filePath(QStringLiteral("auto-bypass.json")));
    if (file.open(QIODevice::WriteOnly)) {
        file.write(QJsonDocument(m_autoBypass.toJson()).toJson(QJsonDocument::Indented));
        file.commit();
    }
}

void AppController::syncNetworkWatcherState()
{
    if (m_shuttingDown) {
        return;
    }
    if (m_autoBypass.enabled) {
        if (m_netWatcher && !m_netWatcher->isRunning()) {
            const QPointer<AppController> self(this);
            m_netWatcher->start([self]() {
                if (!self) {
                    return;
                }
                QMetaObject::invokeMethod(self.data(), [self]() {
                    if (!self || self->m_shuttingDown || !self->m_autoBypass.enabled) {
                        return;
                    }
                    if (self->m_autoBypassOverride != QLatin1String("auto")) {
                        return;
                    }
                    const qint64 now = QDateTime::currentMSecsSinceEpoch();
                    if (now - self->m_lastSelfTransitionMs < 2500) {
                        return;
                    }
                    self->scheduleAutoBypassCheck(self->m_autoBypass.debounceMs);
                }, Qt::QueuedConnection);
            });
        }
        if (m_netPeriodicTimer && !m_netPeriodicTimer->isActive()) {
            m_netPeriodicTimer->start();
        }
    } else {
        if (m_netDebounceTimer && m_netDebounceTimer->isActive()) {
            m_netDebounceTimer->stop();
        }
        if (m_netRetryTimer && m_netRetryTimer->isActive()) {
            m_netRetryTimer->stop();
        }
        if (m_netPeriodicTimer && m_netPeriodicTimer->isActive()) {
            m_netPeriodicTimer->stop();
        }
        if (m_netWatcher && m_netWatcher->isRunning()) {
            m_netWatcher->stop();
        }
    }
}

void AppController::scheduleAutoBypassCheck(int delayMs)
{
    if (!m_netDebounceTimer || m_shuttingDown) {
        return;
    }
    m_netDebounceTimer->start(qBound(300, delayMs, 10000));
}

void AppController::saveAutoBypassSettings(const QVariantMap& cfg)
{
    const AutoBypassSettings next = AutoBypassSettings::fromVariantMap(cfg);
    if (next.enabled && next.probeTargets.isEmpty() && next.trustedGatewayMacs.isEmpty() && next.trustedSsids.isEmpty()) {
        setStatus(QStringLiteral("启用智能内网避让前，请至少填写一个内网探测锚点、信任网关 MAC 或 Wi-Fi SSID"), true);
        return;
    }
    for (const QString& t : next.probeTargets) {
        QString host;
        quint16 port = 0;
        if (!parseHostPortTarget(t, &host, &port)) {
            setStatus(QStringLiteral("内网探测锚点格式无效（需 IPv4:端口）：%1").arg(t), true);
            return;
        }
    }

    const bool wasEnabled = m_autoBypass.enabled;
    m_autoBypass = next;
    saveAutoBypassSettingsToDisk();
    syncNetworkWatcherState();

    if (!m_autoBypass.enabled) {
        const bool wasStandby = m_autoBypassStandby;
        m_autoBypassOverride = QStringLiteral("auto");
        m_autoBypassStandby = false;
        m_autoBypassState = QStringLiteral("disabled");
        m_autoBypassReason = QStringLiteral("未启用智能内网避让");
        emit autoBypassChanged();
        if (wasEnabled && wasStandby) {
            resumeFromStandbyInternal(false);
        }
        setStatus(QStringLiteral("已关闭智能内网避让"), false);
        return;
    }

    m_noNetRetryCount = 0;
    emit autoBypassChanged();
    setStatus(QStringLiteral("已保存智能内网避让配置，正在立即探测…"), false);
    evaluateAutoBypassAsync(false, true);
}

void AppController::setAutoBypassOverride(const QString& mode)
{
    const QString norm = mode.trimmed().toLower();
    if (norm != QLatin1String("auto") && norm != QLatin1String("force_on") && norm != QLatin1String("force_off")) {
        return;
    }
    m_autoBypassOverride = norm;
    emit autoBypassChanged();

    if (norm == QLatin1String("force_on")) {
        m_autoBypassStandby = false;
        m_autoBypassState = QStringLiteral("forced_on");
        m_autoBypassReason = QStringLiteral("已手动临时强制开启 EasyTier（覆盖自动避让）");
        emit autoBypassChanged();
        resumeFromStandbyInternal(false);
        setStatus(m_autoBypassReason, false);
        return;
    }
    if (norm == QLatin1String("force_off")) {
        m_autoBypassStandby = true;
        m_autoBypassState = QStringLiteral("forced_off");
        m_autoBypassReason = QStringLiteral("已手动临时强制待机（覆盖自动避让）");
        emit autoBypassChanged();
        pauseForStandbyInternal(false);
        setStatus(m_autoBypassReason, false);
        return;
    }

    m_noNetRetryCount = 0;
    evaluateAutoBypassAsync(false, true);
}

void AppController::triggerAutoBypassCheckNow(bool forceProbe)
{
    if (m_shuttingDown) {
        return;
    }
    m_noNetRetryCount = 0;
    evaluateAutoBypassAsync(false, forceProbe);
}

void AppController::addTrustedGatewayMac(const QString& mac)
{
    const QString norm = normalizeMacAddress(mac);
    if (norm.isEmpty()) {
        setStatus(QStringLiteral("无效的 MAC 地址"), true);
        return;
    }
    if (!m_autoBypass.trustedGatewayMacs.contains(norm)) {
        m_autoBypass.trustedGatewayMacs.append(norm);
        saveAutoBypassSettingsToDisk();
        emit autoBypassChanged();
        setStatus(QStringLiteral("已将网关 MAC %1 加入信任列表").arg(norm), false);
        if (m_autoBypass.enabled) {
            evaluateAutoBypassAsync(false, false);
        }
    }
}

void AppController::addTrustedSsid(const QString& ssid)
{
    const QString trimmed = ssid.trimmed();
    if (trimmed.isEmpty()) {
        return;
    }
    if (!m_autoBypass.trustedSsids.contains(trimmed, Qt::CaseInsensitive)) {
        m_autoBypass.trustedSsids.append(trimmed);
        saveAutoBypassSettingsToDisk();
        emit autoBypassChanged();
        setStatus(QStringLiteral("已将 Wi-Fi「%1」加入信任列表").arg(trimmed), false);
        if (m_autoBypass.enabled) {
            evaluateAutoBypassAsync(false, false);
        }
    }
}

void AppController::evaluateAutoBypassAsync(bool notifyOnChange, bool forceProbe)
{
    if (m_shuttingDown) {
        return;
    }
    if (m_autoBypassProbing) {
        m_autoBypassProbeQueued = true;
        m_autoBypassQueuedNotify = m_autoBypassQueuedNotify || notifyOnChange;
        m_autoBypassQueuedForce = m_autoBypassQueuedForce || forceProbe;
        return;
    }

    m_autoBypassProbing = true;
    emit autoBypassChanged();

    const AutoBypassSettings cfg = m_autoBypass;
    const QPointer<AppController> self(this);

    enqueueTask([this, self, cfg, notifyOnChange, forceProbe]() {
        if (m_workerStopping.load(std::memory_order_acquire)) {
            return;
        }
        NetworkEnvironmentSnapshot env = captureNetworkEnvironment(cfg, forceProbe);
        if (m_workerStopping.load(std::memory_order_acquire)) {
            return;
        }
        QMetaObject::invokeMethod(this, [self, env = std::move(env), notifyOnChange, forceProbe]() {
            if (!self || self->m_shuttingDown) {
                return;
            }
            self->m_autoBypassProbing = false;
            self->m_lastNetEnv = env;

            const QString prevState = self->m_autoBypassState;
            const bool prevStandby = self->m_autoBypassStandby;
            const AutoBypassEvaluation ev = evaluateAutoBypassDecision(
                self->m_autoBypass, self->m_autoBypassOverride, env);

            self->m_autoBypassState = ev.state;
            self->m_autoBypassReason = ev.reason;

            if (ev.state == QLatin1String("no_network")) {
                emit self->autoBypassChanged();
                if (self->m_noNetRetryCount < 4 && self->m_netRetryTimer) {
                    ++self->m_noNetRetryCount;
                    self->m_netRetryTimer->start(3000);
                }
            } else if (ev.action == AutoBypassAction::Standby) {
                self->m_noNetRetryCount = 0;
                self->m_autoBypassStandby = true;
                emit self->autoBypassChanged();
                const bool transitioned = !prevStandby || prevState == QLatin1String("active")
                    || prevState == QLatin1String("forced_on") || prevState == QLatin1String("probing");
                self->pauseForStandbyInternal(notifyOnChange && transitioned && prevState != QLatin1String("probing"));
            } else if (ev.action == AutoBypassAction::Active) {
                self->m_noNetRetryCount = 0;
                self->m_autoBypassStandby = false;
                emit self->autoBypassChanged();
                const bool transitioned = prevStandby || prevState == QLatin1String("standby")
                    || prevState == QLatin1String("forced_off");
                self->resumeFromStandbyInternal(notifyOnChange && transitioned);
            } else {
                emit self->autoBypassChanged();
            }

            if (forceProbe) {
                self->endTask();
            }

            if (self->m_autoBypassProbeQueued) {
                const bool qn = self->m_autoBypassQueuedNotify;
                const bool qf = self->m_autoBypassQueuedForce;
                self->m_autoBypassProbeQueued = false;
                self->m_autoBypassQueuedNotify = false;
                self->m_autoBypassQueuedForce = false;
                self->evaluateAutoBypassAsync(qn, qf);
            }
        }, Qt::QueuedConnection);
    }, forceProbe);
}

void AppController::pauseForStandbyInternal(bool notifyUser)
{
    if (m_shuttingDown || !m_ffi.isLoaded()) {
        return;
    }
    const bool hasAnythingRunning = m_remoteConnected || m_runningCount > 0 || !m_runtimes.isEmpty();
    if (!hasAnythingRunning) {
        setStatus(m_autoBypassReason, false);
        return;
    }
    m_lastSelfTransitionMs = QDateTime::currentMSecsSinceEpoch();
    const QPointer<AppController> self(this);
    enqueueTask([this, self, notifyUser]() {
        if (m_workerStopping.load(std::memory_order_acquire)) {
            return;
        }
        QString ignored;
        m_ffi.stopConfigServerClient(&ignored);
        m_ffi.retainNetworkInstances({}, &ignored);
        QMap<QString, NetworkRuntimeInfo> runtimes = collectParsedRuntimes(m_ffi);
        const bool remoteConn = m_ffi.isConfigServerConnected();
        const bool legacyRun = isLegacyEasyTierGuiRunning();
        if (m_workerStopping.load(std::memory_order_acquire)) {
            return;
        }
        QMetaObject::invokeMethod(this, [self, notifyUser, runtimes = std::move(runtimes), remoteConn, legacyRun]() {
            if (!self || self->m_shuttingDown) {
                return;
            }
            self->m_lastSelfTransitionMs = QDateTime::currentMSecsSinceEpoch();
            self->applyRuntimeSnapshot(runtimes, remoteConn, legacyRun);
            self->setStatus(self->m_autoBypassReason, false);
            if (notifyUser && self->m_protocol) {
                self->m_protocol->notifyUser(QStringLiteral("上游局域网已覆盖 EasyTier，本机自动切入待机"));
            }
            self->endTask();
        }, Qt::QueuedConnection);
    });
}

void AppController::resumeFromStandbyInternal(bool notifyUser)
{
    if (m_shuttingDown || !m_ffi.isLoaded()) {
        return;
    }
    m_lastSelfTransitionMs = QDateTime::currentMSecsSinceEpoch();
    if (m_remoteConfig.enabled && !m_remoteConfig.serverUrl.trimmed().isEmpty()) {
        if (!m_remoteConnected) {
            startRemoteServerInternal();
            if (notifyUser && m_protocol) {
                m_protocol->notifyUser(QStringLiteral("已切换到外部网络，正在自动连接 EasyTier…"));
            }
        }
        return;
    }
    if (m_autoStartSaved) {
        bool anyNeedStart = false;
        for (const NetworkProfile& p : m_profiles) {
            if (p.desiredEnabled && !isProfileRunning(p)) {
                anyNeedStart = true;
                break;
            }
        }
        if (anyNeedStart) {
            autoStartEnabledNetworks();
            if (notifyUser && m_protocol) {
                m_protocol->notifyUser(QStringLiteral("已切换到外部网络，正在自动启动 EasyTier 组网…"));
            }
        }
    }
}

void AppController::saveAndStartRemoteServer(const QVariantMap& cfg)
{
    RemoteConfigServerSettings next = RemoteConfigServerSettings::fromVariantMap(cfg);
    next.serverUrl = next.serverUrl.trimmed();
    next.hostname = next.hostname.trimmed();
    next.machineId = next.machineId.trimmed();
    if (next.hostname.isEmpty()) {
        next.hostname = QSysInfo::machineHostName().trimmed();
    }
    if (next.serverUrl.isEmpty()) {
        setStatus(QStringLiteral("远程配置服务器地址不能为空"), true);
        return;
    }

    m_remoteConfig = next;
    m_remoteConfig.enabled = true;
    ensureRemoteMachineId();
    saveRemoteConfig();

    m_remoteMode = true;
    emit remoteStateChanged();
    if (m_autoBypass.enabled && m_autoBypassOverride == QLatin1String("auto")) {
        evaluateAutoBypassAsync(false, true);
    } else {
        startRemoteServerInternal();
    }
}

void AppController::stopRemoteServer()
{
    m_remoteConfig.enabled = false;
    saveRemoteConfig();

    if (!m_ffi.isLoaded()) {
        m_remoteConnected = false;
        emit remoteStateChanged();
        setStatus(QStringLiteral("已断开远程配置服务器"), false);
        return;
    }

    const QPointer<AppController> self(this);
    enqueueTask([this, self]() {
        if (m_workerStopping.load(std::memory_order_acquire)) {
            return;
        }
        QString err;
        const bool ok = m_ffi.stopConfigServerClient(&err);
        QMap<QString, NetworkRuntimeInfo> runtimes = collectParsedRuntimes(m_ffi);
        const bool remoteConn = m_ffi.isConfigServerConnected();
        const bool legacyRun = isLegacyEasyTierGuiRunning();
        if (m_workerStopping.load(std::memory_order_acquire)) {
            return;
        }
        QMetaObject::invokeMethod(this, [self, ok, err, runtimes = std::move(runtimes), remoteConn, legacyRun]() {
            if (!self || self->m_shuttingDown) {
                return;
            }
            self->applyRuntimeSnapshot(runtimes, remoteConn, legacyRun);
            self->setStatus(ok ? QStringLiteral("已断开远程配置服务器")
                               : QStringLiteral("断开远程配置服务器失败: %1").arg(err), !ok);
            self->endTask();
        }, Qt::QueuedConnection);
    });
}

void AppController::setAutoStartSaved(bool enabled)
{
    if (m_autoStartSaved == enabled) {
        return;
    }
    m_autoStartSaved = enabled;
    emit settingsChanged();
    pushSettingsUpdate();
    setStatus(enabled ? QStringLiteral("已开启启动时自动恢复组网")
                      : QStringLiteral("已关闭启动时自动恢复组网"), false);
}

void AppController::refreshNow()
{
    if (m_shuttingDown) {
        return;
    }
    if (m_ffi.isLoaded()) {
        pollRuntimeAsync(false);
    }
}

void AppController::checkLegacyGuiConflict()
{
    const bool running = isLegacyEasyTierGuiRunning();
    if (m_legacyGuiRunning != running) {
        m_legacyGuiRunning = running;
        emit runtimeChanged();
    }
}

void AppController::openDataDir()
{
    if (m_dataDir.trimmed().isEmpty()) {
        return;
    }
    QDir().mkpath(m_dataDir);
    if (!isWindowsPlatform()) {
        return;
    }
    const std::wstring nativeDir = QDir::toNativeSeparators(m_dataDir).toStdWString();
    const HINSTANCE res = ::ShellExecuteW(nullptr, L"open", nativeDir.c_str(), nullptr, nullptr, SW_SHOWNORMAL);
    if (reinterpret_cast<INT_PTR>(res) <= 32) {
        setStatus(QStringLiteral("无法打开数据目录: %1").arg(QDir::toNativeSeparators(m_dataDir)), true);
    }
}

QJsonArray AppController::buildQueryItems(const QString& text, int limit) const
{
    QJsonArray items;
    auto pushIfMatch = [&](const QJsonObject& obj, const QString& haystack) {
        if (items.size() >= limit) {
            return;
        }
        if (matchesKeywords(haystack, text)) {
            items.append(obj);
        }
    };

    const QString remoteSuffix = m_remoteConnected ? QStringLiteral(" · 远程配置已连接") : QString();
    const QString panelSub = QStringLiteral("运行中 %1 / 共 %2 个组网%3")
        .arg(m_runningCount)
        .arg(totalCount())
        .arg(remoteSuffix);
    pushIfMatch(
        QJsonObject{
            {QStringLiteral("id"), QStringLiteral("open-panel")},
            {QStringLiteral("title"), QStringLiteral("打开 EasyTier 管理面板")},
            {QStringLiteral("subtitle"), panelSub},
            {QStringLiteral("icon"), QStringLiteral("ph:share-network")},
            {QStringLiteral("score"), 100},
            {QStringLiteral("actions"), QJsonArray{
                QJsonObject{
                    {QStringLiteral("id"), QStringLiteral("default")},
                    {QStringLiteral("title"), QStringLiteral("打开管理界面")},
                    {QStringLiteral("key"), QStringLiteral("Enter")},
                },
                QJsonObject{
                    {QStringLiteral("id"), QStringLiteral("open-panel")},
                    {QStringLiteral("title"), QStringLiteral("打开管理界面")},
                    {QStringLiteral("key"), QStringLiteral("Shift+Enter")},
                },
            }},
        },
        QStringLiteral("打开 EasyTier 管理面板 控制面板 panel gui et easytier 组网 异地组网 vpn mesh ") + panelSub);

    QSet<QString> seenRuntimeKeys;
    int rank = 0;
    for (const NetworkProfile& p : m_profiles) {
        if (items.size() >= limit) {
            break;
        }
        const NetworkRuntimeInfo* rt = runtimeForProfile(p);
        if (rt) {
            if (m_runtimes.contains(p.instanceName)) {
                seenRuntimeKeys.insert(p.instanceName);
            } else if (m_runtimes.contains(p.instanceId)) {
                seenRuntimeKeys.insert(p.instanceId);
            }
        }
        const bool running = rt && rt->running;
        const QString vip = (rt && !rt->virtualIpv4.isEmpty())
            ? rt->virtualIpv4
            : (!p.dhcp && !p.ipv4.isEmpty() ? p.ipv4 : QStringLiteral("DHCP"));
        const int peers = rt ? static_cast<int>(rt->peers.size()) : 0;
        const QString title = running
            ? QStringLiteral("停止组网：%1").arg(p.instanceName)
            : QStringLiteral("启动组网：%1").arg(p.instanceName);
        const QString sub = running
            ? QStringLiteral("运行中 · IP %1 · %2 个节点 · 网络 %3").arg(vip).arg(peers).arg(p.networkName)
            : QStringLiteral("未运行 · IP %1 · 网络 %2").arg(vip, p.networkName);
        const QString hay = QStringLiteral("%1 %2 %3 %4 %5 %6 et easytier 组网 %7")
            .arg(p.instanceId, p.instanceName, p.networkName, p.hostname, vip, title,
                 running ? QStringLiteral("运行中 停止 stop") : QStringLiteral("未运行 启动 start"));

        pushIfMatch(
            QJsonObject{
                {QStringLiteral("id"), QStringLiteral("toggle-net:") + p.instanceId},
                {QStringLiteral("title"), title},
                {QStringLiteral("subtitle"), sub},
                {QStringLiteral("icon"), running ? QStringLiteral("ph:stop-circle") : QStringLiteral("ph:play-circle")},
                {QStringLiteral("score"), qMax(20, 90 - rank)},
                {QStringLiteral("actions"), QJsonArray{
                    QJsonObject{
                        {QStringLiteral("id"), QStringLiteral("default")},
                        {QStringLiteral("title"), running ? QStringLiteral("停止组网") : QStringLiteral("启动组网")},
                        {QStringLiteral("key"), QStringLiteral("Enter")},
                    },
                    QJsonObject{
                        {QStringLiteral("id"), QStringLiteral("open-panel")},
                        {QStringLiteral("title"), QStringLiteral("打开管理界面")},
                        {QStringLiteral("key"), QStringLiteral("Shift+Enter")},
                    },
                }},
            },
            hay);
        ++rank;
    }

    for (auto it = m_runtimes.cbegin(); it != m_runtimes.cend(); ++it) {
        if (items.size() >= limit) {
            break;
        }
        if (seenRuntimeKeys.contains(it.key())) {
            continue;
        }
        const NetworkRuntimeInfo& rt = it.value();
        const QString name = rt.instanceName.isEmpty() ? it.key() : rt.instanceName;
        const QString vip = rt.virtualIpv4.isEmpty() ? QStringLiteral("-") : rt.virtualIpv4;
        const QString sub = QStringLiteral("远程托管 · %1 · IP %2 · %3 个节点")
            .arg(rt.running ? QStringLiteral("运行中") : QStringLiteral("已停止"), vip)
            .arg(rt.peers.size());
        pushIfMatch(
            QJsonObject{
                {QStringLiteral("id"), QStringLiteral("inspect-net:") + it.key()},
                {QStringLiteral("title"), QStringLiteral("远程组网：%1").arg(name)},
                {QStringLiteral("subtitle"), sub},
                {QStringLiteral("icon"), QStringLiteral("ph:cloud-check")},
                {QStringLiteral("score"), qMax(15, 70 - rank)},
                {QStringLiteral("actions"), QJsonArray{
                    QJsonObject{
                        {QStringLiteral("id"), QStringLiteral("default")},
                        {QStringLiteral("title"), QStringLiteral("在面板中查看")},
                        {QStringLiteral("key"), QStringLiteral("Enter")},
                    },
                    QJsonObject{
                        {QStringLiteral("id"), QStringLiteral("open-panel")},
                        {QStringLiteral("title"), QStringLiteral("打开管理界面")},
                        {QStringLiteral("key"), QStringLiteral("Shift+Enter")},
                    },
                }},
            },
            QStringLiteral("远程组网 remote %1 %2 %3 et easytier").arg(it.key(), name, sub));
        ++rank;
    }

    if (m_autoBypass.enabled) {
        const QString modeLabel = m_autoBypassOverride == QLatin1String("force_on")
            ? QStringLiteral("强制开启")
            : (m_autoBypassOverride == QLatin1String("force_off")
                ? QStringLiteral("强制待机")
                : (m_autoBypassStandby ? QStringLiteral("自动待机中") : QStringLiteral("自动运行中")));
        const QString nextId = m_autoBypassStandby
            ? QStringLiteral("bypass-force-on")
            : (m_autoBypassOverride == QLatin1String("auto")
                ? QStringLiteral("bypass-recheck")
                : QStringLiteral("bypass-auto"));
        const QString nextActTitle = m_autoBypassStandby
            ? QStringLiteral("临时强制开启 EasyTier")
            : (m_autoBypassOverride == QLatin1String("auto")
                ? QStringLiteral("立即重新检测网络")
                : QStringLiteral("恢复自动避让模式"));
        pushIfMatch(
            QJsonObject{
                {QStringLiteral("id"), nextId},
                {QStringLiteral("title"), QStringLiteral("智能避让：%1").arg(modeLabel)},
                {QStringLiteral("subtitle"), m_autoBypassReason},
                {QStringLiteral("icon"), m_autoBypassStandby ? QStringLiteral("ph:shield-check") : QStringLiteral("ph:broadcast")},
                {QStringLiteral("score"), 85},
                {QStringLiteral("actions"), QJsonArray{
                    QJsonObject{{QStringLiteral("id"), QStringLiteral("default")}, {QStringLiteral("title"), nextActTitle}, {QStringLiteral("key"), QStringLiteral("Enter")}},
                    QJsonObject{{QStringLiteral("id"), QStringLiteral("open-autobypass")}, {QStringLiteral("title"), QStringLiteral("打开智能避让设置")}, {QStringLiteral("key"), QStringLiteral("Shift+Enter")}},
                }},
            },
            QStringLiteral("智能避让 待机 自动 局域网 bypass standby auto %1 %2 et easytier").arg(modeLabel, m_autoBypassReason));
    }

    pushIfMatch(
        QJsonObject{
            {QStringLiteral("id"), QStringLiteral("start-all")},
            {QStringLiteral("title"), QStringLiteral("启动全部组网")},
            {QStringLiteral("subtitle"), QStringLiteral("启动全部 %1 个已配置的 EasyTier 组网").arg(m_profiles.size())},
            {QStringLiteral("icon"), QStringLiteral("ph:play")},
            {QStringLiteral("score"), 30},
            {QStringLiteral("actions"), QJsonArray{
                QJsonObject{{QStringLiteral("id"), QStringLiteral("default")}, {QStringLiteral("title"), QStringLiteral("启动全部")}, {QStringLiteral("key"), QStringLiteral("Enter")}},
                QJsonObject{{QStringLiteral("id"), QStringLiteral("open-panel")}, {QStringLiteral("title"), QStringLiteral("打开管理界面")}, {QStringLiteral("key"), QStringLiteral("Shift+Enter")}},
            }},
        },
        QStringLiteral("启动全部 全部启动 start all 组网 et easytier"));

    pushIfMatch(
        QJsonObject{
            {QStringLiteral("id"), QStringLiteral("stop-all")},
            {QStringLiteral("title"), QStringLiteral("停止全部组网")},
            {QStringLiteral("subtitle"), QStringLiteral("停止所有运行中的 EasyTier 组网（当前 %1 个运行中）").arg(m_runningCount)},
            {QStringLiteral("icon"), QStringLiteral("ph:stop")},
            {QStringLiteral("score"), 25},
            {QStringLiteral("actions"), QJsonArray{
                QJsonObject{{QStringLiteral("id"), QStringLiteral("default")}, {QStringLiteral("title"), QStringLiteral("停止全部")}, {QStringLiteral("key"), QStringLiteral("Enter")}},
                QJsonObject{{QStringLiteral("id"), QStringLiteral("open-panel")}, {QStringLiteral("title"), QStringLiteral("打开管理界面")}, {QStringLiteral("key"), QStringLiteral("Shift+Enter")}},
            }},
        },
        QStringLiteral("停止全部 全部停止 stop all 组网 et easytier"));

    pushIfMatch(
        QJsonObject{
            {QStringLiteral("id"), QStringLiteral("create-network")},
            {QStringLiteral("title"), QStringLiteral("新建组网配置")},
            {QStringLiteral("subtitle"), QStringLiteral("创建新的 EasyTier 异地组网并打开配置面板")},
            {QStringLiteral("icon"), QStringLiteral("ph:plus-circle")},
            {QStringLiteral("score"), 20},
            {QStringLiteral("actions"), QJsonArray{
                QJsonObject{{QStringLiteral("id"), QStringLiteral("default")}, {QStringLiteral("title"), QStringLiteral("新建组网")}, {QStringLiteral("key"), QStringLiteral("Enter")}},
                QJsonObject{{QStringLiteral("id"), QStringLiteral("open-panel")}, {QStringLiteral("title"), QStringLiteral("打开管理界面")}, {QStringLiteral("key"), QStringLiteral("Shift+Enter")}},
            }},
        },
        QStringLiteral("新建 组网 配置 new create add et easytier"));

    return items;
}

void AppController::handleMessage(const QJsonValue& id, const QString& method, const QJsonObject& params, bool hasId)
{
    if (method == QLatin1String("initialize")) {
        handleInitialize(id, params, hasId);
    } else if (method == QLatin1String("query")) {
        handleQuery(id, params, hasId);
    } else if (method == QLatin1String("action")) {
        handleAction(id, params, hasId);
    } else if (method == QLatin1String("trayMenu")) {
        handleTrayMenu(id, hasId);
    } else if (method == QLatin1String("menu")) {
        handleMenu(params);
    } else if (method == QLatin1String("showSettings")) {
        if (hasId && m_protocol) {
            m_protocol->respond(id, QJsonObject{});
        }
        showWindow();
    } else if (method == QLatin1String("settingsChanged")) {
        handleSettingsChanged(params);
        if (hasId && m_protocol) {
            m_protocol->respond(id, QJsonObject{});
        }
    } else if (method == QLatin1String("appearance")) {
        handleAppearance(params);
        if (hasId && m_protocol) {
            m_protocol->respond(id, QJsonObject{});
        }
    } else if (method == QLatin1String("cancel")) {
        if (hasId && m_protocol) {
            m_protocol->respond(id, QJsonObject{});
        }
    } else if (method == QLatin1String("shutdown")) {
        handleShutdown(id, hasId);
    } else if (hasId && m_protocol) {
        m_protocol->respondError(id, -32601, QStringLiteral("Method not found: %1").arg(method));
    }
}

void AppController::handleInitialize(const QJsonValue& id, const QJsonObject& params, bool hasId)
{
    m_pluginDir = params.value(QStringLiteral("pluginDir")).toString();
    const QString dataDir = params.value(QStringLiteral("dataDir")).toString();
    if (!dataDir.trimmed().isEmpty()) {
        m_dataDir = dataDir.trimmed();
    }
    if (m_dataDir.trimmed().isEmpty()) {
        m_dataDir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    }

    tryLoadFfi();
    loadSettings();
    if (params.contains(QStringLiteral("settings")) && params.value(QStringLiteral("settings")).isObject()) {
        const QJsonObject s = params.value(QStringLiteral("settings")).toObject();
        if (s.contains(QStringLiteral("autoStartSaved"))) {
            m_autoStartSaved = s.value(QStringLiteral("autoStartSaved")).toBool(true);
            saveSettings();
        }
    }
    loadNetworks();
    loadRemoteConfig();
    loadAutoBypassSettings();

    const QString locale = params.value(QStringLiteral("locale")).toString(QStringLiteral("zh"));
    const QString themeStr = params.value(QStringLiteral("theme")).toString(QStringLiteral("dark"));
    const QJsonObject appearance = params.value(QStringLiteral("appearance")).toObject();
    m_theme->update(ThemeData::fromAppearance(locale, themeStr, appearance));
    emit settingsChanged();
    m_initialized = true;

    if (hasId && m_protocol) {
        m_protocol->respond(id, QJsonObject{
            {QStringLiteral("protocol"), 1},
            {QStringLiteral("protocolVersion"), QStringLiteral("1")},
            {QStringLiteral("name"), QStringLiteral("EasyTier 异地组网")},
        });
    }

    startShowTriggerWatch();
    checkLegacyGuiConflictAsync();
    syncNetworkWatcherState();
    if (m_autoBypass.enabled) {
        evaluateAutoBypassAsync(false, false);
    } else if (m_remoteConfig.enabled && !m_remoteConfig.serverUrl.trimmed().isEmpty()) {
        startRemoteServerInternal();
    } else if (m_autoStartSaved) {
        autoStartEnabledNetworks();
    }
    QTimer::singleShot(3000, this, [this]() {
        if (!m_shuttingDown && (!m_window || !m_window->isVisible())) {
            trimProcessWorkingSet();
        }
    });
}

void AppController::handleQuery(const QJsonValue& id, const QJsonObject& params, bool hasId)
{
    if (!hasId || !m_protocol) {
        return;
    }
    const QString text = params.value(QStringLiteral("text")).toString().trimmed();
    const int limit = qBound(1, params.value(QStringLiteral("limit")).toInt(30), 200);
    const QJsonArray items = buildQueryItems(text, limit);
    m_protocol->respond(id, QJsonObject{
        {QStringLiteral("items"), items},
        {QStringLiteral("rerun"), 0},
        {QStringLiteral("cache"), 0},
    });
}

void AppController::handleAction(const QJsonValue& id, const QJsonObject& params, bool hasId)
{
    auto replyEffects = [this, id, hasId](const QJsonArray& effects) {
        if (hasId && m_protocol) {
            m_protocol->respond(id, QJsonObject{{QStringLiteral("effects"), effects}});
        }
    };
    auto notifyEffect = [](const QString& text) {
        return QJsonObject{{QStringLiteral("type"), QStringLiteral("notify")}, {QStringLiteral("text"), text}};
    };
    auto hideEffect = []() {
        return QJsonObject{{QStringLiteral("type"), QStringLiteral("hide")}};
    };

    const QString act = params.value(QStringLiteral("action")).toString();
    const QString itemId = params.value(QStringLiteral("item")).toObject().value(QStringLiteral("id")).toString();

    if (act == QLatin1String("open-panel") || itemId == QLatin1String("open-panel")) {
        if (itemId.startsWith(QLatin1String("toggle-net:"))) {
            selectNetwork(itemId.mid(11));
        } else if (itemId.startsWith(QLatin1String("inspect-net:"))) {
            selectNetwork(itemId.mid(12));
        }
        QMetaObject::invokeMethod(this, [this]() { showWindow(); }, Qt::QueuedConnection);
        replyEffects({hideEffect()});
        return;
    }

    if (itemId.startsWith(QLatin1String("toggle-net:"))) {
        const QString instId = itemId.mid(11);
        const int idx = findProfileIndexById(instId);
        if (idx >= 0) {
            const NetworkProfile& p = m_profiles.at(idx);
            const bool nextStart = !isProfileRunning(p);
            const QString msg = nextStart
                ? QStringLiteral("正在启动 EasyTier 组网：%1").arg(p.instanceName)
                : QStringLiteral("正在停止 EasyTier 组网：%1").arg(p.instanceName);
            toggleNetwork(instId, nextStart);
            replyEffects({notifyEffect(msg), hideEffect()});
            return;
        }
    }

    if (itemId.startsWith(QLatin1String("inspect-net:"))) {
        const QString key = itemId.mid(12);
        QMetaObject::invokeMethod(this, [this, key]() {
            selectNetwork(key);
            showWindow();
        }, Qt::QueuedConnection);
        replyEffects({hideEffect()});
        return;
    }

    if (itemId == QLatin1String("start-all")) {
        startAllNetworks();
        replyEffects({notifyEffect(QStringLiteral("正在启动全部 EasyTier 组网…")), hideEffect()});
        return;
    }

    if (itemId == QLatin1String("stop-all")) {
        stopAllNetworks();
        replyEffects({notifyEffect(QStringLiteral("正在停止全部 EasyTier 组网…")), hideEffect()});
        return;
    }

    if (act == QLatin1String("open-autobypass") || itemId == QLatin1String("open-autobypass")) {
        QMetaObject::invokeMethod(this, [this]() {
            setAutoBypassMode(true);
            openPage(3, QStringLiteral("bypass"));
            showWindow();
        }, Qt::QueuedConnection);
        replyEffects({hideEffect()});
        return;
    }

    if (itemId == QLatin1String("bypass-force-on")) {
        setAutoBypassOverride(QStringLiteral("force_on"));
        replyEffects({notifyEffect(QStringLiteral("已临时强制开启 EasyTier")), hideEffect()});
        return;
    }

    if (itemId == QLatin1String("bypass-force-off")) {
        setAutoBypassOverride(QStringLiteral("force_off"));
        replyEffects({notifyEffect(QStringLiteral("已临时强制待机 EasyTier")), hideEffect()});
        return;
    }

    if (itemId == QLatin1String("bypass-auto")) {
        setAutoBypassOverride(QStringLiteral("auto"));
        replyEffects({notifyEffect(QStringLiteral("已恢复智能内网避让自动模式")), hideEffect()});
        return;
    }

    if (itemId == QLatin1String("bypass-recheck")) {
        triggerAutoBypassCheckNow(true);
        replyEffects({notifyEffect(QStringLiteral("正在重新检测局域网锚点…")), hideEffect()});
        return;
    }

    if (itemId == QLatin1String("create-network")) {
        QMetaObject::invokeMethod(this, [this]() {
            showWindow();
            createNetwork();
        }, Qt::QueuedConnection);
        replyEffects({hideEffect()});
        return;
    }

    replyEffects({notifyEffect(QStringLiteral("未知操作项：%1").arg(itemId)), hideEffect()});
}

void AppController::handleTrayMenu(const QJsonValue& id, bool hasId)
{
    if (!hasId || !m_protocol) {
        return;
    }

    QString header = QStringLiteral("EasyTier · 运行中 %1 / %2").arg(m_runningCount).arg(totalCount());
    if (m_autoBypassStandby) {
        header += QStringLiteral(" [自动待机]");
    } else if (m_remoteConnected) {
        header += QStringLiteral(" [远程已连接]");
    }

    QJsonArray items;
    items.append(QJsonObject{
        {QStringLiteral("title"), header},
        {QStringLiteral("enabled"), false},
    });
    items.append(QJsonObject{});

    QSet<QString> seenRuntimeKeys;
    for (const NetworkProfile& p : m_profiles) {
        const NetworkRuntimeInfo* rt = runtimeForProfile(p);
        if (rt) {
            if (m_runtimes.contains(p.instanceName)) {
                seenRuntimeKeys.insert(p.instanceName);
            } else if (m_runtimes.contains(p.instanceId)) {
                seenRuntimeKeys.insert(p.instanceId);
            }
        }
        const bool running = rt && rt->running;
        const QString vip = (rt && !rt->virtualIpv4.isEmpty()) ? rt->virtualIpv4 : QString();
        const QString title = vip.isEmpty()
            ? p.instanceName
            : QStringLiteral("%1 (%2)").arg(p.instanceName, vip);
        items.append(QJsonObject{
            {QStringLiteral("id"), QStringLiteral("toggle-net:") + p.instanceId},
            {QStringLiteral("title"), title},
            {QStringLiteral("checked"), running},
        });
    }

    for (auto it = m_runtimes.cbegin(); it != m_runtimes.cend(); ++it) {
        if (seenRuntimeKeys.contains(it.key())) {
            continue;
        }
        const NetworkRuntimeInfo& rt = it.value();
        const QString name = rt.instanceName.isEmpty() ? it.key() : rt.instanceName;
        const QString title = rt.virtualIpv4.isEmpty()
            ? QStringLiteral("[远程] %1").arg(name)
            : QStringLiteral("[远程] %1 (%2)").arg(name, rt.virtualIpv4);
        items.append(QJsonObject{
            {QStringLiteral("id"), QStringLiteral("inspect-net:") + it.key()},
            {QStringLiteral("title"), title},
            {QStringLiteral("checked"), rt.running},
        });
    }

    if (m_profiles.isEmpty() && m_runtimes.isEmpty()) {
        items.append(QJsonObject{
            {QStringLiteral("title"), QStringLiteral("暂无组网配置")},
            {QStringLiteral("enabled"), false},
        });
    }

    items.append(QJsonObject{});
    items.append(QJsonObject{
        {QStringLiteral("id"), QStringLiteral("start-all")},
        {QStringLiteral("title"), QStringLiteral("全部启动")},
    });
    items.append(QJsonObject{
        {QStringLiteral("id"), QStringLiteral("stop-all")},
        {QStringLiteral("title"), QStringLiteral("全部停止")},
    });
    if (m_autoBypass.enabled) {
        items.append(QJsonObject{});
        items.append(QJsonObject{
            {QStringLiteral("id"), QStringLiteral("bypass-auto")},
            {QStringLiteral("title"), QStringLiteral("智能避让：自动模式")},
            {QStringLiteral("checked"), m_autoBypassOverride == QLatin1String("auto")},
        });
        items.append(QJsonObject{
            {QStringLiteral("id"), QStringLiteral("bypass-force-on")},
            {QStringLiteral("title"), QStringLiteral("智能避让：临时强制开启")},
            {QStringLiteral("checked"), m_autoBypassOverride == QLatin1String("force_on")},
        });
        items.append(QJsonObject{
            {QStringLiteral("id"), QStringLiteral("bypass-recheck")},
            {QStringLiteral("title"), QStringLiteral("立即重新检测网络")},
        });
    }
    items.append(QJsonObject{});
    items.append(QJsonObject{
        {QStringLiteral("id"), QStringLiteral("open")},
        {QStringLiteral("title"), QStringLiteral("打开控制面板")},
    });

    m_protocol->respond(id, QJsonObject{{QStringLiteral("items"), items}});
}

void AppController::handleMenu(const QJsonObject& params)
{
    const QString menuId = params.value(QStringLiteral("id")).toString();
    if (menuId == QLatin1String("open") || menuId == QLatin1String("open-panel")) {
        showWindow();
        return;
    }
    if (menuId == QLatin1String("bypass-auto")) {
        setAutoBypassOverride(QStringLiteral("auto"));
        if (m_protocol) {
            m_protocol->notifyUser(QStringLiteral("已恢复智能内网避让自动模式"));
        }
        return;
    }
    if (menuId == QLatin1String("bypass-force-on")) {
        setAutoBypassOverride(QStringLiteral("force_on"));
        if (m_protocol) {
            m_protocol->notifyUser(QStringLiteral("已临时强制开启 EasyTier"));
        }
        return;
    }
    if (menuId == QLatin1String("bypass-recheck")) {
        triggerAutoBypassCheckNow(true);
        if (m_protocol) {
            m_protocol->notifyUser(QStringLiteral("正在重新检测局域网锚点…"));
        }
        return;
    }
    if (menuId == QLatin1String("start-all")) {
        startAllNetworks();
        if (m_protocol) {
            m_protocol->notifyUser(QStringLiteral("正在启动全部 EasyTier 组网…"));
        }
        return;
    }
    if (menuId == QLatin1String("stop-all")) {
        stopAllNetworks();
        if (m_protocol) {
            m_protocol->notifyUser(QStringLiteral("正在停止全部 EasyTier 组网…"));
        }
        return;
    }
    if (menuId.startsWith(QLatin1String("toggle-net:"))) {
        const QString instId = menuId.mid(11);
        const int idx = findProfileIndexById(instId);
        if (idx >= 0) {
            const NetworkProfile& p = m_profiles.at(idx);
            const bool nextStart = !isProfileRunning(p);
            toggleNetwork(instId, nextStart);
            if (m_protocol) {
                m_protocol->notifyUser(
                    nextStart ? QStringLiteral("正在启动 EasyTier 组网：%1").arg(p.instanceName)
                              : QStringLiteral("正在停止 EasyTier 组网：%1").arg(p.instanceName));
            }
        }
        return;
    }
    if (menuId.startsWith(QLatin1String("inspect-net:"))) {
        selectNetwork(menuId.mid(12));
        showWindow();
    }
}

void AppController::handleSettingsChanged(const QJsonObject& params)
{
    const QJsonObject obj = params.contains(QStringLiteral("settings"))
        ? params.value(QStringLiteral("settings")).toObject()
        : params;
    if (obj.contains(QStringLiteral("autoStartSaved"))) {
        m_autoStartSaved = obj.value(QStringLiteral("autoStartSaved")).toBool(true);
        saveSettings();
        emit settingsChanged();
    }
}

void AppController::handleAppearance(const QJsonObject& params)
{
    const QString locale = params.value(QStringLiteral("locale")).toString();
    const QString themeStr = params.value(QStringLiteral("theme")).toString();
    m_theme->update(ThemeData::fromAppearance(locale, themeStr, params));
    if (m_window) {
        applyWindowChrome(m_window.data(), m_theme->data());
    }
}

void AppController::handleShutdown(const QJsonValue& id, bool hasId)
{
    beginShutdown();
    if (hasId && m_protocol) {
        m_protocol->respond(id, QJsonObject{});
    }
    QCoreApplication::quit();
}

} // namespace et
