package no.vegard.treningsapp

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import android.provider.DocumentsContract.Document
import java.io.IOException

/** Leser og skriver sikkerhetskopier i mappen brukeren har valgt. */
object Backup {
    private val ours = Regex("""Treningsappen-\d{4}-\d{2}-\d{2}\.json""")

    /** Beholder tilgangen til mappen, og gir (adresse, navn). */
    fun keep(context: Context, tree: Uri): Map<String, String> {
        val resolver = context.contentResolver
        val flags = Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
        resolver.takePersistableUriPermission(tree, flags)
        for (p in resolver.persistedUriPermissions)
            if (p.uri != tree) resolver.releasePersistableUriPermission(p.uri, flags)
        val name = resolver.query(folder(tree), arrayOf(Document.COLUMN_DISPLAY_NAME),
            null, null, null)?.use { if (it.moveToFirst()) it.getString(0) else null }
        return mapOf("uri" to tree.toString(), "name" to (name ?: "Valgt mappe"))
    }

    private fun folder(tree: Uri) = DocumentsContract.buildDocumentUriUsingTree(
        tree, DocumentsContract.getTreeDocumentId(tree))

    private fun list(context: Context, tree: Uri): Map<String, Uri> {
        val out = mutableMapOf<String, Uri>()
        context.contentResolver.query(
            DocumentsContract.buildChildDocumentsUriUsingTree(
                tree, DocumentsContract.getTreeDocumentId(tree)),
            arrayOf(Document.COLUMN_DISPLAY_NAME, Document.COLUMN_DOCUMENT_ID),
            null, null, null)?.use {
            while (it.moveToNext()) out[it.getString(0) ?: continue] =
                DocumentsContract.buildDocumentUriUsingTree(tree, it.getString(1))
        }
        return out
    }

    /**
     * Skriver [text] til filen [name], leser den tilbake for å være sikker, og
     * sletter appens egne kopier utover de [keep] nyeste.
     */
    fun write(context: Context, tree: Uri, name: String, text: String, keep: Int) {
        val resolver = context.contentResolver
        val bytes = text.toByteArray()
        val old = list(context, tree)
        val file = old[name]
            ?: DocumentsContract.createDocument(resolver, folder(tree), "application/json", name)
            ?: throw IOException("Fikk ikke laget filen")
        (resolver.openOutputStream(file, "wt") ?: throw IOException("Fikk ikke åpnet filen"))
            .use { it.write(bytes) }
        val back = resolver.openInputStream(file)?.use { it.readBytes() }
        if (back == null || !back.contentEquals(bytes)) throw IOException("Filen ble ikke riktig")
        val copies = (old.keys + name).filter(ours::matches).sortedDescending()
        for (n in copies.drop(keep)) old[n]?.let {
            runCatching { DocumentsContract.deleteDocument(resolver, it) }
        }
    }

    fun read(context: Context, file: Uri): String =
        (context.contentResolver.openInputStream(file) ?: throw IOException("Fikk ikke åpnet filen"))
            .use {
                val bytes = it.readBytes()
                if (bytes.size > 50_000_000) throw IOException("Filen er for stor")
                String(bytes)
            }
}
