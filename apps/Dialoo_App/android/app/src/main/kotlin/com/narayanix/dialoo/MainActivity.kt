package com.narayanix.dialoo

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.ActivityNotFoundException
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.print.PrintManager
import android.text.TextUtils
import android.webkit.WebView
import android.webkit.WebViewClient
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var receiptView: WebView? = null

    private fun printReceipt(text: String) {
        val manager = getSystemService(PrintManager::class.java)
            ?: throw IllegalStateException("Printing unavailable")
        receiptView?.destroy()
        val view = WebView(this)
        receiptView = view
        view.settings.blockNetworkLoads = true
        view.settings.allowFileAccess = false
        view.settings.allowContentAccess = false
        view.webViewClient = object : WebViewClient() {
            private var started = false
            override fun onPageFinished(webView: WebView, url: String?) {
                if (started || isFinishing || receiptView !== view) return
                started = true
                manager.print("Dialoo receipt", view.createPrintDocumentAdapter("Dialoo receipt"), null)
            }
        }
        val content = TextUtils.htmlEncode(text)
        view.loadDataWithBaseURL(null,
            "<!doctype html><meta charset='utf-8'><style>body{font:14px sans-serif;margin:32px}main{white-space:pre-wrap;overflow-wrap:anywhere}</style><main>$content</main>",
            "text/html", "UTF-8", null)
    }

    override fun onDestroy() {
        receiptView?.destroy()
        receiptView = null
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dialoo/receipt").setMethodCallHandler { call, result ->
            if (call.method != "share" && call.method != "print") {
                result.notImplemented()
            } else {
                val text = call.argument<String>("text")
                if (text.isNullOrBlank() || text.length > 100000) {
                    result.error("INVALID_RECEIPT", "Receipt text is unavailable", null)
                } else if (call.method == "print") {
                    try {
                        printReceipt(text)
                        result.success(null)
                    } catch (_: RuntimeException) {
                        result.error("PRINT_UNAVAILABLE", "Printing is unavailable", null)
                    }
                } else {
                    val shareIntent = Intent(Intent.ACTION_SEND).apply {
                        type = "text/plain"
                        putExtra(Intent.EXTRA_TEXT, text)
                    }
                    try {
                        startActivity(Intent.createChooser(shareIntent, null))
                        result.success(null)
                    } catch (_: ActivityNotFoundException) {
                        result.error("SHARE_UNAVAILABLE", "No app can share this receipt", null)
                    }
                }
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel("dialoo_booking", "Dialoo booking updates", NotificationManager.IMPORTANCE_HIGH)
            getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
    }
}
