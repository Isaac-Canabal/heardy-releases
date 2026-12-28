package com.heardy.app

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.OpenableColumns
import java.io.File
import java.io.IOException
import java.util.UUID

/**
 * Audio que otra app abre o comparte con Heardy. Convierte el Intent en copias
 * locales en `cache/incoming` (la carpeta que Dart acepta y borra). Todo lo que
 * llega es ajeno: tope duro de tamaño mientras se copia, nombre de la copia
 * generado aquí (el nombre visible nunca es una ruta) y ninguna ruta propia.
 */
object IncomingAudio {
    const val MAX_BYTES = 100L * 1024 * 1024
    const val CACHE_DIR = "incoming"
    private const val MAX_URIS = 20
    private const val MAX_NAME_LENGTH = 200
    private const val STALE_MS = 24L * 60 * 60 * 1000

    fun isIncoming(intent: Intent?): Boolean = intent != null && when (intent.action) {
        Intent.ACTION_VIEW, Intent.ACTION_SEND, Intent.ACTION_SEND_MULTIPLE -> true
        else -> false
    }

    /** Solo `content://` y `file://`, y como mucho [MAX_URIS]. */
    @Suppress("DEPRECATION")
    fun uris(intent: Intent): List<Uri> {
        val found = when (intent.action) {
            Intent.ACTION_VIEW -> listOfNotNull(intent.data)
            Intent.ACTION_SEND -> listOfNotNull(
                if (Build.VERSION.SDK_INT >= 33) intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
                else intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)
            )
            Intent.ACTION_SEND_MULTIPLE ->
                (if (Build.VERSION.SDK_INT >= 33) intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
                else intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)) ?: emptyList<Uri>()
            else -> emptyList()
        }
        return found.filter { it.scheme == "content" || it.scheme == "file" }.take(MAX_URIS)
    }

    /**
     * Copia cada uri a la caché. Cada elemento es `{name, path}` o `{name, error}`
     * con `error` en `tooLarge` o `unreadable`. No lanza: lo que falla es un
     * `unreadable` de esa uri. Pensado para un hilo de fondo.
     */
    fun resolve(context: Context, uris: List<Uri>): List<Map<String, String>> {
        val dir = File(context.cacheDir, CACHE_DIR)
        dir.mkdirs()
        deleteStale(dir)
        return uris.map { uri ->
            val name = displayName(context, uri)
            try {
                copy(context, uri, dir, name)
            } catch (e: Exception) {
                mapOf("name" to name, "error" to "unreadable")
            }
        }
    }

    private fun copy(context: Context, uri: Uri, dir: File, name: String): Map<String, String> {
        if (uri.scheme == "file" && pointsIntoAppData(context, uri)) {
            return mapOf("name" to name, "error" to "unreadable")
        }
        val declared = declaredSize(context, uri)
        if (declared != null && declared > MAX_BYTES) return mapOf("name" to name, "error" to "tooLarge")

        val ext = extensionFor(name, context.contentResolver.getType(uri))
        val visibleName = if (name.substringAfterLast('.', "").lowercase() == ext) name else "$name.$ext"
        val target = File(dir, "${UUID.randomUUID()}.$ext")
        var copied = 0L
        try {
            val input = context.contentResolver.openInputStream(uri)
                ?: return mapOf("name" to name, "error" to "unreadable")
            input.use { src ->
                target.outputStream().use { out ->
                    val buffer = ByteArray(64 * 1024)
                    while (true) {
                        val n = src.read(buffer)
                        if (n < 0) break
                        copied += n
                        if (copied > MAX_BYTES) {
                            target.delete()
                            return mapOf("name" to name, "error" to "tooLarge")
                        }
                        out.write(buffer, 0, n)
                    }
                }
            }
        } catch (e: IOException) {
            target.delete()
            return mapOf("name" to name, "error" to "unreadable")
        } catch (e: SecurityException) {
            target.delete()
            return mapOf("name" to name, "error" to "unreadable")
        }
        if (copied == 0L) {
            target.delete()
            return mapOf("name" to name, "error" to "unreadable")
        }
        return mapOf("name" to visibleName, "path" to target.absolutePath)
    }

    /** Un `file://` de otra app no puede apuntar a los datos privados de esta. */
    private fun pointsIntoAppData(context: Context, uri: Uri): Boolean {
        val path = uri.path ?: return true
        val canonical = try {
            File(path).canonicalPath
        } catch (e: IOException) {
            return true
        }
        val dataDir = File(context.applicationInfo.dataDir).canonicalPath
        return canonical == dataDir || canonical.startsWith(dataDir + File.separator)
    }

    private fun declaredSize(context: Context, uri: Uri): Long? {
        if (uri.scheme != "content") return null
        return try {
            context.contentResolver.query(uri, arrayOf(OpenableColumns.SIZE), null, null, null)?.use { c ->
                if (c.moveToFirst() && !c.isNull(0)) c.getLong(0) else null
            }
        } catch (e: Exception) {
            null
        }
    }

    /** Nombre para mostrar, sin separadores ni caracteres de control. Nunca se usa como ruta. */
    private fun displayName(context: Context, uri: Uri): String {
        var raw: String? = null
        if (uri.scheme == "content") {
            raw = try {
                context.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
                    if (c.moveToFirst() && !c.isNull(0)) c.getString(0) else null
                }
            } catch (e: Exception) {
                null
            }
        }
        val base = (raw ?: uri.lastPathSegment ?: "audio").substringAfterLast('/').substringAfterLast('\\')
        val clean = base.filter { !it.isISOControl() }.trim().take(MAX_NAME_LENGTH)
        return clean.ifEmpty { "audio" }
    }

    /** Extensión de la copia: la del nombre si es de las admitidas, si no la que dice el tipo MIME. */
    private fun extensionFor(name: String, mime: String?): String {
        val fromName = name.substringAfterLast('.', "").lowercase()
        if (fromName == "m4a" || fromName == "mp4" || fromName == "mp3") return fromName
        return when (mime?.lowercase()) {
            "audio/mp4", "audio/x-m4a", "audio/m4a" -> "m4a"
            "audio/mpeg", "audio/mp3" -> "mp3"
            else -> "bin"
        }
    }

    private fun deleteStale(dir: File) {
        val limit = System.currentTimeMillis() - STALE_MS
        dir.listFiles()?.forEach { if (it.isFile && it.lastModified() < limit) it.delete() }
    }
}
