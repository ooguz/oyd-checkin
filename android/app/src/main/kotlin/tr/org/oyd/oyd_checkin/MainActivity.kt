package tr.org.oyd.oyd_checkin

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var classicBt: ClassicBtPlugin? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        classicBt = ClassicBtPlugin(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
    }

    // The QLn accepts one SPP link: release it when the engine goes away, or
    // a relaunch in the same process could not connect again.
    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        classicBt?.dispose()
        classicBt = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
