package com.tempo.app

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Bundle

class LinkActivity : Activity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val uri = intent?.data
        if (uri != null) handle(uri)
        finish()
    }

    private fun handle(uri: Uri) {
        val habitId = uri.getQueryParameter("habit") ?: return
        when (uri.host) {
            "done", "undo", "add", "relapse" -> {
                val link = uri.toString()
                MainActivity.deliverLink(link) {}
            }
            "open" -> launch("openHabitId", habitId)
        }
    }

    private fun launch(extra: String, habitId: String) {
        startActivity(
            Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
                putExtra(extra, habitId)
            }
        )
    }

}
