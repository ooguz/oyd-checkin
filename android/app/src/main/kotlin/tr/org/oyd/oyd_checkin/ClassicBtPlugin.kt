package tr.org.oyd.oyd_checkin

import android.Manifest
import android.content.Context
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothSocket
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Classic Bluetooth (RFCOMM/SPP) byte pipe for the Zebra QLn320
 * (spec 2026-12-07 §5.5). Channels: `oyd/bt_classic`, `oyd/bt_classic/events`.
 */
class ClassicBtPlugin(private val context: Context, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        private val SPP: UUID = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")
        private const val CONNECT_TIMEOUT_MS = 10_000L
    }

    private val main = Handler(Looper.getMainLooper())
    private val connector = Executors.newCachedThreadPool()
    private val writer = Executors.newSingleThreadExecutor() // keeps writes in order
    private val sockets = ConcurrentHashMap<String, BluetoothSocket>()
    private var sink: EventChannel.EventSink? = null

    private val methodChannel = MethodChannel(messenger, "oyd/bt_classic")
    private val eventChannel = EventChannel(messenger, "oyd/bt_classic/events")

    init {
        methodChannel.setMethodCallHandler(this)
        eventChannel.setStreamHandler(this)
    }

    /** Closes every link and stops the threads; the engine is going away. */
    fun dispose() {
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        sink = null
        for (address in sockets.keys.toList()) closeSocket(address)
        connector.shutdownNow()
        writer.shutdownNow()
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        sink = events
    }

    override fun onCancel(arguments: Any?) {
        sink = null
    }

    private fun emit(event: Map<String, Any>) = main.post { sink?.success(event) }

    private fun adapter(): BluetoothAdapter? =
        (context.getSystemService(Context.BLUETOOTH_SERVICE) as BluetoothManager?)?.adapter

    /**
     * Null when ready, else an error code. The permission itself is requested
     * by the app's BLE scan (flutter_blue_plus) before the bonded list is read,
     * so this bridge never opens a second, competing permission dialog.
     */
    private fun notReady(): String? {
        if (Build.VERSION.SDK_INT >= 31 &&
            context.checkSelfPermission(Manifest.permission.BLUETOOTH_CONNECT) != PackageManager.PERMISSION_GRANTED
        ) {
            return "permission"
        }
        val a = adapter() ?: return "bt_unavailable"
        if (!a.isEnabled) return "bt_off"
        return null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "bondedDevices" -> bonded(result)
            "connect" -> connect(call.argument<String>("address")!!, result)
            "write" -> write(call.argument<String>("address")!!, call.argument<ByteArray>("data")!!, result)
            "close" -> {
                closeSocket(call.argument<String>("address")!!)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    @Suppress("MissingPermission")
    private fun bonded(result: MethodChannel.Result) {
        notReady()?.let { return result.error(it, it, null) }
        val list = adapter()!!.bondedDevices.map {
            mapOf(
                "address" to it.address,
                "name" to it.name,
                "majorClass" to (it.bluetoothClass?.majorDeviceClass ?: 0),
                "type" to it.type,
            )
        }
        result.success(list)
    }

    @Suppress("MissingPermission")
    private fun connect(address: String, result: MethodChannel.Result) {
        notReady()?.let { return result.error(it, it, null) }
        val replied = AtomicBoolean(false)
        var pending: BluetoothSocket? = null
        fun reply(error: String?) {
            if (!replied.compareAndSet(false, true)) return
            main.post { if (error == null) result.success(null) else result.error("connect_failed", error, null) }
        }
        main.postDelayed({
            if (!replied.get()) {
                try { pending?.close() } catch (_: IOException) {}
                reply("timeout")
            }
        }, CONNECT_TIMEOUT_MS)
        connector.execute {
            try {
                val a = adapter()!!
                try {
                    a.cancelDiscovery() // needs BLUETOOTH_SCAN on Android 12+; best effort
                } catch (_: SecurityException) {
                }
                val device = a.getRemoteDevice(address)
                var s = device.createRfcommSocketToServiceRecord(SPP)
                pending = s
                try {
                    s.connect()
                } catch (e: IOException) {
                    try { s.close() } catch (_: IOException) {}
                    if (replied.get()) throw e
                    s = device.createInsecureRfcommSocketToServiceRecord(SPP)
                    pending = s
                    s.connect()
                }
                if (replied.get()) { // timed out meanwhile
                    s.close()
                    return@execute
                }
                closeSocket(address)
                sockets[address] = s
                startReader(address, s)
                reply(null)
            } catch (e: Exception) {
                reply(e.message ?: e.javaClass.simpleName)
            }
        }
    }

    private fun startReader(address: String, s: BluetoothSocket) {
        Thread {
            val buf = ByteArray(1024)
            try {
                val input = s.inputStream
                while (true) {
                    val n = input.read(buf)
                    if (n < 0) break
                    emit(mapOf("address" to address, "data" to buf.copyOf(n)))
                }
            } catch (_: IOException) {
            }
            // Only a link that is still current reports a drop: a socket we
            // closed ourselves (close/reconnect) must not end its successor.
            if (sockets.remove(address, s)) emit(mapOf("address" to address, "connected" to false))
        }.apply { isDaemon = true }.start()
    }

    private fun write(address: String, data: ByteArray, result: MethodChannel.Result) {
        val s = sockets[address] ?: return result.error("write_failed", "not connected", null)
        writer.execute {
            try {
                s.outputStream.write(data)
                s.outputStream.flush()
                main.post { result.success(null) }
            } catch (e: IOException) {
                main.post { result.error("write_failed", e.message, null) }
            }
        }
    }

    private fun closeSocket(address: String) {
        val s = sockets.remove(address) ?: return
        try { s.close() } catch (_: IOException) {}
    }
}
