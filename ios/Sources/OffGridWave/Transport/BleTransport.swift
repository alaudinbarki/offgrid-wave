import Foundation
import CoreBluetooth

/// BLE dual-role (central + peripheral) transport. Duty-cycled scanning is
/// left to `CBCentralManagerScanOptionAllowDuplicatesKey: false` plus the
/// system's own background-scan throttling on iOS (CoreBluetooth does not
/// expose a manual scan-window API the way Android's does) — the
/// resource-efficiency constraint is honored by not fighting the platform.
/// Fragments any payload over the negotiated MTU using
/// `BleFragmentationCodec`.
///
/// NOT INSTRUMENTED-TESTABLE in this environment: CoreBluetooth requires a
/// real radio and (on iOS) user Bluetooth permission; there is no
/// iOS simulator or device available here. This compiles against the real
/// CoreBluetooth API surface but has not been run.
public final class BleTransport: NSObject, Transport {

    public static let serviceUUID = UUID(uuidString: "7A1E9E00-0001-4A7A-8B1E-AA1C3A000000")!
    public static let writeCharacteristicUUID = UUID(uuidString: "7A1E9E00-0002-4A7A-8B1E-AA1C3A000000")!
    public static let notifyCharacteristicUUID = UUID(uuidString: "7A1E9E00-0003-4A7A-8B1E-AA1C3A000000")!

    private static let serviceCBUUID = CBUUID(nsuuid: serviceUUID)
    private static let writeCharacteristicCBUUID = CBUUID(nsuuid: writeCharacteristicUUID)
    private static let notifyCharacteristicCBUUID = CBUUID(nsuuid: notifyCharacteristicUUID)
    private static let defaultMTU = 23 // BLE's minimum negotiated MTU; real connections may negotiate higher.

    public var onEnvelopeReceived: (MessageEnvelope) -> Void = { _ in }
    public var onPeerDiscovered: (String) -> Void = { _ in }

    private var centralManager: CBCentralManager?
    private var peripheralManager: CBPeripheralManager?
    private var connectedPeripherals: [String: CBPeripheral] = [:]
    private var writeCharacteristic: CBMutableCharacteristic?
    private var notifyCharacteristic: CBMutableCharacteristic?
    private var incomingFragments: [String: [Data]] = [:]

    public func start() {
        centralManager = CBCentralManager(delegate: self, queue: nil)
        peripheralManager = CBPeripheralManager(delegate: self, queue: nil)
    }

    public func stop() {
        centralManager?.stopScan()
        peripheralManager?.stopAdvertising()
        connectedPeripherals.values.forEach { centralManager?.cancelPeripheralConnection($0) }
        connectedPeripherals.removeAll()
    }

    public func send(peerId: String, envelope: MessageEnvelope) {
        guard let peripheral = connectedPeripherals[peerId],
              let service = peripheral.services?.first(where: { $0.uuid == Self.serviceCBUUID }),
              let characteristic = service.characteristics?.first(where: { $0.uuid == Self.writeCharacteristicCBUUID }) else { return }
        guard let fragments = try? BleFragmentationCodec.fragment(envelope, mtu: Self.defaultMTU - 3) else { return }
        fragments.forEach { fragment in
            peripheral.writeValue(fragment, for: characteristic, type: .withResponse)
        }
    }

    private func onFragmentReceived(peerId: String, fragment: Data) {
        var fragments = incomingFragments[peerId] ?? []
        fragments.append(fragment)
        incomingFragments[peerId] = fragments
        let total = Int(fragment[fragment.startIndex.advanced(by: 1)])
        guard fragments.count >= total else { return }
        guard let envelope = try? BleFragmentationCodec.reassemble(fragments) else {
            return // wait for more fragments; do not clear the buffer on a transient gap
        }
        onEnvelopeReceived(envelope)
        incomingFragments.removeValue(forKey: peerId)
    }

    // --- Peripheral role: advertise + GATT server, so this device is discoverable and writable. ---

    private func startGattServer() {
        let service = CBMutableService(type: Self.serviceCBUUID, primary: true)
        let write = CBMutableCharacteristic(type: Self.writeCharacteristicCBUUID, properties: [.write], value: nil, permissions: [.writeable])
        let notify = CBMutableCharacteristic(type: Self.notifyCharacteristicCBUUID, properties: [.notify], value: nil, permissions: [.readable])
        service.characteristics = [write, notify]
        writeCharacteristic = write
        notifyCharacteristic = notify
        peripheralManager?.add(service)
    }

    private func startAdvertising() {
        peripheralManager?.startAdvertising([CBAdvertisementDataServiceUUIDsKey: [Self.serviceCBUUID]])
    }
}

extension BleTransport: CBCentralManagerDelegate {
    public func centralManagerDidUpdateState(_ central: CBCentralManager) {
        guard central.state == .poweredOn else { return }
        central.scanForPeripherals(withServices: [Self.serviceCBUUID], options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
    }

    public func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let peerId = peripheral.identifier.uuidString
        onPeerDiscovered(peerId)
        if connectedPeripherals[peerId] == nil {
            connectedPeripherals[peerId] = peripheral
            peripheral.delegate = self
            central.connect(peripheral, options: nil)
        }
    }

    public func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices([Self.serviceCBUUID])
    }
}

extension BleTransport: CBPeripheralDelegate {
    public func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        peripheral.services?.forEach { peripheral.discoverCharacteristics([Self.notifyCharacteristicCBUUID, Self.writeCharacteristicCBUUID], for: $0) }
    }

    public func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        service.characteristics?.filter { $0.uuid == Self.notifyCharacteristicCBUUID }.forEach {
            peripheral.setNotifyValue(true, for: $0)
        }
    }

    public func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard characteristic.uuid == Self.notifyCharacteristicCBUUID, let value = characteristic.value else { return }
        onFragmentReceived(peerId: peripheral.identifier.uuidString, fragment: value)
    }
}

extension BleTransport: CBPeripheralManagerDelegate {
    public func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
        guard peripheral.state == .poweredOn else { return }
        startGattServer()
        startAdvertising()
    }

    public func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveWrite requests: [CBATTRequest]) {
        requests.forEach { request in
            if request.characteristic.uuid == Self.writeCharacteristicCBUUID, let value = request.value {
                onFragmentReceived(peerId: request.central.identifier.uuidString, fragment: value)
            }
            peripheral.respond(to: request, withResult: .success)
        }
    }
}
