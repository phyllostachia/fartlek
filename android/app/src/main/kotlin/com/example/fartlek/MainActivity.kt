package com.example.fartlek

import android.Manifest.permission.*
import android.annotation.SuppressLint
import android.bluetooth.*
import android.bluetooth.le.*
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.*
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.UUID

@SuppressLint("MissingPermission")
class MainActivity : FlutterActivity() {
    private val handler = Handler(Looper.getMainLooper())
    private val adapter get() = getSystemService(BluetoothManager::class.java)?.adapter
    private val service = uuid("180d")
    private val measurement = uuid("2a37")
    private val cccd = uuid("2902")
    private fun uuid(id: String) = UUID.fromString("0000$id-0000-1000-8000-00805f9b34fb")
    private lateinit var channel: MethodChannel
    private var scan: ScanCallback? = null
    private var link: BluetoothGatt? = null
    private var requesting = false
    private val devices = mutableMapOf<String, BluetoothDevice>()
    private val permissions get() = if (Build.VERSION.SDK_INT >= 31)
        arrayOf(BLUETOOTH_SCAN, BLUETOOTH_CONNECT) else arrayOf(ACCESS_FINE_LOCATION)

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        channel = MethodChannel(engine.dartExecutor.binaryMessenger, "fartlek/heart")
        channel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "scan" -> startScan()
                    "stop" -> stopScan()
                    "connect" -> connect(devices[call.arguments as String])
                    "close" -> { stopScan(); closeLink() }
                    "settings" -> startActivity(when (call.arguments) {
                        "bluetooth" -> Intent(Settings.ACTION_BLUETOOTH_SETTINGS)
                        "location" -> Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS)
                        else -> Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                    })
                    else -> return@setMethodCallHandler result.notImplemented()
                }
                result.success(null)
            } catch (e: Exception) {
                stopScan()
                closeLink()
                result.error("ble", e.message, null)
            }
        }
    }

    private fun event(name: String, data: Any? = null) = channel.invokeMethod(name, data)

    private fun startScan() {
        stopScan()
        if (permissions.any { checkSelfPermission(it) != PackageManager.PERMISSION_GRANTED }) {
            requesting = true
            requestPermissions(permissions, 431)
            return
        }
        val radio = adapter ?: return event("unsupported")
        if (!radio.isEnabled) return event("bluetooth")
        if (Build.VERSION.SDK_INT < 31 &&
            Settings.Secure.getInt(contentResolver, Settings.Secure.LOCATION_MODE, 0) == 0
        ) return event("location")
        val scanner = radio.bluetoothLeScanner ?: return event("bluetooth")
        devices.clear()
        val callback = object : ScanCallback() {
            override fun onScanResult(type: Int, result: ScanResult) {
                if (scan !== this) return
                val id = result.device.address
                if (devices.put(id, result.device) == null) {
                    val name = result.scanRecord?.deviceName ?: runCatching { result.device.name }.getOrNull()
                    event("device", listOf(id, name ?: id))
                }
            }
            override fun onScanFailed(code: Int) {
                if (scan === this) { stopScan(); event("failed") }
            }
        }
        scan = callback
        val filter = ScanFilter.Builder().setServiceUuid(ParcelUuid(service)).build()
        scanner.startScan(listOf(filter), ScanSettings.Builder()
            .setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY).build(), callback)
        handler.postDelayed({
            if (scan === callback) { stopScan(); event("done") }
        }, 12000)
    }

    override fun onRequestPermissionsResult(code: Int, names: Array<out String>, grants: IntArray) {
        super.onRequestPermissionsResult(code, names, grants)
        if (code != 431 || !requesting) return
        requesting = false
        if (permissions.any { checkSelfPermission(it) != PackageManager.PERMISSION_GRANTED })
            event("permission")
        else runCatching { startScan() }.onFailure { event("failed") }
    }

    private fun stopScan() {
        requesting = false
        scan?.let { runCatching { adapter?.bluetoothLeScanner?.stopScan(it) } }
        scan = null
    }

    private fun closeLink() {
        val old = link
        link = null
        runCatching { old?.disconnect() }
        runCatching { old?.close() }
    }

    private fun connect(device: BluetoothDevice?) {
        stopScan()
        closeLink()
        link = device?.connectGatt(this, false, callbacks, BluetoothDevice.TRANSPORT_LE)
        val pending = link ?: return event("failed")
        handler.postDelayed({ if (link === pending && !ready) fail() }, 15000)
        ready = false
    }

    private var ready = false
    private fun fail() {
        val reason = if (ready) "lost" else "failed"
        closeLink()
        event(reason)
    }

    // Serialize callbacks and discard events from a superseded GATT session.
    private fun active(g: BluetoothGatt, action: () -> Unit) {
        handler.post { if (link === g) runCatching(action).onFailure { fail() } }
    }

    private val callbacks = object : BluetoothGattCallback() {
        override fun onConnectionStateChange(g: BluetoothGatt, status: Int, state: Int) = active(g) {
            if (status != 0 || state == BluetoothProfile.STATE_DISCONNECTED) fail()
            else if (state == BluetoothProfile.STATE_CONNECTED && !g.discoverServices()) fail()
        }

        override fun onServicesDiscovered(g: BluetoothGatt, status: Int) = active(g) {
            val c = g.getService(service)?.getCharacteristic(measurement)
            val d = c?.getDescriptor(cccd)
            if (status != 0 || c == null || d == null || !g.setCharacteristicNotification(c, true)) {
                fail()
                return@active
            }
            val enable = BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE
            if (Build.VERSION.SDK_INT >= 33) {
                if (g.writeDescriptor(d, enable) != 0) fail()
            } else {
                d.value = enable
                if (!g.writeDescriptor(d)) fail()
            }
        }

        override fun onDescriptorWrite(g: BluetoothGatt, d: BluetoothGattDescriptor, status: Int) = active(g) {
            if (status != 0) fail()
            else { ready = true; event("ready") }
        }

        override fun onCharacteristicChanged(g: BluetoothGatt, c: BluetoothGattCharacteristic, value: ByteArray) {
            if (c.uuid == measurement) active(g) { event("sample", value) }
        }

        override fun onCharacteristicChanged(g: BluetoothGatt, c: BluetoothGattCharacteristic) {
            c.value?.let { onCharacteristicChanged(g, c, it.copyOf()) }
        }
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        stopScan()
        closeLink()
        super.onDestroy()
    }
}
