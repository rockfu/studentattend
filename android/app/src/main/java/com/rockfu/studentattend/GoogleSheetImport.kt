package com.rockfu.studentattend

import java.net.HttpURLConnection
import java.net.URL
import java.nio.charset.Charset

object GoogleSheetImport {
    fun csvText(link: String): String {
        val export = exportUrl(link) ?: error("請貼上 Google Sheet 連結")
        val response = download(export)
        if (isPrivate(response)) {
            error("未能讀取這個 Google Sheet。請把試算表設為知道連結的人可檢視，或改用 Excel／CSV 檔。")
        }
        if (response.code !in 200..299) {
            error("未能下載 Google Sheet")
        }
        val text = decodeText(response.bytes).trim()
        if (text.isEmpty()) error("這個 Google Sheet 沒有學生資料")
        if (looksLikeHtml(response.bytes)) {
            error("未能讀取這個 Google Sheet。請把試算表設為知道連結的人可檢視，或改用 Excel／CSV 檔。")
        }
        return text
    }

    fun spreadsheetId(link: String): String? {
        val text = extractUrl(link)
        return firstMatch("""/spreadsheets/d/e/([a-zA-Z0-9_-]+)""", text)
            ?: firstMatch("""/spreadsheets/d/([a-zA-Z0-9_-]+)""", text)
    }

    fun exportUrl(link: String): String? {
        val text = extractUrl(link)
        val publishedId = firstMatch("""/spreadsheets/d/e/([a-zA-Z0-9_-]+)""", text)
        if (publishedId != null) {
            val gid = gid(text)
            return if (gid != null) {
                "https://docs.google.com/spreadsheets/d/e/$publishedId/pub?output=csv&gid=$gid&single=true"
            } else {
                "https://docs.google.com/spreadsheets/d/e/$publishedId/pub?output=csv"
            }
        }
        val sheetId = firstMatch("""/spreadsheets/d/([a-zA-Z0-9_-]+)""", text) ?: return null
        val gid = gid(text)
        return if (gid != null) {
            "https://docs.google.com/spreadsheets/d/$sheetId/export?format=csv&gid=$gid"
        } else {
            "https://docs.google.com/spreadsheets/d/$sheetId/export?format=csv"
        }
    }

    fun gid(link: String): String? = firstMatch("""[?&#]gid=([0-9]+)""", extractUrl(link))

    fun extractUrl(text: String): String {
        val trimmed = text.trim()
        val match = firstMatch("""(https?://[^\s]+)""", trimmed) ?: return trimmed
        return match.trimEnd('.', ',', ';', ')', ']', '>', '"', '\'')
    }

    private fun isPrivate(response: DownloadResponse): Boolean {
        val finalUrl = response.finalUrl.lowercase()
        if (finalUrl.contains("accounts.google.com") || finalUrl.contains("servicelogin")) return true
        if (response.code == 401 || response.code == 403) return true
        if (!looksLikeHtml(response.bytes) && !response.contentType.contains("text/html")) return false
        val html = decodeText(response.bytes)
        return html.contains("accounts.google.com", ignoreCase = true) ||
            html.contains("Sign in", ignoreCase = true) ||
            html.contains("ServiceLogin", ignoreCase = true) ||
            html.contains("request access", ignoreCase = true) ||
            html.contains("要求存取權")
    }
}

internal data class DownloadResponse(
    val code: Int,
    val bytes: ByteArray,
    val contentType: String,
    val contentDisposition: String,
    val finalUrl: String,
)

internal fun download(url: String): DownloadResponse {
    val connection = (URL(url).openConnection() as HttpURLConnection).apply {
        instanceFollowRedirects = true
        connectTimeout = 20_000
        readTimeout = 30_000
        setRequestProperty("User-Agent", "Mozilla/5.0")
    }
    return try {
        val code = connection.responseCode
        val stream = if (code in 200..299) connection.inputStream else connection.errorStream
        val bytes = stream?.use { it.readBytes() } ?: ByteArray(0)
        DownloadResponse(
            code = code,
            bytes = bytes,
            contentType = connection.contentType.orEmpty().lowercase(),
            contentDisposition = connection.getHeaderField("Content-Disposition").orEmpty(),
            finalUrl = connection.url?.toString().orEmpty(),
        )
    } finally {
        connection.disconnect()
    }
}

internal fun looksLikeHtml(bytes: ByteArray): Boolean {
    val prefix = bytes.take(64).toByteArray().toString(Charsets.UTF_8).lowercase()
    return prefix.contains("<html") || prefix.contains("<!doctype html")
}

internal fun decodeText(bytes: ByteArray): String {
    return try {
        bytes.toString(Charsets.UTF_8)
    } catch (_: Exception) {
        bytes.toString(Charset.forName("ISO-8859-1"))
    }
}

internal fun firstMatch(pattern: String, text: String): String? {
    return Regex(pattern).find(text)?.groupValues?.getOrNull(1)
}
