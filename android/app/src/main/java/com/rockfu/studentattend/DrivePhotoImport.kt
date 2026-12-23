package com.rockfu.studentattend

object DrivePhotoImport {
    fun files(link: String): List<Pair<String, ByteArray>> {
        val trimmed = GoogleSheetImport.extractUrl(link)
        if (trimmed.isEmpty()) error("請貼上 Google Drive 相片或資料夾連結")
        folderId(trimmed)?.let { return folderFiles(it) }
        val fileId = fileId(trimmed) ?: error("請貼上 Google Drive 相片或資料夾連結")
        return expand(downloadFile(fileId, "drive-photo.jpg"))
    }

    fun fileId(link: String): String? {
        val text = GoogleSheetImport.extractUrl(link)
        if (folderId(text) != null) return null
        val patterns = listOf(
            """/file/d/([a-zA-Z0-9_-]+)""",
            """[?&]id=([a-zA-Z0-9_-]+)""",
            """/d/([a-zA-Z0-9_-]+)""",
        )
        for (pattern in patterns) {
            firstMatch(pattern, text)?.let { return it }
        }
        return if (Regex("^[a-zA-Z0-9_-]{20,}$").matches(text)) text else null
    }

    fun folderId(link: String): String? {
        return firstMatch("""/folders/([a-zA-Z0-9_-]+)""", GoogleSheetImport.extractUrl(link))
    }

    private fun folderFiles(folderId: String): List<Pair<String, ByteArray>> {
        val urls = listOf(
            "https://drive.google.com/embeddedfolderview?id=$folderId#list",
            "https://drive.google.com/embeddedfolderview?id=$folderId",
            "https://drive.google.com/drive/folders/$folderId",
        )
        var html = ""
        var sawPrivate = false
        for (url in urls) {
            val response = runCatching { download(url) }.getOrNull() ?: continue
            val page = decodeText(response.bytes)
            val entries = folderEntries(page)
            if (looksLikeLogin(page, response.finalUrl) && entries.isEmpty()) {
                sawPrivate = true
                continue
            }
            html = page
            if (entries.isNotEmpty()) break
        }
        val entries = folderEntries(html)
        if (entries.isEmpty()) {
            error(if (sawPrivate) privateMessage() else "這個連結沒有相片")
        }
        return entries.flatMap { expand(downloadFile(it.first, it.second)) }
    }

    private fun expand(file: Pair<String, ByteArray>): List<Pair<String, ByteArray>> {
        if (!looksLikeZip(file.second)) return listOf(file)
        val photos = SpreadsheetImport.photoFiles(file.second)
        if (photos.isEmpty()) error("這個連結沒有相片")
        return photos
    }

    private fun folderEntries(html: String): List<Pair<String, String>> {
        val patterns = listOf(
            """/file/d/([a-zA-Z0-9_-]+)[^>]*>[\s\S]*?flip-entry-title[^>]*>([^<]+)""",
            """/file/d/([a-zA-Z0-9_-]+)[^>]*>([^<]+)""",
        )
        val seen = mutableSetOf<String>()
        val entries = mutableListOf<Pair<String, String>>()
        for (pattern in patterns) {
            Regex(pattern).findAll(html).forEach { match ->
                val id = match.groupValues[1]
                val name = match.groupValues[2].trim()
                if (id.isNotEmpty() && name.isNotEmpty() && seen.add(id)) {
                    entries += id to name
                }
            }
            if (entries.isNotEmpty()) break
        }
        return entries
    }

    private fun downloadFile(id: String, fallbackName: String): Pair<String, ByteArray> {
        val urls = listOf(
            "https://drive.usercontent.google.com/download?id=$id&export=download&confirm=t",
            "https://drive.google.com/uc?export=download&id=$id&confirm=t",
            "https://drive.google.com/uc?export=download&id=$id",
            "https://drive.google.com/thumbnail?id=$id&sz=w2000",
            "https://lh3.googleusercontent.com/d/$id",
        )
        var lastError = "未能下載 Google Drive 相片"
        var sawPrivate = false
        for (url in urls) {
            val response = runCatching { download(url) }.getOrElse {
                lastError = it.message ?: lastError
                continue
            }
            if (isPrivate(response)) {
                sawPrivate = true
                lastError = privateMessage()
                continue
            }
            if (looksLikeHtml(response.bytes)) {
                val html = decodeText(response.bytes)
                val confirmUrl = confirmDownloadUrl(html, id)
                if (confirmUrl != null) {
                    val confirmed = download(confirmUrl)
                    if (isPrivate(confirmed)) error(privateMessage())
                    if (looksLikeImage(confirmed.bytes) || looksLikeZip(confirmed.bytes)) {
                        return fileName(confirmed.contentDisposition, fallbackName) to confirmed.bytes
                    }
                }
                continue
            }
            if (looksLikeImage(response.bytes) || looksLikeZip(response.bytes)) {
                return fileName(response.contentDisposition, fallbackName) to response.bytes
            }
        }
        error(if (sawPrivate) privateMessage() else lastError)
    }

    private fun confirmDownloadUrl(html: String, fileId: String): String? {
        firstMatch("""confirm=([0-9A-Za-z_-]+)""", html)?.let {
            return "https://drive.google.com/uc?export=download&id=$fileId&confirm=$it"
        }
        return if (html.contains("download_warning") || html.contains("virus scan", ignoreCase = true)) {
            "https://drive.usercontent.google.com/download?id=$fileId&export=download&confirm=t"
        } else {
            null
        }
    }

    private fun isPrivate(response: DownloadResponse): Boolean {
        if (looksLikeLogin(decodeText(response.bytes), response.finalUrl)) return true
        return response.code == 401 || response.code == 403
    }

    private fun looksLikeLogin(html: String, finalUrl: String): Boolean {
        val url = finalUrl.lowercase()
        if (url.contains("accounts.google.com") || url.contains("servicelogin")) return true
        if (!html.contains("<html", ignoreCase = true) && !html.contains("<!doctype html", ignoreCase = true)) {
            return false
        }
        return html.contains("accounts.google.com/v3/signin", ignoreCase = true) ||
            html.contains("ServiceLogin", ignoreCase = true) ||
            html.contains("要求存取權") ||
            html.contains("request access", ignoreCase = true)
    }

    private fun fileName(disposition: String, fallback: String): String {
        firstMatch("""filename\*=UTF-8''([^;]+)""", disposition)?.let {
            return java.net.URLDecoder.decode(it, "UTF-8")
        }
        val marker = "filename="
        val index = disposition.indexOf(marker)
        if (index >= 0) {
            var name = disposition.substring(index + marker.length)
            val semicolon = name.indexOf(';')
            if (semicolon >= 0) name = name.substring(0, semicolon)
            name = name.trim().trim('"', '\'')
            if (name.isNotEmpty()) return name
        }
        return fallback
    }

    private fun looksLikeZip(bytes: ByteArray): Boolean {
        return bytes.size >= 4 && bytes[0] == 0x50.toByte() && bytes[1] == 0x4B.toByte()
    }

    private fun looksLikeImage(bytes: ByteArray): Boolean {
        if (bytes.size >= 3 && bytes[0] == 0xFF.toByte() && bytes[1] == 0xD8.toByte() && bytes[2] == 0xFF.toByte()) return true
        if (bytes.size >= 4 && bytes[0] == 0x89.toByte() && bytes[1] == 0x50.toByte() && bytes[2] == 0x4E.toByte() && bytes[3] == 0x47.toByte()) return true
        if (bytes.size > 12 && bytes.copyOfRange(8, 12).toString(Charsets.US_ASCII) == "WEBP") return true
        if (bytes.size > 12 && bytes.copyOfRange(4, 8).toString(Charsets.US_ASCII) == "ftyp") return true
        return false
    }

    private fun privateMessage() = "未能讀取私人 Google Drive 檔案。請把連結設為知道連結的人可檢視，或改用 ZIP 匯入。"
}
