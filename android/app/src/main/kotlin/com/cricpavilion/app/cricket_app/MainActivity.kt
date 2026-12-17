package com.cricpavilion.app.cricket_app

import android.app.Activity
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.util.Base64
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import kotlin.math.max
import kotlin.math.roundToInt

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.cricpavilion.app/photo_picker"
        private const val REQ_PICK_IMAGE = 4109
    }

    private var pendingResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableHighRefreshRate()
    }

    private fun enableHighRefreshRate() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            try {
                val activeDisplay = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    display
                } else {
                    @Suppress("DEPRECATION")
                    windowManager.defaultDisplay
                }
                val currentMode = activeDisplay?.mode
                val bestMode = activeDisplay?.supportedModes
                    ?.filter { mode ->
                        currentMode == null ||
                            (mode.physicalWidth == currentMode.physicalWidth &&
                                mode.physicalHeight == currentMode.physicalHeight)
                    }
                    ?.maxByOrNull { it.refreshRate }
                if (bestMode != null) {
                    val params: WindowManager.LayoutParams = window.attributes
                    params.preferredDisplayModeId = bestMode.modeId
                    window.attributes = params
                }
            } catch (_: Exception) {
                // Fallback gracefully if OEM restricts display mode switching
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "pickPhotoDataUrl") {
                    if (pendingResult != null) {
                        result.error("BUSY", "Picker already active", null)
                        return@setMethodCallHandler
                    }
                    pendingResult = result
                    val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
                        type = "image/*"
                        addCategory(Intent.CATEGORY_OPENABLE)
                    }
                    startActivityForResult(
                        Intent.createChooser(intent, "Select Photo"),
                        REQ_PICK_IMAGE
                    )
                } else {
                    result.notImplemented()
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQ_PICK_IMAGE) return

        val res = pendingResult
        pendingResult = null
        if (res == null) return

        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            res.success(null)
            return
        }

        val uri: Uri = data.data!!
        Thread {
            try {
                val decoded = contentResolver.openInputStream(uri)?.use { stream ->
                    BitmapFactory.decodeStream(stream)
                }
                if (decoded == null) {
                    runOnUiThread { res.success(null) }
                    return@Thread
                }
                val maxDim = 384f
                val longest = max(decoded.width, decoded.height).toFloat()
                val scaled = if (longest > maxDim) {
                    val scale = maxDim / longest
                    Bitmap.createScaledBitmap(
                        decoded,
                        max(1, (decoded.width * scale).roundToInt()),
                        max(1, (decoded.height * scale).roundToInt()),
                        true
                    )
                } else {
                    decoded
                }
                val out = ByteArrayOutputStream()
                scaled.compress(Bitmap.CompressFormat.JPEG, 80, out)
                if (scaled !== decoded) decoded.recycle()
                val b64 = Base64.encodeToString(out.toByteArray(), Base64.NO_WRAP)
                runOnUiThread { res.success("data:image/jpeg;base64,$b64") }
            } catch (_: Throwable) {
                runOnUiThread { res.success(null) }
            }
        }.start()
    }
}
