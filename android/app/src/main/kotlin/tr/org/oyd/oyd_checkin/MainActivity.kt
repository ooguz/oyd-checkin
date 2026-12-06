package tr.org.oyd.oyd_checkin

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ClassicBtPlugin(this, flutterEngine.dartExecutor.binaryMessenger)
    }
}
