#pragma once

#include "core/EasyTierModels.h"

#include <atomic>
#include <functional>
#include <memory>

namespace et {

bool isVirtualOrTunnelAdapterName(const QString& friendlyName, const QString& description);

NetworkEnvironmentSnapshot captureNetworkEnvironment(
    const AutoBypassSettings& settings,
    bool forceRunProbes = false);

class NetworkChangeWatcher {
public:
    using Callback = std::function<void()>;

    NetworkChangeWatcher();
    ~NetworkChangeWatcher();

    NetworkChangeWatcher(const NetworkChangeWatcher&) = delete;
    NetworkChangeWatcher& operator=(const NetworkChangeWatcher&) = delete;

    bool start(Callback onChange);
    void stop();
    bool isRunning() const;

private:
    struct Impl;
    std::unique_ptr<Impl> m_impl;
};

} // namespace et
