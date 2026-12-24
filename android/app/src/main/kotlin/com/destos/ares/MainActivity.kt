package com.destos.ares

import android.app.ActivityManager
import android.app.ApplicationExitInfo
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import com.tom_roush.pdfbox.android.PDFBoxResourceLoader
import com.tom_roush.pdfbox.pdmodel.PDDocument
import com.tom_roush.pdfbox.text.PDFTextStripper
import java.io.InputStream
import java.util.zip.ZipInputStream
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Ana etkinlik. Ek olarak "ares/diagnostics" kanalıyla Android'in tuttuğu son
 * çıkış/çökme kayıtlarını (özellikle native çökme izini) Dart tarafına verir.
 */
class MainActivity : FlutterActivity() {

    private var pending: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ares/files")
            .setMethodCallHandler { call, result ->
                if (call.method != "pick") {
                    result.notImplemented()
                } else if (pending != null) {
                    result.error("busy", "Dosya seçici zaten açık", null)
                } else {
                    pending = result
                    val intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
                        .addCategory(Intent.CATEGORY_OPENABLE)
                        .setType(call.argument<String>("type") ?: "*/*")
                        .putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
                    try {
                        startActivityForResult(intent, PICK)
                    } catch (e: Exception) {
                        pending = null
                        result.error("picker", "Dosya seçici açılamadı", null)
                    }
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ares/diagnostics")
            .setMethodCallHandler { call, result ->
                if (call.method == "lastExitReasons") {
                    result.success(readExitReasons())
                } else {
                    result.notImplemented()
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != PICK) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = pending ?: return
        pending = null
        val uris = mutableListOf<Uri>()
        if (resultCode == RESULT_OK) {
            val clip = data?.clipData
            if (clip != null) {
                for (i in 0 until clip.itemCount) uris.add(clip.getItemAt(i).uri)
            } else {
                data?.data?.let { uris.add(it) }
            }
        }
        Thread {
            val files = uris.take(5).map { describe(it) }
            runOnUiThread { result.success(files) }
        }.start()
    }

    private fun describe(uri: Uri): Map<String, Any> {
        var name = "dosya"
        var image = false
        var text = ""
        try {
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use {
                if (it.moveToFirst()) name = it.getString(0) ?: name
            }
            val ext = name.substringAfterLast('.', "").lowercase()
            image = contentResolver.getType(uri)?.startsWith("image/") == true
            if (!image) {
                contentResolver.openInputStream(uri)?.use { text = extract(it, ext) }
            }
        } catch (e: Exception) {
            text = ""
        } catch (e: OutOfMemoryError) {
            text = ""
        }
        return mapOf("name" to name, "text" to text.take(MAX_CHARS), "isImage" to image)
    }

    private fun extract(input: InputStream, ext: String): String = when (ext) {
        "pdf" -> {
            PDFBoxResourceLoader.init(applicationContext)
            PDDocument.load(input).use { doc ->
                PDFTextStripper().apply { endPage = 30 }.getText(doc)
            }
        }
        "zip" -> readZip(input)
        "docx", "xlsx", "pptx" -> readOffice(input)
        else -> {
            val bytes = readLimited(input)
            if (bytes.contains(0.toByte())) "" else String(bytes, Charsets.UTF_8)
        }
    }

    private fun readLimited(input: InputStream): ByteArray {
        val out = java.io.ByteArrayOutputStream()
        val buffer = ByteArray(8192)
        while (out.size() < MAX_BYTES) {
            val n = input.read(buffer)
            if (n < 0) break
            out.write(buffer, 0, n)
        }
        return out.toByteArray()
    }

    /** Zip diske açılmaz: dosya listesi ve metin dosyalarının başı okunur. */
    private fun readZip(input: InputStream): String {
        val names = StringBuilder("Zip içindeki dosyalar:\n")
        val body = StringBuilder()
        ZipInputStream(input).use { zip ->
            var count = 0
            var entry = zip.nextEntry
            while (entry != null && count < 300) {
                if (!entry.isDirectory) {
                    count++
                    names.append(entry.name).append('\n')
                    val ext = entry.name.substringAfterLast('.', "").lowercase()
                    if (ext in TEXT_TYPES && body.length < MAX_CHARS) {
                        body.append("\n## ").append(entry.name).append('\n')
                            .append(String(readLimited(zip), Charsets.UTF_8).take(2000))
                    }
                }
                entry = zip.nextEntry
            }
        }
        return names.toString().take(2000) + body
    }

    private fun readOffice(input: InputStream): String {
        val out = StringBuilder()
        ZipInputStream(input).use { zip ->
            var entry = zip.nextEntry
            while (entry != null && out.length < MAX_CHARS) {
                val n = entry.name
                if (n == "word/document.xml" || n == "xl/sharedStrings.xml" ||
                    n.startsWith("ppt/slides/slide")) {
                    out.append(String(readLimited(zip), Charsets.UTF_8)
                        .replace(Regex("</w:p>|</a:p>|</si>"), "\n")
                        .replace(Regex("<[^>]+>"), "")
                        .replace("&lt;", "<").replace("&gt;", ">").replace("&amp;", "&"))
                }
                entry = zip.nextEntry
            }
        }
        return out.toString()
    }

    private fun readExitReasons(): String {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            return "Android 11 altındaki cihazlarda çıkış kaydı tutulmaz."
        }
        return try {
            val manager = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
            val reasons = manager.getHistoricalProcessExitReasons(packageName, 0, 5)
            if (reasons.isEmpty()) {
                return "Çıkış kaydı yok."
            }
            val builder = StringBuilder()
            for (info in reasons) {
                builder.append("Zaman: ").append(info.timestamp).append('\n')
                builder.append("Neden: ").append(info.reason)
                    .append(" (").append(reasonName(info.reason)).append(")\n")
                builder.append("Açıklama: ").append(info.description ?: "-").append('\n')
                builder.append("Durum: ").append(info.status).append('\n')
                if (info.reason == ApplicationExitInfo.REASON_CRASH_NATIVE) {
                    builder.append(readTrace(info)).append('\n')
                }
                builder.append("---\n")
            }
            builder.toString()
        } catch (e: Exception) {
            "Çıkış kaydı okunamadı: " + e.toString()
        }
    }

    private fun reasonName(reason: Int): String {
        return when (reason) {
            ApplicationExitInfo.REASON_CRASH -> "JAVA_CRASH"
            ApplicationExitInfo.REASON_CRASH_NATIVE -> "NATIVE_CRASH"
            ApplicationExitInfo.REASON_ANR -> "ANR"
            ApplicationExitInfo.REASON_LOW_MEMORY -> "LOW_MEMORY"
            ApplicationExitInfo.REASON_SIGNALED -> "SIGNALED"
            ApplicationExitInfo.REASON_USER_REQUESTED -> "USER_REQUESTED"
            ApplicationExitInfo.REASON_EXCESSIVE_RESOURCE_USAGE -> "EXCESSIVE_RESOURCE_USAGE"
            ApplicationExitInfo.REASON_INITIALIZATION_FAILURE -> "INITIALIZATION_FAILURE"
            ApplicationExitInfo.REASON_PERMISSION_CHANGE -> "PERMISSION_CHANGE"
            ApplicationExitInfo.REASON_EXIT_SELF -> "EXIT_SELF"
            ApplicationExitInfo.REASON_DEPENDENCY_DIED -> "DEPENDENCY_DIED"
            else -> "DIGER"
        }
    }

    private fun readTrace(info: ApplicationExitInfo): String {
        return try {
            val stream = info.traceInputStream
            if (stream == null) {
                "(iz kaydı yok)"
            } else {
                val bytes = stream.use { it.readBytes() }
                "Iz (okunabilir parçalar): " + extractStrings(bytes)
            }
        } catch (e: Exception) {
            "(iz okunamadı: " + e.toString() + ")"
        }
    }

    /**
     * Çökme izindeki okunabilir metin parçalarını ayıklar. Gürültü sayılan bilinen sistem
     * satırları atılır; abort mesajı, kütüphane ve işlev adları kalır.
     */
    private fun extractStrings(bytes: ByteArray): String {
        val seen = LinkedHashSet<String>()
        val current = StringBuilder()
        for (b in bytes) {
            val c = b.toInt() and 0xFF
            if (c in 32..126) {
                current.append(c.toChar())
            } else {
                addIfUseful(current.toString(), seen)
                current.setLength(0)
            }
            if (seen.size >= 120) {
                break
            }
        }
        addIfUseful(current.toString(), seen)
        return seen.joinToString(" | ")
    }

    private fun addIfUseful(text: String, seen: MutableSet<String>) {
        if (text.length < 8) {
            return
        }
        for (noise in NOISE) {
            if (text.contains(noise)) {
                return
            }
        }
        if (HEX.matches(text)) {
            return
        }
        seen.add(text)
    }

    companion object {
        private const val PICK = 4711
        private const val MAX_CHARS = 12000
        private const val MAX_BYTES = 2_000_000
        private val TEXT_TYPES = setOf("txt", "md", "dart", "kt", "java", "json", "yaml", "yml",
            "xml", "gradle", "py", "js", "ts", "html", "css", "csv", "log", "properties")
        private val NOISE = listOf(
            "bionic/libc.so", "libflutter.so", "libhwui.so", "libutils.so",
            "libbinder.so", "libgui.so", "libc++.so", "libandroid_runtime.so",
            "perfetto", "__start_thread", "pthread_cond_wait", "sem_wait", "libGLES"
        )
        private val HEX = Regex("^[0-9a-f]{20,}$")
    }
}
