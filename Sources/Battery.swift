import IOKit.ps

struct Battery: Equatable {
    let percent: Int
    let pluggedIn: Bool
    let charging: Bool

    static func current() -> Battery? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
            let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else { return nil }
        for source in list {
            guard let item = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                item[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                let capacity = item[kIOPSCurrentCapacityKey] as? Int,
                let maximum = item[kIOPSMaxCapacityKey] as? Int, maximum > 0
            else { continue }
            return Battery(
                percent: capacity * 100 / maximum,
                pluggedIn: item[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue,
                charging: item[kIOPSIsChargingKey] as? Bool == true)
        }
        return nil
    }
}
