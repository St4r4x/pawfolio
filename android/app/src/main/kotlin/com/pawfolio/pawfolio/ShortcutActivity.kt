package com.pawfolio.pawfolio

import android.app.Activity
import android.content.Intent
import android.os.Bundle

/**
 * Hands what was chosen under the app's icon over to the app, without ever showing.
 *
 * Android clears the task of the activity a shortcut names: were it MainActivity, the app would
 * start all over each time, even when it was already open.
 */
class ShortcutActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        startActivity(
            Intent(intent.action)
                .setClass(this, MainActivity::class.java)
                .addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP,
                ),
        )
        finish()
    }
}
