package uz.abdulbosit.calorie

import android.content.Intent
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Ilova ichida yangilash: lib/features/update/update.dart
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "uz.abdulbosit.calorie/update")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "info" -> result.success(
                        mapOf(
                            "version" to packageManager.getPackageInfo(packageName, 0).versionName,
                            "dir" to File(cacheDir, "updates").path,
                        ),
                    )
                    "install" -> {
                        install(File(call.arguments as String))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /** Tizimning o'rnatish oynasi. Ruxsat berilmagan bo'lsa, uni tizimning o'zi so'raydi. */
    private fun install(apk: File) {
        val uri = FileProvider.getUriForFile(this, "$packageName.update", apk)
        startActivity(
            Intent(Intent.ACTION_VIEW)
                .setDataAndType(uri, "application/vnd.android.package-archive")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION),
        )
    }
}
