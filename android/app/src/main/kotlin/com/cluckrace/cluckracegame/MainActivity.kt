package com.cluckrace.cluckracegame

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * WebView file-upload bridge. The WebView calls into this MethodChannel
 * whenever an <input type="file"> is triggered; we open the system
 * chooser and hand the picked content:// URIs back to Dart.
 *
 * Dependency-free (no file_picker) so the Kotlin-only 10.x plugin cannot
 * ambush the build — see .cursor/rules/gray_part_pitfalls.md §1.
 *
 * The MethodChannel name is unique to this app and must match the one
 * in lib/portal/portal_stage.dart. The request-code constant is
 * arbitrary but must not collide with any other startActivityForResult
 * caller inside the process.
 */
class MainActivity : FlutterActivity() {
    private val mediaBridgeName = "coop/media"
    private val chooserRequestCode = 0x5EED
    private var pendingResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, mediaBridgeName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "choose" -> {
                        val multiple = call.argument<Boolean>("multiple") ?: false
                        val mimes = call.argument<List<String>>("mimeTypes") ?: emptyList()
                        launchChooser(multiple, mimes, result)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun launchChooser(
        multiple: Boolean,
        mimes: List<String>,
        result: MethodChannel.Result,
    ) {
        // Never leak a lingering result if a previous invocation was
        // abandoned (activity torn down, back-out from chooser, ...).
        pendingResult?.success(emptyList<String>())
        pendingResult = result

        val filtered = mimes.filter { it.contains("/") }
        val chooser = Intent(Intent.ACTION_GET_CONTENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            putExtra(Intent.EXTRA_ALLOW_MULTIPLE, multiple)
            when {
                filtered.isEmpty() -> type = "*/*"
                filtered.size == 1 -> type = filtered[0]
                else -> {
                    type = "*/*"
                    putExtra(Intent.EXTRA_MIME_TYPES, filtered.toTypedArray())
                }
            }
        }

        try {
            startActivityForResult(Intent.createChooser(chooser, null), chooserRequestCode)
        } catch (e: Exception) {
            pendingResult = null
            result.success(emptyList<String>())
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != chooserRequestCode) return

        val settle = pendingResult
        pendingResult = null
        if (settle == null) return

        if (resultCode != Activity.RESULT_OK || data == null) {
            settle.success(emptyList<String>())
            return
        }

        val paths = ArrayList<String>()
        val clip = data.clipData
        if (clip != null) {
            for (i in 0 until clip.itemCount) {
                paths.add(clip.getItemAt(i).uri.toString())
            }
        } else {
            data.data?.let { paths.add(it.toString()) }
        }
        settle.success(paths)
    }
}
