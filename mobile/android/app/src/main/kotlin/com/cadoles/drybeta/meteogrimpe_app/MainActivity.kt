package com.cadoles.drybeta.meteogrimpe_app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val locator by lazy { Locator(this) }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "drybeta/location")
            .setMethodCallHandler { call, result ->
                if (call.method == "getCurrentPosition") locator.locate(result) else result.notImplemented()
            }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == Locator.PERMISSION_REQUEST) locator.onPermissionResult(grantResults)
    }

    override fun onDestroy() {
        locator.stop()
        super.onDestroy()
    }
}
